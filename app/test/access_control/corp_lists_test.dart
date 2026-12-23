import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kaname_app/access_control/ui/sharing_parts.dart';
import 'package:material_ui/material_ui.dart' show Focus, Scrollable;

import 'corp_support.dart';

void main() {
  const groupFailed = "Kaname couldn't load this group.";
  const roleNames = {
    'member': 'Members',
    'manager': 'Managers',
    'administrator': 'Administrators',
  };
  const protected = 'Administrators';
  const outside = 'Neither member nor guest';
  testWidgets(
    'admins see action words and can distinguish older duplicate groups',
    (t) async {
      final r = CorpRig(t);
      r.replies['groupIndex'] = (body) => pageOf(
        body['groupId'] == null
            ? [
                groupRow('1', protected, protected: true, count: 2),
                groupRow('2', protected, count: 3),
                groupRow('8', 'Fleet', count: 4, grants: ['static-data.admin']),
                groupRow('9', 'Fleet', count: 9),
              ]
            : [groupRow(body['groupId']! as String, 'Fleet')],
      );
      await r.open(corp, () async {
        expect(find.text(protected), findsNWidgets(2));
        expect(find.text('No rights yet'), findsNWidgets(2));
        expect(find.text('Every right on this Kaname'), findsOneWidget);
        expect(find.text('Manage static data'), findsOneWidget);
        expect(find.textContaining('static-data.'), findsNothing);
        expect(
          find.bySemanticsLabel('Fleet, manage static data, 4 members'),
          findsOneWidget,
        );
        await r.tap('Fleet');
        expect(r.sent('groupIndex').last['groupId'], '9');
        r.router.go(corp);
        await t.pumpAndSettle();
        await t.tap(find.text('Fleet').first);
        await t.pumpAndSettle();
        expect(r.sent('groupIndex').last['groupId'], '8');
      });
    },
  );
  testWidgets('a group with both rights names both and shows two boxes', (
    t,
  ) async {
    final r = CorpRig(t)..offersPolicy = true;
    final rows = [
      groupRow('1', protected, protected: true, count: 2),
      groupRow(
        '8',
        'Data team',
        count: 14,
        grants: ['static-data.admin', policyRight],
      ),
      groupRow('9', 'Fitting managers', count: 6, grants: [policyRight]),
    ];
    r.replies['groupIndex'] = (body) => pageOf([
      for (final row in rows)
        if (body['groupId'] == null || body['groupId'] == row['id']) row,
    ]);
    const policy = 'Manage sharing policy', data = 'Manage static data';
    const policyDetail =
        'choose what members are asked to share, and who may see it';
    await r.open(corp, () async {
      expect(find.text('$policy, manage static data'), findsOneWidget);
      expect(find.text(policy), findsOneWidget);
      expect(
        find.bySemanticsLabel(
          'Data team, manage sharing policy, manage static data, 14 members',
        ),
        findsOneWidget,
      );
      await r.tap('Data team');
      expect(find.byType(SharingTick), findsNWidgets(2));
      for (final (label, about) in [
        (policy, policyDetail),
        (data, 'update it, roll it back and set updates to run by themselves'),
      ]) {
        expect(find.text(label), findsOneWidget);
        expect(find.text(about), findsOneWidget);
      }
      expect(find.bySemanticsLabel('$policy, $policyDetail'), findsOneWidget);
      expect(
        t.getTopLeft(find.text(policy)).dy,
        lessThan(t.getTopLeft(find.text(data)).dy),
      );
      r.router.go('$corp?group=1');
      await t.pumpAndSettle();
      expect(find.text(policy), findsOneWidget);
      expect(find.text(policyDetail), findsOneWidget);
      r.offersPolicy = false;
      r.router.go(detail);
      await t.pumpAndSettle();
      expect(find.text(policy), findsNothing);
      expect(find.byType(SharingTick), findsOneWidget);
    });
  });
  testWidgets(
    'delegates see only their own groups and recorded character names; manager headers never reveal names or counts of managers',
    (t) async {
      final r = CorpRig(t)..admin = false;
      await r.open(corp, () async {
        expect(
          find.text(
            'The groups you manage. You can add and remove their members.',
          ),
          findsOneWidget,
        );
        await r.tap('Data team');
        expect(find.text('First member'), findsOneWidget);
        expect(find.text('You manage this group · 1 member'), findsOneWidget);
        expect(
          find.bySemanticsLabel('You manage this group, 1 member.'),
          findsOneWidget,
        );
        for (final label in [
          'Member',
          'Guest',
          outside,
          'New group',
          'What this group may do',
          'Manage static data',
          'Rename',
          'Managers',
          'Archive group',
          'Add a manager',
        ]) {
          expect(find.text(label), findsNothing);
        }
        expect(r.sent('groupPeople').single['role'], 'member');
      });
    },
  );
  testWidgets('empty sections explain their state without unshipped controls', (
    t,
  ) async {
    final r = CorpRig(t);
    r.replies['groupIndex'] = (body) => pageOf([
      body['groupId'] == null
          ? groupRow('1', protected, protected: true)
          : groupRow('8', 'New team'),
    ]);
    r.replies['groupPeople'] = (_) => peopleOf([]);
    await r.open(corp, () async {
      expect(find.text('No groups yet'), findsOneWidget);
      r.router.go(detail);
      await t.pumpAndSettle();
      for (final text in [
        'No managers · No members',
        'Nobody is in this group yet.',
        'This group gives nothing yet. Tick what its members may do.',
        'No managers. Only access admins can change the members.',
      ]) {
        expect(find.text(text), findsOneWidget);
      }
      expect(find.text('History'), findsNothing);
    });
  });
  testWidgets(
    'a failed next group page preserves the first fifty and retries that page',
    (t) async {
      final r = CorpRig(t);
      var fail = true;
      r.replies['groupIndex'] = (body) => body['after'] == null
          ? pageOf([
              for (var i = 1; i <= 50; i++) groupRow('$i', 'Team $i'),
            ], next: 'next')
          : fail
          ? failure()
          : pageOf([groupRow('51', 'Team 51')]);
      await r.open(corp, () async {
        await t.scrollUntilVisible(find.text('Show more'), 400);
        await r.tap('Show more');
        expect(find.text('Team 50'), findsOneWidget);
        expect(find.text("Kaname couldn't load more groups."), findsOneWidget);
        fail = false;
        await r.tap('Try again');
        expect(r.sent('groupIndex').map((f) => f['after']), [
          null,
          'next',
          'next',
        ]);
        expect(Focus.of(t.element(find.text('Team 51'))).hasFocus, isTrue);
        expect(find.text('Show more'), findsNothing);
      });
    },
  );
  testWidgets(
    'detail then members then managers share one read and one busy retry',
    (t) async {
      final r = CorpRig(t);
      final hold = Completer<http.Response>();
      r.replies['groupPeople'] = (f) => switch (r.sent('groupPeople').length) {
        1 => hold.future,
        2 => failure(429),
        _ => peopleOf([person('Manager')]),
      };
      await r.open(detail, () async {
        expect(r.sent('groupPeople'), hasLength(1));
        hold.complete(failure(429));
        await t.pump();
        await t.pump(const Duration(seconds: 1));
        expect(r.sent('groupPeople'), hasLength(1));
        await t.pump(const Duration(seconds: 1));
        await t.pumpAndSettle();
        expect(r.sent('groupPeople').map((f) => f['role']), [
          'member',
          'member',
          'manager',
        ]);
        expect(find.text("Kaname couldn't load the members."), findsOneWidget);
        expect(find.text('Manager'), findsOneWidget);
      });
    },
  );
  testWidgets('a queued retry cannot move to another group', (t) async {
    final r = CorpRig(t);
    r.replies['groupPeople'] = (_) => failure(429);
    await r.open(detail, () async {
      r.replies.remove('groupPeople');
      r.router.go('$corp?group=9');
      await t.pumpAndSettle();
      await t.pump(const Duration(seconds: 3));
      expect(r.sent('groupPeople').map((f) => f['groupId']), ['8', '9', '9']);
      expect(find.text('First member'), findsOneWidget);
    });
  });
  for (final openList in [true, false]) {
    testWidgets(
      'initial and partial failures retry only the failed read: a group failure keeps only a same-visit heading; a failed section keeps its own retry and focus list=$openList',
      (t) async {
        final r = CorpRig(t);
        final hold = Completer<http.Response>();
        r.replies['groupIndex'] = (f) =>
            f['groupId'] == null ? pageOf([groupRow('8', 'Fleet')]) : failure();
        await r.open(openList ? corp : detail, () async {
          if (openList) await r.tap('Fleet');
          expect(find.text(openList ? 'Fleet' : 'Group'), findsOneWidget);
          expect(find.text(groupFailed), findsOneWidget);
          expect(find.text('Members'), findsNothing);
          expect(r.sent('groupPeople'), isEmpty);
          r.replies['groupIndex'] = (_) => hold.future;
          await r.tap('Try again');
          expect(Focus.of(t.element(find.text('Try again'))).hasFocus, isTrue);
          hold.complete(pageOf([groupRow('8', 'Renamed')]));
          await t.pumpAndSettle();
          expect(Focus.of(t.element(find.text('Renamed'))).hasFocus, isTrue);
        });
      },
    );
  }
  for (final role in roleNames.keys) {
    testWidgets(
      'headers count every assignment even while a section is unavailable: $role',
      (t) async {
        final r = CorpRig(t);
        final isAdmin = role == 'administrator';
        final label = roleNames[role]!;
        r.replies['groupIndex'] = (_) => pageOf([
          groupRow(
            '8',
            isAdmin ? protected : 'Fleet',
            count: 14,
            managers: 2,
            protected: isAdmin,
          ),
        ]);
        final initial = Completer<http.Response>();
        final retry = Completer<http.Response>();
        r.replies['groupPeople'] = (f) => f['role'] != role
            ? peopleOf([person('Other')])
            : initial.isCompleted
            ? retry.future
            : initial.future;
        await r.open(detail, () async {
          expect(
            find.bySemanticsLabel('Loading ${label.toLowerCase()}'),
            findsOneWidget,
          );
          initial.complete(failure());
          await t.pumpAndSettle();
          expect(
            find.text("Kaname couldn't load the ${label.toLowerCase()}."),
            findsOneWidget,
          );
          if (!isAdmin) {
            expect(find.text('Other'), findsOneWidget);
            expect(find.text('2 managers · 14 members'), findsOneWidget);
            expect(
              find.bySemanticsLabel('2 managers, 14 members.'),
              findsOneWidget,
            );
            expect(find.text(role == 'member' ? '14' : '2'), findsNothing);
          }
          final reads = r.calls.length;
          await r.tap('Try again');
          expect(Focus.of(t.element(find.text('Try again'))).hasFocus, isTrue);
          retry.complete(peopleOf([person('Recovered')]));
          await t.pumpAndSettle();
          expect(r.calls, hasLength(reads + 1));
          expect(r.calls.last.$2['role'], role);
          expect(find.text('Recovered'), findsOneWidget);
          expect(Focus.of(t.element(find.text(label).last)).hasFocus, isTrue);
        });
      },
    );
  }
  for (final groups in [true, false]) {
    testWidgets(
      'an invalid cursor replaces obsolete rows from page one: groups=$groups',
      (t) async {
        final r = CorpRig(t);
        final method = groups ? 'groupIndex' : 'groupPeople';
        var invalidated = false;
        r.replies[method] = (q) {
          if (q['role'] == 'manager') return peopleOf([]);
          if (q['after'] != null) {
            invalidated = true;
            return reply({
              'status': 'invalid',
              (groups ? 'groups' : 'people'): <Fields>[],
            });
          }
          final label = invalidated ? 'Still here' : 'Deleted';
          return pageOf(
            [groups ? groupRow('7', label) : person(label)],
            people: !groups,
            next: invalidated ? null : 'old',
          );
        };
        await r.open(groups ? corp : detail, () async {
          await r.tap('Show more');
          expect(find.text('Still here'), findsOneWidget);
          expect(find.text('Deleted'), findsNothing);
          expect(
            r
                .sent(method)
                .where((q) => q['role'] != 'manager')
                .map((q) => q['after']),
            [null, 'old', null],
          );
        });
      },
    );
  }
  for (final pending in [false, true]) {
    testWidgets(
      'expansion keeps the list retry and remains open across reloads: pending=$pending',
      (t) async {
        final r = CorpRig(t);
        final hold = Completer<http.Response>();
        final rows = [for (var i = 1; i <= 6; i++) person('Pilot $i')];
        final added = person('New pilot');
        r.replies['groupIndex'] = (_) =>
            pageOf([groupRow('8', 'Fleet', count: 8)]);
        r.replies['groupPeople'] = (q) =>
            peopleOf(q['role'] == 'member' ? rows : []);
        r.replies['groupSearch'] = (_) => found([hit('New pilot')]);
        r.replies['groupAssignment'] = (_) =>
            changed(row: added, inserted: true);
        await r.open(detail, () async {
          r.replies['groupPeople'] = (_) => hold.future;
          await r.typeName('New');
          await r.tap('Add');
          if (!pending) {
            hold.complete(failure());
            await t.pumpAndSettle();
            expect(
              find.text("Kaname couldn't load the members."),
              findsOneWidget,
            );
          }
          await r.tap('Show all 8');
          final fresh = peopleOf([added, ...rows], next: 'next');
          if (pending) {
            hold.complete(fresh);
            await t.pumpAndSettle();
          } else {
            r.replies['groupPeople'] = (_) => fresh;
            await r.tap('Try again');
          }
          expect(find.text('Show all 8'), findsNothing);
          expect(find.text('Pilot 6'), findsOneWidget);
          r.replies['groupPeople'] = (_) => peopleOf([person('Remaining')]);
          await r.tap('Show more');
          expect(r.sent('groupPeople').last['after'], 'next');
          expect(find.text('Remaining'), findsOneWidget);
        });
      },
    );
  }
  testWidgets('members and managers expand from five and page independently', (
    t,
  ) async {
    final r = CorpRig(t);
    var failed = true;
    r.replies['groupIndex'] = (_) =>
        pageOf([groupRow('8', 'Fleet', count: 51, managers: 6)]);
    r.replies['groupPeople'] = (f) => f['role'] == 'manager'
        ? peopleOf([for (var i = 1; i <= 6; i++) person('Delegate $i')])
        : f['after'] == null
        ? peopleOf([
            for (var i = 1; i <= 50; i++) person('Pilot $i'),
          ], next: 'more')
        : failed
        ? failure()
        : peopleOf([person('Pilot 51')]);
    await r.open(detail, () async {
      expect(find.text('Pilot 6'), findsNothing);
      expect(find.text('Delegate 6'), findsNothing);
      await t.scrollUntilVisible(
        find.text('Show all 6'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await r.tap('Show all 6');
      expect(find.text('Delegate 6'), findsOneWidget);
      await t.scrollUntilVisible(
        find.text('Show all 51'),
        -250,
        scrollable: find.byType(Scrollable).first,
      );
      await r.tap('Show all 51');
      expect(r.sent('groupPeople'), hasLength(2));
      await t.scrollUntilVisible(
        find.text('Show more'),
        400,
        scrollable: find.byType(Scrollable).first,
      );
      await r.tap('Show more');
      expect(find.text("Kaname couldn't load more people."), findsOneWidget);
      expect(Focus.of(t.element(find.text('Try again'))).hasFocus, isTrue);
      // The next panel can now fill the viewport below the retry button.
      await t.scrollUntilVisible(
        find.text('Pilot 50'),
        -100,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Pilot 50'), findsOneWidget);
      failed = false;
      await r.tap('Try again');
      expect(find.text('Pilot 51'), findsOneWidget);
      expect(r.sent('groupPeople').map((f) => f['after']), [
        null,
        null,
        'more',
        'more',
      ]);
      expect(find.text('Show all 6'), findsNothing);
    });
  });
  for (final admin in [false, true]) {
    testWidgets(
      'admin and delegate handle departed and unrecorded names differently: $admin',
      (t) async {
        final r = CorpRig(t)..admin = admin;
        r.replies['groupPeople'] = (f) => peopleOf([
          if (f['role'] == 'member') person('', key: 'old', admin: admin),
        ], admin: admin);
        await r.open(detail, () async {
          expect(
            find.text(admin ? 'No character name' : 'No name to show'),
            findsOneWidget,
          );
          expect(
            find.text(
              admin
                  ? 'Kaname knows no character of this account'
                  : 'An admin may be able to see who this is.',
            ),
            findsOneWidget,
          );
          expect(
            find.text(admin ? 'No name to show' : 'No character name'),
            findsNothing,
          );
        });
      },
    );
    testWidgets(
      'pinned duplicate labels and spoken actions follow the whole list: $admin',
      (t) async {
        final r = CorpRig(t)..admin = admin;
        r.replies['groupIndex'] = (_) => pageOf([
          groupRow('8', 'Fleet', admin: admin, count: 51),
        ], admin: admin);
        r.replies['groupPeople'] = (f) => peopleOf(
          [
            if (f['role'] == 'member')
              {
                ...person('Tova Varnn', admin: admin),
                'position': 2,
                'equalNames': 3,
              },
          ],
          next: 'more',
          admin: admin,
        );
        await r.open(detail, () async {
          final state = admin ? 'member, ' : '';
          expect(
            find.bySemanticsLabel(
              'Tova Varnn, ${state}2 of 3 with this name, 1 of 51.',
            ),
            findsOneWidget,
          );
          expect(find.textContaining('2 of 3 with this name'), findsOneWidget);
        });
      },
    );
  }
  testWidgets('an admin sees neither member nor guest without a name lookup', (
    t,
  ) async {
    final r = CorpRig(t);
    r.replies['groupPeople'] = (f) => peopleOf([
      if (f['role'] == 'member') person('Orrin Blake', state: 'none'),
    ]);
    await r.open(detail, () async {
      expect(find.text(outside), findsOneWidget);
      expect(find.text('No membership'), findsNothing);
      expect(
        find.bySemanticsLabel('Orrin Blake, neither member nor guest, 1 of 1.'),
        findsOneWidget,
      );
      expect(r.methods, [
        'summary',
        'groupIndex',
        'groupPeople',
        'groupPeople',
      ]);
    });
  });
}
