import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kaname_app/access_control/logic/access_visibility.dart';
import 'package:kaname_app/access_control/logic/connected_access.dart';
import 'package:kaname_app/access_control/logic/corp.dart';
import 'package:kaname_app/esi_sso/data/account_types.dart';
import 'package:kaname_app/esi_sso/data/credential_client.dart';
import 'package:kaname_app/esi_sso/data/session_credential.dart';
import 'package:kaname_app/esi_sso/logic/account.dart';
import 'package:kaname_app/esi_sso/logic/call_log.dart';
import 'package:kaname_app/esi_sso/logic/member_roster.dart';
import 'package:kaname_app/static_data/data/admin_client.dart';
import 'package:kaname_app/static_data/data/rpc_call.dart';
import 'package:kaname_client/kaname_client.dart';

import 'support/web_session_support.dart';

final _a = refOf('a');
final _b = refOf('b');
const _roster = '/api/memberRoster/page';
const _main = '/api/memberAccount/makeMain';
const _history = '/api/esiCallLog/ownRows';
const _summary = '/api/accessControl/summary';
const _archive = '/api/accessControl/groupArchive';

/// Answers with [status] and the body a refused generated call carries.
http.Response _refusal(int status) =>
    json({'status': 'authenticationFailed'}, status);

/// A protected call answers only for the session its header names, and for
/// that session only while the cookie still holds it.
void _protect(
  FakeBrowserServer server,
  String path,
  Object? Function(String ref) body,
) {
  server.routes[path] = (request) {
    final named = request.headers[sessionRefHeader];
    return named != null && server.live.containsKey(named)
        ? json(body(named))
        : _refusal(401);
  };
}

AccessSummary _summaryFor(String memberId) => AccessSummary(
  status: AccessStatus.ok,
  accountId: memberId,
  capabilityIds: [accessAdminPermission],
  managesGroups: true,
  groupProtocol: 1,
  ordinaryCapabilities: [],
);

/// One protected call a tab makes, and what it shows when that call is
/// refused.
typedef _Caller = ({
  String label,
  String path,
  Future<void> Function(WebTab tab) run,
  bool Function(WebTab tab) showsRefusal,
});

final _callers = <_Caller>[
  (
    label: 'skills read',
    path: '/auth/esi/skills',
    run: (tab) => tab.notifier.readSkills(solo: false),
    showsRefusal: (tab) => switch (tab.account) {
      AccountIdle(:final notice) => notice == AccountNotice.blocked,
      _ => false,
    },
  ),
  (
    label: 'opt-in mutation',
    path: '/auth/esi/opt-in',
    run: (tab) => tab.notifier.optIn(true),
    showsRefusal: (tab) => switch (tab.account) {
      AccountIdle(:final notice) => notice == AccountNotice.blocked,
      _ => false,
    },
  ),
  (
    label: 'roster read',
    path: _roster,
    run: (tab) async {
      tab.container.listen(memberRosterProvider, (_, _) {});
      await settle();
    },
    showsRefusal: (tab) => switch (tab.container.read(memberRosterProvider)) {
      MemberRosterFailed(:final status) => status == MemberRosterStatus.denied,
      _ => false,
    },
  ),
  (
    label: 'make-main mutation',
    path: _main,
    run: (tab) => tab.notifier.makeMain('2112000002'),
    showsRefusal: (tab) => switch (tab.account) {
      AccountIdle(:final notice) => notice == AccountNotice.memberRefused,
      _ => false,
    },
  ),
  (
    label: 'call log read',
    path: _history,
    run: (tab) => tab.container.read(callLogProvider.notifier).own(),
    showsRefusal: (tab) => tab.container.read(callLogProvider) is CallLogFailed,
  ),
  (
    label: 'access summary read',
    path: _summary,
    run: (tab) =>
        tab.container.read(connectedAccessProvider.notifier).refresh(),
    showsRefusal: (tab) =>
        tab.container.read(connectedAccessProvider) is AccessUnavailable,
  ),
  (
    label: 'access write',
    path: _archive,
    run: (tab) async {
      final container = tab.container;
      container
          .read(connectedAccessVisibilityProvider.notifier)
          .show('/corp/access?group=8');
      await container.read(connectedAccessProvider.notifier).refresh();
      final loaded = Completer<CorpView>();
      final sub = container.listen(corpProvider, (_, view) {
        if (!loaded.isCompleted && !view.groups.loading) loaded.complete(view);
      });
      try {
        final version = (await loaded.future).revision;
        expect(version, '0');
        await container
            .read(corpProvider.notifier)
            .send(
              (api) => api.groupArchive('8', version!),
              archive: true,
              resume: (_, _) => fail('A refused write must not be resumed.'),
            );
      } finally {
        sub.close();
      }
    },
    showsRefusal: (tab) =>
        tab.container.read(connectedAccessProvider) is AccessUnavailable,
  ),
];

