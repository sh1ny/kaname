import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jose/jose.dart';
import 'package:kaname_esi_sso/kaname_esi_sso.dart';
import 'package:kaname_server/src/esi/esi_call_log_store.dart';
import 'package:kaname_server/src/esi/member_accounts.dart';
import 'package:kaname_server/src/esi/sso_route.dart';
import 'package:kaname_server/src/esi/sso_sessions.dart';
import 'package:kaname_server/src/generated/protocol.dart';
import 'package:kaname_server/src/network/trusted_proxies.dart';
import 'package:kaname_server/src/privacy/privacy_scope.dart';
import 'package:serverpod/serverpod.dart';
import 'package:test/test.dart';

import '../support/account_change.dart';
import '../support/in_process_pod.dart';
import '../support/observe_postgres_lock.dart';
import '../support/observed_database_session.dart';
import '../support/test_access.dart';
import '../support/unlink_snapshot.dart';

const _origin = 'https://kaname.test';
const _cookieName = '__Host-kaname-session';
const _marker = 'x-serverpod-auth-mode';
const _hangGuard = Timeout(Duration(minutes: 3));
final _now = DateTime.utc(2026, 12, 9, 10);

typedef _Pilot = ({int accountId, int character, String bearer, String ref});
typedef _Reply = ({int status, Map<String, List<String>> headers, String body});

