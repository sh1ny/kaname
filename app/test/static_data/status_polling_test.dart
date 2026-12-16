import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:kaname_app/access_control/logic/connected_access.dart';
import 'package:kaname_app/settings/settings_sections.dart';
import 'package:kaname_app/shell/ui/foreground_route_binding.dart';
import 'package:kaname_app/static_data/logic/server_static_data_status_notifier.dart';
import 'package:kaname_app/static_data/logic/static_data_notifier.dart';
import 'package:kaname_client/kaname_client.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_browser_history.dart';
import 'server_static_data_status_notifier_test.dart' as support;

void main() {
  testWidgets('The router publishes Admin addresses on navigation and Back', (
    tester,
  ) async {
    final history = FakeBrowserHistory(tester);
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => const Text('Home')),
        GoRoute(
          path: adminStaticDataPath,
          builder: (_, _) => const Text('Settings'),
          routes: [
            GoRoute(
              path: 'report',
              builder: (_, _) => const Text('Change report'),
            ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
    final locations = <Uri>[];
    final provider = router.routeInformationProvider;
    provider.addListener(() => locations.add(provider.value.uri));

    for (final location in [
      adminStaticDataPath,
      '$adminStaticDataPath?search',
      adminStaticDataReportPath,
    ]) {
      locations.clear();
      router.go(location);
      await tester.pumpAndSettle();
      expect(locations, contains(Uri.parse(location)));
      expect(provider.value.uri, Uri.parse(location));
    }
    expect(find.text('Change report'), findsOneWidget);

    locations.clear();
    await history.pressBack();
    await tester.pumpAndSettle();
    final settings = Uri.parse('$adminStaticDataPath?search');
    expect(locations, contains(settings));
    expect(provider.value.uri, settings);
    expect(find.text('Settings'), findsOneWidget);
  });

  testWidgets('Another destination shown', (tester) async {
    final client = support.FakeStatusClient();
    final container = _adminContainer(client);
    container.read(serverStaticDataStatusProvider);
    final router = _router();
    addTearDown(container.dispose);
    addTearDown(router.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: ForegroundRouteBinding(
          router: router,
          child: MaterialApp.router(routerConfig: router),
        ),
      ),
    );
    router.go(adminStaticDataPath);
    await tester.pumpAndSettle();
    expect(client.calls.length, 1);
    client.complete(support.snapshot(busy: true));
    await tester.pump();
    router.go('/');
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 10));
    expect(client.calls.length, 1);
    router.go(adminStaticDataPath);
    await tester.pumpAndSettle();
    expect(client.calls.length, 2);
    client.complete(support.snapshot());
    await tester.pump();
    router.go('/');
    await tester.pumpAndSettle();
  });

  testWidgets('Quick search open on Settings', (tester) async {
    final client = support.FakeStatusClient();
    final container = _adminContainer(client);
    container.read(serverStaticDataStatusProvider);
    final router = _router();
    addTearDown(container.dispose);
    addTearDown(router.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: ForegroundRouteBinding(
          router: router,
          child: MaterialApp.router(routerConfig: router),
        ),
      ),
    );
    router.go(adminStaticDataPath);
    await tester.pumpAndSettle();
    client.complete(support.snapshot(busy: true));
    await tester.pump();
    router.go('$adminStaticDataPath?search');
    await tester.pumpAndSettle();
    expect(container.read(staticDataAdminVisibleProvider), isTrue);
    await tester.pump(const Duration(seconds: 5));
    expect(client.calls.length, 2);
    client.complete(support.snapshot());
    await tester.pump();
    router.go('/');
    await tester.pumpAndSettle();
  });

  testWidgets('Report page open', (tester) async {
    final history = FakeBrowserHistory(tester);
    final client = support.FakeStatusClient();
    final container = _adminContainer(client);
    container.read(serverStaticDataStatusProvider);
    final router = _router();
    addTearDown(container.dispose);
    addTearDown(router.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: ForegroundRouteBinding(
          router: router,
          child: MaterialApp.router(routerConfig: router),
        ),
      ),
    );
    router.go(adminStaticDataPath);
    await tester.pumpAndSettle();
    client.complete(support.snapshot(busy: true));
    await tester.pump();
    router.go(adminStaticDataReportPath);
    await tester.pumpAndSettle();
    expect(container.read(staticDataAdminVisibleProvider), isFalse);
    await tester.pump(const Duration(seconds: 10));
    expect(client.calls.length, 1);
    await history.pressBack();
    await tester.pumpAndSettle();
    expect(container.read(staticDataAdminVisibleProvider), isTrue);
    expect(client.calls.length, 2);
    client.complete(support.snapshot());
    await tester.pump();
    router.go('/');
    await tester.pumpAndSettle();
  });

  testWidgets('Background suspends polling until foreground', (tester) async {
    final client = support.FakeStatusClient();
    final container = _adminContainer(client);
    container.read(serverStaticDataStatusProvider);
    final router = _router();
    addTearDown(container.dispose);
    addTearDown(router.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: ForegroundRouteBinding(
          router: router,
          child: MaterialApp.router(routerConfig: router),
        ),
      ),
    );
    router.go(adminStaticDataPath);
    await tester.pumpAndSettle();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    client.complete(support.snapshot(busy: true));
    await tester.pump();
    await tester.pump(const Duration(seconds: 10));
    expect(client.calls.length, 1);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    expect(client.calls.length, 2);
    expect(
      container.read(serverStaticDataStatusProvider),
      isA<StatusLoading>(),
    );
    client.complete(support.snapshot());
    await tester.pump();
    router.go('/');
    await tester.pumpAndSettle();
  });
}

ProviderContainer _adminContainer(support.FakeStatusClient client) =>
    ProviderContainer(
      overrides: [
        staticDataStatusClientProvider.overrideWithValue(client),
        staticDataProvider.overrideWith(support.FakeStaticDataNotifier.new),
        connectedAccessProvider.overrideWithBuild(
          (_, _) => AccessReady(
            AccessSummary(
              status: AccessStatus.ok,
              accountId: '4',
              capabilityIds: [staticDataAdminPermission],
              managesGroups: false,
              ordinaryCapabilities: [],
            ),
          ),
        ),
      ],
    );

GoRouter _router() => GoRouter(
  routes: [
    GoRoute(path: '/', builder: (_, _) => const Text('Home')),
    GoRoute(
      path: adminStaticDataPath,
      builder: (_, _) => const Text('Static data'),
      routes: [
        GoRoute(path: 'report', builder: (_, _) => const Text('Change report')),
      ],
    ),
  ],
);
