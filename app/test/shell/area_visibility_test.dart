import 'package:flutter_test/flutter_test.dart';
import 'package:kaname_app/l10n/generated/app_localizations_en.dart';
import 'package:kaname_app/settings/settings_module.dart';
import 'package:kaname_app/shell/logic/area_registry.dart';
import 'package:kaname_app/shell/logic/area_visibility.dart';
import 'package:kaname_app/shell/logic/palette.dart';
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

List<String> _offeredCommandIds(ShellHarness harness) => [
  for (final item in harness.container.read(paletteOfferProvider).commands)
    item.command.id,
];

/// The Logistics test area, gated on [_capability], with a command its
/// module always offers.
ShellModule _logisticsWithCommand() {
  final area = testAreaModule(
    'logistics',
    'Logistics',
    capability: _capability,
  );
  return ShellModule(
    id: area.id,
    area: area.area,
    pages: area.pages,
    commands: [
      ShellCommand(
        id: 'logistics.plan',
        label: (_) => 'Plan a haul',
        offer: (_) => const OpenLocation('/logistics'),
      ),
    ],
  );
}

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

  testWidgets('a gated area\'s commands leave the search with the area', (
    tester,
  ) async {
    final harness = await pumpShell(
      tester,
      location: settingsPath,
      size: _wide,
      modules: [_logisticsWithCommand(), settingsModule],
      extraOverrides: [fakeCapabilitiesOverride],
    );
    final capabilities = harness.container.read(
      fakeCapabilitiesProvider.notifier,
    );

    expect(_offeredCommandIds(harness), isNot(contains('logistics.plan')));

    capabilities.set({_capability});
    await tester.pumpAndSettle();
    expect(_offeredCommandIds(harness), contains('logistics.plan'));

    capabilities.set({'something.else'});
    await tester.pumpAndSettle();
    expect(_offeredCommandIds(harness), isNot(contains('logistics.plan')));
    // The shell's own commands stay.
    expect(_offeredCommandIds(harness), isNotEmpty);
  });

  testWidgets('a module command matches through its area\'s name', (
    tester,
  ) async {
    final harness = await pumpShell(
      tester,
      location: settingsPath,
      size: _wide,
      modules: [_logisticsWithCommand(), settingsModule],
      extraOverrides: [fakeCapabilitiesOverride],
    );
    harness.container.read(fakeCapabilitiesProvider.notifier).set({
      _capability,
    });
    await tester.pumpAndSettle();

    final matches = harness.container
        .read(paletteOfferProvider)
        .match('logistics haul', AppLocalizationsEn());

    expect(
      [
        for (final item in matches)
          if (item case PaletteCommand(:final command)) command.id,
      ],
      ['logistics.plan'],
    );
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
