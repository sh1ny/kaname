import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kaname_app/esi_sso/logic/account.dart';
import 'package:kaname_app/esi_sso/logic/session_gate.dart';
import 'package:kaname_app/esi_sso/logic/sign_in.dart';
import 'package:kaname_app/esi_sso/ui/sign_in_keys.dart';
import 'package:kaname_app/server/data/server_address.dart';
import 'package:kaname_app/shell/ui/app_frame.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump_shell.dart';
import 'support/gate_support.dart';

final _eve = Uri.parse('https://login.eveonline.com/v2/oauth/authorize?x=1');

SignInState _flow(ShellHarness harness) =>
    harness.container.read(signInProvider);

bool _enabled(WidgetTester tester) =>
    tester.widget<ButtonStyleButton>(find.byKey(SignInKeys.button)).onPressed !=
    null;

Future<void> _press(WidgetTester tester) async {
  await tester.tap(find.byKey(SignInKeys.button));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a known page', (tester) async {
    final rig = GateRig();
    await rig.pump(tester, location: '/settings');

    expect(find.byKey(SignInKeys.headingPage), findsOne);
    expect(find.byKey(SignInKeys.headingGeneric), findsNothing);
    expect(
      tester.widget<Text>(find.byKey(SignInKeys.pageName)).data,
      'Settings',
    );
    expect(find.byKey(SignInKeys.button), findsOne);
    // The web app's server is its own origin: no server name, no Change.
    expect(find.byKey(SignInKeys.serverName), findsNothing);
    expect(find.byKey(SignInKeys.change), findsNothing);
  });

  testWidgets('A connected desktop app names its server and offers Change', (
    tester,
  ) async {
    final server = Uri.parse('https://desktop-fixture.test/api/');
    await pumpShell(
      tester,
      location: '/settings/server',
      size: const Size(1440, 900),
      realGate: true,
      target: ConfiguredServer(server),
      health: AnsweringHealth(),
      extraOverrides: [desktopAccountProvider.overrideWith((_) async => null)],
    );
    expect(
      tester.widget<Text>(find.byKey(SignInKeys.serverName)).data,
      server.toString(),
    );
    expect(find.byKey(SignInKeys.change), findsOneWidget);
    expect(find.byType(AppFrame), findsNothing);
    await tester.tap(find.byKey(SignInKeys.change));
    await tester.pumpAndSettle();
    expect(find.byKey(SignInKeys.changeField), findsOneWidget);
  });

  for (final (address, page) in const [
    ('/settings?pane=one#server', 'Server connection'),
    ('/settings/access?group=8#members', 'Corp'),
    ('/corp/access', 'Corp'),
    ('/corp/access?group=42', 'Corp'),
    ('/corp/sharing-policy', 'Corp'),
    ('/admin/health', 'Admin'),
    ('/settings/static-data/report', 'Admin'),
  ]) {
    testWidgets(
      'old and current Corp destinations say only Corp and retain the original URI: a signed-out bookmark to $address names only $page',
      (tester) async {
        final rig = GateRig();
        final app = await rig.pump(tester, location: address);
        expect(tester.widget<Text>(find.byKey(SignInKeys.pageName)).data, page);
        expect(
          app.router.routeInformationProvider.value.uri,
          Uri.parse(address),
        );
      },
    );
  }

  for (final path in [
    '/no-such-area',
    '/admin/no-such-page',
    '/corp/unknown',
  ]) {
    testWidgets('an unknown address $path', (tester) async {
      final rig = GateRig();
      final app = await rig.pump(tester, location: path);

      expect(find.byKey(SignInKeys.headingGeneric), findsOne);
      expect(find.byKey(SignInKeys.headingPage), findsNothing);
      expect(find.byKey(SignInKeys.pageName), findsNothing);
      expect(find.textContaining(path), findsNothing);
      expect(app.router.routeInformationProvider.value.uri.path, path);
    });
  }

  testWidgets('the pilot presses the button', (tester) async {
    final rig = GateRig();
    final harness = await rig.pump(tester, location: '/settings');

    await _press(tester);

    // The tab opens during the press, then `begin`, then it is sent to EVE.
    expect(rig.opener.log, ['open', 'begin', 'navigate']);
    expect(rig.attempts.begins, hasLength(1));
    expect(rig.attempts.begins.single['returnTo'], '/settings');
    expect(rig.attempts.begins.single['native'], false);
    expect(rig.opener.windows.single.url, _eve);
    expect(_flow(harness).attempt, isNotNull);
    expect(harness.container.read(gateProvider), isA<GateWaiting>());
    expect(find.byKey(SignInKeys.waiting), findsOne);
    expect(find.byKey(SignInKeys.openEve), findsOne);
    expect(find.byKey(SignInKeys.cancel), findsOne);
    expect(find.byType(AppFrame), findsNothing);

    // A second press starts no second attempt while one waits.
    expect(_enabled(tester), isFalse);
    expect(rig.attempts.begins, hasLength(1));
  });

  testWidgets('a viewer check while begin is in flight keeps the button off', (
    tester,
  ) async {
    final rig = GateRig();
    final harness = await rig.pump(tester);
    final held = rig.attempts.holdBegin = Completer<void>();

    await tester.tap(find.byKey(SignInKeys.button));
    await tester.pump();
    expect(_flow(harness).starting, isTrue);

    // A focus event runs a viewer check, which finds no session.
    rig.platform.wakeups.focusWindow();
    await tester.pump();
    await tester.pump();
    expect(_flow(harness).starting, isTrue);
    expect(_enabled(tester), isFalse);

    // A second press starts nothing.
    await tester.tap(find.byKey(SignInKeys.button), warnIfMissed: false);
    await tester.pump();
    expect(rig.attempts.begins, hasLength(1));

    held.complete();
    await tester.pumpAndSettle();
    expect(rig.attempts.begins, hasLength(1));
    expect(_flow(harness).attempt, isNotNull);
  });

  testWidgets('Cancel hides the waiting note and nothing else', (tester) async {
    final rig = GateRig();
    final harness = await rig.pump(tester);
    await _press(tester);

    await tester.tap(find.byKey(SignInKeys.cancel));
    await tester.pumpAndSettle();

    expect(find.byKey(SignInKeys.waiting), findsNothing);
    expect(_enabled(tester), isTrue);
    expect(_flow(harness).words, isNull);
    // Nothing was sent to the server to cancel the attempt.
    expect(rig.server.to('/auth/esi/cancel'), isEmpty);
    expect(rig.opener.windows.single.closed, isFalse);
  });

  testWidgets('the server is busy or unreachable', (tester) async {
    final rig = GateRig();
    final harness = await rig.pump(tester);

    rig.attempts.beginStatus = 429;
    await _press(tester);
    expect(rig.opener.log, ['open', 'begin', 'close']);
    expect(_flow(harness).words, SignInWords.busy);
    expect(find.byKey(SignInKeys.words), findsOne);
    expect(find.byKey(SignInKeys.waiting), findsNothing);
    expect(_enabled(tester), isTrue);

    rig.opener.log.clear();
    rig.attempts.beginStatus = 503;
    await _press(tester);
    expect(rig.opener.log, ['open', 'begin', 'close']);
    expect(_flow(harness).words, SignInWords.unavailable);
    expect(_enabled(tester), isTrue);

    rig.opener.log.clear();
    rig.attempts.beginStatus = 200;
    rig.server.down = true;
    await _press(tester);
    expect(_flow(harness).words, SignInWords.unavailable);
    expect(rig.opener.windows.every((window) => window.closed), isTrue);
    expect(find.textContaining('Exception'), findsNothing);
  });

  testWidgets('the browser blocks the new tab', (tester) async {
    final rig = GateRig();
    rig.opener.refuse = true;
    final harness = await rig.pump(tester);

    await _press(tester);

    expect(rig.opener.log, ['open', 'begin']);
    expect(_flow(harness).attempt, isNotNull);
    expect(find.byKey(SignInKeys.waiting), findsOne);

    // The link opens EVE's page for the same attempt.
    rig.opener.refuse = false;
    await tester.tap(find.byKey(SignInKeys.openEve));
    await tester.pumpAndSettle();

    expect(rig.opener.log, ['open', 'begin', 'open', 'navigate']);
    expect(rig.opener.windows.single.url, _eve);
    expect(rig.attempts.begins, hasLength(1));
  });
}
