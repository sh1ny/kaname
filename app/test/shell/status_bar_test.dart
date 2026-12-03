import 'package:flutter_test/flutter_test.dart';
import 'package:kaname_app/server/data/server_address.dart';
import 'package:kaname_app/server/logic/server_status.dart';
import 'package:kaname_app/settings/settings_sections.dart';
import 'package:kaname_app/shell/ui/shell_keys.dart';
import 'package:kaname_app/static_data/logic/static_data_state.dart'
    hide Connected;
import 'package:kaname_client/kaname_client.dart';
import 'package:material_ui/material_ui.dart';

import '../server/fake_server_health.dart';
import '../support/manual_static_data.dart';
import '../support/pump_shell.dart';

HealthReport _report({DependencyStatus redis = DependencyStatus.up}) =>
    HealthReport(version: '1', postgres: DependencyStatus.up, redis: redis);

final _server = ConfiguredServer(Uri.parse('http://localhost:8080/'));

/// Pumps the shell with a server answered by [health] and static data
/// starting from [staticData].
Future<ShellHarness> _pump(
  WidgetTester tester,
  FakeServerHealth health, {
  StaticDataState staticData = const NoBundle(Starting()),
}) => pumpShell(
  tester,
  size: const Size(1440, 900),
  target: _server,
  health: health,
  extraOverrides: [manualStaticDataOverride(staticData)],
);

Future<void> _openList(WidgetTester tester) async {
  await tester.tap(find.byKey(ShellKeys.problemCount));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('no problems shows no count', (tester) async {
    final health = FakeServerHealth();
    await _pump(tester, health);
    health.answer(_report());
    await tester.pumpAndSettle();

    expect(find.byKey(ShellKeys.problemCount), findsNothing);
    expect(find.textContaining('problem'), findsNothing);
  });

  testWidgets('an unreachable server reads 1 problem and opens the server '
      'section', (tester) async {
    final health = FakeServerHealth();
    final harness = await _pump(tester, health);
    health.fail(StateError('down'));
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byKey(ShellKeys.problemCount),
        matching: find.text('1 problem'),
      ),
      findsOne,
    );
    await _openList(tester);
    final entry = find.byKey(ShellKeys.problem('server.unreachable'));
    expect(
      find.descendant(
        of: entry,
        matching: find.text('The server cannot be reached.'),
      ),
      findsOne,
    );

    await tester.tap(entry);
    await tester.pumpAndSettle();
    final uri = harness.router.routeInformationProvider.value.uri;
    expect(uri.toString(), serverSectionLocation);
    expect(entry, findsNothing, reason: 'choosing closes the list');
  });

  testWidgets('a degraded server and an app update read 2 problems', (
    tester,
  ) async {
    final health = FakeServerHealth();
    await _pump(
      tester,
      health,
      staticData: const NoBundle(AppUpdateNeededReason()),
    );
    health.answer(_report(redis: DependencyStatus.down));
    await tester.pumpAndSettle();

    expect(find.text('2 problems'), findsOne);
    await _openList(tester);
    expect(find.byKey(ShellKeys.problem('server.degraded')), findsOne);
    expect(find.byKey(ShellKeys.problem('game-data.app-update')), findsOne);
    expect(
      find.text('The game data needs a newer version of the app.'),
      findsOne,
    );
  });

  testWidgets('the last problem clearing closes the list and focuses the '
      'main column', (tester) async {
    final health = FakeServerHealth();
    final harness = await _pump(tester, health);
    health.fail(StateError('down'));
    await tester.pumpAndSettle();
    await _openList(tester);
    final entry = find.byKey(ShellKeys.problem('server.unreachable'));
    expect(entry, findsOne);

    // A check started while the list is open keeps the problem and the list.
    final done = harness.container.read(serverStatusProvider.notifier).check();
    await tester.pump();
    expect(find.text('1 problem'), findsOne);
    expect(entry, findsOne);

    health.answer(_report());
    await tester.pumpAndSettle();
    await done;

    expect(entry, findsNothing);
    expect(find.byKey(ShellKeys.problemCount), findsNothing);
    final main = tester.widget<Focus>(find.byKey(ShellKeys.mainFocus));
    expect(main.focusNode!.hasPrimaryFocus, isTrue);
    expect(tester.takeException(), isNull);
  });
}
