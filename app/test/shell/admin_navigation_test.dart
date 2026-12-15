import 'package:flutter_test/flutter_test.dart';
import 'package:kaname_app/access_control/logic/connected_access.dart';
import 'package:kaname_app/server/data/server_address.dart';
import 'package:kaname_app/settings/settings_module.dart';
import 'package:kaname_app/shell/ui/shell_keys.dart';
import 'package:kaname_client/kaname_client.dart';
import 'package:material_ui/material_ui.dart';

import '../server/fake_server_health.dart';
import '../support/admin_pages.dart';
import '../support/fake_capabilities.dart';
import '../support/install_admin_harness.dart';
import '../support/pump_shell.dart';

void main() {
  testWidgets('An access administrator opens Admin', (tester) async {
    await withInstallAdmin(
      tester,
      location: '/admin',
      grants: [
        accessAdminPermission,
        staticDataAdminPermission,
        esiRouteTotalsPermission,
      ],
      run: (f) async {
        await tester.pumpAndSettle();
        expect(f.shell.router.routerDelegate.state.uri.path, '/admin/health');
        for (final (path, title) in [
          ('/admin/health', 'Install health'),
          ('/admin/organisation', 'Organisation tree'),
          ('/admin/member-states', 'Member-state rules'),
          ('/admin/static-data', 'Static data'),
          ('/admin/eve-requests', 'EVE requests'),
        ]) {
          expect(
            find.descendant(
              of: find.byKey(ValueKey(path)),
              matching: find.text(title),
            ),
            findsOneWidget,
          );
        }
        expect(
          find.byKey(const ValueKey('/admin/static-data/report')),
          findsNothing,
        );
      },
    );
  });

  testWidgets(
    'failed and restored checks do not insert a Settings notice or move focus',
    (tester) async {
      const appearance = '/settings/appearance';
      const note =
          "Kaname couldn't check what you may open, so a page may be missing here.";
      await withInstallAdmin(
        tester,
        location: appearance,
        configure: (f) => f.summary = () => adminReply(null, status: 503),
        run: (f) async {
          await tester.pumpAndSettle();
          expect(find.text(note), findsNothing);
          expect(find.widgetWithText(TextButton, 'Check again'), findsNothing);
          expect(find.byKey(ShellKeys.rail('corp')), findsNothing);
          final focus = FocusManager.instance.primaryFocus;
          f.summary = null;
          await f.shell.container
              .read(connectedAccessProvider.notifier)
              .refresh();
          await tester.pumpAndSettle();
          expect(find.byKey(ShellKeys.rail('corp')), findsOneWidget);
          expect(find.text(note), findsNothing);
          expect(find.byKey(const ValueKey('/settings/access')), findsNothing);
          expect(f.shell.router.routerDelegate.state.uri.path, appearance);
          expect(FocusManager.instance.primaryFocus, same(focus));
        },
      );
    },
  );

  testWidgets('A cold Admin landing waits for confirmed access', (
    tester,
  ) async {
    final harness = await pumpShell(
      tester,
      location: '/admin',
      modules: [adminTestModule, settingsModule],
      extraOverrides: [fakeCapabilitiesOverride],
    );
    Uri location() => harness.router.routeInformationProvider.value.uri;
    final capabilities = harness.container.read(
      fakeCapabilitiesProvider.notifier,
    );

    expect(location().path, '/admin');
    expect(find.text('Database tile'), findsNothing);
    expect(find.text('Build controls'), findsNothing);
    expect(find.byKey(ShellKeys.rail('admin')), findsNothing);

    capabilities.set({staticDataAdminPermission});
    await tester.pumpAndSettle();
    expect(location().path, '/admin/static-data');
    expect(find.text('Build controls'), findsOneWidget);
    expect(find.text('Database tile'), findsNothing);

    capabilities.set({accessAdminPermission, staticDataAdminPermission});
    await tester.pumpAndSettle();
    expect(location().path, '/admin/static-data');
    expect(find.text('Build controls'), findsOneWidget);
    expect(find.text('Database tile'), findsNothing);
  });

  testWidgets('An Admin address over HTTP', (tester) async {
    final health = FakeServerHealth();
    await pumpShell(
      tester,
      location: '/admin/health',
      target: ConfiguredServer(Uri.parse('http://kaname.example')),
      health: health,
      modules: [adminTestModule, settingsModule],
    );
    health.fail(StateError('Server unreachable'));
    await tester.pumpAndSettle();
    expect(
      find.text('Admin needs a secure connection (https).'),
      findsOneWidget,
    );
    expect(find.text('Try again'), findsNothing);
    expect(find.text('Database tile'), findsNothing);
  });

  testWidgets('Access becomes unavailable with the drawer open', (
    tester,
  ) async {
    await withInstallAdmin(
      tester,
      location: '/admin/health',
      size: const Size(390, 844),
      run: (f) async {
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(ShellKeys.drawerToggle));
        await tester.pumpAndSettle();
        final organisation = find.byKey(const ValueKey('/admin/organisation'));
        final choose = tester.widget<TextButton>(organisation).onPressed!;
        f.summary = () => adminReply(
          AccessSummary(
            status: AccessStatus.ok,
            accountId: '901',
            capabilityIds: [],
            managesGroups: true,
            ordinaryCapabilities: [],
          ),
        );
        await f.shell.container
            .read(connectedAccessProvider.notifier)
            .refresh();
        await tester.pumpAndSettle();
        expect(organisation, findsNothing);
        expect(find.byKey(ShellKeys.bar('admin')), findsNothing);
        choose();
        await tester.pumpAndSettle();
        expect(f.count('installedPolicy'), 0);
        expect(find.text('Organisation tree'), findsNothing);
      },
    );
  });

  testWidgets('A viewer has only one Admin capability', (tester) async {
    final harness = await pumpShell(
      tester,
      location: '/admin/health',
      modules: [adminTestModule, settingsModule],
      extraOverrides: [fakeCapabilitiesOverride],
    );
    final capabilities = harness.container.read(
      fakeCapabilitiesProvider.notifier,
    );
    capabilities.set({staticDataAdminPermission});
    await tester.pumpAndSettle();
    expect(find.byKey(ShellKeys.rail('admin')), findsOneWidget);
    expect(find.text('Database tile'), findsNothing);
    expect(find.text('Install health'), findsNothing);
    expect(
      harness.router.routeInformationProvider.value.uri.path,
      '/admin/health',
    );

    capabilities.set({accessAdminPermission});
    await tester.pumpAndSettle();
    expect(find.text('Database tile'), findsOneWidget);
    expect(find.text('Build controls'), findsNothing);
  });
}
