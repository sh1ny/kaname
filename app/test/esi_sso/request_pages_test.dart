import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kaname_app/access_control/logic/connected_access.dart';
import 'package:kaname_app/esi_sso/logic/account.dart';
import 'package:kaname_client/kaname_client.dart';
import 'package:material_ui/material_ui.dart';

import '../support/install_admin_harness.dart';

const _own = '/settings/eve-requests';
const _totals = '/admin/eve-requests';
const _skills = 'GetCharactersCharacterIdSkills';
const _appearance = '/settings/appearance';
final _recorded = DateTime.utc(2026, 12, 14, 14);
final _cursor = EsiCallLogCursor(recordedAt: _recorded, id: '550');

EsiCallLogReceipt _row(
  String operation, {
  String character = '415',
  String outcome = 'success',
  int? status,
}) => EsiCallLogReceipt(
  cursor: _cursor,
  recordedAt: _recorded,
  characterId: character,
  operation: operation,
  outcome: outcome,
  status: status,
  latencyMicros: 1,
);

EsiCallLogPage _history(List<EsiCallLogReceipt> rows, {bool older = false}) =>
    EsiCallLogPage(status: 'ok', rows: rows, next: older ? _cursor : null);

EsiRouteCountPage _counts(String operation) => EsiRouteCountPage(
  status: 'ok',
  rows: [EsiRouteCount(operation: operation, total: 846, errors: 12)],
);

