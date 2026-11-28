import 'package:flutter_test/flutter_test.dart';
import 'package:kaname_app/shell/logic/slot_registry.dart';
import 'package:kaname_app/shell/ui/empty_state.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump_shell.dart';

void main() {
  testWidgets('en-GB shows English labels', (tester) async {
    await pumpShell(
      tester,
      size: const Size(390, 800),
      deviceLocale: const Locale('en', 'GB'),
    );

    expect(find.text('Kaname'), findsOneWidget);
    expect(find.widgetWithText(EmptyState, 'Home'), findsOneWidget);
    expect(find.text('Nothing here yet.'), findsOneWidget);
    for (final label in ['Home', 'Personal', 'Organisation', 'Settings']) {
      expect(find.text(label), findsWidgets, reason: label);
    }
    expect(_tooltipWithMessage('Open inspector'), findsOneWidget);
    expect(_tooltipWithMessage('Open sidebar'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ja-JP falls back to English without errors', (tester) async {
    await pumpShell(
      tester,
      size: const Size(390, 800),
      deviceLocale: const Locale('ja', 'JP'),
    );

    expect(
      Localizations.localeOf(tester.element(find.byType(EmptyState))),
      const Locale('en'),
    );
    expect(find.text('Kaname'), findsOneWidget);
    expect(find.widgetWithText(EmptyState, 'Home'), findsOneWidget);
    expect(find.text('Nothing here yet.'), findsOneWidget);
    expect(_tooltipWithMessage('Open inspector'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a Material close button inherits Spanish translations', (
    tester,
  ) async {
    await pumpShell(
      tester,
      registry: SlotRegistry(
        slots: [
          ModuleSlot(
            id: 'home',
            path: '/home',
            label: (l10n) => l10n.navHome,
            icon: Icons.home_outlined,
            builder: (context) => Localizations.override(
              context: context,
              locale: const Locale('es'),
              child: CloseButton(onPressed: () {}),
            ),
          ),
        ],
        settings: SlotRegistry.m0().settings,
      ),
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
