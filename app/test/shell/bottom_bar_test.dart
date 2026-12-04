import 'package:flutter_test/flutter_test.dart';
import 'package:kaname_app/settings/settings_module.dart';
import 'package:kaname_app/settings/ui/settings_screen.dart';
import 'package:kaname_app/shell/logic/area_registry.dart';
import 'package:kaname_app/shell/ui/bottom_bar.dart';
import 'package:kaname_app/shell/ui/nav_item.dart';
import 'package:kaname_app/shell/ui/shell_keys.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_capabilities.dart';
import '../support/pump_shell.dart';
import '../support/state_probe.dart';

const _phone = Size(390, 800);
const _gate = 'extra.read';

/// [count] test areas (the last [gated] of them need [_gate]), then
/// Settings.
List<ShellModule> _areas(int count, {int gated = 0}) => [
  for (var i = 1; i <= count; i++)
    testAreaModule(
      'area$i',
      'Area $i',
      capability: i > count - gated ? _gate : null,
    ),
  settingsModule,
];

List<String> _barIds(WidgetTester tester) => [
  for (final element
      in find
          .descendant(
            of: find.byType(ShellBottomBar),
            matching: find.byType(ShellNavItem),
          )
          .evaluate())
    switch (element.widget.key) {
      ValueKey<String>(:final value) => value,
      _ => '?',
    },
];

bool _selected(WidgetTester tester, Key key) =>
    tester.widget<ShellNavItem>(find.byKey(key)).selected;

void main() {
  testWidgets('one area shows one selected item', (tester) async {
    await pumpShell(tester, size: _phone);

    expect(_barIds(tester), ['shell.bar.settings']);
    expect(_selected(tester, ShellKeys.bar('settings')), isTrue);
    expect(find.byKey(ShellKeys.barMore), findsNothing);
  });

  testWidgets('seven areas show four and More, with three in the sheet', (
    tester,
  ) async {
    await pumpShell(
      tester,
      size: _phone,
      location: '/area1',
      modules: _areas(6),
    );

    expect(_barIds(tester), [
      'shell.bar.area1',
      'shell.bar.area2',
      'shell.bar.area3',
      'shell.bar.area4',
      'shell.bar.more',
    ]);
    expect(_selected(tester, ShellKeys.barMore), isFalse);

    await tester.tap(find.byKey(ShellKeys.barMore));
    await tester.pumpAndSettle();

    final sheet = find.byKey(ShellKeys.moreSheet);
    expect(sheet, findsOneWidget);
    for (final id in ['area5', 'area6', 'settings']) {
      expect(
        find.descendant(of: sheet, matching: find.byKey(ShellKeys.more(id))),
        findsOneWidget,
        reason: id,
      );
    }
    expect(
      find.descendant(of: sheet, matching: find.byType(ShellNavItem)),
      findsNWidgets(3),
    );
  });

  testWidgets('dropping to five areas closes the sheet and focuses a '
      'bottom-bar item', (tester) async {
    final harness = await pumpShell(
      tester,
      size: _phone,
      location: '/area1',
      modules: _areas(5, gated: 1),
      extraOverrides: [fakeCapabilitiesOverride],
    );
    final capabilities = harness.container.read(
      fakeCapabilitiesProvider.notifier,
    );
    capabilities.set({_gate});
    await tester.pumpAndSettle();
    expect(find.byKey(ShellKeys.barMore), findsOneWidget);

    await tester.tap(find.byKey(ShellKeys.barMore));
    await tester.pumpAndSettle();
    expect(find.byKey(ShellKeys.moreSheet), findsOneWidget);

    capabilities.set({});
    await tester.pumpAndSettle();

    expect(find.byKey(ShellKeys.moreSheet), findsNothing);
    expect(find.byKey(ShellKeys.barMore), findsNothing);
    expect(_barIds(tester), [
      'shell.bar.area1',
      'shell.bar.area2',
      'shell.bar.area3',
      'shell.bar.area4',
      'shell.bar.settings',
    ]);
    final focused = FocusManager.instance.primaryFocus;
    expect(focused, isNotNull);
    expect(
      find
          .ancestor(
            of: find.byWidgetPredicate(
              (widget) => widget is Focus && widget.focusNode == focused,
            ),
            matching: find.byType(ShellBottomBar),
          )
          .evaluate()
          .isNotEmpty,
      isTrue,
      reason: 'focus is on a bottom-bar item',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('an area opened from More shows More selected', (tester) async {
    final harness = await pumpShell(
      tester,
      size: _phone,
      location: '/area1',
      modules: _areas(6),
    );

    await tester.tap(find.byKey(ShellKeys.barMore));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ShellKeys.more('settings')));
    await tester.pumpAndSettle();

    expect(find.byKey(ShellKeys.moreSheet), findsNothing);
    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(
      harness.router.routeInformationProvider.value.uri.path,
      settingsPath,
    );
    expect(_selected(tester, ShellKeys.barMore), isTrue);
    expect(_selected(tester, ShellKeys.bar('area1')), isFalse);
  });
  testWidgets('the More sheet scrolls when its areas need more height than '
      'the window has', (tester) async {
    final harness = await pumpShell(
      tester,
      size: const Size(390, 390),
      location: '/area1',
      modules: _areas(12),
    );
    await tester.tap(find.byKey(ShellKeys.barMore));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byKey(ShellKeys.more('settings')),
      100,
      scrollable: find.descendant(
        of: find.byKey(ShellKeys.moreSheet),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.tap(find.byKey(ShellKeys.more('settings')));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(
      harness.router.routeInformationProvider.value.uri.path,
      settingsPath,
    );
  });

  testWidgets('a More sheet that fills the window stays below the top '
      'inset', (tester) async {
    await pumpShell(
      tester,
      size: const Size(390, 390),
      location: '/area1',
      modules: _areas(12),
    );
    const top = 44.0;
    tester.view.padding = FakeViewPadding(
      top: top * tester.view.devicePixelRatio,
    );
    tester.view.viewPadding = FakeViewPadding(
      top: top * tester.view.devicePixelRatio,
    );
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewPadding);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(ShellKeys.barMore));
    await tester.pumpAndSettle();

    expect(
      tester.getRect(find.byKey(ShellKeys.moreSheet)).top,
      greaterThanOrEqualTo(top),
    );
  });

  testWidgets('widening the window with More open closes the sheet without '
      'an error', (tester) async {
    await pumpShell(
      tester,
      size: _phone,
      location: '/area1',
      modules: _areas(6),
    );
    await tester.tap(find.byKey(ShellKeys.barMore));
    await tester.pumpAndSettle();
    expect(find.byKey(ShellKeys.moreSheet), findsOneWidget);

    setWindowSize(tester, const Size(1280, 800));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(ShellBottomBar), findsNothing);
    expect(find.byKey(ShellKeys.moreSheet), findsNothing);
    expect(find.text('Area 1 page'), findsOneWidget);
  });
}