Future<void> _press(WidgetTester tester, String label) async {
  final button = find.widgetWithText(OutlinedButton, label).last;
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'Own history opens automatically and retries the same older page',
    (tester) async {
      final older = [Completer<EsiCallLogPage>(), Completer<EsiCallLogPage>()];
      var page = 0;
      await withInstallAdmin(
        tester,
        location: _own,
        grants: [esiRouteTotalsPermission],
        configure: (f) {
          final signing = MemberCharacter(
            characterId: '415',
            name: 'Fixture Pilot',
            blocked: false,
          );
          final linked = MemberCharacter(
            characterId: '416',
            name: 'Loaded Alt',
            blocked: false,
          );
          f.roster = MemberRosterPage(
            status: MemberRosterStatus.ok,
            accountId: '901',
            main: signing,
            signing: signing,
            characters: [signing, linked],
          );
          f.callLog = (_, body) async {
            if (body['after'] == null) {
              return adminReply(
                _history([
                  _row(_skills),
                  _row('GetUniversesSynthetic', character: '416'),
                  _row(
                    'GetUniverseTypesTypeId',
                    character: '987654321',
                    outcome: 'notSent',
                  ),
                ], older: true),
              );
            }
            return adminReply(await older[page++].future);
          };
        },
        run: (f) async {
          await tester.pumpAndSettle();
          expect(f.count('ownRows'), 1);
          expect(f.count('routeCounts'), 0);
          expect(find.text('Read skills'), findsOneWidget);
          expect(find.text('Fixture Pilot'), findsWidgets);
          expect(find.text('Loaded Alt'), findsOneWidget);
          expect(find.text('GetUniverseTypesTypeId'), findsOneWidget);
          expect(find.text('Not sent'), findsOneWidget);
          expect(find.text('A character on your account'), findsOneWidget);
          expect(find.textContaining('987654321'), findsNothing);
          expect(
            find.text(
              'How often this Kaname asked EVE Online over five full days, counted by kind of request.',
            ),
            findsNothing,
          );
          await _press(tester, 'Show older requests');
          older.first.complete(EsiCallLogPage(status: 'unavailable', rows: []));
          await tester.pumpAndSettle();
          expect(find.text('Read skills'), findsOneWidget);
          expect(
            find.text("Kaname couldn't load older requests."),
            findsOneWidget,
          );
          await _press(tester, 'Try again');
          older.last.complete(
            _history([_row('OlderRequest', outcome: 'error', status: 502)]),
          );
          await tester.pumpAndSettle();
          expect(find.text('Read skills'), findsOneWidget);
          expect(find.text('OlderRequest'), findsOneWidget);
          expect(find.text('EVE Online answered 502'), findsOneWidget);
          expect(find.text('Show older requests'), findsNothing);
          expect(f.count('ownRows'), 3);
          expect(
            f.count('page'),
            1,
            reason: 'receipts only use names already loaded by the shell',
          );
          expect(
            f.requests
                .where((r) => r.method == 'ownRows')
                .map((r) => r.body['after']),
            [null, _cursor.toJson(), _cursor.toJson()],
          );
        },
      );
    },
  );

  testWidgets(
    'A pending own response cannot cross a visit, member change or viewer',
    (tester) async {
      final reads = List.generate(4, (_) => Completer<EsiCallLogPage>());
      var next = 0;
      await withInstallAdmin(
        tester,
        location: _own,
        configure: (f) =>
            f.callLog = (_, _) async => adminReply(await reads[next++].future),
        run: (f) async {
          await tester.pumpAndSettle();
          expect(next, 1);
          f.shell.router.go(_appearance);
          await tester.pumpAndSettle();
          f.shell.router.go(_own);
          await tester.pumpAndSettle();
          expect(next, 2);
          reads[0].complete(_history([_row('ClosedVisit')]));
          await tester.pumpAndSettle();
          expect(find.text('ClosedVisit'), findsNothing);

          f.shell.container.read(membershipEpochProvider.notifier).advance();
          await tester.pumpAndSettle();
          reads[1].complete(_history([_row('EarlierMembership')]));
          await tester.pumpAndSettle();
          expect(find.text('EarlierMembership'), findsNothing);
          await _press(tester, 'Refresh');
          expect(next, 3);

          await f.replaceViewer();
          await tester.pumpAndSettle();
          expect(next, 4);
          reads[2].complete(_history([_row('EarlierViewer')]));
          reads[3].complete(_history([_row('CurrentViewer')]));
          await tester.pumpAndSettle();
          expect(find.text('EarlierViewer'), findsNothing);
          expect(find.text('CurrentViewer'), findsOneWidget);
        },
      );
    },
  );

  testWidgets('A late receipt cannot cross a server change', (tester) async {
    final earlier = Completer<EsiCallLogPage>();
    await withInstallAdmin(
      tester,
      location: _own,
      configure: (f) =>
          f.callLog = (_, _) async => adminReply(await earlier.future),
      run: (f) async {
        await tester.pumpAndSettle();
        expect(f.count('ownRows'), 1);
        f.changeServer(Uri.parse('https://replacement.test/api/'));
        await tester.pumpAndSettle();
        earlier.complete(_history([_row('OtherServer')]));
        await tester.pumpAndSettle();
        expect(find.text('OtherServer'), findsNothing);
        expect(f.count('ownRows'), 1);
      },
    );
  });

  testWidgets(
    'A totals-only admin gets the released table without private receipts',
    (tester) async {
      await withInstallAdmin(
        tester,
        location: '/admin',
        grants: [esiRouteTotalsPermission],
        size: const Size(390, 844),
        configure: (f) => f.callLog = (method, _) => switch (method) {
          'routeCounts' => adminReply(_counts(_skills)),
          'ownRows' => adminReply(_history([_row('MyOnlyReceipt')])),
          _ => fail('Unexpected: $method'),
        },
        run: (f) async {
          await tester.pumpAndSettle();
          expect(f.shell.router.routerDelegate.state.uri.path, _totals);
          expect(f.count('routeCounts'), 1);
          expect(f.count('ownRows'), 0);
          expect(
            f.requests.singleWhere((r) => r.method == 'routeCounts').body,
            isEmpty,
          );
          expect(find.text('Skills'), findsOneWidget);
          expect(find.text(_skills), findsOneWidget);
          expect(find.text('846 requests'), findsOneWidget);
          expect(find.text('12 failed'), findsOneWidget);
          expect(
            find.textContaining('Requests for private data'),
            findsOneWidget,
          );
          expect(find.text('Refresh'), findsNothing);
          f.shell.router.go(_own);
          await tester.pumpAndSettle();
          expect(find.text('MyOnlyReceipt'), findsOneWidget);
          expect(find.text('846 requests'), findsNothing);
          expect(f.count('ownRows'), 1);
          expect(f.count('routeCounts'), 1);
        },
      );
    },
  );

  testWidgets(
    'A first history read distinguishes busy, unavailable and empty',
    (tester) async {
      final first = Completer<EsiCallLogPage>();
      final states = ['unavailable', 'ok'].iterator;
      var request = 0;
      final semantics = tester.ensureSemantics();
      try {
        await withInstallAdmin(
          tester,
          location: _own,
          configure: (f) => f.callLog = (_, _) async {
            if (request++ == 0) return adminReply(await first.future);
            states.moveNext();
            return adminReply(EsiCallLogPage(status: states.current, rows: []));
          },
          run: (f) async {
            await tester.pumpAndSettle();
            expect(
              find.bySemanticsLabel('Loading your requests'),
              findsNothing,
            );
            await tester.pump(const Duration(seconds: 1));
            expect(
              find.bySemanticsLabel('Loading your requests'),
              findsOneWidget,
            );
            first.complete(EsiCallLogPage(status: 'busy', rows: []));
            await tester.pumpAndSettle();
            expect(
              find.text('Kaname is busy right now. Try again in a moment.'),
              findsOneWidget,
            );
            expect(
              find.text('No requests in the last seven days'),
              findsNothing,
            );
            await _press(tester, 'Try again');
            expect(
              find.text("Kaname couldn't load your requests."),
              findsOneWidget,
            );
            expect(
              find.text('No requests in the last seven days'),
              findsNothing,
            );
            await _press(tester, 'Try again');
            expect(
              find.text('No requests in the last seven days'),
              findsOneWidget,
            );
            expect(
              find.widgetWithText(OutlinedButton, 'Refresh'),
              findsOneWidget,
            );
            expect(f.count('ownRows'), 3);
          },
        );
      } finally {
        semantics.dispose();
      }
    },
  );

  testWidgets('A busy or unavailable totals release is not an empty release', (
    tester,
  ) async {
    final statuses = ['busy', 'unavailable', 'ok'].iterator;
    await withInstallAdmin(
      tester,
      location: _totals,
      grants: [esiRouteTotalsPermission],
      configure: (f) => f.callLog = (_, _) {
        statuses.moveNext();
        return adminReply(
          EsiRouteCountPage(status: statuses.current, rows: []),
        );
      },
      run: (f) async {
        await tester.pumpAndSettle();
        expect(
          find.text('Kaname is busy right now. Try again in a moment.'),
          findsOneWidget,
        );
        expect(find.text('No totals to show'), findsNothing);
        await _press(tester, 'Try again');
        expect(find.text("Kaname couldn't load the totals."), findsOneWidget);
        expect(find.text('No totals to show'), findsNothing);
        expect(
          tester
              .widget<OutlinedButton>(
                find.widgetWithText(OutlinedButton, 'Try again').last,
              )
              .focusNode
              ?.hasFocus,
          isTrue,
        );
        await _press(tester, 'Try again');
        expect(find.text('No totals to show'), findsOneWidget);
        expect(
          find.textContaining("The server doesn't say why."),
          findsOneWidget,
        );
        expect(find.text('Try again'), findsNothing);
        expect(f.count('routeCounts'), 3);
      },
    );
  });

  testWidgets('A late totals answer cannot cross another authorized viewer', (
    tester,
  ) async {
    final reads = [
      Completer<EsiRouteCountPage>(),
      Completer<EsiRouteCountPage>(),
    ];
    var next = 0;
    await withInstallAdmin(
      tester,
      location: _totals,
      grants: [esiRouteTotalsPermission],
      configure: (f) =>
          f.callLog = (_, _) async => adminReply(await reads[next++].future),
      run: (f) async {
        await tester.pumpAndSettle();
        expect(next, 1);
        await f.replaceViewer();
        await tester.pumpAndSettle();
        expect(next, 2);
        reads.first.complete(_counts('EarlierTotals'));
        await tester.pumpAndSettle();
        expect(find.text('EarlierTotals'), findsNothing);
        reads.last.complete(_counts('CurrentTotals'));
        await tester.pumpAndSettle();
        expect(find.text('CurrentTotals'), findsOneWidget);
      },
    );
  });

  testWidgets(
    'A revoked totals right drops the late response, not eligible own history',
    (tester) async {
      final aggregate = Completer<EsiRouteCountPage>();
      await withInstallAdmin(
        tester,
        location: _totals,
        grants: [esiRouteTotalsPermission],
        configure: (f) => f.callLog = (method, _) async => switch (method) {
          'routeCounts' => adminReply(await aggregate.future),
          'ownRows' => adminReply(_history([_row('EligibleOwnRequest')])),
          _ => fail('Unexpected: $method'),
        },
        run: (f) async {
          await tester.pumpAndSettle();
          expect(f.count('routeCounts'), 1);
          f.summary = () => adminReply(
            AccessSummary(
              status: AccessStatus.ok,
              accountId: '901',
              capabilityIds: [],
              managesGroups: false,
              ordinaryCapabilities: [],
            ),
          );
          await f.shell.container
              .read(connectedAccessProvider.notifier)
              .refresh();
          await tester.pumpAndSettle();
          aggregate.complete(_counts('RevokedTotal'));
          await tester.pumpAndSettle();
          expect(find.text('RevokedTotal'), findsNothing);
          expect(
            find.text("You can't open this page any more"),
            findsOneWidget,
          );
          f.shell.router.go(_own);
          await tester.pumpAndSettle();
          expect(find.text('EligibleOwnRequest'), findsOneWidget);
          expect(f.count('ownRows'), 1);
          expect(f.count('routeCounts'), 1);
        },
      );
    },
  );
}
