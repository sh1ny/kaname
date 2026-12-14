import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kaname_app/esi_sso/data/connected_account.dart';
import 'package:kaname_app/esi_sso/logic/account.dart';
import 'package:kaname_app/esi_sso/logic/call_log.dart';
import 'package:kaname_app/esi_sso/logic/member_roster.dart';
import 'package:kaname_app/esi_sso/logic/session_gate.dart';
import 'package:kaname_app/esi_sso/logic/sign_in.dart';

import 'package:kaname_app/esi_sso/ui/sign_in_keys.dart';
import 'package:kaname_app/l10n/generated/app_localizations.dart';
import 'package:kaname_client/kaname_client.dart';
import 'package:material_ui/material_ui.dart' show ButtonStyleButton;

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

  Future<void> press(WebAttemptKind kind) => flow.pressWrite(
    kind,
    rig.opener.open(),
    target: kind == WebAttemptKind.permission
        ? (characterId: '456', revision: '2')
        : null,
  );

  /// Focus without settling, for a busy account whose spinner never rests.
  Future<void> focusBusy(WidgetTester tester) async {
    rig.platform.wakeups.focusWindow();
    for (var i = 0; i < 10; i++) {
      await tester.pump();
    }
  }

  Future<void> focus(WidgetTester tester) async {
    rig.platform.wakeups.focusWindow();
    await tester.pumpAndSettle();
  }
}

Future<_Tab> _open(
  WidgetTester tester, {
  void Function(FakeBrowserServer server)? prepare,
  bool account = false,
}) async {
  final rig = GateRig()..server.signIn(_a);
  if (account) {
    rig.server.routes['/api/memberRoster/page'] = (_) => json(
      MemberRosterPage(
        status: MemberRosterStatus.ok,
        accountId: '55',
        characters: [
          MemberCharacter(
            characterId: '2112000001',
            name: 'Aster Vey',
            blocked: false,
          ),
        ],
      ).toJson(),
    );
  }
  prepare?.call(rig.server);
  final harness = await rig.pump(
    tester,
    location: account ? '/settings/account' : '/settings',
  );
  return _Tab(rig, harness);
}

WriteWords? _words(_Tab tab) => switch (tab.state.notice) {
  WriteNotice(:final words) => words,
  _ => null,
};

