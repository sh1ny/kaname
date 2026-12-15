import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kaname_app/server/data/server_address.dart';
import 'package:kaname_app/settings/settings_module.dart';
import 'package:kaname_app/shell/logic/area_registry.dart';
import 'package:kaname_app/shell/ui/shell_keys.dart';
import 'package:kaname_app/static_data/ui/quick_search_keys.dart';
import 'package:material_ui/material_ui.dart';

import '../support/manual_static_data.dart';
import '../support/pump_shell.dart';
import '../support/test_sessions.dart';

void main() {
  testWidgets('en-GB shows English labels', (tester) async {
    await pumpShell(
      tester,
      size: const Size(390, 800),
      deviceLocale: const Locale('en', 'GB'),
      target: const InvalidServer('not a url'),
      extraOverrides: [
        manualStaticDataOverride(readyBundle()),
        ...testAccountOverrides,
      ],
    );

    // The area label, the chip and the problem count.
    expect(
      find.descendant(
        of: find.byKey(ShellKeys.bar('settings')),
        matching: find.text('Settings'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(ShellKeys.chip),
        matching: find.text('Sign in'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(ShellKeys.problemCount),
        matching: find.text('1 problem'),
      ),
      findsOneWidget,
    );
    expect(
      tester.widget<Text>(find.byKey(ShellKeys.pageTitle)).data,
      'Appearance',
    );
    expect(_tooltipWithMessage('Open inspector'), findsOneWidget);
    expect(_tooltipWithMessage('Open Settings pages'), findsOneWidget);
    expect(_tooltipWithMessage('Open search'), findsOneWidget);

    // The problem list.
    await tester.tap(find.byKey(ShellKeys.problemCount));
    await tester.pumpAndSettle();
    expect(find.text('The server address is not valid.'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    // The search's groups, pages and commands.
    await tester.tap(find.byKey(QuickSearchKeys.openButton));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(QuickSearchKeys.field), 'li');
    await tester.pump();
    final panel = find.byKey(QuickSearchKeys.panel);
    Finder inPanel(String text) =>
        find.descendant(of: panel, matching: find.text(text));
    expect(inPanel('Pages'), findsOneWidget);
    expect(inPanel('Licences'), findsOneWidget);
    expect(inPanel('Commands'), findsOneWidget);
    expect(inPanel('Use light theme'), findsOneWidget);
    expect(_tooltipWithMessage('Close search'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ja-JP falls back to English without errors', (tester) async {
    await pumpShell(
      tester,
      size: const Size(390, 800),
      deviceLocale: const Locale('ja', 'JP'),
    );

    expect(
      Localizations.localeOf(tester.element(find.byKey(ShellKeys.pageTitle))),
      const Locale('en'),
    );
    expect(find.text('Sign in'), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(ShellKeys.pageTitle)).data,
      'Appearance',
    );
    expect(_tooltipWithMessage('Open inspector'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a Material close button inherits Spanish translations', (
    tester,
  ) async {
    await pumpShell(
      tester,
      location: '/home',
      modules: [
        ShellModule(
          id: 'test.home',
          area: BuiltInArea.today,
          pages: [
            ShellPage(
              id: 'home',
              path: '/home',
              label: (l10n) => l10n.areaToday,
              builder: (context) => Localizations.override(
                context: context,
                locale: const Locale('es'),
                child: CloseButton(onPressed: () {}),
              ),
            ),
          ],
        ),
        settingsModule,
      ],
    );

    final tooltip = find.descendant(
      of: find.byType(CloseButton),
      matching: find.byType(Tooltip),
    );
    tester.state<TooltipState>(tooltip).ensureTooltipVisible();
    await tester.pumpAndSettle();

    expect(find.text('Cerrar'), findsOneWidget);
  });
}

// flutter_test checks the SDK Tooltip type or a RawTooltip semantics label.
// ShellIconButton hides its tooltip from semantics and uses material_ui.
Finder _tooltipWithMessage(String message) => find.byWidgetPredicate(
  (widget) => widget is Tooltip && widget.message == message,
);