void main() {
  late InProcessPod pod;
  late SsoSessions sessions;
  late SsoRoute route;
  late CcpJwtVerifier verifier;
  late int opened;
  late Session Function(Session)? wrapNext;
  final key = JsonWebKey.generate('RS256', keyBitLength: 2048);
  final client = HttpClient();

  setUpAll(() => addTearDown(() => client.close(force: true)));

  setUp(() async {
    opened = 0;
    wrapNext = null;
    final upstream = MockClient((_) async => http.Response('unused', 500));
    addTearDown(upstream.close);
    final oauth = CcpOAuth(upstream, now: () => _now);
    verifier = CcpJwtVerifier(
      now: () => _now,
      loadKeys: () async => [
        {
          'kty': 'RSA',
          'kid': 'end-test',
          'use': 'sig',
          'alg': 'RS256',
          'e': (key.toJson()['e'] as String).replaceAll('=', ''),
          'n': (key.toJson()['n'] as String).replaceAll('=', ''),
        },
      ],
    );
    sessions = SsoSessions(now: () => _now);
    late final InProcessPod started;
    route = SsoRoute(
      registration: CcpConfidential(
        'fixture-app',
        Uri.parse('$_origin/auth/esi/callback'),
        'fixture-secret',
      ),
      allowLocalHttp: false,
      trustedProxies: TrustedProxies.parse('127.0.0.1,::1'),
      oauth: oauth,
      verifier: verifier,
      sessions: sessions,
      now: () => _now,
      withSession: <T>(Future<T> Function(Session) action) {
        opened++;
        return started.pod.withSession<T>((session) {
          final wrap = wrapNext;
          wrapNext = null;
          return withPostgresWaitBarrier(
            () => action(wrap == null ? session : wrap(session)),
          );
        }, enableLogging: false);
      },
    );
    started = pod = await InProcessPod.start(middleware: [route.middleware]);
    sessions.bind(pod.pod);
    bindTestAccess(pod.pod);
    addTearDown(pod.stop);
  });

  Future<CcpVerifiedIdentity> claims(int id, {String owner = 'owner'}) async {
    final signer = JsonWebSignatureBuilder()
      ..stringContent = jsonEncode({
        'iss': 'login.eveonline.com',
        'aud': ['fixture-app', 'EVE Online'],
        'sub': 'CHARACTER:EVE:$id',
        'name': 'Pilot $id',
        'owner': owner,
        'exp':
            _now.add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000,
      })
      ..addRecipient(
        JsonWebKey.fromJson({...key.toJson(), 'kid': 'end-test'}),
        algorithm: 'RS256',
      );
    return await verifier.verify(
      signer.build().toCompactSerialization(),
      clientId: 'fixture-app',
    ) as CcpVerifiedIdentity;
  }

  Map<String, List<String>> baseHeaders({String? cookie}) => {
    'x-forwarded-proto': ['https'],
    'x-forwarded-host': ['kaname.test'],
    'x-forwarded-for': ['192.0.2.1'],
    'origin': [_origin],
    'content-type': ['application/json'],
    _marker: ['cookie'],
    'cookie': ?(cookie == null ? null : [cookie]),
  };

  Future<_Reply> send(
    String path, {
    String method = 'POST',
    required String body,
    required Map<String, List<String>> headers,
  }) async {
    final request = await client.openUrl(
      method,
      Uri.parse('${pod.baseUrl}auth/esi/$path'),
    );
    for (final MapEntry(:key, :value) in headers.entries) {
      for (final each in value) {
        request.headers.add(key, each);
      }
    }
    final bytes = utf8.encode(body);
    request.contentLength = bytes.length;
    request.add(bytes);
    final response = await request.close();
    final text = await utf8.decoder.bind(response).join();
    final seen = <String, List<String>>{};
    response.headers.forEach((name, values) => seen[name] = values);
    return (status: response.statusCode, headers: seen, body: text);
  }

  Future<_Reply> end(
    Object? ref, {
    String? cookie,
    String? rawBody,
    void Function(Map<String, List<String>>)? tune,
  }) {
    final headers = baseHeaders(cookie: cookie);
    tune?.call(headers);
    return send(
      'session/end',
      body: rawBody ?? jsonEncode({'sessionRef': ref}),
      headers: headers,
    );
  }

  Future<_Pilot> signIn(int id, {String owner = 'owner'}) async {
    final identity = await claims(id, owner: owner);
    final reply = await pod.pod.withSession(
      (s) => sessions.signIn(
        s,
        identity,
        identity.expiresAt,
        sessions.registerBrowserAttempt(),
      ),
      enableLogging: false,
    );
    final bearer = reply!['session']! as String;
    final viewer = await send(
      'viewer',
      body: '{}',
      headers: {
        ...baseHeaders(),
        'authorization': ['Bearer $bearer'],
      }..remove(_marker),
    );
    expect(viewer.status, 200);
    final fields = jsonDecode(viewer.body) as Map<String, Object?>;
    return (
      accountId: int.parse(reply['memberId']! as String),
      character: id,
      bearer: bearer,
      ref: fields['sessionRef']! as String,
    );
  }

  Future<int> viewerStatus(_Pilot pilot) async => (await send(
    'viewer',
    body: '{}',
    headers: {
      ...baseHeaders(),
      'authorization': ['Bearer ${pilot.bearer}'],
    }..remove(_marker),
  )).status;

  Future<List<List<Object?>>> rows() => pod.pod.withSession(
    (s) async => [
      for (final row in await s.db.unsafeQuery(
        'SELECT digest, ref FROM esi_session ORDER BY id',
      ))
        row.toList(),
    ],
    enableLogging: false,
  );

  Future<void> link(_Pilot pilot, int id) async {
    final identity = await claims(id);
    final linked = await pod.pod.withSession(
      (s) async => linkOf(
        linkAs(
          MemberAccounts(sessions, EsiCallLogStore()),
          s,
          await _actorOf(s, pilot),
          identity,
          _now.add(const Duration(minutes: 5)),
          () => _now,
          sessions.registerBrowserAttempt(),
        ),
      ),
      enableLogging: false,
    );
    expect(linked, isA<Linked>());
  }

  String cookieOf(_Pilot pilot) => '$_cookieName=${pilot.bearer}';

  Map<String, Object?> decode(_Reply reply) =>
      jsonDecode(reply.body) as Map<String, Object?>;

  group('Given a proven key whose proof has lapsed', () {
    test('when a link completes then it is refused before any work and '
        'nothing is linked (design D14)', () async {
      final main = await signIn(410);
      final identity = await claims(411);
      final result = await pod.pod.withSession(
        (s) async => linkAs(
          MemberAccounts(sessions, EsiCallLogStore()),
          s,
          await _actorOf(s, main),
          identity,
          _now.add(const Duration(hours: 2)),
          () => identity.expiresAt,
          sessions.registerBrowserAttempt(),
        ),
        enableLogging: false,
      );
      expect(result, isA<ChangeRefused<MemberLinkResult>>());
      final linked = await pod.pod.withSession(
        (s) => SsoIdentityRow.db.findFirstRow(
          s,
          where: (t) => t.characterId.equals(411),
        ),
        enableLogging: false,
      );
      expect(linked, isNull);
    });
  });

  group('Given sessions signed in through the sign-in write', () {
    test(
      'when a session is created then its reference is stored and shown',
      () async {
        final pilot = await signIn(410);
        expect(pilot.ref, matches(RegExp(r'^[0-9a-f]{32}$')));
        final stored = await rows();
        expect(stored.single[1], pilot.ref);
        expect(ssoSessionRef(stored.single[0]! as String), pilot.ref);
      },
      timeout: _hangGuard,
    );

    test('when rows keep a NULL ref then they still work by bearer and index only non-NULL refs', () async {
      final a = await signIn(410, owner: 'a');
      final b = await signIn(411, owner: 'b');
      await pod.pod.withSession(
        (s) => s.db.unsafeExecute('UPDATE esi_session SET ref = NULL'),
        enableLogging: false,
      );
      expect(await viewerStatus(a), 200);
      expect(await viewerStatus(b), 200);
      final duplicate = pod.pod.withSession(
        (s) => s.db.unsafeExecute("UPDATE esi_session SET ref = '${'a' * 32}'"),
        enableLogging: false,
      );
      await expectLater(duplicate, throwsA(isA<Exception>()));
    }, timeout: _hangGuard);

    test('the pilot signs out', () async {
      final pilot = await signIn(410);
      final reply = await end(pilot.ref, cookie: cookieOf(pilot));
      expect(reply.status, 200);
      expect(decode(reply), {'status': 'ended'});
      final cleared = reply.headers['set-cookie']!.single;
      expect(cleared, startsWith('$_cookieName=;'));
      expect(cleared, contains('Max-Age=0'));
      expect(cleared, contains('Secure'));
      expect(cleared, contains('HttpOnly'));
      expect(cleared, contains('SameSite=Strict'));
      expect(cleared, contains('Path=/'));
      expect(await rows(), isEmpty);
      expect(await viewerStatus(pilot), 401);
    }, timeout: _hangGuard);

    test(
      'when the cookie names another session then only the old one ends',
      () async {
        final old = await signIn(410);
        final replacement = await signIn(410);
        final reply = await end(old.ref, cookie: cookieOf(replacement));
        expect(reply.status, 200);
        expect(decode(reply), {'status': 'ended'});
        expect(reply.headers['set-cookie'], isNull);
        expect(await viewerStatus(old), 401);
        expect(await viewerStatus(replacement), 200);
      },
      timeout: _hangGuard,
    );

    test(
      'when the cookie value is malformed or repeated then none is cleared',
      () async {
        final pilot = await signIn(410);
        final reply = await end(pilot.ref, cookie: '$_cookieName=short');
        expect(reply.status, 200);
        expect(reply.headers['set-cookie'], isNull);
        final other = await signIn(411, owner: 'b');
        final twice = await end(
          other.ref,
          cookie: '${cookieOf(other)}; ${cookieOf(other)}',
        );
        expect(twice.status, 200);
        expect(twice.headers['set-cookie'], isNull);
      },
      timeout: _hangGuard,
    );

    test('web recovery with no cookie', () async {
      final main = await signIn(410);
      await link(main, 411);
      final actor = await pod.pod.withSession(
        (s) => _actorOf(s, main),
        enableLogging: false,
      );
      final reply = await end(main.ref);
      expect(reply.status, 200);
      expect(decode(reply), {'status': 'ended'});
      expect(reply.headers['set-cookie'], isNull);
      final arriving = await pod.pod.withSession(
        (s) async => statusOf(
          MemberAccounts(
            sessions,
            EsiCallLogStore(),
          ).unlink(s, byId(actor), 411, await keepAccess(s, 411)),
        ),
        enableLogging: false,
      );
      expect(arriving, MemberAccountStatus.denied);
    }, timeout: _hangGuard);

    test('when a reference matches no row then the reply is ended', () async {
      final pilot = await signIn(410);
      final reply = await end('0' * 32);
      expect(reply.status, 200);
      expect(decode(reply), {'status': 'ended'});
      expect(await rows(), hasLength(1));
      expect(await viewerStatus(pilot), 200);
    }, timeout: _hangGuard);

    test(
      'when a valid reference arrives then only its row is deleted',
      () async {
        final a = await signIn(410, owner: 'a');
        final b = await signIn(411, owner: 'b');
        final c = await signIn(412, owner: 'c');
        expect((await end(b.ref)).status, 200);
        expect(await viewerStatus(a), 200);
        expect(await viewerStatus(b), 401);
        expect(await viewerStatus(c), 200);
        expect(await rows(), hasLength(2));
      },
      timeout: _hangGuard,
    );

    test(
      'when several live legacy rows have a NULL ref then they all survive',
      () async {
        final pilots = [
          for (var i = 0; i < 3; i++) await signIn(410 + i, owner: 'o$i'),
        ];
        await pod.pod.withSession(
          (s) => s.db.unsafeExecute('UPDATE esi_session SET ref = NULL'),
          enableLogging: false,
        );
        final reply = await end('f' * 32);
        expect(decode(reply), {'status': 'ended'});
        expect(await rows(), hasLength(3));
        for (final pilot in pilots) {
          expect(await viewerStatus(pilot), 200);
        }
      },
      timeout: _hangGuard,
    );
  });

  group('Given a body the route must refuse before any query', () {
    final good = 'a' * 32;
    final bodies = <String, String>{
      'empty body': '',
      'not an object': '[]',
      'missing field': '{}',
      'empty reference': '{"sessionRef":""}',
      'null reference': '{"sessionRef":null}',
      'numeric reference': '{"sessionRef":1}',
      'upper-case': '{"sessionRef":"${'A' * 32}"}',
      'short': '{"sessionRef":"${'a' * 31}"}',
      'long': '{"sessionRef":"${'a' * 33}"}',
      'non-hex': '{"sessionRef":"${'g' * 32}"}',
      'duplicate key': '{"sessionRef":"$good","sessionRef":"$good"}',
      'duplicate key, valid last': '{"sessionRef":"x","sessionRef":"$good"}',
      'extra field': '{"sessionRef":"$good","other":1}',
      'escaped key': '{"sessionRe\\u0066":"$good"}',
      'escaped value': '{"sessionRef":"\\u0061${'a' * 31}"}',
      'padded value': '{"sessionRef":" $good"}',
    };
    for (final MapEntry(:key, :value) in bodies.entries) {
      test('when the body is $key then 400 and no database work', () async {
        await signIn(410);
        final before = opened;
        final reply = await end(null, rawBody: value);
        expect(reply.status, 400);
        expect(opened, before);
        expect(await rows(), hasLength(1));
      }, timeout: _hangGuard);
    }
  });

  group('Given a request that fails the cookie-mode checks', () {
    final refusals = <String, void Function(Map<String, List<String>>)>{
      'no marker': (h) => h.remove(_marker),
      'anonymous marker': (h) => h[_marker] = ['cookie-transport'],
      'repeated marker': (h) => h[_marker] = ['cookie', 'cookie'],
      'no Origin': (h) => h.remove('origin'),
      'foreign Origin': (h) => h['origin'] = ['https://other.test'],
      'repeated Origin': (h) => h['origin'] = [_origin, _origin],
      'a bearer too': (h) => h['authorization'] = ['Bearer ${'a' * 43}'],
    };
    for (final MapEntry(:key, :value) in refusals.entries) {
      test('when it has $key then it is refused and changes nothing', () async {
        final pilot = await signIn(410);
        final before = opened;
        final reply = await end(
          pilot.ref,
          cookie: cookieOf(pilot),
          tune: value,
        );
        expect(reply.status, 400);
        expect(reply.headers['set-cookie'], isNull);
        expect(opened, before);
        expect(await viewerStatus(pilot), 200);
      }, timeout: _hangGuard);
    }

    test('when it is not a POST then it is refused', () async {
      final pilot = await signIn(410);
      final reply = await send(
        'session/end',
        method: 'GET',
        body: '',
        headers: baseHeaders(),
      );
      expect(reply.status, isNot(200));
      expect(await viewerStatus(pilot), 200);
    }, timeout: _hangGuard);
  });

  group('Given an unlink under the same session lock', () {
    late _Pilot main;
    late MemberActor actor;

    setUp(() async {
      main = await signIn(410);
      await link(main, 411);
      actor = await pod.pod.withSession(
        (s) => _actorOf(s, main),
        enableLogging: false,
      );
    });

    // Starts an unlink that stops after locking the acting session row.
    ({
      Future<int> holder,
      Future<MemberAccountStatus> result,
      void Function() release,
    })
    heldUnlink() {
      final locked = Completer<int>();
      final settle = Completer<void>();
      final result = pod.pod.withSession((s) async {
        final accounts = MemberAccounts(
          sessions,
          EsiCallLogStore(),
          afterActorLock: (session, tx) async {
            final pid = await session.db.unsafeQuery(
              'SELECT pg_backend_pid()',
              transaction: tx,
            );
            locked.complete(pid.single.single! as int);
            await settle.future;
          },
        );
        return statusOf(
          accounts.unlink(s, byId(actor), 411, await keepAccess(s, 411)),
        );
      }, enableLogging: false);
      return (
        holder: locked.future,
        result: result,
        release: () {
          if (!settle.isCompleted) settle.complete();
        },
      );
    }

    test('when the unlink is admitted first then the end confirms only after it settles', () async {
      final unlink = heldUnlink();
      try {
        final holder = await Future.any<int>([
          unlink.holder,
          unlink.result.then((_) => fail('The unlink never took the lock.')),
        ]);
        // The wait is the thing under test, so lift the 5 s bound here.
        wrapNext = (s) => ObservedDatabaseSession(s, unboundedFirstLock: true);
        var replied = false;
        final pending = end(main.ref).whenComplete(() => replied = true);
        await pod.pod.withSession(
          (s) => observePostgresLock(s, holder, pending),
          enableLogging: false,
        );
        expect(replied, isFalse);
        unlink.release();
        expect(await unlink.result, MemberAccountStatus.unlinked);
        final reply = await pending;
        expect(decode(reply), {'status': 'ended'});
      } finally {
        unlink.release();
      }
      expect(await rows(), isEmpty);
    }, timeout: _hangGuard);

    test('when the end is admitted first then an unlink arriving after it is denied', () async {
      final pid = Completer<int>();
      final held = Completer<void>();
      final release = Completer<void>();
      wrapNext = (s) => ObservedDatabaseSession(
        s,
        unboundedFirstLock: true,
        afterBegin: (tx) async {
          final row = await s.db.unsafeQuery(
            'SELECT pg_backend_pid()',
            transaction: tx,
          );
          pid.complete(row.single.single! as int);
        },
        beforeCommit: () async {
          held.complete();
          await release.future;
        },
      );
      final pending = end(main.ref);
      late final Future<MemberAccountStatus> unlink;
      try {
        await Future.any<void>([
          held.future,
          pending.then((_) => fail('The end never reached its commit.')),
        ]);
        unlink = pod.pod.withSession(
          (s) async => statusOf(
            MemberAccounts(sessions, EsiCallLogStore()).unlink(
              ObservedDatabaseSession(s, unboundedFirstLock: true),
              byId(actor),
              411,
              await keepAccess(s, 411),
            ),
          ),
          enableLogging: false,
        );
        await pod.pod.withSession(
          (s) async => observePostgresLock(s, await pid.future, unlink),
          enableLogging: false,
        );
      } finally {
        release.complete();
      }
      expect(decode(await pending), {'status': 'ended'});
      expect(await unlink, MemberAccountStatus.denied);
      expect(await rows(), isEmpty);
    }, timeout: _hangGuard);

    // This is the one test that waits out the design's fixed 5 s
    // lock_timeout in real time; it waits for the reply, not for a duration.
    test(
      'when the lock outlasts lock_timeout then 503 retry and nothing is ended',
      () async {
        final unlink = heldUnlink();
        try {
          await Future.any<int>([
            unlink.holder,
            unlink.result.then((_) => fail('The unlink never took the lock.')),
          ]);
          final reply = await end(main.ref, cookie: cookieOf(main));
          expect(reply.status, 503);
          expect(decode(reply), {'status': 'retry'});
          expect(reply.headers['set-cookie'], isNull);
        } finally {
          unlink.release();
        }
        expect(await unlink.result, MemberAccountStatus.unlinked);
        expect(await rows(), hasLength(1));
        expect(await viewerStatus(main), 200);
      },
      timeout: _hangGuard,
    );
  });
}

/// The exact acting session of [pilot], read the way the account endpoint does.
Future<MemberActor> _actorOf(Session s, _Pilot pilot) async {
  final viewer = (await SsoSessions.forPod(s.serverpod)!
      .viewerForRefresh(s, pilot.bearer))!;
  return (
    account: viewer.accountId,
    session: viewer.sessionId,
    character: viewer.identity.characterId,
    live: LiveViewer.forTest(viewer.accountId, viewer.sessionId),
  );
}
