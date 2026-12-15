import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kaname_app/access_control/logic/connected_access.dart';
import 'package:material_ui/material_ui.dart';

import '../support/test_sessions.dart';
import 'corp_support.dart';

void main() {
  testWidgets('a resize keeps the query paired with its displayed matches', (
    t,
  ) async {
    final r = CorpRig(t);
    r.replies['groupSearch'] = (_) => found([hit('Pilot')]);
    await r.open(detail, () async {
      await r.typeName('Pil');
      for (final size in [const Size(390, 844), r.surface]) {
        t.view.physicalSize = size;
        await t.pumpAndSettle();
        expect(find.text('Pil'), findsOneWidget);
        expect(find.text('Pilot'), findsOneWidget);
      }
      await r.typeName('Pi');
      expect(find.text('Pilot'), findsNothing);
      expect(r.sent('groupSearch'), hasLength(1));
    });
  });

  testWidgets(
    'a delegate who joins their group gains its right and can undo the insertion',
    (t) async {
      final r = CorpRig(t)..admin = false;
      r.web();
      final self = person('Pilot', admin: false, own: true);
      var member = false;
      r.replies['groupSearch'] = (_) => found([hit('Pilot', admin: false)]);
      r.replies['summary'] = (_) => reply({
        'status': 'ok',
        'accountId': viewerId,
        'groupProtocol': 1,
        'managesGroups': true,
        'ordinaryCapabilities': <String>[],
        'capabilityIds': [if (member) staticDataAdminPermission],
      });
      r.replies['groupPeople'] = (_) =>
          peopleOf([if (member) self], admin: false);
      r.replies['groupAssignment'] = (call) {
        member = call['add'] == true;
        return changed(row: member ? self : null, inserted: member);
      };
      await r.open(detail, () async {
        bool hasRight() => r.container
            .read(connectedAccessProvider)
            .allows(staticDataAdminPermission);
        expect(hasRight(), isFalse);
        await r.typeName('Pilot');
        await r.tap('Find');
        await r.tap('Add');
        expect(hasRight(), isTrue);
        expect(find.text('Undo'), findsOneWidget);
        expect(find.text('Manage static data'), findsNothing);
        await r.tap('Undo');
        expect(r.sent('groupAssignment').last['reference'], 'remove-Pilot');
        expect(hasRight(), isFalse);
        expect(find.text('Pilot'), findsNothing);
      });
    },
  );

  for (final rightFirst in [true, false]) {
    testWidgets(
      'a retry cannot overtake the other pending Check: right first=$rightFirst',
      (t) async {
        final r = CorpRig(t);
        r.replies['groupSearch'] = (_) => found([hit('Pilot')]);
        r.replies['groupAssignment'] = (_) =>
            rightFirst ? failure() : failure(429);
        r.replies['groupRight'] = (_) => rightFirst ? failure(429) : failure();
        Future<void> add() async {
          await r.typeName('Pil');
          await r.tap('Add');
        }

        Future<void> right() => r.tap('Manage static data');
        await r.open(detail, () async {
          await (rightFirst ? right() : add());
          await (rightFirst ? add() : right());
          expect(find.text('Check'), findsOneWidget);
          await r.tap('Try again');
          final retry = rightFirst ? 'groupRight' : 'groupAssignment';
          expect(r.sent(retry), hasLength(1));
          r.replies['groupAssignmentCheck'] = (_) =>
              changed(row: person('Pilot'));
          r.replies['groupCheck'] = (_) => changed();
          r.replies['groupIndex'] = (_) => pageOf([
            groupRow('8', 'Data team', grants: [staticDataAdminPermission]),
          ], revision: 'r2');
          await r.tap('Check');
          expect(find.text('Check'), findsNothing);
          await r.tap('Try again');
          expect(r.sent(retry), hasLength(2));
        });
      },
    );
  }
  for (final command in ['Add', 'Remove', 'Undo', 'Rename', 'Archive group']) {
    testWidgets(
      'leaving an uncertain $command reloads the same group without replay or stale locks',
      (t) async {
        final r = CorpRig(t);
        final method = switch (command) {
          'Rename' => 'groupRename',
          'Archive group' => 'groupArchive',
          _ => 'groupAssignment',
        };
        r.replies['groupSearch'] = (_) => found([hit('Pilot')]);
        r.replies[method] = (q) => command == 'Undo' && q['add'] == true
            ? changed(row: person('Pilot'), inserted: true)
            : failure();
        await r.open(detail, () async {
          switch (command) {
            case 'Add' || 'Undo':
              await r.typeName('Pil');
              await r.tap('Add');
              if (command == 'Undo') await r.tap('Undo');
            case 'Remove' || 'Archive group':
              await r.tap(command);
              await r.tap(command);
            case 'Rename':
              await r.tap(command);
              await t.enterText(find.byType(EditableText).last, 'Fleet');
              await r.tap('Save name');
          }
          expect(find.text('Check'), findsOneWidget);
          final count = r.sent(method).length;
          r.router.go(corp);
          await t.pumpAndSettle();
          r.replies['groupIndex'] = (_) =>
              pageOf([groupRow('8', 'Latest')], revision: 'r6');
          r.router.go(detail);
          await t.pumpAndSettle();
          expect(find.text('Check'), findsNothing);
          expect(find.text('Latest'), findsOneWidget);
          expect(r.sent(method), hasLength(count));
          await r.tap('Rename');
          expect(find.text('Save name'), findsOneWidget);
        });
      },
    );
  }
  for (final change in ['session', 'group', 'role']) {
    for (final at in [
      'groupAssignment',
      'groupAssignmentCheck',
      'summary',
      'groupIndex',
      'groupCheck',
    ]) {
      testWidgets('a late $at cannot change a different $change', (t) async {
        final r = CorpRig(t);
        final old = Completer<http.Response>();
        const name = 'Previous Pilot';
        final member = person(name);
        final added = changed(row: member, inserted: true);
        r.replies['groupSearch'] = (_) => found([hit(name)]);
        await r.open(detail, () async {
          final checking = at.endsWith('Check');
          final result = switch (at) {
            'summary' => r.summary(),
            'groupIndex' => pageOf([groupRow('8', 'Previous group')]),
            'groupCheck' => changed(),
            _ => added,
          };
          r.replies['groupAssignment'] = (_) => checking ? failure() : added;
          r.replies['groupRight'] = (_) => failure();
          r.replies[at] = (_) => old.future;
          final before = r.sent(at).length;
          if (at == 'groupCheck') {
            await r.tap('Manage static data');
          } else {
            await r.typeName('Pre');
            await r.tap('Add');
          }
          if (checking) await r.tap('Check');
          expect(r.sent(at), hasLength(before + 1));
          r.replies.remove(at);
          switch (change) {
            case 'session':
              r.replace(await testSession(token: 'c' * 43));
            case 'group':
              r.router.go('$corp?group=9');
            case 'role':
              r.admin = false;
              await r.container
                  .read(connectedAccessProvider.notifier)
                  .refresh();
          }
          await t.pumpAndSettle();
          expect(find.textContaining('Previous'), findsNothing);
          final calls = r.methods;
          old.complete(result);
          await t.pumpAndSettle();
          expect(r.methods, calls);
          expect(find.textContaining('Previous'), findsNothing);
          expect(find.text('Undo'), findsNothing);
          expect(find.text('Check'), findsNothing);
          expect(find.text('First member'), findsOneWidget);
          expect(find.text('Rename'), r.admin ? findsOneWidget : findsNothing);
          expect(
            r.location.queryParameters['group'],
            change == 'group' ? '9' : '8',
          );
        });
      });
    }
  }
}
