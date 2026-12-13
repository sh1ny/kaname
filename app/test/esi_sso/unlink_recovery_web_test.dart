import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kaname_app/esi_sso/data/account_types.dart';
import 'package:kaname_app/esi_sso/data/session_credential.dart';
import 'package:kaname_app/esi_sso/logic/account.dart';
import 'package:kaname_app/esi_sso/logic/member_roster.dart';
import 'package:kaname_client/kaname_client.dart';

import 'support/web_session_support.dart';

final _a = refOf('a');
final _b = refOf('b');
const _roster = '/api/memberRoster/page';
const _unlink = '/api/memberAccount/unlinkCharacter';
const _end = '/auth/esi/session/end';
const _character = '2112000002';

/// A tab showing session A whose roster answers for the session each read
/// names, and whose unlink never gets a reply.
final class _Scene {
  _Scene._(this.server, this.tab);

  static Future<_Scene> open({Completer<void>? unlinkHeld}) async {
    final server = FakeBrowserServer()..signIn(_a);
    final scene = _Scene._(server, await WebTab.open(server, check: false));
    server.routes[_roster] = (request) {
      final named = request.headers[sessionRefHeader];
      scene.rosterReads.add(named);
      if (named == null || !server.live.containsKey(named)) {
        return json({'status': 'authenticationFailed'}, 401);
      }
      return json(
        MemberRosterPage(
          status: MemberRosterStatus.ok,
          accountId: server.live[named]!.memberId,
          characters: [],
        ).toJson(),
      );
    };
    server.routes[_unlink] = (request) async {
      scene.markerWhenSent.add(scene.tab.platform.markers.value);
      await unlinkHeld?.future;
      throw http.ClientException('lost reply');
    };
    await scene.tab.notifier.checkViewer();
    scene.review = await removalReview(server, scene.tab.notifier, _character);
    return scene;
  }

  final FakeBrowserServer server;
  WebTab tab;
  late final UnlinkReview review;

  /// The session each roster read named.
  final rosterReads = <String?>[];

  /// What the marker held at the moment each unlink was sent.
  final markerWhenSent = <String?>[];

  /// Watches the roster the way connected Settings does.
  void watchRoster([WebTab? of]) =>
      (of ?? tab).container.listen(memberRosterProvider, (_, _) {});

  /// Sends the unlink whose reply is lost and leaves the tab in recovery.
  ///
  /// The tab starts ending the old session at once; the server refuses that
  /// first attempt, so the tab waits on its 2 second backoff with the end
  /// route called once.
  Future<void> unlinkAmbiguously() async {
    watchRoster();
    await settle();
    rosterReads.clear();
    server.endAnswers.insert(0, EndAnswer.retry);
    await tab.notifier.unlink(review, removePermissions: true);
    await settle();
    expect(tab.account, isA<AccountUnlinkRecovery>());
    expect(server.ended, [_a]);
  }
}

