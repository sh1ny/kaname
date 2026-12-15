import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kaname_app/esi_sso/logic/account.dart';
import 'package:kaname_app/esi_sso/logic/session_gate.dart';
import 'package:kaname_app/esi_sso/logic/sign_in.dart';
import 'package:kaname_app/esi_sso/ui/sign_in_keys.dart';
import 'package:kaname_app/server/data/server_address.dart';
import 'package:kaname_app/server/logic/server_status.dart';
import 'package:kaname_app/settings/ui/settings_screen.dart';
import 'package:kaname_app/shell/logic/router.dart' show notFoundPath;
import 'package:kaname_app/shell/ui/app_frame.dart';
import 'package:kaname_app/shell/ui/not_found_screen.dart';
import 'package:kaname_app/shell/ui/shell_keys.dart';
import 'package:material_ui/material_ui.dart' show Focus;

import '../support/pump_shell.dart';
import 'support/gate_support.dart';
import 'support/web_session_support.dart';

final _a = refOf('a');
final _b = refOf('b');

Uri _address(ShellHarness harness) =>
    harness.router.routeInformationProvider.value.uri;

GateState _gate(ShellHarness harness) => harness.container.read(gateProvider);

SignInState _flow(ShellHarness harness) =>
    harness.container.read(signInProvider);

Future<void> _press(WidgetTester tester) async {
  await tester.tap(find.byKey(SignInKeys.button));
  await tester.pumpAndSettle();
}

void _expectNoFrame() {
  expect(find.byType(AppFrame), findsNothing);
  expect(find.byKey(ShellKeys.chip), findsNothing);
  expect(find.byType(SettingsScreen), findsNothing);
}

