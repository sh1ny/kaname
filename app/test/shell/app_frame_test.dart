import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kaname_app/settings/settings_module.dart';
import 'package:kaname_app/settings/ui/settings_screen.dart';
import 'package:kaname_app/shell/logic/area_registry.dart';
import 'package:kaname_app/shell/logic/inspector_notifier.dart';
import 'package:kaname_app/shell/ui/bottom_bar.dart';
import 'package:kaname_app/shell/ui/drawer.dart';
import 'package:kaname_app/shell/ui/inspector_dock.dart';
import 'package:kaname_app/shell/ui/inspector_sheet.dart';
import 'package:kaname_app/shell/ui/nav_item.dart';
import 'package:kaname_app/shell/ui/not_found_screen.dart';
import 'package:kaname_app/shell/ui/rail.dart';
import 'package:kaname_app/shell/ui/shell_icon_button.dart';
import 'package:kaname_app/shell/ui/shell_keys.dart';
import 'package:kaname_app/shell/ui/shell_main.dart';
import 'package:kaname_app/shell/ui/sidebar.dart';
import 'package:kaname_app/shell/ui/status_bar.dart';
import 'package:kaname_app/shell/ui/top_bar.dart';
import 'package:kaname_app/static_data/ui/quick_search_keys.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump_shell.dart';
import '../support/state_probe.dart';

