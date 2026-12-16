import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kaname_app/settings/data/theme_choice.dart';
import 'package:kaname_app/settings/ui/settings_keys.dart';
import 'package:kaname_app/shell/ui/shell_keys.dart';
import 'package:material_ui/material_ui.dart';

import '../support/install_admin_harness.dart';
import '../support/pump_shell.dart';

void main() {
  for (final phone in [false, true]) {
    testWidgets(
      'an admin sees personal pages only in Settings on wide and narrow screens: phone=$phone',
      (t) async {
        await withInstallAdmin(
          t,
          location: '/settings',
          size: phone ? const Size(390, 844) : const Size(1440, 900),
          run: (f) async {
            await t.pumpAndSettle();
            if (phone) {
              await t.tap(find.byKey(ShellKeys.drawerToggle));
              await t.pumpAndSettle();
            }
            expect(find.text('Keyboard'), findsOneWidget);
            expect(find.text('Groups and access'), findsNothing);
            expect(
              find.byKey(const ValueKey('/settings/access')),
              findsNothing,
            );
            expect(
              find.byKey(
                phone ? ShellKeys.bar('corp') : ShellKeys.rail('corp'),
              ),
              findsOneWidget,
            );
          },
        );
      },
    );
  }
  testWidgets('Settings opens Appearance without mounting other pages', (
    tester,
  ) async {
    final app = await pumpShell(tester, size: const Size(1440, 900));

    expect(
      app.router.routeInformationProvider.value.uri.path,
      '/settings/appearance',
    );
    expect(find.byKey(SettingsKeys.appearance), findsOneWidget);
    expect(find.byKey(SettingsKeys.server), findsNothing);
    expect(find.byKey(SettingsKeys.about), findsNothing);
    expect(find.text('Server connection'), findsOneWidget);
    expect(find.text('Keyboard'), findsOneWidget);
  });

  testWidgets(
    'Appearance has one focused phone heading and full-width theme choices',
    (tester) async {
      await pumpShell(tester, size: const Size(390, 844));
      final title = find.byKey(ShellKeys.pageTitle);
      expect(find.text('Appearance'), findsOneWidget);
      expect(Focus.of(tester.element(title)).hasPrimaryFocus, isTrue);
      final system = tester.getRect(
        find.byKey(SettingsKeys.themeOption(ThemeChoice.system)),
      );
      final dark = tester.getRect(
        find.byKey(SettingsKeys.themeOption(ThemeChoice.dark)),
      );
      final light = tester.getRect(
        find.byKey(SettingsKeys.themeOption(ThemeChoice.light)),
      );
      expect(system.top, dark.top);
      expect(system.top, light.top);
      expect(
        [system, dark, light].map((r) => r.height),
        everyElement(greaterThanOrEqualTo(48)),
      );
      expect(light.right - system.left, greaterThan(290));
    },
  );

  testWidgets('A 390px Settings drawer opens Server connection', (
    tester,
  ) async {
    final app = await pumpShell(tester, size: const Size(390, 800));
    await tester.tap(find.byKey(ShellKeys.drawerToggle));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Server connection'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(
      app.router.routeInformationProvider.value.uri.path,
      '/settings/server',
    );
    expect(find.byKey(SettingsKeys.appearance), findsNothing);
    final server = tester.getRect(find.byKey(SettingsKeys.server));
    expect(server.left, greaterThanOrEqualTo(0));
    expect(server.right, lessThanOrEqualTo(390));
    expect(find.byKey(const ValueKey('/settings/server')), findsNothing);
  });

  testWidgets('The Settings drawer returns focus to its opener on Escape', (
    tester,
  ) async {
    await pumpShell(tester, size: const Size(390, 800));
    await tester.tap(find.byKey(ShellKeys.drawerToggle));
    await tester.pumpAndSettle();
    final selected = find.byKey(const ValueKey('/settings/appearance'));
    expect(tester.widget<TextButton>(selected).focusNode!.hasFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(selected, findsNothing);
    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      'pages drawer toggle',
    );
  });

  for (final (platform, key) in const [
    (TargetPlatform.macOS, 'Cmd K'),
    (TargetPlatform.linux, 'Ctrl K'),
  ]) {
    testWidgets('Keyboard advertises only the live keys on $platform', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = platform;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      await pumpShell(tester, location: '/settings/keyboard');
      expect(find.text(key), findsOne);
      expect(find.text('Close a menu or a question'), findsOne);
      expect(
        find.text('Open the marked page or run the marked command'),
        findsOne,
      );
      expect(find.textContaining('Ctrl 1'), findsNothing);
      expect(find.textContaining('F1'), findsNothing);
    });
  }

  testWidgets('A game-data bookmark keeps its query and focuses the heading', (
    tester,
  ) async {
    final app = await pumpShell(
      tester,
      location: '/settings?pane=one&pane=two#game-data',
    );
    expect(
      app.router.routeInformationProvider.value.uri,
      Uri.parse('/settings/server?pane=one&pane=two#game-data'),
    );
    expect(find.text('Game data on this device'), findsOneWidget);
    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      'settings section game-data',
    );
    expect(find.byKey(SettingsKeys.about), findsNothing);
  });

  testWidgets('No server configured: Server connection keeps device data', (
    tester,
  ) async {
    await pumpShell(tester, location: '/settings/server');
    expect(
      find.text("This app isn't connected to a Kaname server."),
      findsOneWidget,
    );
    expect(find.text('Game data on this device'), findsOneWidget);
    expect(find.text('Check again'), findsNothing);
  });
}