void main() {
  const reason =
      'A sign-in ends after 30 days. It can end sooner if you sign it out on another device, or sign in with the same character in more than eight places.';
  for (final path in ['focus', 'refusal', 'reload']) {
    testWidgets(
      path == 'focus' ? 'An open page loses its viewer' : 'Loss through $path',
      (tester) async {
        final rig = GateRig()..server.signIn(_a);
        final harness = await rig.pump(tester, location: '/settings#account');
        final account = harness.container.read(accountProvider.notifier);
        rig.server.cookie = null;
        switch (path) {
          case 'focus':
            rig.platform.wakeups.focusWindow();
          case 'refusal':
            await account.checkSession(
              harness.container.read(accountProvider).connected!,
            );
          case 'reload':
            await account.reloadViewer();
        }
        await tester.pumpAndSettle();
        expect(find.text("You've been signed out."), findsOneWidget);
        expect(find.text(reason), findsOneWidget);
        expect(find.byKey(SignInKeys.headingPage), findsOneWidget);
        expect(_address(harness).toString(), '/settings/account');
        await harness.container.read(signInProvider.notifier).check();
        await tester.pumpAndSettle();
        expect(find.text(reason), findsOneWidget);
        rig.server.signIn(_b);
        await harness.container.read(signInProvider.notifier).check();
        await tester.pumpAndSettle();
        expect(_gate(harness), isA<GateOpen>());
        expect(find.text(reason), findsNothing);
      },
    );
  }

  testWidgets('No previous viewer', (tester) async {
    final rig = GateRig();
    final harness = await rig.pump(tester);
    expect(_gate(harness), isA<GateSignIn>());
    expect(find.text(reason), findsNothing);
    rig.server.signIn(_a);
    await harness.container.read(signInProvider.notifier).check();
    await tester.pumpAndSettle();
    await harness.container.read(accountProvider.notifier).signOut();
    await tester.pumpAndSettle();
    expect(_gate(harness), isA<GateSignIn>());
    expect(find.text(reason), findsNothing);
  });

  testWidgets('server stopped', (tester) async {
    final rig = GateRig()..server.down = true;
    final harness = await rig.pump(tester);

    expect(_gate(harness), isA<GateUnreachable>());
    expect(find.byKey(SignInKeys.unreachable), findsOne);
    expect(find.byKey(SignInKeys.tryAgain), findsOne);
    expect(find.textContaining('Exception'), findsNothing);
    expect(find.textContaining('kaname.test'), findsNothing);
    _expectNoFrame();

    rig.server.down = false;
    await tester.tap(find.byKey(SignInKeys.tryAgain));
    await tester.pumpAndSettle();

    expect(_gate(harness), isA<GateSignIn>());
    expect(find.byKey(SignInKeys.button), findsOne);
  });

  testWidgets('the first health check starts with the frame unmounted', (
    tester,
  ) async {
    final rig = GateRig();
    await rig.pump(tester);

    expect(rig.health.calls, 1);
    _expectNoFrame();
  });

  testWidgets('while the first check is out the page says it is confirming', (
    tester,
  ) async {
    final rig = GateRig()..server.holdViewer = Completer<void>();
    final harness = await rig.pump(tester, settle: false);
    await tester.pump();

    expect(_gate(harness), isA<GateConfirming>());
    expect(find.byKey(SignInKeys.confirming), findsOne);
    expect(find.byKey(SignInKeys.button), findsNothing);
    _expectNoFrame();

    rig.server.holdViewer!.complete();
    await tester.pumpAndSettle();
    expect(_gate(harness), isA<GateSignIn>());
  });

  testWidgets('deep link signed out', (tester) async {
    final rig = GateRig();
    final harness = await rig.pump(tester, location: '/settings');

    expect(_gate(harness), isA<GateSignIn>());
    expect(find.byKey(SignInKeys.page), findsOne);
    expect(_address(harness).path, '/settings');
  });

  testWidgets('a deep link opened signed out', (tester) async {
    final rig = GateRig();
    final harness = await rig.pump(tester, location: '/settings#account');

    expect(find.byKey(SignInKeys.page), findsOne);
    expect(_address(harness).path, '/settings');
    expect(_address(harness).fragment, 'account');
    _expectNoFrame();
    expect(find.byKey(ShellKeys.chip), findsNothing);
  });

  testWidgets('the root address opened signed out', (tester) async {
    final rig = GateRig();
    final harness = await rig.pump(tester, location: '/');

    expect(_address(harness).path, '/');
    expect(find.byKey(SignInKeys.headingGeneric), findsOne);
    expect(find.byKey(SignInKeys.headingPage), findsNothing);
    _expectNoFrame();
  });

  testWidgets('a settled sign-in with the viewer down offers Try again and '
      'then confirms the issued session', (tester) async {
    final rig = GateRig();
    final harness = await rig.pump(tester);
    rig.attempts.answerWith(settled('signedIn', name: 'Aster Vey', ref: _a));
    await _press(tester);
    expect(find.byKey(SignInKeys.waiting), findsOne);

    rig.server.signIn(_a);
    rig.server.viewerDown = true;
    rig.channel.deliver(attemptNotice);
    await tester.pumpAndSettle();

    expect(_gate(harness), isA<GateUnreachable>());
    expect(find.byKey(SignInKeys.unreachable), findsOne);
    expect(find.byKey(SignInKeys.tryAgain), findsOne);
    expect(_flow(harness).attempt, isNotNull);
    _expectNoFrame();

    rig.server.viewerDown = false;
    await tester.tap(find.byKey(SignInKeys.tryAgain));
    await tester.pumpAndSettle();

    expect(_gate(harness), isA<GateOpen>());
    expect(find.byType(AppFrame), findsOne);
    expect(
      _flow(harness).notice,
      isA<SignedInNotice>().having(
        (notice) => notice.name,
        'name',
        'Aster Vey',
      ),
    );
    expect(_flow(harness).attempt, isNull);
  });

  testWidgets('an unknown address opened signed out', (tester) async {
    final rig = GateRig();
    final harness = await rig.pump(tester, location: '/no-such-area');

    expect(_address(harness).path, '/no-such-area');
    expect(find.byKey(SignInKeys.headingGeneric), findsOne);
    _expectNoFrame();

    // After the sign-in, the not-found page is shown at that address.
    rig.attempts.answerWith(settled('signedIn', name: 'Aster Vey', ref: _a));
    await _press(tester);
    rig.server.signIn(_a);
    rig.channel.deliver(attemptNotice);
    await tester.pumpAndSettle();

    expect(_address(harness).path, notFoundPath);
    expect(find.byType(NotFoundScreen), findsOne);
    expect(find.byType(AppFrame), findsOne);
  });

  testWidgets('the session ends while a page is open', (tester) async {
    final rig = GateRig()..server.signIn(_a);
    final harness = await rig.pump(tester, location: '/settings');
    expect(_gate(harness), isA<GateOpen>());
    expect(find.byType(AppFrame), findsOne);

    rig.server.cookie = null;
    rig.platform.wakeups.focusWindow();
    await tester.pumpAndSettle();

    expect(_gate(harness), isA<GateSignIn>());
    expect(find.byKey(SignInKeys.page), findsOne);
    expect(_address(harness).path, '/settings/appearance');
    _expectNoFrame();
  });

  testWidgets('the session has expired', (tester) async {
    // The cookie names a session the server no longer holds.
    final rig = GateRig()..server.cookie = _a;
    final harness = await rig.pump(tester);

    expect(rig.server.to('/auth/esi/viewer'), hasLength(1));
    expect(_gate(harness), isA<GateSignIn>());
    expect(find.byKey(SignInKeys.page), findsOne);
  });

  testWidgets('the pilot closes the EVE tab', (tester) async {
    final rig = GateRig();
    final harness = await rig.pump(tester, location: '/settings');
    rig.attempts.answerWith(settled('signedIn', name: 'Aster Vey', ref: _a));
    await _press(tester);
    expect(find.byKey(SignInKeys.waiting), findsOne);

    rig.server.signIn(_a);
    rig.channel.deliver(attemptNotice);
    await tester.pumpAndSettle();

    expect(_gate(harness), isA<GateOpen>());
    expect(find.byType(AppFrame), findsOne);
    expect(_address(harness).path, '/settings/appearance');
    expect(
      _flow(harness).notice,
      isA<SignedInNotice>()
          .having((notice) => notice.name, 'name', 'Aster Vey')
          .having((notice) => notice.guest, 'guest', isFalse),
    );
    expect(find.byKey(SignInKeys.noticeBar), findsOne);
    expect(_flow(harness).attempt, isNull);
  });

  testWidgets('the message is lost', (tester) async {
    final rig = GateRig();
    final harness = await rig.pump(tester);
    rig.attempts.answerWith(settled('signedIn', name: 'Aster Vey', ref: _a));
    await _press(tester);

    // No message arrives; the pilot comes back to the tab.
    rig.server.signIn(_a);
    rig.platform.wakeups.focusWindow();
    await tester.pumpAndSettle();

    expect(_gate(harness), isA<GateOpen>());
    expect(_flow(harness).notice, isA<SignedInNotice>());
  });

  for (final (outcome, words) in [
    ('cancelled', SignInWords.cancelled),
    ('failed', SignInWords.failed),
    ('eveDown', SignInWords.eveDown),
  ]) {
    testWidgets('the message is lost after a $outcome attempt', (tester) async {
      final rig = GateRig();
      final harness = await rig.pump(tester);
      rig.attempts.answerWith(settled(outcome));
      await _press(tester);

      rig.platform.wakeups.focusWindow();
      await tester.pumpAndSettle();

      expect(_gate(harness), isA<GateSignIn>());
      expect(_flow(harness).words, words);
      expect(find.byKey(SignInKeys.words), findsOne);
      expect(find.byKey(SignInKeys.waiting), findsNothing);
      expect(find.byKey(SignInKeys.button), findsOne);
      expect(_flow(harness).notice, isNull);
    });
  }

  testWidgets('the message arrives during a check', (tester) async {
    final rig = GateRig();
    final harness = await rig.pump(tester);
    await _press(tester);

    // A focus-started check asks, and its reply is still on the way.
    final reply = Completer<http.Response>();
    rig.attempts.outcomes.add(() => reply.future);
    rig.platform.wakeups.focusWindow();
    await tester.pump();
    expect(rig.attempts.completes, hasLength(1));

    // The callback page's message arrives before that reply.
    rig.server.signIn(_a);
    rig.channel.deliver(attemptNotice);
    await tester.pump();
    expect(rig.attempts.completes, hasLength(1));

    rig.attempts.answerWith(settled('signedIn', name: 'Aster Vey', ref: _a));
    reply.complete(pending());
    await tester.pumpAndSettle();

    expect(rig.attempts.completes, hasLength(2));
    expect(_gate(harness), isA<GateOpen>());
    expect(_flow(harness).notice, isA<SignedInNotice>());
  });

  testWidgets('the starting tab answers the page that names its attempt', (
    tester,
  ) async {
    final rig = GateRig();
    await rig.pump(tester);
    await _press(tester);

    rig.channel.deliver('notice-of-some-other-attempt');
    await tester.pumpAndSettle();
    expect(rig.channel.answers, isEmpty);

    rig.channel.deliver(attemptNotice);
    await tester.pumpAndSettle();
    expect(rig.channel.answers, [attemptNotice]);
  });

  testWidgets('a forged message', (tester) async {
    final rig = GateRig();
    final harness = await rig.pump(tester);
    await _press(tester);

    rig.channel.deliver(attemptNotice);
    await tester.pumpAndSettle();
    rig.channel.deliver('notice-of-some-other-attempt');
    await tester.pumpAndSettle();

    // The server still says the attempt is live, so nothing changed.
    expect(rig.attempts.completes, isNotEmpty);
    expect(_gate(harness), isA<GateWaiting>());
    expect(find.byKey(SignInKeys.waiting), findsOne);
    expect(_flow(harness).notice, isNull);
    expect(_flow(harness).attempt, isNotNull);
    expect(find.byType(AppFrame), findsNothing);
  });

  testWidgets('the message arrives while the tab is still starting', (
    tester,
  ) async {
    final rig = GateRig()..server.holdViewer = Completer<void>();
    final harness = await rig.pump(tester, settle: false);
    await tester.pump();
    expect(rig.server.to('/auth/esi/viewer'), hasLength(1));

    // The first check answered "no session" when it reached the server; a
    // sign-in lands, and the callback page's message arrives before it ends.
    rig.server.signIn(_a);
    rig.channel.deliver(attemptNotice);
    rig.server.holdViewer!.complete();
    await tester.pumpAndSettle();

    expect(rig.server.to('/auth/esi/viewer'), hasLength(2));
    expect(_gate(harness), isA<GateOpen>());
    final shown = harness.container.read(accountProvider).connected;
    expect(shown?.pilot.name, 'Aster Vey');
  });

  testWidgets('another sign-in replaced the cookie', (tester) async {
    final rig = GateRig();
    final harness = await rig.pump(tester);
    rig.attempts.answerWith(settled('signedIn', name: 'Aster Vey', ref: _a));
    await _press(tester);

    // Another tab's sign-in set the cookie after the first attempt finished.
    rig.server
      ..signIn(_a)
      ..signIn(_b, name: 'Bo Kaner', characterId: '2112000002');
    rig.channel.deliver(attemptNotice);
    await tester.pumpAndSettle();

    final shown = harness.container.read(accountProvider).connected;
    expect(shown?.pilot.name, 'Bo Kaner');
    expect(_gate(harness), isA<GateOpen>());
    expect(_flow(harness).notice, isNull);
  });

  testWidgets('the cookie never arrived', (tester) async {
    final rig = GateRig();
    final harness = await rig.pump(tester);
    rig.attempts.answerWith(settled('signedIn', name: 'Aster Vey', ref: _a));
    await _press(tester);

    // The server recorded the sign-in; the browser holds no cookie.
    rig.channel.deliver(attemptNotice);
    await tester.pumpAndSettle();

    expect(_gate(harness), isA<GateSignIn>());
    expect(_flow(harness).words, SignInWords.notConfirmed);
    expect(find.byKey(SignInKeys.button), findsOne);
    expect(_flow(harness).notice, isNull);
  });

  testWidgets('the attempt ended', (tester) async {
    final rig = GateRig();
    final harness = await rig.pump(tester);
    rig.attempts.answerWith(settled('ended'));
    await _press(tester);

    rig.platform.wakeups.focusWindow();
    await tester.pumpAndSettle();

    expect(_flow(harness).words, SignInWords.ended);
    expect(find.byKey(SignInKeys.words), findsOne);
    expect(find.byKey(SignInKeys.button), findsOne);
    expect(find.byKey(SignInKeys.waiting), findsNothing);
  });

  testWidgets('a first press whose callback never reached the server is read '
      'as ended at expiry, with no further focus', (tester) async {
    final rig = GateRig();
    final harness = await rig.pump(tester);
    // The callback was refused for the overwritten browser value, so the
    // attempt stays live and pending until the server expires it.
    await _press(tester);
    rig.platform.wakeups.focusWindow();
    await tester.pumpAndSettle();
    expect(_flow(harness).signInAttempt, isNotNull);
    expect(find.byKey(SignInKeys.waiting), findsOne);
    expect(rig.timers.waiting, contains(SignInNotifier.attemptExpiryCheck));

    // The clock reaches expiry; the server now answers ended.
    rig.attempts.answerWith(settled('ended'));
    rig.timers.fireDelayed(SignInNotifier.attemptExpiryCheck);
    await tester.pumpAndSettle();

    expect(_flow(harness).words, SignInWords.ended);
    expect(find.byKey(SignInKeys.button), findsOne);
    expect(find.byKey(SignInKeys.waiting), findsNothing);
  });

  testWidgets('an attempt still live at the expiry check is asked about '
      'again', (tester) async {
    final rig = GateRig();
    final harness = await rig.pump(tester);
    await _press(tester);

    rig.timers.fireDelayed(SignInNotifier.attemptExpiryCheck);
    await tester.pumpAndSettle();
    expect(_flow(harness).signInAttempt, isNotNull);
    expect(rig.timers.waiting, contains(SignInNotifier.expiryRetry));

    rig.attempts.answerWith(settled('ended'));
    rig.timers.fireDelayed(SignInNotifier.expiryRetry);
    await tester.pumpAndSettle();
    expect(_flow(harness).words, SignInWords.ended);
  });

  testWidgets('the outcome was lost', (tester) async {
    final rig = GateRig();
    final harness = await rig.pump(tester);
    rig.attempts.answerWith(lost());
    await _press(tester);

    rig.platform.wakeups.focusWindow();
    await tester.pumpAndSettle();

    // The viewer shows no session: not confirmed, and never "nothing changed".
    expect(_flow(harness).words, SignInWords.notConfirmed);
    expect(_flow(harness).words, isNot(SignInWords.ended));
    expect(_flow(harness).words, isNot(SignInWords.cancelled));
    expect(find.byKey(SignInKeys.button), findsOne);
  });

  testWidgets('a lost outcome whose viewer check fails still says not '
      'confirmed after Try again finds no session', (tester) async {
    final rig = GateRig();
    final harness = await rig.pump(tester);
    rig.attempts.answerWith(lost());
    await _press(tester);

    rig.server.viewerDown = true;
    rig.platform.wakeups.focusWindow();
    await tester.pumpAndSettle();
    expect(_gate(harness), isA<GateUnreachable>());

    rig.server.viewerDown = false;
    await tester.tap(find.byKey(SignInKeys.tryAgain));
    await tester.pumpAndSettle();

    expect(_gate(harness), isA<GateSignIn>());
    expect(_flow(harness).words, SignInWords.notConfirmed);
    expect(find.byKey(SignInKeys.words), findsOne);
  });

  testWidgets('a lost outcome whose viewer check fails shows no words once '
      'Try again finds a session', (tester) async {
    final rig = GateRig();
    final harness = await rig.pump(tester);
    rig.attempts.answerWith(lost());
    await _press(tester);

    rig.server.viewerDown = true;
    rig.platform.wakeups.focusWindow();
    await tester.pumpAndSettle();
    rig.server.signIn(_a);
    rig.server.viewerDown = false;
    await tester.tap(find.byKey(SignInKeys.tryAgain));
    await tester.pumpAndSettle();

    expect(_gate(harness), isA<GateOpen>());
    // Later, with the session gone, the old loss is not announced again.
    rig.server.live.clear();
    rig.server.cookie = null;
    rig.platform.wakeups.focusWindow();
    await tester.pumpAndSettle();
    expect(_flow(harness).words, isNull);
  });

  testWidgets('the outcome was lost but the cookie names a session', (
    tester,
  ) async {
    final rig = GateRig();
    final harness = await rig.pump(tester);
    rig.attempts.answerWith(lost());
    await _press(tester);

    rig.server.signIn(_a);
    rig.platform.wakeups.focusWindow();
    await tester.pumpAndSettle();

    expect(_gate(harness), isA<GateOpen>());
    expect(harness.container.read(accountProvider).connected, isNotNull);
  });

  testWidgets('a guest', (tester) async {
    final rig = GateRig();
    rig.server.standings[_a] = 'guest';
    final harness = await rig.pump(tester);
    rig.attempts.answerWith(settled('guest', name: 'Aster Vey', ref: _a));
    await _press(tester);

    rig.server.signIn(_a);
    rig.channel.deliver(attemptNotice);
    await tester.pumpAndSettle();

    expect(_gate(harness), isA<GateOpen>());
    expect(
      _flow(harness).notice,
      isA<SignedInNotice>().having((notice) => notice.guest, 'guest', isTrue),
    );
    expect(find.byKey(SignInKeys.noticeBar), findsOne);
  });

  testWidgets('no access offers Check again without the account ID', (
    tester,
  ) async {
    final rig = GateRig()..server.signIn(_a, name: 'The Signer');
    rig.server.standings[_a] = 'noAccess';
    await rig.pump(tester, location: '/settings/account');
    expect(
      find.text(
        'Ask your Kaname admin to give you access. They can find you by the name The Signer.',
      ),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel(RegExp('The Signer')), findsWidgets);
    expect(
      find.bySemanticsLabel(RegExp('account ID|9007199254740993')),
      findsNothing,
    );
    expect(find.text('Copy account ID'), findsNothing);
    expect(find.text('Check again'), findsOneWidget);
    expect(find.text('Add a character'), findsNothing);
    _expectNoFrame();
  });
  testWidgets('no access', (tester) async {
    final rig = GateRig()..server.signIn(_a);
    rig.server.standings[_a] = 'noAccess';
    final harness = await rig.pump(tester, location: '/settings');

    expect(_gate(harness), isA<GateNoAccess>());
    expect(find.byKey(SignInKeys.noAccess), findsOne);
    expect(find.byKey(SignInKeys.noAccessSignOut), findsOne);
    // The test platform is not a desktop holding a reservation.
    expect(find.byKey(SignInKeys.noAccessReturn), findsNothing);
    _expectNoFrame();
    expect(_address(harness).path, '/settings');
  });

  const viewerPath = '/auth/esi/viewer';
  final check = find.text('Check again');
  GateRig denied() {
    final rig = GateRig()..server.signIn(_a);
    rig.server.standings[_a] = 'noAccess';
    return rig;
  }

  testWidgets(
    'Check again opens the retained gated destination or sign-in on expiry',
    (t) async {
      final rig = denied();
      final app = await rig.pump(t, location: '/settings/server');
      rig.server.standings[_a] = 'guest';
      await t.tap(check);
      await t.pumpAndSettle();
      expect(_gate(app), isA<GateOpen>());
      expect(_address(app).path, '/settings/server');
      expect(rig.opener.windows, isEmpty);
      rig.server.standings[_a] = 'noAccess';
      await app.container.read(accountProvider.notifier).checkViewer();
      await t.pumpAndSettle();
      rig.server.cookie = null;
      await t.tap(check);
      await t.pumpAndSettle();
      expect(_gate(app), isA<GateSignIn>());
      expect(_address(app).path, '/settings/server');
    },
  );
  testWidgets(
    'a negative check announces local completion time while Sign out and Return remain usable',
    (t) async {
      final rig = denied();
      var now = DateTime(2026, 12, 15, 18, 23);
      final app = await pumpShell(
        t,
        realGate: true,
        target: ConfiguredServer(webServerBase),
        health: rig.health,
        extraOverrides: [
          ...rig.overrides,
          serverCheckClockProvider.overrideWithValue(() => now),
        ],
      );
      final previous = rig.server.to(viewerPath).length;
      final hold = rig.server.holdViewer = Completer<void>();
      await t.sendKeyEvent(LogicalKeyboardKey.tab);
      await t.pumpAndSettle();
      expect(Focus.of(t.element(check)).hasFocus, isTrue);
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await t.pump();
      expect(find.bySemanticsLabel('Checking your access'), findsOneWidget);
      await t.tap(find.text('Checking…'));
      await t.pump();
      expect(rig.server.to(viewerPath), hasLength(previous + 1));
      now = now.add(const Duration(minutes: 1));
      hold.complete();
      await t.pumpAndSettle();
      const words = 'You still have no access. Checked today at 18:24.';
      expect(find.text(words), findsOneWidget);
      expect(find.bySemanticsLabel(words), findsOneWidget);
      expect(Focus.of(t.element(check)).hasFocus, isTrue);
      final older = rig.server.holdViewer = Completer<void>();
      rig.server.standings[_a] = 'member';
      await t.tap(check);
      await t.pump();
      expect(find.text(words), findsNothing);
      await t.tap(find.byKey(SignInKeys.noAccessSignOut));
      await t.pump();
      older.complete();
      await t.pumpAndSettle();
      expect(_gate(app), isA<GateSignIn>());
      _expectNoFrame();
    },
  );
  testWidgets(
    'failed and expired checks keep the previous no-access page retryable',
    (t) async {
      final rig = denied();
      final app = await rig.pump(t);
      rig.server.viewerDown = true;
      await t.tap(check);
      await t.pumpAndSettle();
      final warning = find.textContaining("Kaname couldn't check your access.");
      expect(warning, findsOneWidget);
      rig.server.viewerDown = false;
      final old = rig.server.holdViewer = Completer<void>();
      rig.server.standings[_a] = 'member';
      await t.tap(check);
      await t.pump();
      expect(warning, findsNothing);
      await t.pump(const Duration(seconds: 10));
      await t.pumpAndSettle();
      expect(warning, findsOneWidget);
      _expectNoFrame();
      rig.server.holdViewer = null;
      rig.server.standings[_a] = 'noAccess';
      await t.tap(check);
      await t.pumpAndSettle();
      old.complete();
      await t.pumpAndSettle();
      expect(_gate(app), isA<GateNoAccess>());
      expect(find.textContaining('You still have no access.'), findsOneWidget);
    },
  );
  testWidgets(
    'an obsolete reply cannot authorize a different viewer or erase a newer check',
    (t) async {
      final rig = denied();
      final app = await rig.pump(t);
      rig.server.standings[_a] = 'member';
      final old = rig.server.holdViewer = Completer<void>();
      await t.tap(check);
      await t.pump();
      rig.server.holdViewer = null;
      rig.server.signIn(_b, name: 'Other Signer');
      rig.server.standings[_b] = 'noAccess';
      await app.container.read(accountProvider.notifier).checkViewer();
      await t.pumpAndSettle();
      await t.tap(check);
      await t.pumpAndSettle();
      old.complete();
      await t.pumpAndSettle();
      expect(find.textContaining('Other Signer'), findsOneWidget);
      expect(find.textContaining('You still have no access.'), findsOneWidget);
      _expectNoFrame();
    },
  );
  testWidgets('access is granted later', (tester) async {
    final rig = GateRig()..server.signIn(_a);
    rig.server.standings[_a] = 'noAccess';
    final harness = await rig.pump(tester, location: '/settings');
    expect(_gate(harness), isA<GateNoAccess>());

    rig.server.standings[_a] = 'member';
    rig.platform.wakeups.focusWindow();
    await tester.pumpAndSettle();

    expect(_gate(harness), isA<GateOpen>());
    expect(find.byType(AppFrame), findsOne);
    expect(_address(harness).path, '/settings/appearance');
  });

  testWidgets('sign-out the server has not confirmed is not re-adopted', (
    tester,
  ) async {
    final rig = GateRig()..server.signIn(_a);
    rig.server.endAnswers.add(EndAnswer.retry);
    final harness = await rig.pump(tester);
    expect(_gate(harness), isA<GateOpen>());

    await harness.container.read(accountProvider.notifier).signOut();
    await tester.pumpAndSettle();

    expect(_gate(harness), isA<GateSignOutUnconfirmed>());
    expect(find.byKey(SignInKeys.signOutUnconfirmed), findsOne);
    _expectNoFrame();

    // The cookie still names the session, and a check does not take it back.
    final account = harness.container.read(accountProvider.notifier);
    expect(await account.checkViewer(), isA<ViewerCheckSkipped>());
    expect(harness.container.read(accountProvider).connected, isNull);

    await tester.tap(find.byKey(SignInKeys.signOutAgain));
    await tester.pumpAndSettle();

    expect(_gate(harness), isA<GateSignIn>());
    expect(find.byKey(SignInKeys.button), findsOne);
  });

  testWidgets('a sign-out whose viewer check fails keeps the check open and '
      'retries only the check', (tester) async {
    final rig = GateRig()..server.signIn(_a);
    final harness = await rig.pump(tester);
    expect(_gate(harness), isA<GateOpen>());

    // Another tab holds session B; the check that follows the end fails.
    rig.server.signIn(_b, name: 'Bo Kaner', characterId: '2112000002');
    rig.server.viewerDown = true;
    await harness.container.read(accountProvider.notifier).signOut();
    await tester.pumpAndSettle();

    expect(rig.server.ended, [_a]);
    expect(_gate(harness), isA<GateUnreachable>());
    expect(find.byKey(SignInKeys.unreachable), findsOne);
    expect(find.byKey(SignInKeys.tryAgain), findsOne);
    expect(find.byKey(SignInKeys.button), findsNothing);
    _expectNoFrame();

    rig.server.viewerDown = false;
    await tester.tap(find.byKey(SignInKeys.tryAgain));
    await tester.pumpAndSettle();

    // Only the viewer was asked again, and it names B.
    expect(rig.server.ended, [_a]);
    expect(_gate(harness), isA<GateOpen>());
    expect(harness.container.read(accountProvider).connected, isNotNull);
  });

  testWidgets('a sign-out whose retried check finds no session shows the '
      'sign-in page', (tester) async {
    final rig = GateRig()..server.signIn(_a);
    final harness = await rig.pump(tester);
    rig.server.viewerDown = true;

    await harness.container.read(accountProvider.notifier).signOut();
    await tester.pumpAndSettle();
    expect(_gate(harness), isA<GateUnreachable>());

    rig.server.viewerDown = false;
    await tester.tap(find.byKey(SignInKeys.tryAgain));
    await tester.pumpAndSettle();

    expect(rig.server.ended, [_a]);
    expect(_gate(harness), isA<GateSignIn>());
    expect(find.byKey(SignInKeys.button), findsOne);
  });
}
