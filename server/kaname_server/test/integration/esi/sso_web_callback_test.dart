import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jose/jose.dart';
import 'package:kaname_esi_sso/kaname_esi_sso.dart';
import 'package:kaname_server/src/esi/sso_route.dart';
import 'package:kaname_server/src/esi/sso_sessions.dart';
import 'package:kaname_server/src/network/trusted_proxies.dart';
import 'package:serverpod/serverpod.dart';
import 'package:test/test.dart';

import '../support/in_process_pod.dart';
import '../support/test_access.dart';

const _serverId = 'fake-server';
const _serverSecret = 'fake-confidential-sentinel';
const _origin = 'https://kaname.test';
const _ccp = 'https://login.eveonline.com';
const _good = 'fixture-identity-code';
const _scoped = 'fixture-scoped-code';
const _rejected = 'fixture-rejected-code';
const _down = 'fixture-down-code';
const _sessionCookie = '__Host-kaname-session';
final _redirect = Uri.parse('$_origin/auth/esi/callback');

typedef _Started = ({
  String id,
  String state,
  String notice,
  String? cookie,
  String proof,
});

/// The JSON a closing page carries for its script.
Map<String, Object?> _pageData(String html) {
  final block = RegExp(
    r'<script type="application/json" id="kaname-data">(.*?)</script>',
    dotAll: true,
  ).firstMatch(html);
  expect(block, isNotNull, reason: 'a closing page');
  return jsonDecode(block!.group(1)!) as Map<String, Object?>;
}

/// The one `Set-Cookie` value of a reply, or `null`.
String? _setCookie(http.Response response) => response.headers['set-cookie'];

/// The bearer in a session `Set-Cookie`, or `null` for another cookie.
String? _sessionValue(http.Response response) {
  final cookie = _setCookie(response);
  if (cookie == null || !cookie.startsWith('$_sessionCookie=')) return null;
  return cookie.split(';').first.substring(_sessionCookie.length + 1);
}

