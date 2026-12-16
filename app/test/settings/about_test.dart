import 'package:flutter_test/flutter_test.dart';
import 'package:kaname_app/settings/data/theme_choice.dart';
import 'package:kaname_app/settings/ui/settings_keys.dart';
import 'package:kaname_app/static_data/logic/server_static_data_status_notifier.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../static_data/server_static_data_status_notifier_test.dart'
    show snapshot;
import '../support/fake_browser_history.dart';
import '../support/fake_theme_store.dart';
import '../support/pump_shell.dart';

void main() {
  setUp(() {
    final binding = TestWidgetsFlutterBinding.ensureInitialized();
    addTearDown(binding.platformDispatcher.clearPlatformBrightnessTestValue);
  });

  testWidgets('About shows the version', (tester) async {
    await pumpShell(
      tester,
      location: '/settings/about',
      size: const Size(1440, 900),
      version: '0.0.1+1',
    );
    expect(
      find.descendant(
        of: find.byKey(SettingsKeys.appVersion),
        matching: find.text('0.0.1+1'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('No bundle yet does not echo the server build', (tester) async {
    await pumpShell(
      tester,
      location: '/settings/about',
      size: const Size(1440, 900),
      extraOverrides: [
        serverStaticDataStatusProvider.overrideWithBuild(
          (_, _) => StatusShown(snapshot(build: 3766037)),
        ),
      ],
    );
    expect(find.text('None yet'), findsOneWidget);
    expect(find.text('Build 3766037'), findsNothing);
  });

  testWidgets('licence page lists Geist and Literata', (tester) async {
    await EmberFonts.registerLicences();
    await pumpShell(
      tester,
      location: '/settings/about',
      size: const Size(1440, 900),
    );

    await tester.tap(find.byKey(SettingsKeys.licences));
    await tester.pumpAndSettle();

    expect(find.byType(LicensePage), findsOneWidget);
    // Wide windows list each package and show the selected one's details.
    expect(find.text('Geist'), findsWidgets);
    expect(find.text('Literata'), findsWidgets);
    final licenceText = find.textContaining(
      RegExp('open font license', caseSensitive: false),
    );
    expect(licenceText, findsWidgets);
    await tester.tap(find.text('Literata').first);
    await tester.pumpAndSettle();
    expect(licenceText, findsWidgets);
  });

  testWidgets('back from licences returns to Settings with the choice '
      'unchanged', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    final store = FakeThemePreferenceStore();
    final history = FakeBrowserHistory(tester);
    final harness = await pumpShell(
      tester,
      location: '/settings',
      size: const Size(1440, 900),
      store: store,
      browserHistory: history,
    );
    await tester.tap(find.byKey(SettingsKeys.themeOption(ThemeChoice.light)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('/settings/about')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(SettingsKeys.licences));
    await tester.pumpAndSettle();
    expect(
      harness.router.routeInformationProvider.value.uri.path,
      '/settings/licences',
    );

    await history.pressBack();
    await tester.pumpAndSettle();
    expect(
      harness.router.routeInformationProvider.value.uri.path,
      '/settings/about',
    );
    expect(find.byKey(SettingsKeys.about), findsOneWidget);
    expect(
      tester
          .widget<ListTile>(find.byKey(SettingsKeys.licences))
          .focusNode!
          .hasFocus,
      isTrue,
    );
    expect(renderedCanvasOf(tester), EmberColors.light.canvas);

    await tester.tap(find.byKey(SettingsKeys.licences));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(
      harness.router.routeInformationProvider.value.uri.path,
      '/settings/about',
    );

    await tester.tap(find.byKey(const ValueKey('/settings/appearance')));
    await tester.pumpAndSettle();
    expect(
      isSelectedNode(
        tester,
        find.byKey(SettingsKeys.themeOption(ThemeChoice.light)),
      ),
      isTrue,
    );
    expect(renderedCanvasOf(tester), EmberColors.light.canvas);
  });
}
