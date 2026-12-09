import 'package:flutter_test/flutter_test.dart';
import 'package:kaname_app/esi_sso/data/connected_account.dart';
import 'package:kaname_app/esi_sso/logic/account.dart';
import 'package:kaname_app/esi_sso/logic/sign_in.dart';

import 'package:kaname_app/esi_sso/ui/sign_in_keys.dart';

import '../support/pump_shell.dart';
import 'support/gate_support.dart';
import 'support/web_session_support.dart';

final _a = refOf('a');
final _b = refOf('b');

/// A signed-in tab on Settings, with the viewer's requests counted.
final class _Tab {
  _Tab(this.rig, this.harness);

  final GateRig rig;
  final ShellHarness harness;

  SignInNotifier get flow => harness.container.read(signInProvider.notifier);

  SignInState get state => harness.container.read(signInProvider);

  int get epoch => harness.container.read(membershipEpochProvider);

  int get viewerRequests => rig.server.to('/auth/esi/viewer').length;

  Future<void> press(WebAttemptKind kind) =>
      flow.pressWrite(kind, rig.opener.open());

  Future<void> focus(WidgetTester tester) async {
    rig.platform.wakeups.focusWindow();
    await tester.pumpAndSettle();
  }
}

Future<_Tab> _open(WidgetTester tester) async {
  final rig = GateRig()..server.signIn(_a);
  final harness = await rig.pump(tester);
  return _Tab(rig, harness);
}

WriteWords? _words(_Tab tab) => switch (tab.state.notice) {
  WriteNotice(:final words) => words,
  _ => null,
};

