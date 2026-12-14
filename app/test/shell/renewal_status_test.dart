import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kaname_app/esi_sso/logic/member_roster.dart';
import 'package:kaname_app/shell/ui/shell_keys.dart';

import '../esi_sso/support/character_shell.dart';
import '../esi_sso/support/web_session_support.dart';

void main() {
  for (final phone in [true, false]) {
    testWidgets(
      'A single renewal from any page: The main is not the affected character phone=$phone',
      (t) async {
        final s = CharacterShell(t, rejected: {2});
        await s.start(phone: phone);
        expect(
          s.label,
          'Aster Vey, character menu, 1 character needs signing in',
        );
        const status = '1 character needs signing in';
        expect(find.text(status), phone ? findsNothing : findsOneWidget);
        final before = s.app.router.routeInformationProvider.value.uri;
        if (phone) {
          await s.menu();
          await s.tap(find.text('Pilot 2'));
        } else {
          await s.tap(find.text(status));
        }
        expect(find.text('Sign Pilot 2 in again'), findsOneWidget);
        expect(find.text('Read skills'), findsOneWidget);
        expect(s.app.router.routeInformationProvider.value.uri, before);
        expect(s.rig.attempts.begins, isEmpty);
        await s.tap(find.text('Allow on EVE Online'));
        expect(s.rig.attempts.begins.single['characterId'], '2');
        expect(s.server.ended, isEmpty);
      },
    );
  }
  testWidgets('More than one affected character', (t) async {
    final s = CharacterShell(t, total: 10, rejected: {2, 3, 4, 5, 6, 7, 8});
    await s.start();
    await s.tap(find.text('7 characters need signing in'));
    expect(find.text('Need signing in again'), findsOneWidget);
    expect(find.text('Pilot 7'), findsOneWidget);
    expect(find.text('Pilot 8'), findsNothing);
    expect(find.text('All characters'), findsOneWidget);
    await s.tap(find.text('Pilot 3'));
    expect(find.text('Sign Pilot 3 in again'), findsOneWidget);
    await s.tap(find.text('Not now'));
    expect(find.text('Need signing in again'), findsNothing);
    expect(s.rig.opener.windows, isEmpty);
  });
  testWidgets(
    'Known count while more pages remain: The original computer observes rejection beyond page one',
    (t) async {
      final s = CharacterShell(t, total: 51, rejected: {2}, local: 51);
      await s.start();
      expect(
        find.text('At least 1 character needs signing in'),
        findsOneWidget,
      );
      await s.app.container.read(memberRosterProvider.notifier).next();
      await t.pumpAndSettle();
      expect(s.label, contains('2 characters need signing in'));
      expect(find.text('At least 1 character needs signing in'), findsNothing);
      await s.tap(find.text('2 characters need signing in'));
      expect(find.text('Pilot 51'), findsOneWidget);
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await t.pumpAndSettle();
      await s.menu();
      expect(find.text('Pilot 51'), findsNothing);
      expect(find.text('Pilot 6'), findsOneWidget);
    },
  );
  testWidgets('Phone or stale activation', (t) async {
    final s = CharacterShell(t, rejected: {2});
    await s.start();
    s.server.routes['/auth/esi/character-access'] = (_) => json({
      'characterId': '2',
      'characterName': 'Pilot 2',
      'blocked': false,
      'phase': 'serverHeld',
      'generation': '7',
      'revision': '2',
      'permission': 'renew',
      'policy': 'optional',
      'canAllow': true,
      'canMove': false,
      'canRead': false,
      'canRemove': true,
    });
    await s.tap(find.text('1 character needs signing in'));
    expect(s.server.to('/auth/esi/character-access'), hasLength(1));
    expect(find.text('Allow on EVE Online'), findsNothing);
    expect(s.rig.opener.windows, isEmpty);
  });
  testWidgets('Policy drift, unavailable evidence or a temporary EVE failure', (
    t,
  ) async {
    final s = CharacterShell(t);
    s.first.characters[1].reading!.canRead = false;
    s.first.characters[2].reading = null;
    await s.start();
    expect(s.label, 'Aster Vey, character menu');
    await s.menu();
    expect(find.text('Pilot 2'), findsOneWidget);
    expect(find.text('Needs signing in again'), findsNothing);
    expect(s.rig.attempts.begins, isEmpty);
    expect(find.byKey(ShellKeys.chipSettings), findsOneWidget);
  });
}
