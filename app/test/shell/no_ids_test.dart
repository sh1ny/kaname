import 'package:flutter_test/flutter_test.dart';
import 'package:kaname_app/shell/ui/shell_keys.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump_shell.dart';
import '../support/test_sessions.dart';

const _characterId = '2112000001';
const _accountId = '9007199254740993';

/// Every string the tree shows or names for assistive technology.
List<String> _strings(WidgetTester tester) => [
  for (final element in find.byType(RichText).evaluate())
    (element.widget as RichText).text.toPlainText(),
  for (final element in find.byType(Semantics).evaluate())
    ?(element.widget as Semantics).properties.label,
  for (final element in find.byType(Tooltip).evaluate())
    ?(element.widget as Tooltip).message,
];

void _expectNoIds(WidgetTester tester, String where) {
  for (final text in _strings(tester)) {
    expect(text, isNot(contains(_characterId)), reason: '$where: "$text"');
    expect(text, isNot(contains(_accountId)), reason: '$where: "$text"');
  }
}

void main() {
  for (final (name, size) in [
    ('wide', const Size(1440, 900)),
    ('phone', const Size(390, 800)),
  ]) {
    testWidgets('no frame text contains the session\'s character or account '
        'ID ($name)', (tester) async {
      final session = await testSession(
        characterId: _characterId,
        accountId: _accountId,
      );
      expect(session.pilot.characterId, _characterId);
      final harness = await pumpShell(
        tester,
        size: size,
        extraOverrides: testAccountOverrides,
      );
      harness.container.read(testAccountProvider.notifier).use(session);
      await tester.pumpAndSettle();

      expect(find.text('Aster Vey'), findsOne);
      _expectNoIds(tester, 'frame');

      await tester.tap(find.byKey(ShellKeys.chip));
      await tester.pumpAndSettle();
      expect(find.byKey(ShellKeys.chipSignOut), findsOne);
      _expectNoIds(tester, 'chip menu');
    });
  }
}