void main() {
  Future<_Tab> loseViewer(WidgetTester tester, WebAttemptKind kind) async {
    final tab = await _open(tester);
    await tab.press(kind);
    tab.rig.server.cookie = null;
    await tab.focus(tester);
    expect(tab.harness.container.read(gateProvider), isA<GateSignIn>());
    expect(tab.state.attempt, isNotNull);
    return tab;
  }

  testWidgets('A link finishes after another tab signs in', (tester) async {
    final tab = await loseViewer(tester, WebAttemptKind.link);
    final requests = tab.viewerRequests;
    tab.rig.server.signIn(_b, name: 'Other pilot');
    tab.rig.attempts.answerWith(settled('linked'));
    await tab.focus(tester);
    expect(tab.viewerRequests, requests + 1);
    expect(
      tab.harness.container.read(accountProvider).connected?.pilot.name,
      'Other pilot',
    );
    expect(_words(tab), isNull);
    expect(tab.state.attempt, isNull);
  });

  testWidgets('The old outcome was lost', (tester) async {
    final tab = await loseViewer(tester, WebAttemptKind.permission);
    tab.rig.server.viewerDown = true;
    tab.rig.attempts.answerWith(lost());
    await tab.focus(tester);
    expect(tab.harness.container.read(gateProvider), isA<GateUnreachable>());
    expect(tab.state.attempt, isNull);
    tab.rig.server
      ..viewerDown = false
      ..signIn(_b, name: 'New pilot');
    final before = tab.viewerRequests;
    await tab.focus(tester);
    expect(tab.harness.container.read(gateProvider), isA<GateOpen>());
    expect(
      tab.harness.container.read(accountProvider).connected?.pilot.name,
      'New pilot',
    );
    expect(tab.viewerRequests, before + 1);
    expect(_words(tab), isNull);
  });

  testWidgets('No cookie remains', (tester) async {
    final tab = await loseViewer(tester, WebAttemptKind.permission);
    final requests = tab.viewerRequests;
    tab.rig.attempts.answerWith(settled('granted'));
    await tab.focus(tester);
    expect(tab.viewerRequests, requests + 1);
    expect(tab.harness.container.read(gateProvider), isA<GateSignIn>());
    expect(_words(tab), isNull);
  });

  for (final (kind, refusal) in [
    (WebAttemptKind.link, 'notLinked'),
    (WebAttemptKind.permission, 'notGranted'),
  ]) {
    testWidgets('Cancel then sign out hides $refusal from the replacement', (
      tester,
    ) async {
      final tab = await _open(tester);
      await tab.press(kind);
      tab.flow.cancel();
      await tab.harness.container.read(accountProvider.notifier).signOut();
      expect(tab.rig.server.ended, [_a]);
      tab.rig.server.signIn(_b, name: 'Next pilot');
      tab.rig.attempts.answerWith(settled(refusal));
      await tab.focus(tester);
      expect(
        tab.harness.container.read(accountProvider).connected?.pilot.name,
        'Next pilot',
      );
      expect(tab.rig.attempts.completes, hasLength(1));
      expect(tab.state.attempt, isNull);
      expect(_words(tab), isNull);
    });
  }
  testWidgets('Recovery is not a signed-out tab', (tester) async {
    final tab = await _open(tester);
    await tab.press(WebAttemptKind.link);
    tab.rig.server.endAnswers.add(EndAnswer.retry);
    final account = tab.harness.container.read(accountProvider.notifier);
    await account.signOut();
    final count = tab.viewerRequests;
    tab.rig.server.signIn(_b, name: 'Next pilot');
    tab.rig.attempts.answerWith(settled('linked'));
    // A channel message asks for the outcome but does not retry the end
    // request, unlike focusing the window.
    await tab.flow.check();
    await tester.pumpAndSettle();
    expect(tab.viewerRequests, count);
    expect(
      tab.harness.container.read(accountProvider),
      isA<AccountSignOutUnconfirmed>(),
    );
    expect(_words(tab), isNull);
    await account.retrySignOut();
    await tester.pumpAndSettle();
    expect(
      tab.harness.container.read(accountProvider).connected?.pilot.name,
      'Next pilot',
    );
    expect(_words(tab), isNull);
  });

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

  testWidgets('a plain grant keeps the roster pages and an open own history', (
    tester,
  ) async {
    final rosterAfters = <String?>[];
    final logAfters = <Object?>[];
    final tab = await _open(
      tester,
      prepare: (server) {
        server.routes['/api/memberRoster/page'] = (request) async {
          final body = jsonDecode(request.body) as Map<String, Object?>;
          rosterAfters.add(body['after'] as String?);
          return json(
            MemberRosterPage(
              status: MemberRosterStatus.ok,
              accountId: '9007199254740993',
              characters: const [],
              next: 'cursor-${rosterAfters.length}',
            ).toJson(),
          );
        };
        server.routes['/api/esiCallLog/ownRows'] = (request) {
          final body = jsonDecode(request.body) as Map<String, Object?>;
          logAfters.add(body['after']);
          return json({
            '__className__': 'EsiCallLogPage',
            'status': 'ok',
            'rows': <Object?>[],
            'next': {
              '__className__': 'EsiCallLogCursor',
              'id': 'row-${logAfters.length}',
              'recordedAt': DateTime.utc(2026).toIso8601String(),
            },
          });
        };
      },
    );
    final container = tab.harness.container;
    container.listen(memberRosterProvider, (_, _) {});
    container.listen(callLogProvider, (_, _) {});
    await tab.focusBusy(tester);
    await container.read(callLogProvider.notifier).own();
    expect(rosterAfters, [null]);
    expect(logAfters, hasLength(1));
    final before = container.read(accountProvider).connected;

    await tab.press(WebAttemptKind.permission);
    final epoch = tab.epoch;
    final viewers = tab.viewerRequests;
    tab.rig.attempts.answerWith(settled('granted'));
    await tab.focusBusy(tester);
    await tab.focusBusy(tester);

    // The viewer was reloaded, but nothing the views depend on changed.
    expect(tab.epoch, epoch);
    expect(tab.viewerRequests, greaterThan(viewers));
    expect(container.read(accountProvider).connected, isNot(same(before)));
    expect(rosterAfters, [null]);
    expect(logAfters, hasLength(1));
    expect(container.read(memberRosterProvider), isA<MemberRosterReady>());
    expect(container.read(callLogProvider), isA<CallLogOwn>());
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
      // The server cannot tell a revoked source session from a live-session
      // refusal, so a refused link or permission always asks the viewer
      // (design D12).
      if (outcome == 'notLinked' || outcome == 'notGranted') {
        expect(tab.viewerRequests, greaterThan(viewers));
      } else {
        expect(tab.viewerRequests, viewers);
      }
      expect(_words(tab), words);
    });
  }

  testWidgets('a link refused after its session was revoked leaves the old '
      'session', (tester) async {
    final tab = await _open(tester);
    await tab.press(WebAttemptKind.link);
    expect(tab.harness.container.read(accountProvider).connected, isNotNull);

    // The source session ended before the callback: the server refuses.
    tab.rig.server.live.remove(_a);
    tab.rig.server.cookie = null;
    tab.rig.attempts.answerWith(settled('notLinked'));
    await tab.focus(tester);

    expect(tab.harness.container.read(accountProvider).connected, isNull);
    expect(_words(tab), isNull);
  });

  testWidgets('a permission refused after its session was revoked leaves the '
      'old session', (tester) async {
    final tab = await _open(tester);
    await tab.press(WebAttemptKind.permission);
    expect(tab.harness.container.read(accountProvider).connected, isNotNull);

    // The source session ended before the callback: the server refuses.
    tab.rig.server.live.remove(_a);
    tab.rig.server.cookie = null;
    tab.rig.attempts.answerWith(settled('notGranted'));
    await tab.focus(tester);

    expect(tab.harness.container.read(accountProvider).connected, isNull);
    expect(_words(tab), isNull);
  });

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

  testWidgets('words never outlive the session they were made for', (
    tester,
  ) async {
    final tab = await _open(tester);
    await tab.press(WebAttemptKind.link);
    tab.rig.attempts.answerWith(settled('linked'));
    await tab.focus(tester);
    expect(_words(tab), WriteWords.added);

    // Another tab signs in as B. The tab finds it by a focus check.
    tab.rig.server.signIn(_b, name: 'Bo Kaner', characterId: '2112000002');
    await tab.focus(tester);

    expect(tab.harness.container.read(accountProvider).connected, isNotNull);
    expect(tab.state.notice, isNull);
  });

  testWidgets('words are dropped when a call replaces the session', (
    tester,
  ) async {
    final tab = await _open(tester);
    await tab.press(WebAttemptKind.link);
    tab.rig.attempts.answerWith(settled('linked'));
    await tab.focus(tester);
    expect(_words(tab), WriteWords.added);

    // A refused call checks the session and adopts B; the flow is not asked.
    tab.rig.server.signIn(_b, name: 'Bo Kaner', characterId: '2112000002');
    final account = tab.harness.container.read(accountProvider.notifier);
    await account.checkSession(
      tab.harness.container.read(accountProvider).connected!,
    );
    await tester.pumpAndSettle();

    expect(
      tab.harness.container.read(accountProvider).connected?.pilot.name,
      'Bo Kaner',
    );
    expect(tab.state.notice, isNull);
  });

  testWidgets('words are dropped when the epoch moves after they show', (
    tester,
  ) async {
    final tab = await _open(tester);
    await tab.press(WebAttemptKind.link);
    tab.rig.attempts.answerWith(settled('linked'));
    await tab.focus(tester);
    expect(_words(tab), WriteWords.added);

    tab.harness.container.read(membershipEpochProvider.notifier).advance();
    await tester.pumpAndSettle();

    expect(tab.state.notice, isNull);
  });

  testWidgets('a reload that found the account busy runs when it is idle, '
      'and only then says granted', (tester) async {
    final tab = await _open(tester);
    final optIn = Completer<void>();
    tab.rig.server.routes['/auth/esi/opt-in'] = (_) async {
      await optIn.future;
      return json(const <String, Object?>{});
    };
    await tab.press(WebAttemptKind.permission);
    final account = tab.harness.container.read(accountProvider.notifier);
    final saving = account.optIn(true);
    await tester.pump();
    expect(tab.harness.container.read(accountProvider), isA<AccountWorking>());
    final viewers = tab.viewerRequests;

    tab.rig.attempts.answerWith(settled('granted'));
    await tab.focusBusy(tester);

    // The account was busy: nothing was reloaded or announced.
    expect(_words(tab), isNull);
    expect(tab.state.attempt, isNull);

    optIn.complete();
    await saving;
    // Going idle must start the reload without a second focus event.
    await tester.pumpAndSettle();
    expect(tab.viewerRequests, greaterThan(viewers));
    expect(_words(tab), WriteWords.granted);
  });

  for (final failed in [true, false]) {
    final outcome = failed ? 'failed' : 'confirmed';
    testWidgets('An older idle reload cannot replace a newer $outcome reload', (
      tester,
    ) async {
      final tab = await _open(tester);
      final server = tab.rig.server;
      final saving = Completer<void>();
      server.routes['/auth/esi/opt-in'] = (_) async {
        await saving.future;
        return json(const <String, Object?>{});
      };
      await tab.press(failed ? WebAttemptKind.permission : WebAttemptKind.link);
      final busy = tab.harness.container
          .read(accountProvider.notifier)
          .optIn(true);
      tab.rig.attempts.answerWith(settled(failed ? 'granted' : 'linked'));
      await tab.flow.check();
      final arrived = Completer<void>();
      final first = server.holdViewer = Completer<void>();
      server.viewerArrived = arrived.complete;
      saving.complete();
      await busy;
      await arrived.future;
      server
        ..holdViewer = null
        ..viewerArrived = null;
      // A grant keeps the epoch, so it cannot hide stale words from the link.
      await tab.press(failed ? WebAttemptKind.link : WebAttemptKind.permission);
      tab.rig.attempts.answerWith(settled(failed ? 'linked' : 'granted'));
      server.viewerDown = failed;
      await tab.flow.check();
      first.completeError(http.ClientException('lost viewer response'));
      await tester.pumpAndSettle();
      expect(_words(tab), failed ? isNull : WriteWords.granted);
      server.viewerDown = false;
      await tab.focus(tester);
      expect(_words(tab), failed ? WriteWords.added : WriteWords.granted);
    });
  }

  testWidgets('a reload that could not reach the viewer says nothing until '
      'one succeeds', (tester) async {
    final tab = await _open(tester);
    await tab.press(WebAttemptKind.permission);
    // The outcome reads fine; the viewer is unreachable right after.
    tab.rig.server.routes['/auth/esi/complete'] = (request) {
      tab.rig.server.down = true;
      return settled('granted');
    };

    await tab.focus(tester);

    // The holder and permissions are stale, and the outcome is not confirmed.
    expect(_words(tab), isNull);

    tab.rig.server.down = false;
    await tab.focus(tester);

    expect(_words(tab), WriteWords.granted);
  });

  testWidgets('unconfirmed permission while the session is live', (
    tester,
  ) async {
    var rosterReads = 0;
    final tab = await _open(
      tester,
      prepare: (server) {
        server.routes['/api/memberRoster/page'] = (request) async {
          rosterReads++;
          return json(
            MemberRosterPage(
              status: MemberRosterStatus.ok,
              accountId: '9007199254740993',
              characters: const [],
            ).toJson(),
          );
        };
      },
    );
    final container = tab.harness.container;
    container.listen(memberRosterProvider, (_, _) {});
    await tab.focusBusy(tester);
    await tab.press(WebAttemptKind.permission);
    final epoch = tab.epoch;
    final viewers = tab.viewerRequests;
    final reads = rosterReads;

    tab.rig.attempts.answerWith(lost());
    await tab.focusBusy(tester);

    // The epoch moves, so roster cursors and own history are dropped and
    // read again; the viewer request reloads account, holder and permissions.
    expect(tab.epoch, epoch + 1);
    expect(tab.viewerRequests, greaterThan(viewers));
    expect(rosterReads, greaterThan(reads));
    expect(_words(tab), WriteWords.unconfirmed);
    expect(find.byKey(SignInKeys.noticeBar), findsOne);
    expect(
      find.descendant(
        of: find.byKey(SignInKeys.noticeBar),
        matching: find.text(
          lookupAppLocalizations(const Locale('en')).writeUnconfirmed,
        ),
      ),
      findsOne,
    );
  });

  testWidgets('unconfirmed permission after the session was revoked', (
    tester,
  ) async {
    final tab = await _open(tester);
    await tab.press(WebAttemptKind.permission);

    // The callback moved the character to another EVE account, which
    // revoked the starting session, and its held outcome was lost.
    tab.rig.server.live.remove(_a);
    tab.rig.attempts.answerWith(lost());
    await tab.focus(tester);

    expect(tab.harness.container.read(accountProvider).connected, isNull);
    expect(tab.harness.container.read(gateProvider), isA<GateSignIn>());
    expect(find.byKey(SignInKeys.page), findsOne);
    expect(find.byKey(SignInKeys.noticeBar), findsNothing);
    expect(_words(tab), isNull);
  });

  testWidgets('cancelled in the tab, approved on EVE', (tester) async {
    final staleReply = Completer<void>();
    final reads = <String?>[];
    MemberRosterPage page(String id, String? next) => MemberRosterPage(
      status: MemberRosterStatus.ok,
      accountId: '9007199254740993',
      characters: [MemberCharacter(characterId: id, name: id, blocked: false)],
      next: next,
    );
    final tab = await _open(
      tester,
      prepare: (server) {
        server.routes['/api/memberRoster/page'] = (request) async {
          final after =
              (jsonDecode(request.body) as Map<String, Object?>)['after']
                  as String?;
          reads.add(after);
          if (after == 'cursor-1') {
            // The older page, answered only after the refresh.
            await staleReply.future;
            return json(page('stale-row', 'stale-cursor').toJson());
          }
          return json(
            (reads.length == 1
                    ? page('first-row', 'cursor-1')
                    : page('fresh-row', 'fresh-cursor'))
                .toJson(),
          );
        };
      },
    );
    final container = tab.harness.container;
    container.listen(memberRosterProvider, (_, _) {});
    await tab.focusBusy(tester);
    expect(
      container.read(memberRosterProvider),
      isA<MemberRosterReady>().having(
        (state) => state.page.next,
        'next',
        'cursor-1',
      ),
    );

    // An older roster page is in flight.
    unawaited(container.read(memberRosterProvider.notifier).next());
    await tab.focusBusy(tester);
    expect(reads, [null, 'cursor-1']);

    await tab.press(WebAttemptKind.link);
    tab.flow.cancel();
    await tester.pump();
    final epoch = tab.epoch;
    final viewers = tab.viewerRequests;

    // The pilot approves on EVE; the link settles for the same session.
    tab.rig.attempts.answerWith(settled('linked'));
    await tab.focusBusy(tester);
    expect(tab.epoch, epoch + 1);
    expect(tab.viewerRequests, greaterThan(viewers));
    expect(_words(tab), WriteWords.added);

    staleReply.complete();
    await tab.focusBusy(tester);

    final shown = container.read(memberRosterProvider);
    expect(shown, isA<MemberRosterReady>());
    final ready = shown as MemberRosterReady;
    expect(
      [for (final row in ready.page.characters) row.characterId],
      ['fresh-row'],
    );
    expect(ready.page.next, 'fresh-cursor');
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

  testWidgets('a write attempt left over from a lost session does not block '
      'signing in', (tester) async {
    final tab = await _open(tester);
    await tab.press(WebAttemptKind.link);
    expect(tab.state.attempt?.attempt.kind, WebAttemptKind.link);

    // The session ends while the EVE tab is abandoned.
    tab.rig.server
      ..live.clear()
      ..cookie = null;
    await tab.focus(tester);

    expect(tab.harness.container.read(accountProvider).connected, isNull);
    // The old write is not the pending sign-in.
    expect(tab.harness.container.read(gateProvider), isA<GateSignIn>());

    final begins = tab.rig.attempts.begins.length;
    await tab.flow.press(tab.rig.opener.open(), '/');
    await tester.pumpAndSettle();

    expect(tab.rig.attempts.begins, hasLength(begins + 1));
    expect(tab.state.attempt?.attempt.kind, WebAttemptKind.signIn);

    // The old write is still asked about, beside the sign-in.
    final asked = tab.rig.attempts.completes.length;
    await tab.focus(tester);
    expect(tab.rig.attempts.completes.length, asked + 2);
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

  testWidgets('an open own history restarts at its first page after the epoch '
      'moves, and an unopened one stays idle', (tester) async {
    final afters = <Object?>[];
    var generation = 0;
    final tab = await _open(
      tester,
      prepare: (server) {
        server.routes['/api/esiCallLog/ownRows'] = (request) {
          final body = jsonDecode(request.body) as Map<String, Object?>;
          afters.add(body['after']);
          final cursor = {
            '__className__': 'EsiCallLogCursor',
            'id': 'g$generation-${afters.length}',
            'recordedAt': DateTime.utc(2026).toIso8601String(),
          };
          return json({
            '__className__': 'EsiCallLogPage',
            'status': 'ok',
            'rows': <Object?>[],
            'next': cursor,
          });
        };
      },
    );
    final container = tab.harness.container;
    container.listen(callLogProvider, (_, _) {});
    final history = container.read(callLogProvider.notifier);

    // Never opened: an epoch change leaves it idle and asks nothing.
    container.read(membershipEpochProvider.notifier).advance();
    await tab.focusBusy(tester);
    expect(container.read(callLogProvider), isA<CallLogIdle>());
    expect(afters, isEmpty);

    await history.own();
    await history.own(older: true);
    expect(afters, hasLength(2));
    expect(afters.last, isNotNull);

    generation = 1;
    await tab.press(WebAttemptKind.link);
    tab.rig.attempts.answerWith(settled('linked'));
    await tab.focus(tester);
    await tab.focusBusy(tester);

    // Page one again, with no cursor, and the rows are the new ones.
    expect(afters, hasLength(3));
    expect(afters.last, isNull);
    final shown = container.read(callLogProvider);
    expect(shown, isA<CallLogOwn>());
    expect((shown as CallLogOwn).page.next?.id, startsWith('g1-'));
  });

  /// A tab whose own-history route records each request's cursor and holds the
  /// reply of a page-one request while [page] gives a completer.
  Future<_Tab> openHistory(
    WidgetTester tester,
    List<Object?> afters, {
    required int Function() generation,
    required Completer<void>? Function() page,
  }) => _open(
    tester,
    prepare: (server) {
      server.routes['/api/esiCallLog/ownRows'] = (request) async {
        final body = jsonDecode(request.body) as Map<String, Object?>;
        afters.add(body['after']);
        final hold = page();
        if (hold != null && body['after'] == null) await hold.future;
        return json({
          '__className__': 'EsiCallLogPage',
          'status': 'ok',
          'rows': <Object?>[],
          'next': {
            '__className__': 'EsiCallLogCursor',
            'id': 'g${generation()}-${afters.length}',
            'recordedAt': DateTime.utc(2026).toIso8601String(),
          },
        });
      };
    },
  );

  testWidgets('a restart waits for the viewer reply, then shows page one', (
    tester,
  ) async {
    final afters = <Object?>[];
    var generation = 0;
    final tab = await openHistory(
      tester,
      afters,
      generation: () => generation,
      page: () => null,
    );
    final container = tab.harness.container;
    container.listen(callLogProvider, (_, _) {});
    final history = container.read(callLogProvider.notifier);
    await history.own();
    expect(afters, hasLength(1));

    generation = 1;
    await tab.press(WebAttemptKind.link);
    final viewer = tab.rig.server.holdViewer = Completer<void>();
    tab.rig.attempts.answerWith(settled('linked'));
    final epoch = tab.epoch;
    await tab.focusBusy(tester);

    // The epoch moved, but no page is asked for until the viewer answers.
    expect(tab.epoch, epoch + 1);
    expect(afters, hasLength(1));

    viewer.complete();
    await tab.focusBusy(tester);
    await tab.focusBusy(tester);

    expect(afters, hasLength(2));
    expect(afters.last, isNull);
    final shown = container.read(callLogProvider);
    expect(shown, isA<CallLogOwn>());
    expect((shown as CallLogOwn).page.next?.id, startsWith('g1-'));
  });

  testWidgets('a page one reply held past the viewer reply is still shown', (
    tester,
  ) async {
    final afters = <Object?>[];
    var generation = 0;
    Completer<void>? held;
    final tab = await openHistory(
      tester,
      afters,
      generation: () => generation,
      page: () => held,
    );
    final container = tab.harness.container;
    container.listen(callLogProvider, (_, _) {});
    final history = container.read(callLogProvider.notifier);
    await history.own();

    generation = 1;
    held = Completer<void>();
    await tab.press(WebAttemptKind.link);
    tab.rig.attempts.answerWith(settled('linked'));
    await tab.focusBusy(tester);
    await tab.focusBusy(tester);

    // The viewer answered and page one is in flight for the confirmed session.
    expect(afters, hasLength(2));
    expect(container.read(callLogProvider), isA<CallLogLoading>());

    held.complete();
    await tab.focusBusy(tester);

    final shown = container.read(callLogProvider);
    expect(shown, isA<CallLogOwn>());
    expect((shown as CallLogOwn).page.next?.id, startsWith('g1-'));
  });

  testWidgets('Cancel while the outcome is being read still settles it', (
    tester,
  ) async {
    final tab = await _open(tester);
    await tab.press(WebAttemptKind.link);
    final reply = Completer<http.Response>();
    tab.rig.attempts.outcomes.add(() => reply.future);
    final epoch = tab.epoch;

    tab.rig.platform.wakeups.focusWindow();
    await tester.pump();
    expect(tab.rig.attempts.completes, hasLength(1));

    tab.flow.cancel();
    reply.complete(settled('linked'));
    // No further focus: the held reply alone must settle the attempt.
    for (var i = 0; i < 20; i++) {
      await tester.pump();
    }

    expect(tab.rig.attempts.completes, hasLength(1));
    expect(tab.epoch, epoch + 1);
    expect(tab.state.attempt, isNull);
    expect(_words(tab), WriteWords.added);
  });

  testWidgets('a refused permission begin shows the refusal and keeps the '
      'session', (tester) async {
    final tab = await _open(tester);
    tab.rig.attempts.beginStatus = 403;
    final account = tab.harness.container.read(accountProvider).connected;
    final viewers = tab.viewerRequests;
    final epoch = tab.epoch;

    await tab.press(WebAttemptKind.permission);
    await tester.pumpAndSettle();

    expect(_words(tab), WriteWords.notGranted);
    expect(tab.state.attempt, isNull);
    expect(tab.harness.container.read(accountProvider).connected, account);
    expect(tab.viewerRequests, viewers);
    expect(tab.epoch, epoch);
  });

  testWidgets('a late refusal of a press made under another session shows '
      'no notice', (tester) async {
    final tab = await _open(tester);
    tab.rig.attempts.holdBegin = Completer<void>();
    final pressing = tab.press(WebAttemptKind.permission);
    await tester.pump();
    expect(tab.state.starting, isTrue);

    // Another tab's sign-in replaced the cookie, and this tab adopts B.
    tab.rig.server.signIn(_b, name: 'Bo Kaner', characterId: '2112000002');
    await tab.focusBusy(tester);
    expect(
      tab.harness.container.read(accountProvider).connected?.pilot.name,
      'Bo Kaner',
    );

    tab.rig.attempts.beginStatus = 503;
    tab.rig.attempts.holdBegin!.complete();
    await pressing;
    await tester.pumpAndSettle();

    expect(tab.state.notice, isNull);
  });

  testWidgets('a refusal under the shown session records its epoch', (
    tester,
  ) async {
    final tab = await _open(tester);
    tab.rig.attempts.beginStatus = 503;
    final epoch = tab.epoch;

    await tab.press(WebAttemptKind.permission);
    await tester.pumpAndSettle();

    expect(_words(tab), WriteWords.unavailable);
    expect((tab.state.notice! as WriteNotice).epoch, epoch);
  });

  testWidgets('a write attempt left under another session is parked: '
      'Account keeps its buttons and offers no reopen', (tester) async {
    final tab = await _open(tester, account: true);
    await tester.ensureVisible(find.byKey(SignInKeys.addCharacter));
    await tab.press(WebAttemptKind.permission);
    await tester.pumpAndSettle();
    expect(find.byKey(SignInKeys.waiting), findsOne);

    // Another tab's sign-in replaced the cookie; this tab adopts B.
    tab.rig.server.signIn(_b, name: 'Bo Kaner', characterId: '2112000002');
    await tab.focus(tester);
    expect(
      tab.harness.container.read(accountProvider).connected?.pilot.name,
      'Bo Kaner',
    );

    expect(tab.state.attempt, isNull);
    expect(find.byKey(SignInKeys.waiting), findsNothing);
    expect(
      tester
          .widget<ButtonStyleButton>(find.byKey(SignInKeys.addCharacter))
          .onPressed,
      isNotNull,
    );

    // A's outcome is still asked about on the next check, and says nothing
    // under B.
    final asked = tab.rig.attempts.completes.length;
    tab.rig.attempts.answerWith(settled('granted'));
    await tab.focus(tester);
    expect(tab.rig.attempts.completes.length, greaterThan(asked));
    expect(tab.state.notice, isNull);
  });

  testWidgets('a late link of a parked attempt settled while the shown '
      'session is busy still reloads it and resumes its history, with no '
      'notice', (tester) async {
    final afters = <Object?>[];
    var generation = 0;
    final tab = await openHistory(
      tester,
      afters,
      generation: () => generation,
      page: () => null,
    );
    final container = tab.harness.container;
    container.listen(callLogProvider, (_, _) {});
    final optIn = Completer<void>();
    tab.rig.server.routes['/auth/esi/opt-in'] = (_) async {
      await optIn.future;
      return json(const <String, Object?>{});
    };
    await tab.press(WebAttemptKind.link);

    // Another tab's sign-in replaced the cookie; this tab adopts B and opens
    // its history.
    tab.rig.server.signIn(_b, name: 'Bo Kaner', characterId: '2112000002');
    await tab.focus(tester);
    expect(container.read(accountProvider).connected?.pilot.name, 'Bo Kaner');
    await container.read(callLogProvider.notifier).own();
    expect(afters, hasLength(1));

    // B is busy when A's parked link settles.
    final saving = container.read(accountProvider.notifier).optIn(true);
    await tester.pump();
    expect(container.read(accountProvider), isA<AccountWorking>());
    generation = 1;
    tab.rig.attempts.answerWith(settled('linked'));
    await tab.focusBusy(tester);
    expect(afters, hasLength(1));

    optIn.complete();
    await saving;
    await tab.focusBusy(tester);
    await tab.focusBusy(tester);

    // B was reloaded and its open history starts again at page one; A's
    // notice is not shown.
    expect(afters, hasLength(2));
    expect(afters.last, isNull);
    final shown = container.read(callLogProvider);
    expect(shown, isA<CallLogOwn>());
    expect((shown as CallLogOwn).page.next?.id, startsWith('g1-'));
    expect(tab.state.notice, isNull);
  });

  testWidgets('the add-character button opens the tab first', (tester) async {
    final tab = await _open(tester, account: true);
    tab.rig.opener.log.clear();

    await tester.ensureVisible(find.byKey(SignInKeys.addCharacter));
    await tester.tap(find.byKey(SignInKeys.addCharacter));
    await tester.pumpAndSettle();
    expect(tab.rig.opener.log, isEmpty);
    await tester.tap(find.text('Sign in with EVE Online'));
    await tester.pumpAndSettle();

    expect(tab.rig.opener.log, ['open', 'begin', 'navigate']);
    expect(tab.rig.attempts.begins.single['link'], true);
    expect(tab.state.attempt, isNotNull);
    expect(find.byKey(SignInKeys.waiting), findsOne);
    // The button is off while an attempt waits.
    expect(
      tester
          .widget<ButtonStyleButton>(find.byKey(SignInKeys.addCharacter))
          .onPressed,
      isNull,
    );
  });

  testWidgets('the permission button starts a scoped attempt', (tester) async {
    final tab = await _open(
      tester,
      account: true,
      prepare: (server) {
        server.routes['/api/memberRoster/page'] = (_) => json(
          MemberRosterPage(
            status: MemberRosterStatus.ok,
            accountId: '9007199254740993',
            characters: [
              MemberCharacter(characterId: '456', name: 'Alt', blocked: false),
            ],
          ).toJson(),
        );
        server.routes['/auth/esi/character-access'] = (_) => json({
          'characterId': '456',
          'characterName': 'Alt',
          'blocked': false,
          'phase': 'unassigned',
          'generation': '0',
          'revision': '2',
          'policy': 'optional',
          'permission': 'none',
          'canAllow': true,
          'canRead': false,
          'canMove': false,
          'canRemove': false,
        });
      },
    );
    for (final label in ['Details', 'Allow', 'Allow on EVE Online']) {
      final button = find.text(label);
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
    }
    expect(tab.rig.attempts.begins.single, containsPair('characterId', '456'));
    expect(
      tab.rig.attempts.begins.single,
      containsPair('permission', 'skills'),
    );
    expect(tab.rig.opener.windows, hasLength(1));
    expect(tab.rig.opener.log, ['open', 'begin', 'navigate']);
    expect(find.textContaining('Approve as Alt'), findsOneWidget);
    await tester.tap(find.text('Cancel').last);
    await tester.pumpAndSettle();
    tab.rig.attempts.answerWith(settled('granted'));
    await tab.focus(tester);
    expect(find.textContaining('Kaname may now read'), findsNothing);
    expect(
      tab.rig.server.to('/auth/esi/character-access').length,
      greaterThan(1),
    );
  });
}