void main() {
  late InProcessPod pod;
  late DateTime clock;
  late http.Client browser;
  late SsoRoute route;
  late int exchanges;
  late bool jwksDown;
  late JsonWebKey signing;
  Future<void> Function()? beforeSession;
  Future<void> Function()? beforeToken;
  Future<void> Function(Uri)? afterRoute;

  setUpAll(() => signing = JsonWebKey.generate('RS256', keyBitLength: 2048));

  setUp(() async {
    clock = DateTime.utc(2026, 12, 9, 10);
    exchanges = 0;
    jwksDown = false;
    beforeSession = null;
    beforeToken = null;
    afterRoute = null;
    final upstream = MockClient((request) async {
      if (request.url.path.startsWith('/.well-known/')) {
        return http.Response(
          jsonEncode({
            'authorization_endpoint': '$_ccp/authorize',
            'token_endpoint': '$_ccp/token',
            'jwks_uri': '$_ccp/jwks',
          }),
          200,
        );
      }
      if (request.url.path == '/jwks') {
        if (jwksDown) return http.Response('down', 503);
        String unpadded(String key) =>
            (signing.toJson()[key] as String).replaceAll('=', '');
        return http.Response(
          jsonEncode({
            'keys': [
              {
                'kty': 'RSA',
                'kid': 'fixture',
                'use': 'sig',
                'alg': 'RS256',
                'n': unpadded('n'),
                'e': unpadded('e'),
              },
            ],
          }),
          200,
        );
      }
      expect(request.url.path, '/token');
      exchanges++;
      await beforeToken?.call();
      final code = request.bodyFields['code'];
      if (code == _down) return http.Response('down', 503);
      if (code == _rejected) {
        return http.Response(jsonEncode({'error': 'invalid_grant'}), 400);
      }
      final key = JsonWebKey.fromJson({...signing.toJson(), 'kid': 'fixture'});
      final signer = JsonWebSignatureBuilder()
        ..stringContent = jsonEncode({
          'iss': 'login.eveonline.com',
          'aud': [_serverId, 'EVE Online'],
          'sub': 'CHARACTER:EVE:410',
          'name': 'Synthetic <Pilot>',
          'owner': 'VEVTVCBPTkxZ',
          'exp':
              clock.add(const Duration(minutes: 20)).millisecondsSinceEpoch ~/
              1000,
          if (code == _scoped) 'scp': ['esi-skills.read_skills.v1'],
        })
        ..addRecipient(key, algorithm: 'RS256');
      return http.Response(
        jsonEncode({
          'token_type': 'Bearer',
          'refresh_token': 'fixture-refresh-secret',
          'access_token': signer.build().toCompactSerialization(),
        }),
        200,
      );
    });
    browser = http.Client();
    addTearDown(browser.close);
    addTearDown(upstream.close);
    final oauth = CcpOAuth(upstream, now: () => clock);
    final sessions = SsoSessions(now: () => clock);
    route = SsoRoute(
      registration: CcpConfidential(_serverId, _redirect, _serverSecret),
      allowLocalHttp: false,
      trustedProxies: TrustedProxies.parse('127.0.0.1,::1'),
      oauth: oauth,
      verifier: CcpJwtVerifier(
        now: () => clock,
        loadKeys: oauth.loadSigningKeys,
      ),
      sessions: sessions,
      now: () => clock,
      withSession: <T>(Future<T> Function(Session) action) =>
          pod.pod.withSession<T>((session) async {
            await beforeSession?.call();
            return action(session);
          }, enableLogging: false),
    );
    pod = await InProcessPod.start(
      middleware: [
        (next) => (request) async {
          final response = await route.middleware(next)(request);
          await afterRoute?.call(request.url);
          return response;
        },
      ],
    );
    sessions.bind(pod.pod);
    addTearDown(pod.stop);
  });

  Map<String, String> headers({String? cookie, String ip = '192.0.2.1'}) => {
    'x-forwarded-proto': 'https',
    'x-forwarded-host': 'kaname.test',
    'x-forwarded-for': ip,
    'origin': _origin,
    'content-type': 'application/json',
    'cookie': ?cookie,
  };

  Future<http.Response> post(
    String path,
    Object body, {
    String? cookie,
    String ip = '192.0.2.1',
    bool withOrigin = true,
  }) => browser.post(
    Uri.parse('${pod.baseUrl}auth/esi/$path'),
    headers: {...headers(cookie: cookie, ip: ip), if (!withOrigin) 'origin': ''}
      ..removeWhere((key, value) => key == 'origin' && value.isEmpty),
    body: jsonEncode(body),
  );

  Future<_Started> begin({
    String? cookie,
    String ip = '192.0.2.1',
    String? returnTo,
    bool native = false,
  }) async {
    final proof = newOAuthProof();
    final response = await post(
      'begin',
      {
        'proofDigest': sha256.convert(utf8.encode(proof)).toString(),
        'native': native,
        if (native) ...{'nativeReturn': 1, 'delivery': 'code'},
        'returnTo': ?returnTo,
      },
      cookie: cookie,
      ip: ip,
      withOrigin: !native,
    );
    expect(response.statusCode, 200);
    final data = jsonDecode(response.body) as Map<String, Object?>;
    final url = Uri.parse(data['authorizationUrl'] as String);
    expect(url.origin, _ccp);
    return (
      id: data['attemptId'] as String,
      state: url.queryParameters['state']!,
      notice: data['notice'] as String? ?? '',
      cookie: _setCookie(response)?.split(';').first,
      proof: proof,
    );
  }

  Future<http.Response> callback(
    _Started start, {
    String? cookie,
    String? query,
    String ip = '192.0.2.1',
  }) => browser.get(
    Uri.parse(
      '${pod.baseUrl}auth/esi/callback?${query ?? 'code=$_good&state=${start.state}'}',
    ),
    headers: headers(cookie: cookie ?? start.cookie, ip: ip),
  );

  Future<http.Response> complete(_Started start, {String? proof}) =>
      post('complete', {'attemptId': start.id, 'proof': proof ?? start.proof});

  Future<int> sessionCount() => pod.pod.withSession(
    (s) async =>
        (await s.db.unsafeQuery('SELECT count(*) FROM esi_session'))
                .single
                .single
            as int,
    enableLogging: false,
  );

  test('confidential browser sign-in', () async {
    final start = await begin();
    expect(start.notice, isNotEmpty);
    expect(start.cookie, startsWith('__Host-kaname-sso='));
    final page = await callback(start);
    expect(page.statusCode, 200);
    expect(exchanges, 1);
    expect(_sessionValue(page), isNotNull);
    // Another browser that lacks the attempt cookie finishes nothing.
    final forwarded = await begin();
    expect((await callback(forwarded, cookie: 'other=1')).statusCode, 400);
    expect(exchanges, 1);
    expect(await sessionCount(), 1);
  });

  test(
    'a callback from the wrong browser does not use the attempt up',
    () async {
      final first = await begin();
      final stranger = await begin(ip: '192.0.2.2');
      final refused = await callback(first, cookie: stranger.cookie);
      expect(refused.statusCode, 400);
      expect(_sessionValue(refused), isNull);
      expect(exchanges, 0);
      // The attempt is still live for its own browser.
      expect((await complete(first)).statusCode, 202);
      final finished = await callback(first);
      expect(finished.statusCode, 200);
      expect(_sessionValue(finished), isNotNull);
      expect(exchanges, 1);
      expect(await sessionCount(), 1);
    },
  );

  test('held completions retain their attempt slots', () async {
    final starts = [for (var i = 0; i < 4; i++) await begin()];
    var entered = 0;
    final allEntered = Completer<void>();
    final release = Completer<void>();
    beforeSession = () async {
      if (++entered == starts.length) allEntered.complete();
      await release.future;
    };
    final replies = Future.wait([for (final start in starts) callback(start)]);
    await Future.any([
      allEntered.future,
      replies.then((_) => fail('A callback skipped its write.')),
    ]);
    // Every attempt is past its expiry while its write is still held.
    clock = clock.add(const Duration(minutes: 5));
    final body = {'proofDigest': 'a' * 64, 'native': false};
    expect((await post('begin', body)).statusCode, 429);
    // A replayed callback starts no second write or exchange.
    expect((await callback(starts.first)).statusCode, 400);
    expect(exchanges, starts.length);
    release.complete();
    final settled = await replies;
    expect(settled.map((reply) => reply.statusCode), everyElement(403));
    expect(settled.map(_sessionValue), everyElement(isNull));
    expect(await sessionCount(), 0);
    // As soon as the completions settle, the slots admit a new attempt.
    expect((await post('begin', body)).statusCode, 200);
  });

  test('web script cannot read the session', () async {
    final start = await begin();
    final page = await callback(start);
    final bearer = _sessionValue(page)!;
    expect(_setCookie(page), contains('HttpOnly'));
    final settled = await complete(start);
    for (final text in [page.body, settled.body, start.notice]) {
      expect(text, isNot(contains(bearer)));
    }
    expect(page.headers.containsKey('location'), isFalse);
  });

  test('plain sign-in', () async {
    for (final native in [false, true]) {
      final proof = newOAuthProof();
      final response = await post('begin', {
        'proofDigest': sha256.convert(utf8.encode(proof)).toString(),
        'native': native,
        if (native) ...{'nativeReturn': 1, 'delivery': 'code'},
      }, withOrigin: !native);
      final url = Uri.parse(
        (jsonDecode(response.body) as Map)['authorizationUrl'] as String,
      );
      expect(url.queryParameters.containsKey('scope'), isFalse);
    }
  });

  test('a sign-in token carries a scope', () async {
    final start = await begin();
    final page = await callback(
      start,
      query: 'code=$_scoped&state=${start.state}',
    );
    expect(page.statusCode, 403);
    expect(_sessionValue(page), isNull);
    expect(_pageData(page.body)['outcome'], 'failed');
    expect(await sessionCount(), 0);
    final settled = jsonDecode((await complete(start)).body) as Map;
    expect(settled['outcome'], 'failed');
  });

  test('a second callback with the same state', () async {
    final start = await begin();
    expect((await callback(start)).statusCode, 200);
    final again = await callback(start);
    expect(again.statusCode, 400);
    expect(_sessionValue(again), isNull);
    expect(exchanges, 1);
    expect(await sessionCount(), 1);
  });

  test('an expired attempt', () async {
    final start = await begin();
    clock = clock.add(const Duration(minutes: 5));
    final page = await callback(start);
    expect(page.statusCode, 400);
    expect(_sessionValue(page), isNull);
    expect(exchanges, 0);
    expect(await sessionCount(), 0);
    final settled = jsonDecode((await complete(start)).body) as Map;
    expect(settled['outcome'], 'ended');
  });

  test('an unclaimed attempt is held from its expiry', () async {
    final within = await begin();
    final late = await begin();
    clock = clock.add(const Duration(minutes: 5, seconds: 4));
    final settled = jsonDecode((await complete(within)).body) as Map;
    expect(settled['outcome'], 'ended');
    // Hours later: expiry plus the hold has long passed, nothing is known.
    clock = clock.add(const Duration(hours: 3));
    expect(jsonDecode((await complete(late)).body), {'status': 'unknown'});
    expect(jsonDecode((await complete(within)).body), {'status': 'unknown'});
  });

  test('exchanges at their limit', () async {
    final starts = [
      for (var i = 0; i < 9; i++) await begin(ip: '192.0.2.${1 + i}'),
    ];
    var entered = 0;
    final eight = Completer<void>();
    final release = Completer<void>();
    beforeToken = () async {
      if (++entered == 8) eight.complete();
      await release.future;
    };
    final held = Future.wait([
      for (var i = 0; i < 8; i++) callback(starts[i], ip: '192.0.2.${1 + i}'),
    ]);
    await Future.any([
      eight.future,
      held.then((_) => fail('A callback skipped its exchange.')),
    ]);
    final busy = await callback(starts[8], ip: '192.0.2.9');
    expect(busy.statusCode, 429);
    expect(_pageData(busy.body)['outcome'], 'busy');
    expect(_sessionValue(busy), isNull);
    release.complete();
    expect((await held).map((reply) => reply.statusCode), everyElement(200));
    // The refused attempt stayed unclaimed.
    final retry = await callback(starts[8], ip: '192.0.2.9');
    expect(retry.statusCode, 200);
  });

  test('nothing on the callback is logged', () async {
    final good = await begin();
    final bad = await begin();
    final page = await callback(good);
    await callback(bad, query: 'code=$_rejected&state=${bad.state}');
    final secrets = [
      _sessionValue(page)!,
      good.cookie!.split('=').last,
      good.state,
      _good,
      _rejected,
      good.proof,
    ];
    final logs = await pod.pod.withSession((s) async {
      final rows = <String>[];
      for (final table in [
        'serverpod_log',
        'serverpod_session_log',
        'serverpod_query_log',
        'serverpod_message_log',
      ]) {
        final result = await s.db.unsafeQuery(
          'SELECT to_jsonb(t)::text FROM $table AS t',
        );
        rows.addAll(result.map((row) => row.single as String));
      }
      return rows.join('\n');
    }, enableLogging: false);
    for (final secret in secrets) {
      expect(logs, isNot(contains(secret)));
    }
    expect(logs, isNot(contains('/auth/esi/callback')));
  });

  test('callback replies are neither cached nor referred', () async {
    final good = await begin();
    final cancelled = await begin();
    final scoped = await begin();
    final stranger = await begin();
    final replies = [
      await callback(good),
      await callback(good),
      await callback(
        cancelled,
        query: 'state=${cancelled.state}&error=access_denied',
      ),
      await callback(scoped, query: 'code=$_scoped&state=${scoped.state}'),
      await callback(stranger, cookie: 'other=1'),
    ];
    expect(
      replies.map((reply) => reply.statusCode),
      containsAll([200, 400, 403]),
    );
    for (final reply in replies) {
      expect(reply.headers['cache-control'], 'no-store');
      expect(reply.headers['referrer-policy'], 'no-referrer');
    }
  });

  test('two tabs start attempts', () async {
    final first = await begin();
    final second = await begin(cookie: first.cookie);
    expect(second.cookie, first.cookie);
    for (final start in [first, second]) {
      final page = await callback(start, cookie: first.cookie);
      expect(page.statusCode, 200);
      expect(_pageData(page.body)['notice'], start.notice);
    }
    expect(await sessionCount(), 2);
    for (final start in [first, second]) {
      final settled = jsonDecode((await complete(start)).body) as Map;
      expect(settled['outcome'], 'signedIn');
    }
    // A callback never clears the attempt cookie.
    final again = await callback(first);
    expect(_setCookie(again), isNull);
  });

  test('two first presses at once', () async {
    final first = await begin();
    final second = await begin();
    expect(first.cookie, isNot(second.cookie));
    // The browser kept only the later value.
    final refused = await callback(first, cookie: second.cookie);
    expect(refused.statusCode, 400);
    expect(exchanges, 0);
    expect((await callback(second, cookie: second.cookie)).statusCode, 200);
    clock = clock.add(const Duration(minutes: 5));
    final settled = jsonDecode((await complete(first)).body) as Map;
    expect(settled['outcome'], 'ended');
  });

  test("the pilot approves on EVE's page", () async {
    final start = await begin(returnTo: '/settings/access?tab=groups#members');
    expect((await complete(start)).statusCode, 202);
    expect(jsonDecode((await complete(start)).body), {'status': 'pending'});
    late http.Response reply;
    Map<String, Object?>? seenWhileHeld;
    afterRoute = (uri) async {
      if (uri.path != '/auth/esi/callback') return;
      // The reply is built; a tab told by it must already find the outcome.
      seenWhileHeld =
          jsonDecode((await complete(start)).body) as Map<String, Object?>;
    };
    reply = await callback(start);
    expect(reply.statusCode, 200);
    final bearer = _sessionValue(reply)!;
    final ref = ssoSessionRef(ssoDigest(bearer));
    final data = _pageData(reply.body);
    expect(data['notice'], start.notice);
    expect(data['outcome'], 'signedIn');
    expect(data['name'], 'Synthetic <Pilot>');
    expect(data['returnTo'], '/settings/access?tab=groups#members');
    expect(data['sessionRef'], ref);
    expect(seenWhileHeld, {
      'status': 'settled',
      'outcome': 'signedIn',
      'characterName': 'Synthetic <Pilot>',
      'sessionRef': ref,
    });
    // Only the attempt's own proof reads it.
    expect((await complete(start, proof: newOAuthProof())).statusCode, 400);
  });

  test('the session is never in a page or URL', () async {
    final start = await begin();
    final page = await callback(start);
    final bearer = _sessionValue(page)!;
    final ref = ssoSessionRef(ssoDigest(bearer));
    final replies = [page, await complete(start)];
    for (final reply in replies) {
      expect(reply.body, isNot(contains(bearer)));
      final others = reply.headers.entries
          .where((header) => header.key != 'set-cookie')
          .map((header) => header.value);
      expect(others.join('\n'), isNot(contains(bearer)));
      expect(reply.request!.url.toString(), isNot(contains(bearer)));
    }
    expect(replies.last.body, contains(ref));
    // The cookie is the only place the credential appears.
    expect(
      replies.where((reply) => _setCookie(reply)?.contains(bearer) ?? false),
      hasLength(1),
    );
  });

  test('The callback finishes after session creation', () async {
    final start = await begin();
    var calls = 0;
    beforeSession = () async {
      if (++calls == 2) clock = clock.add(const Duration(milliseconds: 1500));
    };
    final cookie = _setCookie(await callback(start));
    expect(
      cookie,
      contains('Max-Age=${const Duration(days: 30).inSeconds - 2}'),
    );
  });

  test('Use near expiry', () async {
    bindTestAccess(pod.pod);
    final bearer = _sessionValue(await callback(await begin()))!;
    final end = clock.add(const Duration(days: 30));
    Future<http.Response> viewer() => browser.post(
      Uri.parse('${pod.baseUrl}auth/esi/viewer'),
      headers: {
        ...headers(cookie: '$_sessionCookie=$bearer'),
        'x-serverpod-auth-mode': 'cookie',
      },
      body: '{}',
    );
    clock = end.subtract(const Duration(microseconds: 1));
    final response = await viewer();
    expect(response.statusCode, 200);
    expect(_setCookie(response), isNull);
    clock = end;
    expect((await viewer()).statusCode, 401);
  });

  test("the cookie's attributes", () async {
    final start = await begin();
    final page = await callback(start);
    final cookie = _setCookie(page)!;
    final parts = cookie.split(';').map((part) => part.trim()).toList();
    expect(parts.first, startsWith('$_sessionCookie='));
    expect(
      parts,
      containsAll(['Secure', 'HttpOnly', 'SameSite=Strict', 'Path=/']),
    );
    expect(
      parts.any((part) => part.toLowerCase().startsWith('domain')),
      isFalse,
    );
    final maxAge = int.parse(
      parts.firstWhere((part) => part.startsWith('Max-Age=')).substring(8),
    );
    final expires = await pod.pod.withSession(
      (s) async =>
          (await s.db.unsafeQuery('SELECT "expiresAt" FROM esi_session'))
                  .single
                  .single
              as DateTime,
      enableLogging: false,
    );
    expect(maxAge, greaterThan(0));
    expect(maxAge, lessThanOrEqualTo(expires.difference(clock).inSeconds));
  });

  test('a return parameter on the callback', () async {
    final start = await begin(returnTo: '/settings');
    for (final extra in [
      'returnTo=https://evil.example/',
      'return=/other',
      'next=//evil.example',
    ]) {
      final refused = await callback(
        start,
        query: 'code=$_good&state=${start.state}&$extra',
      );
      expect(refused.statusCode, 400);
      expect(_sessionValue(refused), isNull);
    }
    expect(exchanges, 0);
    final finished = await callback(start);
    expect(finished.statusCode, 200);
    expect(_pageData(finished.body)['returnTo'], '/settings');
  });

  test("cancelled on EVE's page", () async {
    final start = await begin();
    final page = await callback(
      start,
      query: 'state=${start.state}&error=access_denied',
    );
    expect(page.statusCode, 400);
    expect(_sessionValue(page), isNull);
    final data = _pageData(page.body);
    expect(data['outcome'], 'cancelled');
    expect(data.containsKey('returnTo'), isFalse);
    expect(exchanges, 0);
    final settled = jsonDecode((await complete(start)).body) as Map;
    expect(settled['outcome'], 'cancelled');
  });

  test('failed after EVE approved', () async {
    final start = await begin();
    final page = await callback(
      start,
      query: 'code=$_rejected&state=${start.state}',
    );
    expect(page.statusCode, 403);
    expect(_sessionValue(page), isNull);
    expect(_pageData(page.body)['outcome'], 'failed');
    expect(await sessionCount(), 0);
    final settled = jsonDecode((await complete(start)).body) as Map;
    expect(settled['outcome'], 'failed');
  });

  test('a sign-in write that throws is reported as not confirmed', () async {
    final start = await begin();
    beforeSession = () async {
      beforeSession = null;
      // The write may have committed before the connection dropped, so the
      // callback cannot say "nothing was saved".
      throw StateError('the write lost its connection');
    };
    final page = await callback(start);
    expect(page.statusCode, 503);
    expect(_sessionValue(page), isNull);
    expect(_pageData(page.body)['outcome'], 'unconfirmed');
    // The starting tab is told the same: nothing is known, nothing held.
    final reply = await post('complete', {
      'attemptId': start.id,
      'proof': start.proof,
    });
    expect(jsonDecode(reply.body), {'status': 'unknown'});
  });

  test('callback directs a known blocked pilot to the administrator', () async {
    bindTestAccess(pod.pod);
    final page = await callback(await begin());
    expect(_pageData(page.body)['outcome'], 'noAccess');
    expect(page.body, contains('Signed in as Synthetic &lt;Pilot&gt;.'));
    expect(page.body, contains('Ask your Kaname admin to give you access.'));
    expect(page.body, isNot(contains('account ID')));
  });

  test('the standing read fails after the sign-in committed', () async {
    final start = await begin();
    var calls = 0;
    beforeSession = () async {
      // The first session writes the identity and session; the next one is
      // the standing read.
      if (++calls == 2) throw StateError('standing read down');
    };
    final page = await callback(start);
    expect(calls, 2);
    // The sign-in is saved, so it is reported and cookied as one.
    expect(page.statusCode, 200);
    expect(_sessionValue(page), isNotNull);
    expect(_pageData(page.body)['outcome'], 'signedIn');
    expect(await sessionCount(), 1);
    expect(page.body, contains('Signed in as Synthetic &lt;Pilot&gt;.'));
    expect(page.body, isNot(contains('Ask your Kaname admin')));
    final settled = jsonDecode((await complete(start)).body) as Map;
    expect(settled['outcome'], 'signedIn');
  });

  test('the session runs out during the standing read', () async {
    final start = await begin();
    var calls = 0;
    beforeSession = () async {
      // The first session writes the identity and session; the next one is
      // the standing read, during which the session's lifetime passes.
      if (++calls == 2) clock = clock.add(const Duration(days: 30));
    };
    final page = await callback(start);
    expect(calls, 2);
    // The sign-in committed, so the page cannot say nothing was saved, and it
    // sets no cookie for a session that has already ended.
    expect(page.statusCode, 503);
    expect(_sessionValue(page), isNull);
    expect(_pageData(page.body)['outcome'], 'unconfirmed');
    expect(await sessionCount(), 1);
    final reply = await post('complete', {
      'attemptId': start.id,
      'proof': start.proof,
    });
    expect(jsonDecode(reply.body), {'status': 'unknown'});
  });

  test('eVE is down', () async {
    final exchange = await begin();
    final page = await callback(
      exchange,
      query: 'code=$_down&state=${exchange.state}',
    );
    expect(page.statusCode, 503);
    expect(_pageData(page.body)['outcome'], 'eveDown');
    jwksDown = true;
    final keys = await begin();
    final keysPage = await callback(keys);
    expect(keysPage.statusCode, 503);
    expect(_pageData(keysPage.body)['outcome'], 'eveDown');
    expect(_sessionValue(keysPage), isNull);
    expect(await sessionCount(), 0);
    final settled = jsonDecode((await complete(keys)).body) as Map;
    expect(settled['outcome'], 'eveDown');
  });

  test('a web attempt that is neither live nor held answers unknown', () async {
    final answer = await post('complete', {
      'attemptId': newOAuthProof(),
      'proof': newOAuthProof(),
    });
    expect(jsonDecode(answer.body), {'status': 'unknown'});
    // A native app keeps its fixed refusal.
    final native = await post('complete', {
      'attemptId': newOAuthProof(),
      'proof': newOAuthProof(),
    }, withOrigin: false);
    expect(native.statusCode, 400);
  });
}
