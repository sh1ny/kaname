import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import 'corp_support.dart';

const _write = 'groupAssignment', _check = 'groupAssignmentCheck';
void main() {
  testWidgets(
    'a failed detail refresh cannot erase a confirmed insertion or its Undo',
    (t) async {
      final r = CorpRig(t);
      var added = false;
      final row = person('Pilot');
      r.replies['groupSearch'] = (_) => found([hit('Pilot')]);
      r.replies[_write] = (body) {
        added = body['add'] == true;
        return reply({
          'status': 'ok',
          'groupId': '8',
          'revision': added ? 'r2' : 'r3',
          'group': groupRow('8', 'Data team', count: added ? 2 : 1),
          if (added) ...{'person': row, 'inserted': true},
        });
      };
      await r.open(detail, () async {
        r.replies['groupIndex'] = (_) => failure();
        r.replies['groupPeople'] = (_) => peopleOf([
          person('First member'),
          if (added) row,
        ], revision: added ? 'r2' : 'r3');
        await r.typeName('Pil');
        await r.tap('Add');
        expect(find.text('Pilot was added to Data team.'), findsOneWidget);
        expect(find.text('No managers · 2 members'), findsOneWidget);
        await r.tap('Undo');
        expect(r.sent(_write).last['revision'], 'r2');
        expect(find.text('Pilot was removed from Data team.'), findsOneWidget);
        expect(find.text('No managers · 1 member'), findsOneWidget);
        expect(find.text('Check'), findsNothing);
      });
    },
  );
  for (final manager in [false, true]) {
    for (final inserted in [false, true]) {
      testWidgets(
        'only a confirmed new ordinary assignment offers eight seconds of Undo: manager=$manager, new=$inserted',
        (t) async {
          final r = CorpRig(t);
          final write = Completer<http.Response>(),
              hold = Completer<http.Response>();
          final role = manager ? 'manager' : 'member';
          final added = person('Main pilot', key: 'added');
          final notice = manager
              ? 'Pilot now manages Data team.'
              : 'Pilot was added to Data team.';
          r.replies['groupSearch'] = (_) =>
              found([hit('Pilot', main: 'Main pilot'), hit('Piloter')]);
          r.replies[_write] = (_) => write.future;
          await r.open(detail, () async {
            if (manager) await r.tap('Add a manager');
            await r.typeName('Pil');
            await t.tap(find.text('Add').first);
            await t.pumpAndSettle();
            expect(find.text('Adding…'), findsOneWidget);
            await t.tap(find.text('Add').last);
            await t.pump();
            expect(r.sent(_write).single, {
              'groupId': '8',
              'role': role,
              'admin': true,
              'add': true,
              'reference': 'choice-Pilot',
              'revision': 'r1',
            });
            r.replies['groupIndex'] = (_) => pageOf([
              groupRow(
                '8',
                'Data team',
                count: manager ? 1 : 2,
                managers: manager ? 1 : 0,
              ),
            ], revision: 'r2');
            r.replies['groupPeople'] = (_) => hold.future;
            write.complete(changed(row: added, inserted: inserted));
            await t.pump();
            await t.pump();
            expect(find.text(notice), findsOneWidget);
            expect(find.text('Piloter'), findsNothing);
            expect(find.text('Main pilot'), findsOneWidget);
            expect(
              find.text(
                manager ? '1 manager · 1 member' : 'No managers · 2 members',
              ),
              findsOneWidget,
            );
            expect(
              t
                  .widget<EditableText>(find.byType(EditableText).last)
                  .controller
                  .text,
              isEmpty,
            );
            expect(r.sent('groupPeople').last['role'], role);
            await t.pump(const Duration(milliseconds: 7999));
            expect(find.text('Undo'), inserted ? findsOneWidget : findsNothing);
            await t.pump(const Duration(milliseconds: 1));
            expect(find.text('Undo'), findsNothing);
            hold.complete(peopleOf([person('Older'), added], revision: 'r2'));
            await t.pumpAndSettle();
            expect(find.text('Main pilot'), findsOneWidget);
            expect(
              t.getTopLeft(find.text('Main pilot')).dy,
              lessThan(t.getTopLeft(find.text('Older')).dy),
            );
          });
        },
      );
    }
  }
  for (final replaced in [true, false]) {
    testWidgets(
      'Undo cannot remove another insertion after the list moves: replaced=$replaced',
      (t) async {
        final r = CorpRig(t);
        final hold = Completer<http.Response>();
        final added = person('Pilot', key: 'original');
        r.replies['groupSearch'] = (_) => found([hit('Pilot')]);
        r.replies[_write] = (_) => changed(row: added, inserted: true);
        await r.open(detail, () async {
          await r.typeName('Pil');
          r.replies['groupPeople'] = (_) => hold.future;
          r.replies['groupIndex'] = (_) =>
              pageOf([groupRow('8', 'Data team', count: 2)], revision: 'r2');
          await r.tap('Add');
          r.replies[_write] = (_) => replaced
              ? reply({'status': 'invalid', 'issue': 'replaced'})
              : changed(revision: 'r3');
          r.replies['groupPeople'] = (_) => peopleOf([
            if (replaced) person('Pilot', key: 'new'),
          ], revision: 'r3');
          r.replies['groupIndex'] = (_) => pageOf([
            groupRow('8', 'Data team', count: replaced ? 1 : 0),
          ], revision: 'r3');
          await r.tap('Undo');
          expect(r.sent(_write).last, {
            'groupId': '8',
            'role': 'member',
            'admin': true,
            'add': false,
            'reference': 'remove-original',
            'revision': 'r2',
          });
          hold.complete(peopleOf([added], revision: 'r2'));
          await t.pumpAndSettle();
          expect(find.text('Pilot'), replaced ? findsOneWidget : findsNothing);
          expect(find.text('Undo'), findsNothing);
          expect(r.sent(_write), hasLength(2));
          expect(
            find.text('Pilot was removed from Data team.'),
            replaced ? findsNothing : findsOneWidget,
          );
        });
      },
    );
  }
  for (final result in ['moved', 'ambiguous', 'manager']) {
    testWidgets('a closed search recovers from a changed match: $result', (
      t,
    ) async {
      final r = CorpRig(t)..admin = result != 'ambiguous';
      final manager = result == 'manager';
      r.replies['groupSearch'] = (_) => found([hit('Pilot', admin: r.admin)]);
      r.replies[_write] = (_) =>
          manager ? reply({'status': 'invalid', 'issue': 'moved'}) : failure();
      r.replies[_check] = (_) => reply({
        'status': 'ok',
        'groupId': '8',
        'revision': 'r2',
        'issue': result,
      });
      await r.open(detail, () async {
        if (manager) await r.tap('Add a manager');
        await r.typeName(r.admin ? 'Pil' : 'Pilot');
        if (!r.admin) await r.tap('Find');
        await r.tap('Add');
        if (manager) {
          await r.tap('Cancel');
        } else {
          await t.sendKeyEvent(LogicalKeyboardKey.escape);
          await t.pumpAndSettle();
          expect(find.text(r.admin ? 'Pil' : 'Pilot'), findsNothing);
          await r.tap('Check');
        }
        if (r.admin) {
          await r.tap('Search again');
          expect(r.sent('groupSearch').last['query'], 'Pilot');
          expect(
            r.sent('groupSearch').last['role'],
            manager ? 'manager' : 'member',
          );
          expect(find.text('Add'), findsOneWidget);
        } else {
          expect(
            find.text('Kaname can\'t tell which "Pilot" you mean.'),
            findsOneWidget,
          );
          expect(r.sent('groupSearch'), hasLength(1));
        }
        expect(
          t
              .widget<EditableText>(find.byType(EditableText).last)
              .controller
              .text,
          'Pilot',
        );
        expect(r.sent(_write), hasLength(1));
      });
    });
  }
  testWidgets(
    'Cancel on the next manager field preserves a confirmed Undo and closes the field',
    (t) async {
      final r = CorpRig(t);
      r.replies['groupSearch'] = (_) => found([hit('Pilot')]);
      r.replies[_write] = (q) => q['add'] == true
          ? changed(row: person('Pilot'), inserted: true)
          : failure();
      await r.open(detail, () async {
        await r.tap('Add a manager');
        await r.typeName('Pil');
        await r.tap('Add');
        await r.tap('Cancel');
        expect(find.byType(EditableText), findsOneWidget);
        await r.tap('Undo');
        expect(find.text('Check'), findsOneWidget);
        r.replies[_check] = (_) => changed(revision: 'r3');
        await r.tap('Check');
        expect(find.text('Pilot no longer manages Data team.'), findsOneWidget);
      });
    },
  );
  for (final reason in ['moved', 'ambiguous']) {
    testWidgets(
      'Add refuses a changed match and requires a fresh selection: $reason',
      (t) async {
        final r = CorpRig(t)..admin = reason == 'moved';
        r.replies['groupSearch'] = (_) => found([hit('Pilot', admin: r.admin)]);
        r.replies[_write] = (_) =>
            reply({'status': 'invalid', 'issue': reason});
        await r.open(detail, () async {
          await r.typeName('Pilot');
          if (!r.admin) await r.tap('Find');
          await r.tap('Add');
          expect(find.text('Add'), findsNothing);
          expect(find.text('Undo'), findsNothing);
          if (r.admin) {
            expect(find.text('Nobody was added.'), findsOneWidget);
            r.replies['groupSearch'] = (_) =>
                found([hit('Pilot', selection: 'fresh')]);
            await r.tap('Search again');
            expect(r.sent(_write), hasLength(1));
            expect(find.text('Add'), findsOneWidget);
          } else {
            expect(
              find.text('Kaname can\'t tell which "Pilot" you mean.'),
              findsOneWidget,
            );
            expect(find.textContaining('with this name'), findsNothing);
          }
        });
      },
    );
  }
  for (final outcome in ['busy', 'found', 'absent', 'closed']) {
    testWidgets(
      'refusal preserves input while a lost reply requires Check and cannot grant Undo: $outcome',
      (t) async {
        final r = CorpRig(t);
        r.replies['groupSearch'] = (_) => found([hit('Pilot')]);
        r.replies[_write] = (_) => outcome == 'busy' ? failure(429) : failure();
        r.replies[_check] = (_) => failure();
        await r.open(detail, () async {
          await r.typeName('Pil');
          await r.tap('Add');
          expect(r.sent(_write), hasLength(1));
          expect(find.text('Undo'), findsNothing);
          if (outcome == 'busy') {
            expect(find.text("Pilot wasn't added."), findsOneWidget);
            expect(find.text('Try again'), findsOneWidget);
            expect(find.text('Pil'), findsOneWidget);
            expect(find.text('Check'), findsNothing);
            return;
          }
          if (outcome == 'closed') {
            await t.sendKeyEvent(LogicalKeyboardKey.escape);
            await t.pumpAndSettle();
          }
          expect(find.text('Add'), findsNothing);
          await r.tap('Check');
          expect(find.text('Check'), findsOneWidget);
          r.replies['groupPeople'] = (_) => peopleOf(
            [for (var i = 1; i <= 50; i++) person('Older $i')],
            next: 'another page',
            revision: 'r7',
          );
          r.replies[_check] = (_) => changed(
            row: outcome == 'absent' ? null : person('Main pilot'),
            revision: 'r7',
          );
          await r.tap('Check');
          expect(r.sent(_check).last, r.sent(_write).single);
          expect(find.text('Undo'), findsNothing);
          expect(r.sent(_write), hasLength(1));
          if (outcome == 'absent') {
            expect(
              find.text("Checked. Pilot isn't in Data team."),
              findsOneWidget,
            );
            expect(find.text('Add'), findsOneWidget);
          } else {
            expect(find.text('Main pilot'), findsOneWidget);
            expect(find.text('Pilot was added to Data team.'), findsOneWidget);
          }
        });
      },
    );
  }
}
