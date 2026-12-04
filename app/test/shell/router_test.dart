import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:kaname_app/settings/settings_module.dart';
import 'package:kaname_app/settings/ui/settings_screen.dart';
import 'package:kaname_app/shell/logic/area_registry.dart';
import 'package:kaname_app/shell/logic/router.dart';
import 'package:kaname_app/shell/ui/nav_item.dart';
import 'package:kaname_app/shell/ui/not_found_screen.dart';
import 'package:kaname_app/shell/ui/rail.dart';
import 'package:kaname_app/shell/ui/shell_keys.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump_shell.dart';
import '../support/state_probe.dart';

bool _selected(WidgetTester tester, String id) =>
    tester.widget<ShellNavItem>(find.byKey(ShellKeys.rail(id))).selected;

const _wide = Size(1440, 900);

/// A test area whose page shows the fragment of its own route state.
ShellModule _fragmentModule() => ShellModule(
  id: 'test.fragment',
  area: DeclaredArea(id: 'fragment', label: (_) => 'Fragment', icon: Icons.tag),
  pages: [
    ShellPage(
      id: 'fragment',
      path: '/fragment',
      label: (_) => 'Fragment',
      builder: (context) =>
          Text('fragment=${GoRouterState.of(context).uri.fragment}'),
    ),
  ],
);

void main() {
  testWidgets('a deep link opens its page with its area selected', (
    tester,
  ) async {
    await pumpShell(
      tester,
      location: '/settings',
      size: _wide,
      modules: probeModules(),
    );

    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(_selected(tester, 'settings'), isTrue);
    expect(_selected(tester, 'home'), isFalse);
  });

  testWidgets('the first visit to an area opens its landing page, even when '
      'it sits below a page registered after it', (tester) async {
    final harness = await pumpShell(
      tester,
      location: settingsPath,
      size: _wide,
      modules: [
        ShellModule(
          id: 'test.trade',
          area: DeclaredArea(
            id: 'trade',
            label: (_) => 'Trade',
            icon: Icons.storefront,
          ),
          pages: [
            ShellPage(
              id: 'trade.orders',
              path: '/trade/orders',
              label: (_) => 'Orders',
              builder: (_) => const Text('Orders page'),
            ),
            ShellPage(
              id: 'trade.overview',
              path: '/trade',
              label: (_) => 'Overview',
              builder: (_) => const Text('Overview page'),
            ),
          ],
        ),
        settingsModule,
      ],
    );

    await tester.tap(find.byKey(ShellKeys.rail('trade')));
    await tester.pumpAndSettle();

    expect(
      harness.router.routeInformationProvider.value.uri.path,
      '/trade/orders',
    );
    expect(find.text('Orders page'), findsOneWidget);
  });

  testWidgets('a hidden area\'s path stays in the address and shows '
      'not-found in place, with no area selected', (tester) async {
    final harness = await pumpShell(
      tester,
      location: '/logistics',
      size: _wide,
      modules: [
        testAreaModule('logistics', 'Logistics', capability: 'logistics.read'),
        settingsModule,
      ],
    );

    expect(
      harness.router.routeInformationProvider.value.uri.path,
      '/logistics',
    );
    expect(find.byType(NotFoundScreen), findsOneWidget);
    expect(find.text('Logistics page'), findsNothing);
    expect(find.byKey(ShellKeys.rail('logistics')), findsNothing);
    expect(_selected(tester, 'settings'), isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the root location redirects to the first visible area', (
    tester,
  ) async {
    final harness = await pumpShell(tester, location: '/', size: _wide);

    expect(
      harness.router.routeInformationProvider.value.uri.path,
      settingsPath,
    );
    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(_selected(tester, 'settings'), isTrue);
  });

  testWidgets('the root location skips a hidden area', (tester) async {
    final harness = await pumpShell(
      tester,
      location: '/',
      size: _wide,
      modules: [
        testAreaModule('logistics', 'Logistics', capability: 'logistics.read'),
        ...probeModules(),
      ],
    );

    expect(harness.router.routeInformationProvider.value.uri.path, '/home');
  });

  testWidgets('an unknown path shows not-found in place with a way to the '
      'first visible area', (tester) async {
    final harness = await pumpShell(tester, location: '/home', size: _wide);

    expect(
      harness.router.routeInformationProvider.value.uri.path,
      notFoundPath,
    );
    expect(find.byType(NotFoundScreen), findsOneWidget);
    expect(find.byType(ShellRail), findsOneWidget, reason: 'frame is kept');
    expect(_selected(tester, 'settings'), isFalse);
    expect(find.textContaining('/home'), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.tap(find.widgetWithText(TextButton, 'Go to the start page'));
    await tester.pumpAndSettle();

    expect(
      harness.router.routeInformationProvider.value.uri.path,
      settingsPath,
    );
    expect(_selected(tester, 'settings'), isTrue);
  });

  testWidgets('A2: a fragment survives the redirect check and a branch '
      'switch in GoRouterState.uri', (tester) async {
    final harness = await pumpShell(
      tester,
      location: '/fragment#first',
      size: _wide,
      modules: [_fragmentModule(), settingsModule],
    );

    expect(find.text('fragment=first'), findsOneWidget);

    harness.router.go(settingsPath);
    await tester.pumpAndSettle();
    harness.router.go('/fragment#second');
    await tester.pumpAndSettle();

    expect(find.text('fragment=second'), findsOneWidget);
    expect(
      harness.router.routeInformationProvider.value.uri.fragment,
      'second',
    );
  });

  test('the search marker changes only the query: path, other parameters '
      'and fragment are kept', () {
    final plain = Uri.parse('/settings?tab=a#section');
    final marked = Uri.parse(withSearchMarker(plain));

    expect(hasSearchMarker(marked), isTrue);
    expect(marked.path, '/settings');
    expect(marked.queryParameters['tab'], 'a');
    expect(marked.fragment, 'section');
    expect(withoutSearchMarker(marked), '/settings?tab=a#section');
    expect(
      withoutSearchMarker(Uri.parse('/settings?search#top')),
      '/settings#top',
    );
  });
}