void main() {
  testWidgets('wide window shows top bar, rail, sidebar, main and status bar', (
    tester,
  ) async {
    await pumpShell(tester, size: const Size(1440, 900));

    expect(find.byType(ShellTopBar), findsOneWidget);
    expect(find.byType(ShellRail), findsOneWidget);
    expect(find.byType(ShellSidebar), findsOneWidget);
    expect(find.byType(ShellMain), findsOneWidget);
    expect(find.byType(ShellStatusBar), findsOneWidget);
    expect(find.byType(ShellBottomBar), findsNothing);
    expect(find.byType(ShellDrawer), findsNothing);
    expect(find.byType(InspectorDock), findsOneWidget);
    expect(tester.getSize(find.byType(InspectorDock)).width, 0);

    expect(tester.getSize(find.byType(ShellTopBar)).height, EmberSize.topBar);
    expect(
      tester.getSize(find.byType(ShellStatusBar)).height,
      EmberSize.statusBar,
    );
    expect(tester.getSize(find.byType(ShellRail)).width, shellRailWidth);
    expect(tester.getSize(find.byType(ShellSidebar)).width, EmberSize.sidebar);
    expect(tester.getSize(find.byType(ShellTopBar)).width, 1440);
    expect(tester.getSize(find.byType(ShellStatusBar)).width, 1440);
  });

  testWidgets(
    'narrowing to 1000 turns the open inspector into a sheet and keeps main '
    'state',
    (tester) async {
      final harness = await pumpShell(
        tester,
        size: const Size(1440, 900),
        modules: probeModules(),
        location: '/home',
      );
      await tester.tap(find.byKey(const Key('probe.tap')));
      await tester.pump();
      final probe = tester.state<StateProbeState>(find.byType(StateProbe));
      expect(probe.taps, 1);

      harness.container.read(inspectorProvider.notifier).open();
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(InspectorDock)).width, 352);
      expect(find.byType(InspectorSheet), findsNothing);

      setWindowSize(tester, const Size(1000, 900));
      await tester.pumpAndSettle();

      expect(find.byType(ShellRail), findsOneWidget);
      expect(find.byType(ShellSidebar), findsOneWidget);
      expect(find.byType(InspectorDock), findsNothing);
      expect(find.byType(InspectorSheet), findsOneWidget);
      expect(
        tester.state<StateProbeState>(find.byType(StateProbe)),
        same(probe),
      );
      expect(find.text('probe 1'), findsOneWidget);
    },
  );

  testWidgets(
    'phone width shows the bottom bar with areas and the drawer toggle',
    (tester) async {
      await pumpShell(
        tester,
        size: const Size(390, 800),
        modules: fourAreaModules(),
      );

      expect(find.byType(ShellBottomBar), findsOneWidget);
      expect(find.byType(ShellRail), findsNothing);
      expect(find.byType(ShellSidebar), findsNothing);
      expect(find.byType(ShellDrawer), findsNothing);

      final ids = ['home', 'personal', 'organisation', 'settings'];
      final labels = ['Home', 'Personal', 'Organisation', 'Settings'];
      double? previousX;
      for (var i = 0; i < ids.length; i++) {
        final item = find.byKey(ShellKeys.bar(ids[i]));
        expect(item, findsOneWidget, reason: ids[i]);
        expect(
          find.descendant(of: item, matching: find.text(labels[i])),
          findsOneWidget,
        );
        final x = tester.getCenter(item).dx;
        if (previousX != null) expect(x, greaterThan(previousX));
        previousX = x;
      }

      await tester.tap(find.byKey(ShellKeys.drawerToggle));
      await tester.pumpAndSettle();
      expect(find.byType(ShellDrawer), findsOneWidget);
      expect(find.byType(ShellSidebar), findsOneWidget);
    },
  );

  testWidgets('picking a bottom-bar destination closes the drawer', (
    tester,
  ) async {
    await pumpShell(
      tester,
      size: const Size(390, 800),
      modules: fourAreaModules(),
    );
    await tester.tap(find.byKey(ShellKeys.drawerToggle));
    await tester.pumpAndSettle();
    expect(find.byType(ShellDrawer), findsOneWidget);

    await tester.tap(find.byKey(ShellKeys.bar('personal')));
    await tester.pumpAndSettle();

    expect(find.byType(ShellDrawer), findsNothing);
    expect(find.text('Personal page'), findsOneWidget);
  });

  testWidgets('narrow window keeps the shell inside the system insets', (
    tester,
  ) async {
    // A phone with a status bar or cutout on top and a home indicator below.
    tester.view.padding = const FakeViewPadding(top: 44, bottom: 34);
    addTearDown(tester.view.resetPadding);
    await pumpShell(tester, size: const Size(390, 844));

    expect(tester.getTopLeft(find.byType(ShellTopBar)).dy, 44);
    expect(tester.getBottomLeft(find.byType(ShellStatusBar)).dy, 844 - 34);
    // The bottom bar sits right above the status bar: no inset counted twice.
    expect(
      tester.getBottomLeft(find.byType(ShellBottomBar)).dy,
      tester.getTopLeft(find.byType(ShellStatusBar)).dy,
    );
    expect(
      tester.getSize(find.byType(ShellStatusBar)).height,
      EmberSize.statusBar,
    );
  });

  testWidgets('only Settings is in the rail, bottom bar and search', (
    tester,
  ) async {
    await pumpShell(tester, size: const Size(1440, 900));
    final railItems = find.descendant(
      of: find.byType(ShellRail),
      matching: find.byType(ShellNavItem),
    );
    expect(railItems, findsOneWidget);
    expect(find.byKey(ShellKeys.rail('settings')), findsOneWidget);

    setWindowSize(tester, const Size(390, 800));
    await tester.pumpAndSettle();
    final barItems = find.descendant(
      of: find.byType(ShellBottomBar),
      matching: find.byType(ShellNavItem),
    );
    expect(barItems, findsOneWidget);
    expect(find.byKey(ShellKeys.bar('settings')), findsOneWidget);

    // The search's Pages group lists only Settings and its pages.
    await tester.tap(find.byKey(QuickSearchKeys.openButton));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(QuickSearchKeys.field), 'settings');
    await tester.pump();
    final pageRows = find.byWidgetPredicate(
      (widget) => switch (widget.key) {
        ValueKey<String>(:final value) => value.startsWith('quickSearch.page.'),
        _ => false,
      },
    );
    expect(
      [
        for (final element in pageRows.evaluate())
          (element.widget.key! as ValueKey<String>).value,
      ],
      unorderedEquals([
        'quickSearch.page.settings',
        'quickSearch.page.licences',
        'quickSearch.page.server-connection',
        'quickSearch.page.keyboard',
        'quickSearch.page.about',
        'quickSearch.page.this-computer',
      ]),
    );
  });

  for (final (name, path) in [('Today', '/today'), ('Market', '/market')]) {
    testWidgets('the built-in area $name, with no module, is not in the '
        'search and its address shows only the not-found breadcrumb', (
      tester,
    ) async {
      final harness = await pumpShell(tester, size: const Size(1440, 900));

      await tester.tap(find.byKey(QuickSearchKeys.field));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(QuickSearchKeys.field), name);
      await tester.pump();
      expect(
        find.byWidgetPredicate(
          (widget) => switch (widget.key) {
            ValueKey<String>(:final value) => value.startsWith(
              'quickSearch.page.',
            ),
            _ => false,
          },
        ),
        findsNothing,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      harness.router.go(path);
      await tester.pumpAndSettle();

      // An address no page has redirects to the not-found branch.
      expect(
        harness.router.routeInformationProvider.value.uri.path,
        notFoundPath,
      );
      expect(find.byType(NotFoundScreen), findsOneWidget);
      expect(find.byKey(ShellKeys.crumb(0)), findsOneWidget);
      expect(find.byKey(ShellKeys.crumb(1)), findsNothing);
      expect(
        find.descendant(
          of: find.byKey(ShellKeys.crumb(0)),
          matching: find.text('Page not found'),
        ),
        findsOneWidget,
      );
      expect(find.byKey(ShellKeys.rail(path.substring(1))), findsNothing);
    });
  }

  testWidgets('Settings sits at the foot of the rail when the areas fit', (
    tester,
  ) async {
    await pumpShell(
      tester,
      size: const Size(1440, 900),
      modules: fourAreaModules(),
    );

    final rail = tester.getRect(find.byType(ShellRail));
    final settings = tester.getRect(find.byKey(ShellKeys.rail('settings')));
    final organisation = tester.getRect(
      find.byKey(ShellKeys.rail('organisation')),
    );
    expect(rail.bottom - settings.bottom, lessThan(EmberSpace.xl));
    expect(settings.top - organisation.bottom, greaterThan(rail.height / 2));
  });

  testWidgets('a rail with more areas than the window holds scrolls to '
      'reach them all', (tester) async {
    await pumpShell(
      tester,
      size: const Size(1440, 480),
      location: '/area1',
      modules: [
        for (var i = 1; i <= 12; i++) testAreaModule('area$i', 'Area $i'),
        settingsModule,
      ],
    );
    expect(tester.takeException(), isNull);

    final settings = find.byKey(ShellKeys.rail('settings'));
    await tester.scrollUntilVisible(
      settings,
      100,
      scrollable: find.descendant(
        of: find.byType(ShellRail),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.tap(settings);
    await tester.pumpAndSettle();

    expect(find.byType(SettingsScreen), findsOne);
  });

  testWidgets('Tab enters a scrolled rail at its first area and scrolls it '
      'into view', (tester) async {
    await pumpShell(
      tester,
      size: const Size(1440, 480),
      location: '/area1',
      modules: [
        for (var i = 1; i <= 30; i++) testAreaModule('area$i', 'Area $i'),
        settingsModule,
      ],
    );
    final rail = find.byType(ShellRail);
    await tester.scrollUntilVisible(
      find.byKey(ShellKeys.rail('settings')),
      200,
      scrollable: find.descendant(of: rail, matching: find.byType(Scrollable)),
    );
    final viewport = tester.getRect(
      find.descendant(of: rail, matching: find.byType(Scrollable)),
    );
    expect(
      tester.getRect(find.byKey(ShellKeys.rail('area1'))).bottom,
      lessThanOrEqualTo(viewport.top),
      reason: 'the first area is scrolled out of view',
    );

    // The top bar comes before the rail in the traversal order.
    tester
        .widget<ShellIconButton>(find.byKey(ShellKeys.inspectorToggle))
        .focusNode!
        .requestFocus();
    await tester.pump();
    final ids = [for (var i = 1; i <= 30; i++) 'area$i', 'settings'];
    String? focusedRailId() {
      final focused = FocusManager.instance.primaryFocus;
      for (final id in ids) {
        final icon = find.descendant(
          of: find.byKey(ShellKeys.rail(id), skipOffstage: false),
          matching: find.byType(Icon, skipOffstage: false),
        );
        if (icon.evaluate().isEmpty) continue;
        if (Focus.of(tester.element(icon)) == focused) return id;
      }
      return null;
    }

    String? first;
    for (var i = 0; i < 12 && first == null; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      first = focusedRailId();
    }

    expect(first, 'area1');
    final item = tester.getRect(find.byKey(ShellKeys.rail('area1')));
    expect(item.top, greaterThanOrEqualTo(viewport.top));
    expect(item.bottom, lessThanOrEqualTo(viewport.bottom));
  });

  testWidgets('the 68px rail shows a label under each icon', (tester) async {
    await pumpShell(tester, size: const Size(1440, 900));

    expect(tester.getSize(find.byType(ShellRail)).width, 68);
    final item = find.byKey(ShellKeys.rail('settings'));
    final icon = find.descendant(of: item, matching: find.byType(Icon));
    final label = find.descendant(of: item, matching: find.text('Settings'));
    expect(icon, findsOneWidget);
    expect(label, findsOneWidget);
    expect(
      tester.getTopLeft(label).dy,
      greaterThanOrEqualTo(tester.getBottomLeft(icon).dy),
    );
  });

  testWidgets('a long rail label ends in an ellipsis at large text scale', (
    tester,
  ) async {
    const long = 'Administration';
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final semantics = tester.ensureSemantics();
    await pumpShell(
      tester,
      size: const Size(1440, 900),
      location: '/admin-test',
      modules: [testAreaModule('admin-test', long), ...probeModules()],
    );

    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(ShellRail)).width, 68);
    final item = find.byKey(ShellKeys.rail('admin-test'));
    final text = find.descendant(of: item, matching: find.text(long));
    expect(
      tester.renderObject<RenderParagraph>(text).didExceedMaxLines,
      isTrue,
    );
    expect(tester.getSemantics(item).label, long);
    semantics.dispose();
  });
}
