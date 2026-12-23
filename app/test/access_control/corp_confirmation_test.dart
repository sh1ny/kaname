import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kaname_app/access_control/logic/connected_access.dart';
import 'package:kaname_app/esi_sso/logic/session_gate.dart';
import 'package:material_ui/material_ui.dart';

import '../support/test_sessions.dart';
import 'corp_support.dart';

const _write = 'groupAssignment', _check = 'groupAssignmentCheck';
const _admin = 'administrator';
void _rows(
  CorpRig r,
  List<Fields> rows, {
  String role = 'member',
  bool grants = true,
  int? active,
}) {
  final protected = role == _admin;
  r.replies['groupIndex'] = (_) => pageOf([
    {
      ...groupRow(
        '8',
        protected ? 'Administrators' : 'Data team',
        admin: r.admin,
        count: role == 'manager' ? 0 : rows.length,
        managers: role == 'manager' ? rows.length : 0,
        protected: protected,
        grants: [if (grants) 'static-data.admin'],
      ),
      'activeAdmins': ?active,
    },
  ], admin: r.admin);
  r.replies['groupPeople'] = (q) =>
      peopleOf(q['role'] == role ? rows : [], admin: r.admin);
}

bool _focus(WidgetTester t, String label) =>
    Focus.of(t.element(find.text(label).last)).hasFocus;
