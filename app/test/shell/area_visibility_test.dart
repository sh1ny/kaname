import 'package:flutter_test/flutter_test.dart';
import 'package:kaname_app/settings/settings_module.dart';
import 'package:kaname_app/shell/logic/area_visibility.dart';
import 'package:kaname_app/shell/ui/not_found_screen.dart';
import 'package:kaname_app/shell/ui/shell_keys.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_capabilities.dart';
import '../support/pump_shell.dart';
import '../support/state_probe.dart';

const _wide = Size(1440, 900);
const _capability = 'logistics.read';

List<String> _visibleIds(ShellHarness harness) => [
  for (final area in harness.container.read(visibleAreasProvider)) area.id,
];

void main() {
  testWidgets('a gated area is hidden and its address shows not-found in '
      'place while unconfirmed', (tester) async {
    final harness = await pumpShell(
      tester,
      location: '/logistics',
      size: _wide,
      modules: [
        testAreaModule('logistics', 'Logistics', capability: _capability),
        settingsModule,
      ],
      extraOverrides: [fakeCapabilitiesOverride],
    );

    expect(_visibleIds(harness), ['settings']);
    expect(find.byKey(ShellKeys.rail('logistics')), findsNothing);
    expect(find.byType(NotFoundScreen), findsOneWidget);
    expect(
      harness.router.routeInformationProvider.value.uri.path,
      '/logistics',
    );
  });

  testWidgets('a gated area appears when confirmed and shows not-found in '
      'place when lost', (tester) async {
    final harness = await pumpShell(
      tester,
      location: '/logistics',
      size: _wide,
      modules: [
        testAreaModule('logistics', 'Logistics', capability: _capability),
        settingsModule,
      ],
      extraOverrides: [fakeCapabilitiesOverride],
    );
    final capabilities = harness.container.read(
      fakeCapabilitiesProvider.notifier,
    );

    capabilities.set({_capability});
    await tester.pumpAndSettle();

    expect(_visibleIds(harness), ['logistics', 'settings']);
    expect(find.byKey(ShellKeys.rail('logistics')), findsOneWidget);
    expect(find.text('Logistics page'), findsOneWidget);
    expect(
      harness.router.routeInformationProvider.value.uri.path,
      '/logistics',
    );

    capabilities.set({'something.else'});
    await tester.pumpAndSettle();

    expect(_visibleIds(harness), ['settings']);
    expect(find.byKey(ShellKeys.rail('logistics')), findsNothing);
    expect(find.text('Logistics page'), findsNothing);
    expect(find.byType(NotFoundScreen), findsOneWidget);
    expect(
      harness.router.routeInformationProvider.value.uri.path,
      '/logistics',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('C4: outside Settings the real access binding leaves a gated '
      'area hidden', (tester) async {
    final harness = await pumpShell(
      tester,
      location: '/logistics',
      size: _wide,
      modules: [
        testAreaModule('logistics', 'Logistics', capability: _capability),
        settingsModule,
      ],
    );

    expect(harness.container.read(shellCapabilitiesProvider), isNull);
    expect(_visibleIds(harness), ['settings']);
    expect(find.byType(NotFoundScreen), findsOneWidget);
  });

  testWidgets('an area with no capability needs no access read', (
    tester,
  ) async {
    final harness = await pumpShell(
      tester,
      size: _wide,
      modules: probeModules(),
    );

    expect(_visibleIds(harness), ['home', 'settings']);
  });
}
