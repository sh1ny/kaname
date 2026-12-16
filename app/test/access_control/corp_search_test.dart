import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kaname_app/access_control/logic/connected_access.dart';
import 'package:kaname_app/server/logic/server_status.dart';
import 'package:material_ui/material_ui.dart';

import '../support/test_sessions.dart';
import 'corp_support.dart';

void main() {
  const query = 'groupSearch';
  final fields = find.byType(EditableText);
  testWidgets(
    'only a paused three-character admin query may publish current results',
    (t) async {
      final r = CorpRig(t);
      final hold = Completer<http.Response>();
      r.replies[query] = (body) =>
          body['query'] == 'Tov' ? hold.future : found([hit('Lisa')]);
      await r.open(detail, () async {
        expect(
          find.textContaining('Kaname adds their whole account'),
          findsOneWidget,
        );
        await r.typeName('  to  ');
        expect(find.text('Type at least three letters.'), findsOneWidget);
        expect(r.sent(query), isEmpty);
        await r.typeName(' Tov ', pause: false);
        await t.pump(const Duration(milliseconds: 299));
        expect(r.sent(query), isEmpty);
        await t.pump(const Duration(milliseconds: 1));
        await t.pumpAndSettle();
        expect(r.sent(query).single, {
          'groupId': '8',
          'role': 'member',
          'admin': true,
          'query': 'Tov',
        });
        expect(find.text('Searching…'), findsOneWidget);
        await r.typeName('Lis');
        hold.complete(found([hit('Old')]));
        await t.pumpAndSettle();
        expect(find.text('Old'), findsNothing);
        expect(find.text('Lisa'), findsOneWidget);
        expect(t.widget<EditableText>(fields.first).focusNode.hasFocus, isTrue);
        expect(r.location.toString(), detail);
        await t.sendKeyEvent(LogicalKeyboardKey.escape);
        await t.pumpAndSettle();
        expect(find.text('Lisa'), findsNothing);
        expect(t.widget<EditableText>(fields.first).controller.text, isEmpty);
        await r.tap('Add a manager');
        await r.typeName('Lis');
        expect(r.sent(query).last['role'], 'manager');
        await r.tap('Cancel');
        expect(
          Focus.of(t.element(find.text('Add a manager'))).hasFocus,
          isTrue,
        );
      });
    },
  );
  for (final change in [
    'role',
    'group',
    'session',
    'server',
    'rights',
    'close',
  ]) {
    testWidgets(
      'a different $change drops the pending lookup and its actions',
      (t) async {
        final r = CorpRig(t);
        final hold = Completer<http.Response>();
        r.replies[query] = (_) => hold.future;
        await r.open(detail, () async {
          await r.typeName('Old');
          expect(r.sent(query), hasLength(1));
          switch (change) {
            case 'role':
              await r.tap('Add a manager');
            case 'group':
              r.router.go('$corp?group=9');
            case 'session':
              r.replace(await testSession(token: 'c' * 43));
            case 'server':
              r.server = Uri.https('other.test', '/api/');
              r.container.invalidate(serverTargetProvider);
            case 'rights':
              r.admin = false;
              await r.container
                  .read(connectedAccessProvider.notifier)
                  .refresh();
            case 'close':
              await t.sendKeyEvent(LogicalKeyboardKey.escape);
          }
          await t.pumpAndSettle();
          hold.complete(found([hit('Old result')]));
          await t.pumpAndSettle();
          expect(find.textContaining('Old'), findsNothing);
          expect(find.text('Add'), findsNothing);
          expect(r.pictures.where((p) => p.url.host == 'other.test'), isEmpty);
        });
      },
    );
  }
  testWidgets(
    'main and alt rows reflect account-wide assignment to this role; search results use the same outside-state label as group rows',
    (t) async {
      final r = CorpRig(t);
      r.replies[query] = (_) => found([
        hit('Tova', assigned: true, status: 'none'),
        hit('Tovan', main: 'Tova', assigned: true, status: 'none'),
      ]);
      await r.open(detail, () async {
        await r.typeName('Tov');
        expect(find.text('Main · Neither member nor guest'), findsOneWidget);
        expect(
          find.text('Alt of Tova · Neither member nor guest'),
          findsOneWidget,
        );
        expect(
          find.bySemanticsLabel(
            'Tovan, alt of Tova, neither member nor guest, in this group',
          ),
          findsOneWidget,
        );
        expect(find.text('In this group'), findsNWidgets(2));
        expect(find.text('Add'), findsNothing);
        await t.sendKeyEvent(LogicalKeyboardKey.escape);
        await t.pumpAndSettle();
        await r.tap('Add a manager');
        await r.typeName('Tov');
        expect(find.text('Manages this group'), findsNWidgets(2));
      });
    },
  );
  for (final admin in [false, true]) {
    testWidgets(
      'admin can select a numbered duplicate but a manager cannot act on ambiguity: admin=$admin',
      (t) async {
        final r = CorpRig(t)..admin = admin;
        r.replies[query] = (_) => found([
          if (admin)
            for (var i = 1; i <= 2; i++)
              hit('Tova', number: i, selection: 'choice$i'),
        ], ambiguous: !admin);
        await r.open(detail, () async {
          await r.typeName('Tova');
          if (!admin) await r.tap('Find');
          if (admin) {
            expect(
              find.bySemanticsLabel(
                'Add Tova, main, member, 2 of 2 with this name',
              ),
              findsOneWidget,
            );
            expect(
              find.bySemanticsLabel('2 people found. Some have the same name.'),
              findsOneWidget,
            );
            expect(
              find.textContaining(
                'More than one character here is called Tova.',
              ),
              findsOneWidget,
            );
          } else {
            expect(
              find.text('Kaname can\'t tell which "Tova" you mean.'),
              findsOneWidget,
            );
            expect(find.text('Add'), findsNothing);
            expect(find.textContaining('with this name'), findsNothing);
            expect(r.pictures, hasLength(1));
          }
        });
      },
    );
  }
  testWidgets(
    'an off-screen sixth exact name counts without announcing a query total',
    (t) async {
      final r = CorpRig(t);
      r.replies[query] = (_) => found([
        hit('Tova', number: 1),
        for (var i = 1; i <= 4; i++) hit('Tov$i'),
      ], more: true);
      await r.open(detail, () async {
        await r.typeName('Tov');
        expect(
          find.text('Main · Member · 1 of 2 with this name'),
          findsOneWidget,
        );
        expect(
          find.bySemanticsLabel(
            '5 shown, more people match. Type more letters. Some have the same name.',
          ),
          findsOneWidget,
        );
        expect(
          t.getTopLeft(find.textContaining('More than one character')).dy,
          lessThan(t.getTopLeft(find.textContaining('More people match.')).dy),
        );
        expect(find.text('Show more'), findsNothing);
      });
    },
  );
  testWidgets('no match differs from a more-results hint without paging', (
    t,
  ) async {
    final r = CorpRig(t);
    r.replies[query] = (_) => found([]);
    await r.open(detail, () async {
      await r.typeName('tovx');
      expect(
        find.text('Nobody on this Kaname matches "tovx".'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Type a name from the start of a word.'),
        findsOneWidget,
      );
      expect(find.text('Add'), findsNothing);
    });
  });
  testWidgets(
    'only Find or Enter searches a delegate name and never suggests a completion',
    (t) async {
      final r = CorpRig(t)..admin = false;
      r.replies[query] = (q) =>
          found([if (q['query'] == 'Tovan') hit('Tovan', admin: false)]);
      await r.open(detail, () async {
        await r.typeName('  T  ');
        await r.tap('Find');
        expect(find.text("Type the character's full name."), findsOneWidget);
        await r.typeName('Tov');
        expect(r.sent(query), isEmpty);
        await r.tap('Find');
        expect(
          find.text('Nobody on this Kaname is called "Tov".'),
          findsOneWidget,
        );
        expect(find.textContaining('Tovan'), findsNothing);
        await r.typeName(' Tovan ');
        expect(r.sent(query), hasLength(1));
        await t.testTextInput.receiveAction(TextInputAction.search);
        await t.pumpAndSettle();
        expect(r.sent(query).last, {
          'groupId': '8',
          'role': 'member',
          'admin': false,
          'query': 'Tovan',
        });
        expect(find.bySemanticsLabel('Add Tovan'), findsOneWidget);
        expect(Focus.of(t.element(find.text('Add'))).hasFocus, isTrue);
        expect(find.textContaining('Main'), findsNothing);
        expect(find.text('Member'), findsNothing);
        r.replies[query] = (_) =>
            found([hit('Tovan', admin: false, assigned: true)]);
        await r.typeName('tovan');
        expect(find.text('Add'), findsNothing);
        await r.tap('Find');
        expect(find.text('In this group'), findsOneWidget);
        expect(find.text('Add'), findsNothing);
      });
    },
  );
  for (final via in ['Find', 'Enter', 'admin typing']) {
    for (final outcome in ['refused', 'absent', 'moved']) {
      testWidgets(
        '$via replaces the Add notice with the new search result: $outcome',
        (t) async {
          final r = CorpRig(t)..admin = via == 'admin typing';
          r.replies[query] = (_) => found([hit('Pilot', admin: r.admin)]);
          r.replies['groupAssignment'] = (_) => switch (outcome) {
            'moved' => reply({'status': 'invalid', 'issue': 'moved'}),
            'absent' => failure(),
            _ => failure(429),
          };
          r.replies['groupAssignmentCheck'] = (_) => changed();
          await r.open(detail, () async {
            await r.typeName('Pilot');
            if (!r.admin) await r.tap('Find');
            await r.tap('Add');
            if (outcome == 'absent') await r.tap('Check');
            final notice = find.text(switch (outcome) {
              'moved' => 'Nobody was added.',
              'absent' => "Checked. Pilot isn't in Data team.",
              _ => "Pilot wasn't added.",
            });
            expect(notice, findsOneWidget);
            final next = Completer<http.Response>();
            r.replies[query] = (_) => next.future;
            switch (via) {
              case 'Find':
                await r.tap('Find');
              case 'Enter':
                await t.showKeyboard(fields.first);
                await t.testTextInput.receiveAction(TextInputAction.search);
                await t.pumpAndSettle();
              default:
                await r.typeName('Pilo');
            }
            expect(notice, findsNothing);
            expect(r.sent(query).last['query'], r.admin ? 'Pilo' : 'Pilot');
            next.complete(switch (outcome) {
              'moved' => reply({
                'status': 'busy',
                'matches': <Fields>[],
                'limited': true,
                'ambiguous': false,
                'more': false,
              }),
              'absent' => found([]),
              _ => found([hit('Pilot', admin: r.admin, assigned: true)]),
            });
            await t.pumpAndSettle();
            expect(
              find.text(switch (outcome) {
                'moved' => 'Too many searches in a short time.',
                'absent' =>
                  r.admin
                      ? 'Nobody on this Kaname matches "Pilo".'
                      : 'Nobody on this Kaname is called "Pilot".',
                _ => 'In this group',
              }),
              findsOneWidget,
            );
            expect(find.text('Add'), findsNothing);
            expect(r.sent(query), hasLength(2));
            expect(r.sent('groupAssignment'), hasLength(1));
          });
        },
      );
    }
  }
  for (final failureCase in ['limited', 'busy', 'failed', 'timeout']) {
    testWidgets(
      'busy limited and failed searches clear choices without automatic resubmission: $failureCase',
      (t) async {
        final r = CorpRig(t);
        r.replies[query] = (_) => found([hit('Lisa')]);
        await r.open(detail, () async {
          await r.typeName('Lis');
          expect(find.text('Add'), findsOneWidget);
          final hold = Completer<http.Response>();
          r.replies[query] = (_) => switch (failureCase) {
            'limited' => reply({
              'status': 'busy',
              'limited': true,
              'matches': <Fields>[],
            }),
            'busy' => failure(429),
            'timeout' => hold.future,
            _ => failure(),
          };
          await r.typeName('Liss');
          await t.pump(const Duration(minutes: 1));
          await t.pumpAndSettle();
          expect(r.sent(query), hasLength(2));
          expect(find.text('Add'), findsNothing);
          expect(
            find.text(
              failureCase == 'limited'
                  ? 'Too many searches in a short time.'
                  : "Kaname couldn't search.",
            ),
            findsOneWidget,
          );
          expect(t.widget<EditableText>(fields.first).controller.text, 'Liss');
          r.replies[query] = (_) => found([hit('Lissa')]);
          await r.tap('Try again');
          hold.complete(found([hit('Stale')]));
          await t.pumpAndSettle();
          expect(find.text('Lissa'), findsOneWidget);
          expect(find.text('Stale'), findsNothing);
        });
      },
    );
  }
}