/// Opens a tab showing session A, with its protected routes answering for the
/// session each call names.
Future<WebTab> _open() async {
  final server = FakeBrowserServer()..signIn(_a);
  _protect(
    server,
    _summary,
    (ref) => _summaryFor(server.live[ref]!.memberId).toJson(),
  );
  _protect(
    server,
    '/api/accessControl/groupIndex',
    (_) => {
      'status': 'ok',
      'admin': true,
      'revision': '0',
      'groups': [
        {
          'id': '8',
          'label': 'Test',
          'memberCount': 0,
          'managerCount': 0,
          'isProtected': false,
          'grants': <String>[],
        },
      ],
    },
  );
  _protect(
    server,
    '/api/accessControl/groupPeople',
    (_) => {
      'status': 'ok',
      'admin': true,
      'revision': '0',
      'people': <Object?>[],
    },
  );
  final tab = await WebTab.open(server);
  expect(tab.shownRef, _a);
  return tab;
}

void main() {
  group('the generated client factory', () {
    final base = webServerBase;

    test('a cookie credential sets cookieAuth, no auth header, and names '
        'its session', () async {
      final server = FakeBrowserServer()..signIn(_a);
      server.routes[_history] = (_) =>
          json({'status': 'ok', 'rows': <Object?>[]});
      final platform = FakeWebPlatform(server);
      final client = KanameClientFactory(web: platform)
          .build(base, BrowserCookieCredential(_a));
      addTearDown(client.close);

      await client.esiCallLog.ownRows(null);

      expect(platform.enabled, [same(client)]);
      expect(platform.generatedFor, [_a]);
      expect(client.authKeyProvider, isNull);
      final sent = server.to(_history).single;
      expect(sent.headers.containsKey('authorization'), isFalse);
      expect(sent.headers[sessionRefHeader], _a);
    });

    test('a bearer sets authKeyProvider, enables no cookies and names no '
        'session', () async {
      final server = FakeBrowserServer();
      server.routes[_history] = (_) =>
          json({'status': 'ok', 'rows': <Object?>[]});
      final platform = FakeWebPlatform(server);
      final client = KanameClientFactory(web: platform).build(
        base,
        const BearerCredential('token-1'),
        httpClient: MockClient(server.handle),
      );
      addTearDown(client.close);

      await client.esiCallLog.ownRows(null);

      expect(platform.enabled, isEmpty);
      expect(platform.generatedFor, isEmpty);
      expect(client.authKeyProvider, isA<KanameRpcBearer>());
      final sent = server.to(_history).single;
      expect(sent.headers['authorization'], 'Bearer token-1');
      expect(sent.headers.containsKey(sessionRefHeader), isFalse);
    });

    test('a public client carries no credential', () {
      final client = const KanameClientFactory().build(base, null);
      addTearDown(client.close);

      expect(client.authKeyProvider, isNull);
    });

    test('a cookie credential cannot be built without the browser', () {
      expect(
        () => const KanameClientFactory().build(
          base,
          BrowserCookieCredential(_a),
        ),
        throwsStateError,
      );
    });
  });

  group('refusals of every caller', () {
    for (final caller in _callers) {
      for (final status in [409, 401]) {
        test('${caller.label}: HTTP $status checks the session and adopts '
            'what the viewer shows', () async {
          final tab = await _open();
          tab.server.signIn(_b, name: 'Other Pilot', memberId: '77');
          tab.server.routes[caller.path] = (_) => _refusal(status);
          final before = tab.viewerChecks;

          await caller.run(tab);
          await settle();

          expect(tab.viewerChecks, greaterThan(before));
          expect(tab.shownRef, _b);
          expect(tab.session!.pilot.name, 'Other Pilot');
        });

        test('${caller.label}: HTTP $status with no session signs the tab '
            'out', () async {
          final tab = await _open();
          tab.server.cookie = null;
          tab.server.routes[caller.path] = (_) => _refusal(status);

          await caller.run(tab);
          await settle();

          expect(tab.session, isNull);
          expect(tab.account, isA<AccountIdle>());
        });
      }

      test(
        '${caller.label}: HTTP 403 is a refusal and keeps the session',
        () async {
          final tab = await _open();
          tab.server.routes[caller.path] = (_) => _refusal(403);
          final before = tab.viewerChecks;

          await caller.run(tab);
          await settle();

          expect(tab.viewerChecks, before);
          expect(tab.shownRef, _a);
          expect(caller.showsRefusal(tab), isTrue);
        },
      );

      test(
        '${caller.label}: a late refusal cannot undo a newer session',
        () async {
          final tab = await _open();
          final reply = Completer<void>();
          // Only the first call, made for the old session, is held.
          final held = Completer<void>();
          tab.server.routes[caller.path] = (request) async {
            if (held.isCompleted) return json(const <String, Object?>{});
            expect(request.headers[sessionRefHeader], _a);
            held.complete();
            await reply.future;
            return _refusal(401);
          };

          final call = caller.run(tab);
          await Future.any([
            held.future,
            call.then((_) => fail('The request never reached ${caller.path}')),
          ]);
          tab.server.signIn(_b, name: 'Other Pilot', memberId: '77');
          await tab.notifier.checkSession(tab.session!);
          expect(tab.shownRef, _b);
          final before = tab.viewerChecks;
          reply.complete();
          await call;
          await settle();

          expect(tab.viewerChecks, before);
          expect(tab.shownRef, _b);
        },
      );
    }

    test('static-data admin sends map 409 and 401 to a session check and '
        '403 to a refusal', () async {
      final server = FakeBrowserServer()..signIn(_a);
      final admin = ClientStaticDataAdmin(
        webServerBase,
        factory: KanameClientFactory(web: FakeWebPlatform(server)),
      );
      final credential = BrowserCookieCredential(_a);
      final sends = <RpcCall<AdminAnswer> Function()>[
        () => admin.updateNow(credential, 'op-1'),
        () => admin.rollBack(credential, 'op-2', 1),
      ];
      const paths = [
        '/api/staticDataAdmin/updateNow',
        '/api/staticDataAdmin/rollBack',
      ];
      for (final (index, send) in sends.indexed) {
        for (final (status, refusal) in [
          (409, SessionRefusal.checkSession),
          (401, SessionRefusal.checkSession),
          (403, SessionRefusal.capability),
        ]) {
          server.routes[paths[index]] = (_) => _refusal(status);

          final result = await send().answer;

          expect(result, isA<RpcUnanswered<AdminAnswer>>());
          expect((result as RpcUnanswered<AdminAnswer>).refusal, refusal);
        }
      }
    });
  });

  test('another tab signs in as someone else', () async {
    final server = FakeBrowserServer()..signIn(_a);
    final seen = <String?>[];
    server.routes[_roster] = (request) {
      final named = request.headers[sessionRefHeader];
      seen.add(named);
      if (named != server.cookie) return _refusal(401);
      return json(
        MemberRosterPage(
          status: MemberRosterStatus.ok,
          accountId: server.live[named]!.memberId,
          characters: [],
        ).toJson(),
      );
    };
    final tab = await WebTab.open(server);
    expect(tab.shownRef, _a);
    server.signIn(_b, name: 'Other Pilot', memberId: '77');

    tab.container.listen(memberRosterProvider, (_, _) {});
    await settle();

    expect(seen, [_a, _b]);
    expect(tab.shownRef, _b);
    final roster = tab.container.read(memberRosterProvider);
    expect(roster, isA<MemberRosterReady>());
    expect((roster as MemberRosterReady).page.accountId, '77');
  });

  test('signing out after another tab signed in', () async {
    final tab = await _open();
    tab.server.signIn(_b, name: 'Other Pilot', memberId: '77');

    await tab.notifier.signOut();

    expect(tab.server.ended, [_a]);
    expect(tab.server.live.keys, [_b]);
    expect(tab.server.cookie, _b);
    expect(tab.shownRef, _b);
    final end = tab.server.to('/auth/esi/session/end').single;
    expect(end.headers.containsKey('authorization'), isFalse);
    expect(end.headers[authModeHeader], authModeCookie);
  });

  test('a capability refusal', () async {
    final tab = await _open();
    tab.server.routes['/auth/esi/skills'] = (_) => _refusal(403);
    final before = tab.viewerChecks;

    await tab.notifier.readSkills(solo: false);

    expect(tab.viewerChecks, before);
    expect(tab.shownRef, _a);
    expect(
      tab.account,
      isA<AccountIdle>().having(
        (state) => state.notice,
        'notice',
        AccountNotice.blocked,
      ),
    );
  });

  group('sign-out', () {
    test('the server cannot be reached', () async {
      final tab = await _open();
      tab.server.endAnswers.add(EndAnswer.retry);

      await tab.notifier.signOut();

      expect(
        tab.account,
        isA<AccountSignOutUnconfirmed>()
            .having((state) => state.sessionRef, 'sessionRef', _a)
            .having((state) => state.sending, 'sending', isFalse),
      );
      expect(tab.session, isNull);
      // A viewer check, as a focus does, must not sign the tab back in.
      await tab.notifier.checkViewer();
      expect(tab.account, isA<AccountSignOutUnconfirmed>());
      expect(tab.session, isNull);
      expect(tab.timers.waiting, [const Duration(seconds: 2)]);
    });

    test('retries follow 2, 4, 8, 16 and 32 seconds, then every 60', () async {
      final tab = await _open();
      tab.server.endAnswers.addAll(List.filled(8, EndAnswer.retry));

      await tab.notifier.signOut();
      for (var i = 0; i < 7; i++) {
        tab.timers.fire();
        await settle();
      }

      expect(tab.timers.armed, [
        for (final seconds in [2, 4, 8, 16, 32, 60, 60, 60])
          Duration(seconds: seconds),
      ]);
      expect(tab.server.ended, List.filled(8, _a));
      expect(tab.account, isA<AccountSignOutUnconfirmed>());
    });

    test('focus, online and the button each retry once', () async {
      final tab = await _open();
      tab.server.endAnswers.addAll(List.filled(3, EndAnswer.retry));
      await tab.notifier.signOut();
      expect(tab.server.ended, [_a]);

      tab.platform.wakeups.focusWindow();
      await settle();
      expect(tab.server.ended, [_a, _a]);

      tab.platform.wakeups.comeOnline();
      await settle();
      expect(tab.server.ended, [_a, _a, _a]);

      await tab.notifier.retrySignOut();
      expect(tab.server.ended, [_a, _a, _a, _a]);
      expect(tab.account, isNot(isA<AccountSignOutUnconfirmed>()));
    });

    test('a second press while sending sends nothing more', () async {
      final tab = await _open();
      final hold = Completer<void>();
      tab.server.endAnswers.add(EndAnswer.ended.held(hold));

      final first = tab.notifier.signOut();
      await settle();
      await tab.notifier.signOut();
      expect(tab.server.ended, [_a]);

      hold.complete();
      await first;
    });

    test('a retry is confirmed', () async {
      final tab = await _open();
      tab.server.endAnswers.add(EndAnswer.retry);
      await tab.notifier.signOut();

      await tab.notifier.retrySignOut();

      expect(tab.server.live, isEmpty);
      expect(tab.session, isNull);
      expect(
        tab.account,
        isA<AccountIdle>().having(
          (state) => state.notice,
          'notice',
          AccountNotice.none,
        ),
      );
      expect(tab.timers.waiting, isEmpty);
    });

    test(
      'the first sign-out ended the session but its reply was lost',
      () async {
        final tab = await _open();
        tab.server.endAnswers.add(EndAnswer.lost);
        await tab.notifier.signOut();
        expect(tab.account, isA<AccountSignOutUnconfirmed>());
        expect(tab.server.live, isEmpty);
        expect(tab.server.cookie, isNull);

        await tab.notifier.retrySignOut();

        expect(tab.server.ended, [_a, _a]);
        expect(tab.session, isNull);
        expect(
          tab.account,
          isA<AccountIdle>().having(
            (state) => state.notice,
            'notice',
            AccountNotice.none,
          ),
        );
      },
    );

    test('another tab signed in before the retry', () async {
      final tab = await _open();
      tab.server.endAnswers.add(EndAnswer.lost);
      await tab.notifier.signOut();
      tab.server.signIn(_b, name: 'Other Pilot', memberId: '77');

      await tab.notifier.retrySignOut();

      expect(tab.server.ended, [_a, _a]);
      expect(tab.server.live.keys, [_b]);
      expect(tab.server.cookie, _b);
      expect(tab.shownRef, _b);
    });

    test("a late sign-out reply in another tab's sign-in", () async {
      final server = FakeBrowserServer()..signIn(_a);
      final statuses = <String?, List<int>>{};
      _protect(server, _roster, (_) => <String, Object?>{});
      final protectedRoster = server.routes[_roster]!;
      server.routes[_roster] = (request) async {
        // The server answers only while the cookie carries the named session.
        final named = request.headers[sessionRefHeader];
        final reply = named == server.cookie
            ? await protectedRoster(request)
            : _refusal(401);
        (statuses[request.headers[sessionRefHeader]] ??= []).add(
          reply.statusCode,
        );
        return reply;
      };
      final first = await WebTab.open(server);
      final second = await WebTab.open(server);
      final reply = Completer<void>();
      server.endAnswers.add(EndAnswer.ended.held(reply));

      // The first tab's sign-out reaches the server carrying cookie A.
      final signOut = first.notifier.signOut();
      await settle();
      expect(server.ended, [_a]);

      // Another sign-in in the browser sets cookie B, and the second tab,
      // which showed A, adopts B before the reply comes back.
      server.signIn(_b, name: 'Other Pilot', memberId: '77');
      await second.notifier.checkViewer();
      expect(second.shownRef, _b);

      // The late reply is for a request that carried A, so it clears the
      // browser's cookie, which now names B.
      reply.complete();
      await signOut;
      expect(server.cookie, isNull);
      expect(server.live.keys, [_b]);

      // The second tab's next protected call names B with no cookie behind
      // it: it is refused, and the tab returns to sign-in.
      second.container.listen(memberRosterProvider, (_, _) {});
      await settle();
      expect(statuses[_b], [401]);
      expect(statuses.containsKey(_a), isFalse);
      expect(second.session, isNull);
      expect(second.account, isA<AccountIdle>());
      expect(first.session, isNull);
    });
  });
}