void main() {
  test('A lost unlink response: another tab replaces the cookie during web recovery', () async {
    final scene = await _Scene.open();
    await scene.unlinkAmbiguously();
    scene.server.signIn(_b, name: 'Other Pilot', memberId: '77');
    scene.watchRoster();
    await settle();
    // Withheld while the unlink may be pending.
    expect(scene.rosterReads, isEmpty);

    await scene.tab.notifier.recoverUnlink();
    await settle();

    expect((scene.tab.account as AccountIdle).unconfirmedRemoval, isNull);
    // Only the old session ended; the new session and its cookie stay.
    expect(scene.server.ended, [_a, _a]);
    expect(scene.server.live.keys, [_b]);
    expect(scene.server.cookie, _b);
    // The viewer check follows the confirmation, and only then do the views
    // resume, for the new session alone.
    final paths = [for (final r in scene.server.requests) r.url.path];
    expect(
      paths.lastIndexOf('/auth/esi/viewer'),
      greaterThan(paths.indexOf(_end)),
    );
    expect(scene.tab.shownRef, _b);
    expect(scene.rosterReads, [_b]);
    expect(scene.tab.platform.markers.value, isNull);
  });

  test('web recovery while the cookie names the old session', () async {
    final scene = await _Scene.open();
    await scene.unlinkAmbiguously();

    await scene.tab.notifier.recoverUnlink();
    await settle();

    expect(scene.server.ended, [_a, _a]);
    expect(scene.server.cookie, isNull);
    expect(scene.tab.session, isNull);
    expect(
      scene.tab.account,
      isA<AccountIdle>().having(
        (state) => state.notice,
        'notice',
        AccountNotice.signedOut,
      ),
    );
    // The views resume only after a fresh sign-in.
    expect(scene.rosterReads, isEmpty);
  });

  test('recovery whose viewer check fails keeps the check open and retries '
      'only the check', () async {
    final scene = await _Scene.open();
    await scene.unlinkAmbiguously();
    scene.server.signIn(_b, name: 'Other Pilot', memberId: '77');
    scene.server.viewerDown = true;

    await scene.tab.notifier.recoverUnlink();
    await settle();

    // The old session ended; what the cookie holds is not established.
    expect(scene.server.ended, [_a, _a]);
    expect(scene.tab.account, isA<AccountViewerUnconfirmed>());
    expect(scene.tab.session, isNull);
    expect(scene.tab.platform.markers.value, isNull);

    scene.server.viewerDown = false;
    final check = await scene.tab.notifier.checkViewer();
    await settle();

    expect(check, isA<ViewerCheckSession>());
    expect(scene.server.ended, [_a, _a]);
    expect(scene.tab.shownRef, _b);
  });

  test('Self-unlink does not claim involuntary loss', () async {
    final scene = await _Scene.open();
    scene.server.routes[_unlink] = (_) => json(
      MemberAccountMutation(status: MemberAccountStatus.selfUnlinked).toJson(),
    );
    await scene.tab.notifier.unlink(
      await removalReview(scene.server, scene.tab.notifier, '2112000001'),
      removePermissions: true,
    );
    expect(scene.tab.session, isNull);
    final idle = scene.tab.account as AccountIdle;
    expect(idle.notice, AccountNotice.signedOut);
    expect(idle.sessionEnded, isFalse);
  });

  test('no session survives web recovery', () async {
    final scene = await _Scene.open();
    await scene.unlinkAmbiguously();

    await scene.tab.notifier.recoverUnlink();
    await settle();

    expect(scene.tab.session, isNull);
    expect((scene.tab.account as AccountIdle).sessionEnded, isFalse);
    expect(
      scene.tab.container.read(memberRosterProvider),
      isA<MemberRosterHidden>(),
    );
    expect(scene.rosterReads, isEmpty);

    expect((scene.tab.account as AccountIdle).unconfirmedRemoval?.server, true);
    // A new sign-in is what brings the roster back.
    scene.server.signIn(refOf('c'), name: 'New Pilot', memberId: '88');
    await scene.tab.notifier.checkViewer();
    await settle();

    expect(scene.tab.shownRef, refOf('c'));
    expect(scene.rosterReads, [refOf('c')]);
  });

  test('the tab reloads while the unlink is still pending', () async {
    final held = Completer<void>();
    final scene = await _Scene.open(unlinkHeld: held);
    scene.watchRoster();
    await settle();
    scene.rosterReads.clear();
    final unlink = scene.tab.notifier.unlink(
      scene.review,
      removePermissions: true,
    );
    await settle();
    // The marker was written before the unlink went out.
    expect(scene.markerWhenSent, [_a]);
    expect(scene.tab.platform.markers.value, _a);

    // Reload: a new tab over the same sessionStorage, with no reply in sight.
    final reloaded = await scene.tab.reload(check: true);
    scene.tab = reloaded;
    scene.watchRoster();
    expect(reloaded.account, isA<AccountUnlinkRecovery>());
    await settle();

    expect(scene.rosterReads, isEmpty);
    // It recovered the old session by its reference before showing anything.
    expect(scene.server.ended, [_a]);
    expect(reloaded.session, isNull);
    expect(reloaded.platform.markers.value, isNull);
    expect(scene.rosterReads, isEmpty);

    held.complete();
    await unlink;
  });

  test('a refused access call cannot adopt a replacement while the unlink '
      'is in flight', () async {
    final held = Completer<void>();
    final scene = await _Scene.open(unlinkHeld: held);
    scene.watchRoster();
    await settle();
    scene.rosterReads.clear();
    final shown = scene.tab.session!;
    final unlink = scene.tab.notifier.unlink(
      scene.review,
      removePermissions: true,
    );
    await settle();
    expect(scene.tab.account, isA<AccountWorking>());

    // Another call is refused with 409 and checks the viewer, which reports
    // a replacement session.
    scene.server.signIn(_b, name: 'Other Pilot', memberId: '77');
    await scene.tab.notifier.checkSession(shown);
    await settle();

    expect(scene.tab.account, isA<AccountWorking>());
    expect(scene.tab.session, same(shown));
    expect(scene.rosterReads, isEmpty);

    // The unlink's reply is lost: recovery, never the replacement.
    scene.server.endAnswers.add(EndAnswer.retry);
    held.complete();
    await unlink;
    await settle();
    expect(scene.tab.account, isA<AccountUnlinkRecovery>());
    expect(scene.tab.session, isNull);
    expect(scene.rosterReads, isEmpty);
  });

  test('a viewer reload cannot adopt a replacement while the unlink is in '
      'flight', () async {
    final held = Completer<void>();
    final scene = await _Scene.open(unlinkHeld: held);
    scene.watchRoster();
    await settle();
    scene.rosterReads.clear();
    final shown = scene.tab.session!;
    scene.server.signIn(_b, name: 'Other Pilot', memberId: '77');
    final viewerHeld = scene.server.holdViewer = Completer<void>();
    final reload = scene.tab.notifier.reloadViewer();
    await settle();
    final unlink = scene.tab.notifier.unlink(
      scene.review,
      removePermissions: true,
    );
    await settle();
    expect(scene.tab.account, isA<AccountWorking>());

    viewerHeld.complete();
    await reload;
    await settle();

    expect(scene.tab.account, isA<AccountWorking>());
    expect(scene.tab.session, same(shown));
    expect(scene.rosterReads, isEmpty);

    held.complete();
    await unlink;
  });

  test('web recovery reply is lost', () async {
    final scene = await _Scene.open();
    await scene.unlinkAmbiguously();
    scene.server.endAnswers.add(EndAnswer.lost);

    await scene.tab.notifier.recoverUnlink();
    await settle();

    // The server ended the session, but the tab never heard: it keeps the
    // views withheld, keeps the marker and retries.
    expect(scene.server.live, isEmpty);
    expect(scene.tab.account, isA<AccountUnlinkRecovery>());
    expect(scene.tab.platform.markers.value, _a);
    expect(scene.tab.timers.waiting, [const Duration(seconds: 4)]);
    expect(scene.rosterReads, isEmpty);

    scene.tab.timers.fire();
    await settle();

    // The next reply confirms the session is gone.
    expect(scene.server.ended, [_a, _a, _a]);
    expect(scene.tab.account, isNot(isA<AccountUnlinkRecovery>()));
    expect(scene.tab.platform.markers.value, isNull);
    expect(scene.tab.session, isNull);
  });

  test('a lost unlink reply starts ending the old session at once', () async {
    final scene = await _Scene.open();
    scene.watchRoster();
    await settle();

    // No button, focus, online event or reload follows the lost reply.
    await scene.tab.notifier.unlink(scene.review, removePermissions: true);
    await settle();

    expect(scene.server.ended, [_a]);
    expect(scene.tab.session, isNull);
    expect(scene.tab.account, isNot(isA<AccountUnlinkRecovery>()));
    expect(scene.tab.platform.markers.value, isNull);
  });

  test('a failed first attempt retries on the clock', () async {
    final scene = await _Scene.open();
    scene.server.endAnswers.add(EndAnswer.retry);
    scene.watchRoster();
    await settle();

    await scene.tab.notifier.unlink(scene.review, removePermissions: true);
    await settle();

    expect(scene.server.ended, [_a]);
    expect(scene.tab.account, isA<AccountUnlinkRecovery>());
    expect(scene.tab.timers.waiting, [const Duration(seconds: 2)]);

    scene.tab.timers.fire();
    await settle();

    expect(scene.server.ended, [_a, _a]);
    expect(scene.tab.account, isNot(isA<AccountUnlinkRecovery>()));
  });

  group('recovery', () {
    test('retries follow 2, 4, 8, 16 and 32 seconds, then every 60', () async {
      final scene = await _Scene.open();
      await scene.unlinkAmbiguously();
      // The first refusal is the automatic attempt's; seven more follow.
      scene.server.endAnswers.addAll(List.filled(7, EndAnswer.retry));

      for (var i = 0; i < 7; i++) {
        scene.tab.timers.fire();
        await settle();
      }

      expect(scene.tab.timers.armed, [
        for (final seconds in [2, 4, 8, 16, 32, 60, 60, 60])
          Duration(seconds: seconds),
      ]);
      expect(scene.server.ended, List.filled(8, _a));
      expect(scene.tab.account, isA<AccountUnlinkRecovery>());
    });

    test('focus and online each retry once', () async {
      final scene = await _Scene.open();
      await scene.unlinkAmbiguously();
      scene.server.endAnswers.addAll(List.filled(2, EndAnswer.retry));
      await scene.tab.notifier.recoverUnlink();
      await settle();
      expect(scene.server.ended, [_a, _a]);

      scene.tab.platform.wakeups.focusWindow();
      await settle();
      expect(scene.server.ended, [_a, _a, _a]);

      scene.tab.platform.wakeups.comeOnline();
      await settle();
      expect(scene.server.ended, [_a, _a, _a, _a]);
      expect(scene.tab.account, isNot(isA<AccountUnlinkRecovery>()));
    });

    for (final status in [401, 409]) {
      test('an end answered HTTP $status does not end recovery', () async {
        final scene = await _Scene.open();
        await scene.unlinkAmbiguously();
        scene.server.endAnswers.add(EndAnswer.refused(status));

        await scene.tab.notifier.recoverUnlink();
        await settle();

        expect(scene.tab.account, isA<AccountUnlinkRecovery>());
        expect(scene.tab.platform.markers.value, _a);
        expect(scene.rosterReads, isEmpty);
      });
    }

    test('the viewer check does not leave recovery', () async {
      final scene = await _Scene.open();
      await scene.unlinkAmbiguously();
      scene.server.signIn(_b, name: 'Other Pilot', memberId: '77');

      await scene.tab.notifier.checkViewer();

      expect(scene.tab.account, isA<AccountUnlinkRecovery>());
      expect(scene.tab.session, isNull);
    });
  });

  group('the recovery marker', () {
    test('is written before the unlink is sent', () async {
      final scene = await _Scene.open();
      await scene.unlinkAmbiguously();

      expect(scene.markerWhenSent, [_a]);
      expect(scene.tab.platform.markers.log.first, 'write:$_a');
    });

    test('a failed write means no unlink is sent', () async {
      final scene = await _Scene.open();
      scene.tab.platform.markers.failWrites = true;

      await scene.tab.notifier.unlink(scene.review, removePermissions: true);
      await settle();

      expect(scene.server.to(_unlink), isEmpty);
      expect(scene.markerWhenSent, isEmpty);
      expect(scene.tab.platform.markers.log, ['refused:$_a']);
      expect(scene.tab.shownRef, _a);
      expect(
        scene.tab.account,
        isA<AccountIdle>().having(
          (state) => state.notice,
          'notice',
          AccountNotice.unavailable,
        ),
      );
    });

    test('a definitive unlink result clears it', () async {
      final scene = await _Scene.open();
      scene.server.routes[_unlink] = (_) => json(
        MemberAccountMutation(status: MemberAccountStatus.unlinked).toJson(),
      );

      await scene.tab.notifier.unlink(scene.review, removePermissions: true);
      await settle();

      expect(scene.tab.platform.markers.value, isNull);
      expect(scene.tab.platform.markers.log, ['write:$_a', 'clear']);
      expect(scene.tab.shownRef, _a);
    });
  });
}