void main() {
  testWidgets('forgetting a web link attempt in the tab does not cancel it', (
    tester,
  ) async {
    final tab = await _open(tester);
    await tab.press(WebAttemptKind.link);
    await tester.pumpAndSettle();
    expect(tab.state.attempt, isNotNull);

    tab.flow.cancel();
    await tester.pumpAndSettle();

    // The note is hidden; the record stays until an outcome is read.
    expect(tab.state.attempt, isNotNull);
    expect(tab.state.attempt!.shown, isFalse);
    expect(tab.rig.attempts.completes, isEmpty);

    tab.rig.attempts.answerWith(settled('linked'));
    await tab.focus(tester);
    expect(tab.rig.attempts.completes, hasLength(1));
    expect(tab.state.attempt, isNull);
    expect(_words(tab), WriteWords.added);
  });

  testWidgets('an ownership change on add-character', (tester) async {
    final tab = await _open(tester);
    await tab.press(WebAttemptKind.link);
    final epoch = tab.epoch;
    final viewers = tab.viewerRequests;

    tab.rig.attempts.answerWith(settled('ownershipChanged'));
    await tab.focus(tester);

    expect(tab.epoch, epoch + 1);
    expect(tab.viewerRequests, greaterThan(viewers));
    expect(_words(tab), WriteWords.ownershipChangedAdd);
  });

  testWidgets('a granted permission reloads the holder and keeps the epoch', (
    tester,
  ) async {
    final tab = await _open(tester);
    await tab.press(WebAttemptKind.permission);
    final epoch = tab.epoch;
    final viewers = tab.viewerRequests;

    tab.rig.attempts.answerWith(settled('granted'));
    await tab.focus(tester);

    expect(tab.epoch, epoch);
    expect(tab.viewerRequests, greaterThan(viewers));
    expect(_words(tab), WriteWords.granted);
  });

  testWidgets('an ownership change on a permission says nothing was granted', (
    tester,
  ) async {
    final tab = await _open(tester);
    await tab.press(WebAttemptKind.permission);
    final epoch = tab.epoch;

    tab.rig.attempts.answerWith(settled('ownershipChanged'));
    await tab.focus(tester);

    expect(tab.epoch, epoch + 1);
    expect(_words(tab), WriteWords.ownershipChangedGrant);
  });

  for (final (kind, outcome, words) in [
    (WebAttemptKind.link, 'notLinked', WriteWords.notAdded),
    (WebAttemptKind.link, 'onAnotherAccount', WriteWords.onAnotherAccount),
    (WebAttemptKind.permission, 'notGranted', WriteWords.notGranted),
    (WebAttemptKind.link, 'cancelled', WriteWords.cancelled),
    (WebAttemptKind.link, 'failed', WriteWords.failed),
    (WebAttemptKind.permission, 'eveDown', WriteWords.eveDown),
    (WebAttemptKind.permission, 'ended', WriteWords.ended),
  ]) {
    testWidgets('$outcome on $kind refreshes nothing and says its words', (
      tester,
    ) async {
      final tab = await _open(tester);
      await tab.press(kind);
      final epoch = tab.epoch;
      final viewers = tab.viewerRequests;

      tab.rig.attempts.answerWith(settled(outcome));
      await tab.focus(tester);

      expect(tab.epoch, epoch);
      expect(tab.viewerRequests, viewers);
      expect(_words(tab), words);
    });
  }

  testWidgets('a late outcome after the tab changed session', (tester) async {
    final tab = await _open(tester);
    await tab.press(WebAttemptKind.link);
    final epoch = tab.epoch;

    // Another tab's sign-in replaced the cookie; this tab still shows A.
    tab.rig.server.signIn(_b, name: 'Bo Kaner', characterId: '2112000002');
    tab.rig.attempts.answerWith(settled('linked'));
    await tab.focus(tester);

    // The views reload, and the tab shows B without saying "added".
    expect(tab.epoch, greaterThan(epoch));
    expect(_words(tab), isNull);
    expect(
      tab.harness.container.read(accountProvider).connected?.pilot.name,
      'Bo Kaner',
    );
  });

  testWidgets('unconfirmed permission', (tester) async {
    final tab = await _open(tester);
    await tab.press(WebAttemptKind.permission);
    final epoch = tab.epoch;
    final viewers = tab.viewerRequests;

    tab.rig.attempts.answerWith(lost());
    await tab.focus(tester);

    expect(tab.epoch, epoch + 1);
    expect(tab.viewerRequests, greaterThan(viewers));
    expect(_words(tab), WriteWords.unconfirmed);
  });

  testWidgets('cancelled in the tab, approved on EVE', (tester) async {
    final tab = await _open(tester);
    await tab.press(WebAttemptKind.link);
    tab.flow.cancel();
    await tester.pumpAndSettle();
    final epoch = tab.epoch;
    final viewers = tab.viewerRequests;

    // An older roster page is still in flight; the pilot approves on EVE.
    tab.rig.attempts.answerWith(settled('linked'));
    await tab.focus(tester);

    expect(tab.epoch, epoch + 1);
    expect(tab.viewerRequests, greaterThan(viewers));
    expect(_words(tab), WriteWords.added);
  });

  testWidgets('unconfirmed add-character', (tester) async {
    final tab = await _open(tester);
    await tab.press(WebAttemptKind.link);
    final epoch = tab.epoch;

    tab.rig.attempts.answerWith(lost());
    await tab.focus(tester);

    expect(tab.epoch, epoch + 1);
    expect(_words(tab), WriteWords.unconfirmed);
  });

  testWidgets('a permission or link whose result is lost', (tester) async {
    for (final kind in [WebAttemptKind.permission, WebAttemptKind.link]) {
      final tab = await _open(tester);
      await tab.press(kind);
      final begins = tab.rig.attempts.begins.length;

      tab.rig.attempts.answerWith(lost());
      await tab.focus(tester);

      expect(_words(tab), WriteWords.unconfirmed);
      // The change is not repeated.
      expect(tab.rig.attempts.begins, hasLength(begins));
      expect(tab.state.attempt, isNull);
    }
  });

  testWidgets('a pending write attempt stays recorded for the next check', (
    tester,
  ) async {
    final tab = await _open(tester);
    await tab.press(WebAttemptKind.link);

    await tab.focus(tester);
    expect(tab.state.attempt, isNotNull);
    expect(_words(tab), isNull);

    tab.rig.attempts.answerWith(settled('linked'));
    await tab.focus(tester);
    expect(_words(tab), WriteWords.added);
  });

  testWidgets('words are dropped when the epoch moved for another reason', (
    tester,
  ) async {
    final tab = await _open(tester);
    await tab.press(WebAttemptKind.permission);

    // Something else (another membership write) advanced the epoch.
    tab.harness.container.read(membershipEpochProvider.notifier).advance();
    tab.rig.attempts.answerWith(settled('granted'));
    await tab.focus(tester);

    expect(_words(tab), isNull);
    expect(tab.state.attempt, isNull);
  });

  testWidgets('the add-character button opens the tab first', (tester) async {
    final tab = await _open(tester);
    tab.rig.opener.log.clear();

    await tester.ensureVisible(find.byKey(SignInKeys.addCharacter));
    await tester.tap(find.byKey(SignInKeys.addCharacter));
    await tester.pumpAndSettle();

    expect(tab.rig.opener.log, ['open', 'begin', 'navigate']);
    expect(tab.rig.attempts.begins.single['link'], true);
    expect(tab.state.attempt, isNotNull);
    expect(find.byKey(SignInKeys.waiting), findsOne);
    // The button is off while an attempt waits.
    expect(find.byKey(SignInKeys.grantPermission), findsOne);
  });

  testWidgets('the permission button starts a scoped attempt', (tester) async {
    final tab = await _open(tester);

    await tester.ensureVisible(find.byKey(SignInKeys.grantPermission));
    await tester.tap(find.byKey(SignInKeys.grantPermission));
    await tester.pumpAndSettle();

    expect(tab.rig.attempts.begins.single['scoped'], true);
    expect(tab.rig.opener.windows, hasLength(1));
  });
}
