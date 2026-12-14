import 'package:flutter_test/flutter_test.dart';
import 'package:kaname_app/access_control/logic/connected_access.dart';
import 'package:kaname_app/server/data/server_address.dart';
import 'package:kaname_app/settings/settings_module.dart';
import 'package:kaname_app/shell/ui/shell_keys.dart';
import 'package:material_ui/material_ui.dart';

import '../server/fake_server_health.dart';
import '../support/admin_pages.dart';
import '../support/fake_capabilities.dart';
import '../support/pump_shell.dart';

void main() {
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
