import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kaname_app/esi_sso/logic/account.dart';
import 'package:kaname_app/esi_sso/logic/member_roster.dart';
import 'package:kaname_app/esi_sso/ui/sign_in_keys.dart';
import 'package:kaname_app/settings/ui/settings_screen.dart';
import 'package:kaname_app/shell/ui/shell_keys.dart';
import 'package:kaname_client/kaname_client.dart';
import 'package:material_ui/material_ui.dart';

import '../esi_sso/support/gate_support.dart';
import '../esi_sso/support/web_session_support.dart';
import '../support/pump_shell.dart';
import '../support/test_sessions.dart';

const _wide = Size(1440, 900);

Finder get _chip => find.byKey(ShellKeys.chip);

String? _focusLabel() => FocusManager.instance.primaryFocus?.debugLabel;

Future<ShellHarness> _pump(
  WidgetTester tester, {
  Size size = _wide,
  String location = '/settings',
}) => pumpShell(
  tester,
  size: size,
  location: location,
  extraOverrides: testAccountOverrides,
);

TestAccount _account(ShellHarness harness) =>
    harness.container.read(testAccountProvider.notifier);

void main() {
  testWidgets('without a confirmed main the signer is not substituted', (
    tester,
  ) async {
    final session = await testSession();
    final harness = await _pump(tester);
    _account(harness).use(session);
    await tester.pumpAndSettle();

    expect(
      find.descendant(of: _chip, matching: find.text('Signed in')),
      findsOne,
    );
    expect(
      find.descendant(of: _chip, matching: find.text('Aster Vey')),
      findsNothing,
    );

    await tester.tap(_chip);
    await tester.pumpAndSettle();

    expect(find.byKey(ShellKeys.chipSettings), findsOne);
    expect(find.byKey(ShellKeys.chipSignOut), findsOne);
    expect(
      tester.widget<MenuItemButton>(find.byKey(ShellKeys.chipSignOut)).enabled,
      isTrue,
    );
  });

  testWidgets(
    'A name too long for the bar keeps its complete accessible name',
    (tester) async {
      const name = 'Aster Vey With a Name Wider than the Phone Header';
      final session = await testSession();
      final main = MemberCharacter(
        characterId: '2112000001',
        name: name,
        blocked: false,
      );
      final semantics = tester.ensureSemantics();
      try {
        final harness = await pumpShell(
          tester,
          size: const Size(390, 844),
          extraOverrides: [
            ...testAccountOverrides,
            memberRosterProvider.overrideWithBuild(
              (_, _) => MemberRosterReady(
                MemberRosterPage(
                  status: MemberRosterStatus.ok,
                  main: main,
                  signing: main,
                  characters: [main],
                ),
              ),
            ),
          ],
        );
        _account(harness).use(session);
        await tester.pumpAndSettle();
        final title = find.descendant(of: _chip, matching: find.text(name));
        expect(tester.widget<Text>(title).overflow, TextOverflow.ellipsis);
        expect(tester.getSize(title).width, lessThan(150));
        expect(find.bySemanticsLabel('$name, character menu'), findsOneWidget);
      } finally {
        semantics.dispose();
      }
    },
  );

  testWidgets('Sign out is disabled with a reason while the account is busy', (
    tester,
  ) async {
    final session = await testSession();
    final harness = await _pump(tester);
    _account(harness)
      ..use(session)
      ..setBusy(true);
    await tester.pumpAndSettle();

    await tester.tap(_chip);
    await tester.pumpAndSettle();

    for (final row in [
      find.widgetWithText(MenuItemButton, 'Add a character'),
      find.byKey(ShellKeys.chipSignOut),
    ]) {
      expect(tester.widget<MenuItemButton>(row).enabled, isFalse);
      expect(
        find.descendant(
          of: row,
          matching: find.text('An account change is finishing.'),
        ),
        findsOneWidget,
      );
    }
  });

  testWidgets('a replaced session closes the menu, focuses the chip, and the '
      'retained Sign out for the old session does nothing', (tester) async {
    // Two distinct sessions of one character: an id comparison would take
    // them for the same.
    final first = await testSession(token: 'a' * 43);
    final second = await testSession(token: 'b' * 43);
    final harness = await _pump(tester);
    final account = _account(harness)..use(first);
    await tester.pumpAndSettle();

    await tester.tap(_chip);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    final retained = tester
        .widget<MenuItemButton>(find.byKey(ShellKeys.chipSignOut))
        .onPressed!;

    account.use(second);
    await tester.pumpAndSettle();

    expect(find.byKey(ShellKeys.chipSignOut), findsNothing);
    expect(_focusLabel(), 'character chip');

    retained();
    await tester.pumpAndSettle();

    final state = harness.container.read(testAccountProvider);
    expect(identical(state.session, second), isTrue);
    expect(state.signOuts, 0);
    expect(
      find.descendant(of: _chip, matching: find.text('Signed in')),
      findsOne,
    );
  });

  testWidgets('Sign out from the menu signs out and shows Sign in', (
    tester,
  ) async {
    final session = await testSession();
    final harness = await _pump(tester);
    _account(harness).use(session);
    await tester.pumpAndSettle();

    await tester.tap(_chip);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ShellKeys.chipSignOut));
    await tester.pumpAndSettle();

    final state = harness.container.read(testAccountProvider);
    expect(state.signOuts, 1);
    expect(state.session, isNull);
    expect(
      find.descendant(of: _chip, matching: find.text('Sign in')),
      findsOne,
    );
  });

  testWidgets('signed out shows Sign in', (tester) async {
    final harness = await _pump(tester, location: '/licences-elsewhere');

    expect(
      find.descendant(of: _chip, matching: find.text('Sign in')),
      findsOne,
    );

    await tester.tap(_chip);
    await tester.pumpAndSettle();

    final uri = harness.router.routeInformationProvider.value.uri;
    expect(uri.path, '/settings/this-computer');
    expect(uri.fragment, isEmpty);
    expect(find.byType(SettingsScreen), findsOne);
  });

  testWidgets('an empty name shows Signed in with no initials or ID', (
    tester,
  ) async {
    final session = await testSession(name: '');
    final harness = await _pump(tester);
    _account(harness).use(session);
    await tester.pumpAndSettle();

    expect(
      find.descendant(of: _chip, matching: find.text('Signed in')),
      findsOne,
    );
    final texts = find.descendant(of: _chip, matching: find.byType(Text));
    expect(texts, findsOne, reason: 'no monogram');
  });

  testWidgets('the chip menu opens, moves and closes by keyboard', (
    tester,
  ) async {
    final session = await testSession();
    final harness = await _pump(tester);
    _account(harness).use(session);
    await tester.pumpAndSettle();

    Focus.of(
      tester.element(find.descendant(of: _chip, matching: find.byType(Center))),
    ).requestFocus();
    await tester.pump();
    expect(_focusLabel(), 'character chip');

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.byKey(ShellKeys.chipSettings), findsOne);
    expect(_focusLabel(), 'chip menu first item');

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    final settings = find.byKey(ShellKeys.chipSettings);
    expect(
      Focus.of(
        tester.element(
          find.descendant(of: settings, matching: find.byType(Text)),
        ),
      ).hasPrimaryFocus,
      isTrue,
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byKey(ShellKeys.chipSettings), findsNothing);
    expect(_focusLabel(), 'character chip');
  });

  testWidgets('signing out from the chip', (tester) async {
    final rig = GateRig()..server.signIn(refOf('a'));
    final harness = await rig.pump(tester, location: '/settings');
    expect(
      find.descendant(of: _chip, matching: find.text('Signed in')),
      findsOne,
    );

    await tester.tap(_chip);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ShellKeys.chipSignOut));
    await tester.pumpAndSettle();

    // The session ended, the viewer was checked, and the sign-in page
    // replaced the frame at the same address.
    expect(rig.server.ended, [refOf('a')]);
    expect(rig.server.to('/auth/esi/viewer').length, greaterThan(1));
    expect(harness.container.read(accountProvider).connected, isNull);
    expect(find.byKey(SignInKeys.page), findsOne);
    expect(_chip, findsNothing);
    expect(
      harness.router.routeInformationProvider.value.uri.path,
      '/settings/appearance',
    );
  });

  testWidgets('signing out from the chip shows another tab\'s session', (
    tester,
  ) async {
    final rig = GateRig()..server.signIn(refOf('a'));
    final harness = await rig.pump(tester, location: '/settings');
    await tester.tap(_chip);
    await tester.pumpAndSettle();

    // Another tab signs in as someone else before the sign-out request.
    rig.server.signIn(refOf('b'), name: 'Bo Kaner', characterId: '2112000002');
    await tester.tap(find.byKey(ShellKeys.chipSignOut));
    await tester.pumpAndSettle();

    expect(rig.server.ended, [refOf('a')]);
    expect(
      harness.container.read(accountProvider).connected?.pilot.name,
      'Bo Kaner',
    );
    expect(find.byKey(SignInKeys.page), findsNothing);
    expect(
      find.descendant(of: _chip, matching: find.text('Signed in')),
      findsOne,
    );
  });

  testWidgets('signed out', (tester) async {
    // A connected app signed out has no chip: the sign-in page shows alone.
    final rig = GateRig();
    await rig.pump(tester, location: '/settings');
    expect(find.byKey(SignInKeys.page), findsOne);
    expect(_chip, findsNothing);

    // A standalone desktop offers its local sign-in page.
    await tester.pumpWidget(const SizedBox());
    final harness = await pumpShell(
      tester,
      location: '/settings',
      extraOverrides: testAccountOverrides,
      realGate: true,
    );
    expect(find.byKey(SignInKeys.page), findsNothing);
    expect(
      find.descendant(of: _chip, matching: find.text('Sign in')),
      findsOne,
    );
    await tester.tap(_chip);
    await tester.pumpAndSettle();
    final uri = harness.router.routeInformationProvider.value.uri;
    expect(uri.path, '/settings/this-computer');
    expect(uri.fragment, isEmpty);
  });
}