void main() {
  testWidgets(
    'protected membership has eligibility counts and no ordinary editors',
    (t) async {
      final r = CorpRig(t);
      _rows(
        r,
        [person('Solo', own: true), person('Blocked', eligible: false)],
        role: _admin,
        active: 1,
      );
      await r.open(detail, () async {
        for (final label in [
          'Add an administrator',
          'What administrators may do',
          'Manage groups and access',
          'Manage static data',
          'See the health of this install',
          'with the organisation tree and the member-state rules',
          'See EVE request totals',
          'for the whole server, without names',
          'Only one administrator can sign in.',
          "Can't sign in to Kaname now",
        ]) {
          expect(find.text(label), findsOneWidget, reason: label);
        }
        for (final item in [
          'Rename',
          'Archive group',
          'Managers',
          'Add a manager',
        ]) {
          expect(find.text(item), findsNothing);
        }
        expect(r.sent('groupPeople').single['role'], _admin);
      });
    },
  );
  for (final ineligible in [true, false]) {
    testWidgets(
      'administrator appointment repeats the selected identity and never offers Undo: ineligible=$ineligible',
      (t) async {
        final r = CorpRig(t);
        final rows = [person('Solo')];
        _rows(r, rows, role: _admin);
        final wait = Completer<http.Response>();
        r.replies[_write] = (_) => wait.future;
        r.replies['groupSearch'] = (_) => found([
          hit('Tova', number: 1),
          hit('Tova', number: 2, selection: 'second', status: 'none'),
        ]);
        await r.open(detail, () async {
          await r.typeName('Tov');
          await r.tap('Add');
          expect(find.text('Make Tova an administrator?'), findsOneWidget);
          expect(
            find.textContaining('remove other administrators, you too.'),
            findsOneWidget,
          );
          expect(
            find.text(
              'Main · Neither member nor guest · 2 of 2 with this name',
            ),
            findsOneWidget,
          );
          expect(_focus(t, 'Cancel'), isTrue);
          expect(
            find.bySemanticsLabel(
              RegExp(
                'You chose: main, neither member nor guest, 2 of 2 with this name',
              ),
            ),
            findsOneWidget,
          );
          expect(r.sent(_write), isEmpty);
          await r.tap('Make administrator');
          expect(find.text('Adding…'), findsOneWidget);
          expect(r.sent(_write).single['reference'], 'second');
          final row = person('Tova');
          if (!ineligible) rows.add(row);
          wait.complete(
            ineligible
                ? reply({'status': 'invalid', 'issue': 'ineligible'})
                : changed(row: row, inserted: true),
          );
          await t.pumpAndSettle();
          expect(find.text('Undo'), findsNothing);
          if (ineligible) {
            expect(
              find.textContaining('None of their characters can sign in'),
              findsOneWidget,
            );
            expect(_focus(t, 'Close'), isTrue);
            await r.tap('Close');
          } else {
            expect(find.text('Tova is now an administrator.'), findsOneWidget);
            expect(find.text('Make Tova an administrator?'), findsNothing);
          }
        });
      },
    );
  }
  for (final admin in [false, true]) {
    testWidgets(
      'the confirmed duplicate keeps its assignment even if its position changes: admin=$admin',
      (t) async {
        final r = CorpRig(t)..admin = admin;
        final rows = [
          for (var i = 1; i <= 2; i++)
            {
              ...person('Tova', key: '$i', admin: admin),
              'position': i,
              'equalNames': 2,
            },
        ];
        _rows(r, rows);
        r.replies[_write] = (_) => failure();
        await r.open(detail, () async {
          final detailText = '${admin ? 'Member · ' : ''}2 of 2 with this name';
          expect(
            find.bySemanticsLabel(
              'Remove Tova, ${admin ? 'member, ' : ''}2 of 2 with this name',
            ),
            findsOneWidget,
          );
          await r.tap('Remove');
          expect(find.text('Remove Tova from Data team?'), findsOneWidget);
          expect(find.text(detailText), findsNWidgets(2));
          rows.removeAt(0);
          await r.tap('Remove');
          expect(find.text(detailText), findsNWidgets(2));
          expect(r.sent(_write).single['reference'], 'remove-2');
          await r.tap('Close');
          expect(
            find.text(
              "Kaname doesn't know yet whether this person was removed.",
            ),
            findsOneWidget,
          );
          r.replies[_check] = (_) => changed(
            row: person('Tova', key: '2', admin: admin),
          );
          await r.tap('Check');
          expect(r.sent(_check).single['reference'], 'remove-2');
          expect(
            find.text('Checked. Tova is still in Data team.'),
            findsOneWidget,
          );
        });
      },
    );
  }
  for (final role in ['member', 'manager', _admin]) {
    for (final own in [false, true]) {
      for (final standing in ['member', 'guest', 'none']) {
        testWidgets(
          'member questions describe this group and qualify possible loss of entry; manager administrator and self questions warn for the selected role: $role own=$own $standing',
          (t) async {
            final r = CorpRig(t);
            _rows(r, [person('Orrin', own: own, state: standing)], role: role);
            await r.open(detail, () async {
              await r.tap('Remove');
              expect(
                find.textContaining(own ? 'Remove yourself' : 'Remove Orrin'),
                findsOneWidget,
              );
              expect(_focus(t, 'Cancel'), isTrue);
              expect(
                find.textContaining('only way into Kaname'),
                standing == 'none' ? findsOneWidget : findsNothing,
              );
              if (role == 'manager') {
                expect(find.textContaining('stay one'), findsOneWidget);
                expect(find.textContaining('manage static data'), findsNothing);
              }
              if (role == _admin) {
                expect(
                  find.textContaining(
                    own ? "can't add yourself back" : 'open the Admin pages',
                  ),
                  findsOneWidget,
                );
              }
              if (role == 'member') {
                expect(
                  find.text('Data team lets its members manage static data.'),
                  findsOneWidget,
                );
                expect(find.textContaining('may still give'), findsOneWidget);
              }
              await r.tap('Cancel');
              expect(r.sent(_write), isEmpty);
            });
          },
        );
      }
    }
  }
  for (final both in [true, false]) {
    testWidgets(
      'remove and archive questions name the sharing policy right: both=$both',
      (t) async {
        final r = CorpRig(t)..offersPolicy = true;
        const policy = 'manage the sharing policy';
        final what = both ? 'manage static data and $policy' : policy;
        final rows = [
          for (var i = 1; i <= 14; i++) person(i == 1 ? 'Orrin' : 'Pilot $i'),
        ];
        _rows(r, rows);
        final group = groupRow(
          '8',
          'Data team',
          count: 14,
          grants: [if (both) 'static-data.admin', policyRight],
        );
        r.replies['groupIndex'] = (_) => pageOf([group]);
        await r.open(detail, () async {
          await t.tap(find.text('Remove').first);
          await t.pumpAndSettle();
          expect(
            find.text('Data team lets its members $what.'),
            findsOneWidget,
          );
          await r.tap('Cancel');
          await r.tap('Archive group');
          expect(
            find.text(
              'The group lets its 14 members $what. That ends, but something else, such as another group, may still give them the same.',
            ),
            findsOneWidget,
          );
          await r.tap('Cancel');
          _rows(r, [person('Orrin')], role: _admin);
          await r.container.read(connectedAccessProvider.notifier).refresh();
          await t.pumpAndSettle();
          await r.tap('Remove');
          expect(find.text(policy), findsOneWidget);
          await r.tap('Cancel');
          r.offersPolicy = false;
          await r.container.read(connectedAccessProvider.notifier).refresh();
          await t.pumpAndSettle();
          await r.tap('Remove');
          expect(find.text(policy), findsNothing);
          expect(find.text('manage static data'), findsOneWidget);
        });
      },
    );
  }
  testWidgets('an empty grant set has no conditional entry warning', (t) async {
    final r = CorpRig(t);
    _rows(r, [person('Guest', state: 'none')], grants: false);
    await r.open(detail, () async {
      await r.tap('Remove');
      expect(
        find.text(
          'The group gives no rights yet. The whole account leaves it.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('only way'), findsNothing);
    });
  });
  for (final admin in [false, true]) {
    testWidgets(
      'missing names share one manager warning but an admin sees empty accounts: admin=$admin',
      (t) async {
        final r = CorpRig(t)..admin = admin;
        final rows = [
          for (final key in ['one', 'two'])
            person('', key: key, admin: admin, state: 'none'),
        ];
        _rows(r, rows);
        r.replies[_write] = (_) {
          rows.removeLast();
          return changed();
        };
        await r.open(detail, () async {
          await r.tap('Remove');
          expect(
            find.text(
              'Remove this ${admin ? 'account' : 'member'} from Data team?',
            ),
            findsOneWidget,
          );
          expect(
            find.textContaining("can't add it back"),
            admin ? findsOneWidget : findsNothing,
          );
          expect(
            find.textContaining('only way into Kaname'),
            admin ? findsNothing : findsOneWidget,
          );
          await r.tap('Remove anyway');
          expect(r.sent(_write).single['reference'], 'remove-two');
          expect(
            find.text(admin ? 'No character name' : 'No name to show'),
            findsOneWidget,
          );
          if (!admin) {
            expect(
              find.text('This member was removed from Data team.'),
              findsOneWidget,
            );
          }
        });
      },
    );
  }
  testWidgets(
    'Cancel submits nothing and double confirmation sends one removal',
    (t) async {
      final r = CorpRig(t);
      final rows = [person('First'), person('Second')];
      _rows(r, rows);
      final hold = Completer<http.Response>();
      r.replies[_write] = (_) => hold.future;
      await r.open(detail, () async {
        await t.tap(find.text('Remove').first);
        await t.pumpAndSettle();
        await r.tap('Cancel');
        expect(r.sent(_write), isEmpty);
        await t.tap(find.text('Remove').first);
        await t.pumpAndSettle();
        await r.tap('Remove');
        await r.tap('Removing…');
        expect(r.sent(_write).single, {
          'groupId': '8',
          'role': 'member',
          'admin': true,
          'add': false,
          'reference': 'remove-First',
          'revision': 'r1',
        });
        rows.removeAt(0);
        hold.complete(changed());
        await t.pumpAndSettle();
        expect(find.text('First'), findsNothing);
        expect(_focus(t, 'Remove'), isTrue);
        expect(find.text('Undo'), findsNothing);
      });
    },
  );
  for (final others in [false, true]) {
    testWidgets(
      'the last eligible administrator stays when a concurrent removal wins: others=$others',
      (t) async {
        final r = CorpRig(t);
        _rows(
          r,
          [if (others) person('Blocked', eligible: false), person('Solo')],
          role: _admin,
          active: 1,
        );
        r.replies[_write] = (_) => reply({'status': 'lastAdministrator'});
        await r.open(detail, () async {
          await r.tap('Remove');
          await r.tap('Remove');
          expect(
            find.text('Solo is the last active administrator.'),
            findsOneWidget,
          );
          expect(
            find.textContaining("others on the list can't sign in"),
            others ? findsOneWidget : findsNothing,
          );
          await r.tap('Close');
          expect(find.text('Solo'), findsOneWidget);
          expect(
            t
                .widget<EditableText>(find.byType(EditableText))
                .focusNode
                .hasFocus,
            isTrue,
          );
        });
      },
    );
  }
  for (final undo in [true, false]) {
    testWidgets(
      'refused removal or Undo leaves a retryable row without false success: undo=$undo',
      (t) async {
        final r = CorpRig(t);
        final row = person('Pilot');
        final rows = [row];
        _rows(r, rows);
        r.replies['groupSearch'] = (_) => found([hit('Pilot')]);
        r.replies[_write] = (q) =>
            q['add'] == true ? changed(row: row, inserted: true) : failure(429);
        await r.open(detail, () async {
          if (undo) {
            await r.typeName('Pil');
            await r.tap('Add');
            await r.tap('Undo');
          } else {
            await r.tap('Remove');
            await r.tap('Remove');
          }
          expect(find.text("Pilot wasn't removed."), findsOneWidget);
          expect(find.text('Pilot'), findsOneWidget);
          r.replies[_write] = (_) {
            rows.clear();
            return changed();
          };
          await r.tap('Try again');
          expect(
            find.text('Pilot was removed from Data team.'),
            findsOneWidget,
          );
          expect(find.text('Pilot'), findsNothing);
          expect(_focus(t, 'Members'), isTrue);
        });
      },
    );
  }
  for (final replacement in [true, false]) {
    testWidgets(
      'uncertain removal reconciles the original assignment without touching a replacement: replacement=$replacement',
      (t) async {
        final r = CorpRig(t);
        final rows = [person('Pilot')];
        _rows(r, rows);
        r.replies[_write] = (_) => failure();
        await r.open(detail, () async {
          await r.tap('Remove');
          await r.tap('Remove');
          await r.tap('Close');
          expect(find.text('Remove'), findsNothing);
          expect(find.text('Check'), findsOneWidget);
          rows.clear();
          if (replacement) rows.add(person('Pilot', key: 'replacement'));
          r.replies[_check] = (_) => changed(row: rows.firstOrNull);
          await r.tap('Check');
          expect(r.sent(_check).single, r.sent(_write).single);
          expect(r.sent(_write), hasLength(1));
          expect(
            find.text('Remove'),
            replacement ? findsOneWidget : findsNothing,
          );
          expect(
            find.text('Pilot'),
            replacement ? findsOneWidget : findsNothing,
          );
        });
      },
    );
  }
  testWidgets(
    'a vanished row after a cursor restart keeps the original Check reachable',
    (t) async {
      final r = CorpRig(t);
      var removed = false;
      r.replies['groupPeople'] = (q) {
        if (q['role'] == 'manager') return peopleOf([]);
        if (q['after'] != null) {
          return reply({'status': 'invalid', 'people': <Fields>[]});
        }
        return removed
            ? peopleOf([person('Remaining')])
            : peopleOf([person('Pilot')], next: 'old');
      };
      r.replies[_write] = (_) => failure();
      r.replies[_check] = (_) => changed();
      await r.open(detail, () async {
        await r.tap('Remove');
        await r.tap('Remove');
        await r.tap('Close');
        removed = true;
        await r.tap('Show more');
        expect(find.text('Remaining'), findsOneWidget);
        expect(find.text('Check'), findsOneWidget);
        await r.tap('Check');
        expect(r.sent(_check).single, r.sent(_write).single);
        expect(find.text('Pilot was removed from Data team.'), findsOneWidget);
        await r.tap('Remove');
        expect(find.text('Remove Remaining from Data team?'), findsOneWidget);
      });
    },
  );
  for (final role in ['member', 'manager']) {
    testWidgets(
      'self-removal announces once only on the confirmed group: $role',
      (t) async {
        final r = CorpRig(t);
        r.web();
        final rows = [person('Solo', own: true)];
        _rows(r, rows, role: role);
        r.replies[_write] = (_) {
          rows.clear();
          return changed();
        };
        final text = role == 'manager'
            ? 'Solo no longer manages Data team.'
            : 'Solo was removed from Data team.';
        await r.open(detail, () async {
          await r.tap('Remove');
          await r.tap('Remove myself');
          expect(find.text(text), findsOneWidget);
          expect(find.text('Remove'), findsNothing);
          r.router.go(corp);
          await t.pumpAndSettle();
          r.router.go(detail);
          await t.pumpAndSettle();
          expect(find.text(text), findsNothing);
          await r.tap('Rename');
          expect(find.text('Save name'), findsOneWidget);
        });
      },
    );
  }
  for (final destination in ['delegate', 'other', 'blocked', 'ended']) {
    testWidgets(
      'self-removal routes by fresh standing and remaining delegation: $destination',
      (t) async {
        final r = CorpRig(t);
        final web = r.web().server;
        _rows(r, [person('Solo', own: true)], role: _admin);
        final hold = Completer<void>();
        r.replies[_write] = (_) {
          web.holdViewer = hold;
          r.admin = false;
          r.allowed = destination == 'delegate';
          if (destination == 'ended') {
            web.cookie = null;
          } else if (destination == 'blocked') {
            web.standings[web.cookie!] = 'noAccess';
          }
          r.replies['groupIndex'] = (_) => pageOf([
            groupRow('17', 'Still managed', admin: false),
          ], admin: false);
          return changed();
        };
        await r.open(detail, () async {
          expect(r.container.read(gateProvider), isA<GateOpen>());
          await t.pumpAndSettle();
          final initialReads = web.to('/auth/esi/viewer').length;
          await r.tap('Remove');
          await r.tap('Remove myself');
          expect(find.text('Solo'), findsNothing);
          expect(find.text('Still managed'), findsNothing);
          expect(find.text('Cancel'), findsNothing);
          expect(web.to('/auth/esi/viewer').length, initialReads + 1);
          hold.complete();
          await t.pumpAndSettle();
          switch (destination) {
            case 'delegate':
              expect(r.location.toString(), corp);
              expect(find.text('Still managed'), findsOneWidget);
              expect(find.text('New group'), findsNothing);
            case 'other':
              expect(
                find.textContaining("can't open this page any more"),
                findsOneWidget,
              );
            case 'blocked':
              expect(r.container.read(gateProvider), isA<GateNoAccess>());
            case 'ended':
              expect(r.container.read(gateProvider), isA<GateSignIn>());
          }
        });
      },
    );
  }
  for (final change in ['viewer', 'group', 'revoked']) {
    testWidgets('a pending removal loses its target on $change', (t) async {
      final r = CorpRig(t);
      final hold = Completer<http.Response>();
      r.replies[_write] = (_) => hold.future;
      await r.open(detail, () async {
        await r.tap('Remove');
        await r.tap('Remove');
        switch (change) {
          case 'viewer':
            r.replace(await testSession(token: 'c' * 43));
          case 'group':
            r.router.go('$corp?group=9');
          case 'revoked':
            r.allowed = false;
            await r.container.read(connectedAccessProvider.notifier).refresh();
        }
        await t.pumpAndSettle();
        expect(find.text('Cancel'), findsNothing);
        hold.complete(changed());
        await t.pumpAndSettle();
        expect(find.textContaining('was removed'), findsNothing);
        expect(r.sent(_write), hasLength(1));
      });
    });
  }
}
