import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kaname_app/settings/settings_module.dart';
import 'package:kaname_app/settings/ui/settings_screen.dart';
import 'package:kaname_app/shell/logic/area_registry.dart';
import 'package:kaname_app/shell/ui/breadcrumbs.dart';
import 'package:kaname_app/shell/ui/nav_item.dart';
import 'package:kaname_app/shell/ui/shell_keys.dart';
import 'package:kaname_app/static_data/ui/quick_search_keys.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump_shell.dart';

const _wide = Size(1440, 900);
const _phone = Size(390, 800);

String _crumbText(WidgetTester tester, int index) => tester
    .widget<Text>(
      find.descendant(
        of: find.byKey(ShellKeys.crumb(index)),
        matching: find.byType(Text),
      ),
    )
    .data!;

double _x(WidgetTester tester, Finder finder) => tester.getCenter(finder).dx;

void main() {
  testWidgets('breadcrumbs name Settings and the page', (tester) async {
    final harness = await pumpShell(
      tester,
      size: _wide,
      location: licencesPath,
    );

    expect(_crumbText(tester, 0), 'Settings');
    expect(_crumbText(tester, 1), 'Licences');
    expect(find.byKey(ShellKeys.crumb(2)), findsNothing);

    await tester.tap(find.byKey(ShellKeys.crumb(0)));
    await tester.pumpAndSettle();

    expect(
      harness.router.routeInformationProvider.value.uri.path,
      settingsPath,
    );
    expect(find.byType(SettingsScreen), findsOne);
    expect(_crumbText(tester, 0), 'Settings');
    expect(find.byKey(ShellKeys.crumb(1)), findsNothing);
  });

  testWidgets('breadcrumbs name the not-found state', (tester) async {
    await pumpShell(tester, size: _wide, location: '/no/such/place');

    expect(_crumbText(tester, 0), 'Page not found');
    expect(find.byKey(ShellKeys.crumb(1)), findsNothing);
    expect(
      tester
          .widget<ShellNavItem>(find.byKey(ShellKeys.rail('settings')))
          .selected,
      isFalse,
    );
  });

  testWidgets('phone top bar shows drawer toggle, page name, search button, '
      'inspector toggle and chip', (tester) async {
    await pumpShell(tester, size: _phone, location: licencesPath);

    expect(find.byType(ShellBreadcrumbs), findsNothing);
    final title = find.byKey(ShellKeys.pageTitle);
    expect(tester.widget<Text>(title).data, 'Licences');
    final order = [
      find.byKey(ShellKeys.drawerToggle),
      title,
      find.byKey(QuickSearchKeys.openButton),
      find.byKey(ShellKeys.inspectorToggle),
      find.byKey(ShellKeys.chip),
    ];
    for (final finder in order) {
      expect(finder, findsOne);
    }
    for (var i = 1; i < order.length; i++) {
      expect(
        _x(tester, order[i]),
        greaterThan(_x(tester, order[i - 1])),
        reason: 'item $i',
      );
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('the phone title names a first page by its own label, not '
      "its area's", (tester) async {
    await pumpShell(
      tester,
      size: _phone,
      location: '/trade-test',
      modules: [
        ShellModule(
          id: 'test.trade',
          area: DeclaredArea(
            id: 'trade-test',
            label: (_) => 'Market',
            icon: Icons.circle_outlined,
          ),
          pages: [
            ShellPage(
              id: 'orders',
              path: '/trade-test',
              label: (_) => 'Orders',
              builder: (_) => const SizedBox.shrink(),
            ),
          ],
        ),
        settingsModule,
      ],
    );

    expect(tester.widget<Text>(find.byKey(ShellKeys.pageTitle)).data, 'Orders');
  });

  testWidgets('the chip hides while the phone search is open and returns '
      'when it closes', (tester) async {
    await pumpShell(tester, size: _phone);
    expect(find.byKey(ShellKeys.chip), findsOne);

    await tester.tap(find.byKey(QuickSearchKeys.openButton));
    await tester.pumpAndSettle();
    expect(find.byKey(QuickSearchKeys.field), findsOne);
    expect(find.byKey(ShellKeys.chip), findsNothing);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byKey(QuickSearchKeys.field), findsNothing);
    expect(find.byKey(ShellKeys.chip), findsOne);
  });

  testWidgets('at 760 pixels the bar has the search button and the page '
      'name; at 761 the inline field and breadcrumbs', (tester) async {
    await pumpShell(tester, size: const Size(760, 800));

    expect(find.byKey(QuickSearchKeys.openButton), findsOne);
    expect(find.byKey(QuickSearchKeys.field), findsNothing);
    expect(find.byKey(ShellKeys.pageTitle), findsOne);
    expect(find.byType(ShellBreadcrumbs), findsNothing);

    setWindowSize(tester, const Size(761, 800));
    await tester.pumpAndSettle();

    expect(find.byKey(QuickSearchKeys.openButton), findsNothing);
    expect(find.byKey(QuickSearchKeys.field), findsOne);
    expect(find.byType(ShellBreadcrumbs), findsOne);
    expect(find.byKey(ShellKeys.pageTitle), findsNothing);
    expect(tester.getSize(find.byKey(QuickSearchKeys.field)).width, 240);
    expect(tester.takeException(), isNull);

    setWindowSize(tester, _wide);
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byKey(QuickSearchKeys.field)).width, 360);
  });
}
