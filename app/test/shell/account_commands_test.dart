import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kaname_app/static_data/ui/quick_search_keys.dart';

import '../esi_sso/support/character_shell.dart';
import '../esi_sso/support/ordered_account.dart';
import '../esi_sso/support/web_session_support.dart';
import '../support/pump_shell.dart';

Future<void> _search(WidgetTester t, String words) async {
  await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await t.sendKeyEvent(LogicalKeyboardKey.keyK);
  await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await t.pumpAndSettle();
  await t.enterText(find.byKey(QuickSearchKeys.field), words);
  await t.pumpAndSettle();
}

void main() {
  testWidgets('Cancel restores Sign out in search but not a second Add', (
    t,
  ) async {
    final s = CharacterShell(t);
    await s.start(location: '/settings/account');
    await s.tap(find.text('Add a character'));
    await s.tap(find.text('Sign in with EVE Online'));
    await s.tap(find.text('Cancel'));
    await _search(t, 'Sign out');
    await s.tap(find.byKey(QuickSearchKeys.command('account.sign-out')));
    expect(s.server.ended, [refOf('a')]);
    expect(s.rig.attempts.begins, hasLength(1));
  });
  testWidgets('The account page is connected only: no server', (t) async {
    await pumpShell(t, location: '/', size: const Size(1440, 900));
    await _search(t, 'Account and characters');
    expect(
      find.descendant(
        of: find.byKey(QuickSearchKeys.panel),
        matching: find.text('Account and characters'),
      ),
      findsNothing,
    );
  });
  testWidgets('The account page is connected only: verified account', (
    t,
  ) async {
    final s = CharacterShell(t);
    await s.start();
    await _search(t, 'characters');
    await s.tap(find.byKey(QuickSearchKeys.page('account')));
    expect(
      s.app.router.routeInformationProvider.value.uri.path,
      '/settings/account',
    );
    expect(find.byTooltip('More for Pilot 2'), findsOneWidget);
  });
  for (final phone in [true, false]) {
    testWidgets('Character commands reuse the approval prompts: phone=$phone', (
      t,
    ) async {
      final s = CharacterShell(t, rejected: {2});
      await s.start(phone: phone);
      await _search(t, 'add a char');
      await s.tap(find.text('Add a character'));
      expect(find.textContaining('Switch character first.'), findsOneWidget);
      expect(s.rig.opener.windows, isEmpty);
      await s.tap(find.text('Not now'));
      await _search(t, 'Sign in again');
      await s.tap(find.text('Sign in again: Pilot 2'));
      expect(find.text('Sign Pilot 2 in again'), findsOneWidget);
      expect(s.rig.attempts.begins, isEmpty);
      expect(find.byKey(QuickSearchKeys.panel), findsNothing);
    });
  }
  testWidgets('An outstanding attempt or a changed session', (t) async {
    final s = CharacterShell(t, rejected: {2, 3});
    await s.start();
    await _search(t, 'Sign in again');
    await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await t.pumpAndSettle();
    s.first = accountBatch(
      1,
      total: 7,
      signer: 2,
      renewals: 1,
      card: (id) => accountCard(id, rejected: id == 3),
    );
    await s.refresh();
    expect(find.text('Sign in again: Pilot 3'), findsOneWidget);
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();
    expect(s.server.to('/auth/esi/character-access'), isEmpty);
    expect(s.rig.opener.windows, isEmpty);
  });
}
