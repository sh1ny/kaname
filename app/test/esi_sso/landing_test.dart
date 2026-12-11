import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kaname_app/esi_sso/logic/account.dart';
import 'package:kaname_app/esi_sso/logic/session_gate.dart';
import 'package:kaname_app/esi_sso/logic/sign_in.dart';
import 'package:kaname_app/esi_sso/ui/sign_in_keys.dart';

import '../support/pump_shell.dart';
import 'support/gate_support.dart';
import 'support/web_session_support.dart';

final _a = refOf('a');
final _b = refOf('b');

SignInState _flow(ShellHarness harness) =>
    harness.container.read(signInProvider);

void main() {
  testWidgets('the landing entry is read and deleted before the first check', (
    tester,
  ) async {
    final rig = GateRig();
    rig.platform.landing.entry = (sessionRef: _a, name: 'Aster Vey');
    rig.server.signIn(_a);
    rig.server.holdViewer = Completer<void>();
    await rig.pump(tester, settle: false);
    await tester.pump();

    // The first viewer check is out, and the entry was already taken.
    expect(rig.server.to('/auth/esi/viewer'), hasLength(1));
    expect(rig.platform.landing.takes, 1);
    expect(rig.platform.landing.entry, isNull);

    rig.server.holdViewer!.complete();
    await tester.pumpAndSettle();
    expect(rig.platform.landing.takes, 1);
  });

  testWidgets('a matching reference shows Signed in as the name', (
    tester,
  ) async {
    final rig = GateRig();
    rig.platform.landing.entry = (sessionRef: _a, name: 'Aster Vey');
    rig.server.signIn(_a);
    final harness = await rig.pump(tester);

    expect(harness.container.read(gateProvider), isA<GateOpen>());
    expect(
      _flow(harness).notice,
      isA<SignedInNotice>().having(
        (notice) => notice.name,
        'name',
        'Aster Vey',
      ),
    );
    expect(find.byKey(SignInKeys.noticeBar), findsOne);
  });

  testWidgets('another sign-in replaced the cookie first', (tester) async {
    final rig = GateRig();
    rig.platform.landing.entry = (sessionRef: _a, name: 'Aster Vey');
    // Another tab's sign-in by another account replaced the cookie.
    rig.server.signIn(_b, name: 'Bo Kaner', characterId: '2112000002');
    final harness = await rig.pump(tester);

    expect(_flow(harness).notice, isA<ReplacedNotice>());
    expect(
      harness.container.read(accountProvider).connected?.pilot.name,
      'Bo Kaner',
    );
    expect(find.byKey(SignInKeys.noticeBar), findsOne);
  });

  testWidgets('a replacement session with no access still shows the notice', (
    tester,
  ) async {
    final rig = GateRig();
    rig.platform.landing.entry = (sessionRef: _a, name: 'Aster Vey');
    rig.server.signIn(_b, name: 'Bo Kaner', characterId: '2112000002');
    rig.server.standings[_b] = 'noAccess';
    final harness = await rig.pump(tester);

    expect(harness.container.read(gateProvider), isA<GateNoAccess>());
    expect(_flow(harness).notice, isA<ReplacedNotice>());
    expect(find.byKey(SignInKeys.noAccess), findsOne);
    expect(find.byKey(SignInKeys.noticeBar), findsOne);

    await tester.tap(find.byKey(SignInKeys.noticeDismiss));
    await tester.pumpAndSettle();
    expect(find.byKey(SignInKeys.noticeBar), findsNothing);
    expect(find.byKey(SignInKeys.noAccess), findsOne);
  });

  testWidgets('another session of the same character shows the notice', (
    tester,
  ) async {
    final rig = GateRig();
    rig.platform.landing.entry = (sessionRef: _a, name: 'Aster Vey');
    rig.server.signIn(_b);
    final harness = await rig.pump(tester);

    expect(_flow(harness).notice, isA<ReplacedNotice>());
    expect(
      harness.container.read(accountProvider).connected?.pilot.name,
      'Aster Vey',
    );
  });

  testWidgets('no session shows the not-confirmed words', (tester) async {
    final rig = GateRig();
    rig.platform.landing.entry = (sessionRef: _a, name: 'Aster Vey');
    final harness = await rig.pump(tester);

    expect(harness.container.read(gateProvider), isA<GateSignIn>());
    expect(_flow(harness).words, SignInWords.notConfirmed);
    expect(_flow(harness).notice, isNull);
  });

  testWidgets('the entry is read once: a later check shows no notice', (
    tester,
  ) async {
    final rig = GateRig();
    rig.platform.landing.entry = (sessionRef: _a, name: 'Aster Vey');
    rig.server.signIn(_a);
    final harness = await rig.pump(tester);
    harness.container.read(signInProvider.notifier).dismissNotice();
    await tester.pumpAndSettle();
    expect(_flow(harness).notice, isNull);

    rig.platform.wakeups.focusWindow();
    await tester.pumpAndSettle();

    expect(rig.platform.landing.takes, 1);
    expect(_flow(harness).notice, isNull);
  });
  testWidgets('an unavailable first check keeps the entry for Try again: '
      'signed in', (tester) async {
    final rig = GateRig();
    rig.platform.landing.entry = (sessionRef: _a, name: 'Aster Vey');
    rig.server
      ..signIn(_a)
      ..down = true;
    final harness = await rig.pump(tester);
    expect(_flow(harness).phase, SignInPhase.unreachable);
    expect(rig.platform.landing.entry, isNull);

    rig.server.down = false;
    await harness.container.read(signInProvider.notifier).tryAgain();
    await tester.pumpAndSettle();

    expect(rig.platform.landing.takes, 1);
    expect(
      _flow(harness).notice,
      isA<SignedInNotice>().having(
        (notice) => notice.name,
        'name',
        'Aster Vey',
      ),
    );
  });

  testWidgets('an unavailable first check keeps the entry for Try again: '
      'replaced', (tester) async {
    final rig = GateRig();
    rig.platform.landing.entry = (sessionRef: _a, name: 'Aster Vey');
    rig.server
      ..signIn(_b, name: 'Bo Kaner', characterId: '2112000002')
      ..down = true;
    final harness = await rig.pump(tester);
    expect(_flow(harness).phase, SignInPhase.unreachable);

    rig.server.down = false;
    await harness.container.read(signInProvider.notifier).tryAgain();
    await tester.pumpAndSettle();

    expect(_flow(harness).notice, isA<ReplacedNotice>());
  });

  testWidgets('an unavailable first check keeps the entry for Try again: '
      'not confirmed', (tester) async {
    final rig = GateRig();
    rig.platform.landing.entry = (sessionRef: _a, name: 'Aster Vey');
    rig.server.down = true;
    final harness = await rig.pump(tester);
    expect(_flow(harness).phase, SignInPhase.unreachable);

    rig.server.down = false;
    await harness.container.read(signInProvider.notifier).tryAgain();
    await tester.pumpAndSettle();

    expect(harness.container.read(gateProvider), isA<GateSignIn>());
    expect(_flow(harness).words, SignInWords.notConfirmed);
  });
}
