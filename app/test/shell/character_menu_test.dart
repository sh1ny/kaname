import 'dart:async';

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kaname_app/esi_sso/logic/account.dart';
import 'package:kaname_app/shell/ui/shell_keys.dart';
import 'package:kaname_client/kaname_client.dart';
import 'package:material_ui/material_ui.dart';

import '../esi_sso/support/character_shell.dart';
import '../esi_sso/support/gate_support.dart';
import '../esi_sso/support/ordered_account.dart';
import '../esi_sso/support/web_session_support.dart';

Future<void> _scrollTo(WidgetTester t, Finder target) async {
  await t.scrollUntilVisible(
    target,
    380,
    scrollable: find
        .ancestor(
          of: find.byKey(
            const ValueKey('account-heading'),
            skipOffstage: false,
          ),
          matching: find.byType(Scrollable, skipOffstage: false),
        )
        .first,
    maxScrolls: 150,
  );
  await t.pumpAndSettle();
}

void main() {
  testWidgets('Signed in', (t) async {
    final s = CharacterShell(t, signer: 1);
    await s.start();
    expect(s.label, 'Aster Vey, character menu');
    expect(
      find.descendant(of: s.chip, matching: find.text('AV')),
      findsOneWidget,
    );
    await s.menu();
    expect(find.text('Of this browser only'), findsOneWidget);
    expect(find.byKey(ShellKeys.chipSettings), findsOneWidget);
    await s.tap(find.byKey(ShellKeys.chipSignOut));
    expect(s.server.ended, [refOf('a')]);
  });
  for (final phone in [true, false]) {
    testWidgets('An alt opens the menu: phone=$phone', (t) async {
      final s = CharacterShell(t);
      await s.start(phone: phone);
      expect(s.label, 'Aster Vey, character menu');
      await s.menu();
      expect(find.text('Your characters'), findsOneWidget);
      expect(find.text('Pilot 7'), findsNothing);
      expect(find.text('Pilot 6'), findsOneWidget);
      expect(find.text('All characters'), findsOneWidget);
      expect(Focus.of(t.element(find.text('Aster Vey').last)).hasFocus, isTrue);
      await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await t.pumpAndSettle();
      expect(Focus.of(t.element(find.text('Pilot 2'))).hasFocus, isTrue);
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await t.pumpAndSettle();
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'character chip');
      await s.menu();
      await s.tap(find.text('All characters'));
      await _scrollTo(t, find.byTooltip('More for Pilot 7'));
      expect(find.byTooltip('More for Pilot 7'), findsOneWidget);
    });
  }
  testWidgets('Open a character from outside Settings', (t) async {
    final s = CharacterShell(t);
    await s.start();
    await s.menu();
    await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await t.pump();
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();
    expect(find.text('Make main'), findsOneWidget);
    expect(
      s.app.router.routeInformationProvider.value.uri.toString(),
      '/settings/account',
    );
    await s.tap(find.byTooltip('Close').last);
    expect(find.text('Make main'), findsNothing);
  });
  testWidgets('A name too long for the bar', (t) async {
    final s = CharacterShell(t);
    const name = 'Crystal Rose of the Outer Reaches';
    s.first = accountBatch(
      1,
      total: 2,
      signer: 2,
      card: (id) => id == 1 ? accountCard(1, name: name) : accountCard(id),
    );
    await s.start(phone: true);
    expect(s.label, '$name, character menu');
    expect(
      t.renderObject<RenderParagraph>(find.text(name)).didExceedMaxLines,
      isTrue,
    );
    expect(find.text('CR'), findsOneWidget);
  });
  testWidgets('A phone with large text still reaches an alt and its card', (
    t,
  ) async {
    t.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    final shell = CharacterShell(t, total: 2, rejected: {2});
    await shell.start(phone: true, location: '/settings/account');
    expect(shell.label, contains('1 character needs signing in'));
    await shell.menu();
    expect(
      find.widgetWithText(MenuItemButton, 'Needs signing in again'),
      findsOneWidget,
    );
    await shell.tap(
      find.widgetWithText(MenuItemButton, 'Account and characters'),
    );
    await _scrollTo(t, find.byTooltip('More for Pilot 2'));
    await shell.tap(find.byTooltip('More for Pilot 2'));
    expect(find.text('Make main'), findsOneWidget);
  });
  testWidgets('The session changes with the menu open', (t) async {
    final s = CharacterShell(t);
    await s.start();
    await s.menu();
    final old = t
        .widget<MenuItemButton>(find.byKey(ShellKeys.chipSignOut))
        .onPressed!;
    s.server.routes[orderedPath] = (_) => json({}, 503);
    await s.replace();
    expect(find.text('Your characters'), findsNothing);
    expect(s.label, contains('Signed in'));
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'character chip');
    old();
    await t.pumpAndSettle();
    expect(s.server.ended, isEmpty);
    expect(s.server.cookie, refOf('b'));
  });
  testWidgets('Loading or unavailable characters: A character with no name', (
    t,
  ) async {
    final s = CharacterShell(t);
    final hold = Completer<http.Response>();
    s.server.routes[orderedPath] = (_) => hold.future;
    await s.start();
    expect(s.label, contains('Signed in'));
    await s.menu();
    expect(find.text('Add a character'), findsOneWidget);
    expect(find.text('Pilot 2'), findsNothing);
    hold.complete(json({}, 503));
    await t.pumpAndSettle();
    expect(
      find.text("Your characters can't be shown right now"),
      findsOneWidget,
    );
    s.server.routes[orderedPath] = (_) => json(s.first.toJson());
    await s.tap(find.text('Try again'));
    expect(find.text('Pilot 2'), findsOneWidget);
  });
  testWidgets('Two sessions load the same account together', (t) async {
    final s = CharacterShell(t);
    var calls = 0;
    s.server.routes[orderedPath] = (_) => json(
      (++calls == 1
              ? OrderedRosterPage(
                  status: OrderedRosterStatus.busy,
                  characters: [],
                )
              : s.first)
          .toJson(),
    );
    await s.start();
    s.rig.timers.fire();
    await t.pumpAndSettle();
    await s.menu();
    expect(find.text('Pilot 2'), findsOneWidget);
    expect(calls, 2);
  });
  testWidgets('A non-EVE account change never suggests a waiting approval', (
    t,
  ) async {
    final s = CharacterShell(t);
    await s.start();
    final response = Completer<http.Response>();
    s.server.routes['/api/memberAccount/chooseMain'] = (_) => response.future;
    final writing = s.app.container.read(accountProvider.notifier).chooseMain((
      characterId: '2',
      revision: '0',
    ), '1');
    await t.pump();
    expect(s.server.to('/api/memberAccount/chooseMain'), hasLength(1));
    await t.tap(s.chip);
    await t.pump();
    expect(find.text('Finish the one that is waiting first.'), findsNothing);
    expect(
      find.widgetWithText(MenuItemButton, 'An account change is finishing.'),
      findsNWidgets(2),
    );
    response.complete(
      json(MemberAccountMutation(status: MemberAccountStatus.refused).toJson()),
    );
    await writing;
    await t.pumpAndSettle();
  });
  testWidgets('Cancel explains the hidden web approval beside Add', (t) async {
    final s = CharacterShell(t);
    await s.start(location: '/settings/account');
    await s.tap(find.text('Add a character'));
    await s.tap(find.text('Sign in with EVE Online'));
    const line =
        'The approval you cancelled can still go through. Wait up to 5 minutes.';
    expect(find.text(line), findsNothing);
    await s.tap(find.text('Cancel'));
    expect(find.text(line, skipOffstage: false), findsOneWidget);
    await s.menu();
    expect(find.widgetWithText(MenuItemButton, line), findsOneWidget);
    expect(
      t
          .widget<MenuItemButton>(
            find.widgetWithText(MenuItemButton, 'Add a character'),
          )
          .onPressed,
      isNull,
    );
    await s.tap(find.byKey(ShellKeys.chipSignOut));
    expect(s.server.ended, [refOf('a')]);
    expect(find.text('Finish the one that is waiting first.'), findsNothing);
    expect(s.rig.attempts.begins, hasLength(1));
  });
  testWidgets('Cancelled approvals block both consent controls in details', (
    t,
  ) async {
    final s = CharacterShell(t, rejected: {2});
    await s.start(location: '/settings/account');
    await s.tap(find.text('Add a character'));
    await s.tap(find.text('Sign in with EVE Online'));
    await s.tap(find.text('Cancel'));
    await _scrollTo(t, find.byTooltip('More for Pilot 2'));
    await s.tap(find.byTooltip('More for Pilot 2'));
    expect(
      t
          .widget<OutlinedButton>(
            find.widgetWithText(OutlinedButton, 'Allow again'),
          )
          .onPressed,
      isNull,
    );
    expect(
      t.widget<TextButton>(find.widgetWithText(TextButton, 'Remove')).onPressed,
      isNull,
    );
    expect(
      find.text(
        'The approval you cancelled can still go through. Wait up to 5 minutes.',
      ),
      findsOneWidget,
    );
    expect(s.rig.attempts.begins, hasLength(1));
    TextButton unlink() => t.widget<TextButton>(
      find.widgetWithText(TextButton, 'Remove from account'),
    );
    expect(unlink().onPressed, isNull);
    s.rig.attempts.answerWith(settled('notLinked'));
    s.rig.platform.wakeups.focusWindow();
    await t.pumpAndSettle();
    expect(unlink().onPressed, isNotNull);
  });
  testWidgets('A link or permission is waiting', (t) async {
    final s = CharacterShell(t);
    await s.start();
    await s.menu();
    await s.tap(find.text('Add a character'));
    expect(s.rig.attempts.begins, isEmpty);
    await s.tap(find.text('Sign in with EVE Online'));
    await s.menu();
    expect(find.text('Finish the one that is waiting first.'), findsOneWidget);
    expect(
      t.widget<MenuItemButton>(find.byKey(ShellKeys.chipSignOut)).onPressed,
      isNull,
    );
    await s.tap(find.text('Add a character'));
    expect(s.rig.attempts.begins, hasLength(1));
    expect(find.text('Sign in with EVE Online'), findsNothing);
  });
}
