import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jose/jose.dart';
import 'package:kaname_esi_sso/kaname_esi_sso.dart';
import 'package:kaname_server/src/access_control/capability_gate.dart';
import 'package:kaname_server/src/affiliation/member_state_reader.dart';
import 'package:kaname_server/src/affiliation/org_tree_config.dart';
import 'package:kaname_server/src/esi/esi_call_log_store.dart';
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
const _sessionCookie = '__Host-kaname-session';
const _owner = 'VEVTVCBPTkxZ';
final _redirect = Uri.parse('$_origin/auth/esi/callback');

/// The character each fixture code signs in as, and the corporation the
/// install's rules put it in: 7001 is the tree, 7002 is a guest corporation.
const _codes = {'member-code': 501, 'guest-code': 502, 'none-code': 503};
const _corporations = {501: 7001, 502: 7002};

typedef _Started = ({String id, String state, String? cookie, String proof});

Map<String, Object?> _pageData(String html) {
  final block = RegExp(
    r'<script type="application/json" id="kaname-data">(.*?)</script>',
    dotAll: true,
  ).firstMatch(html);
  expect(block, isNotNull, reason: 'a closing page');
  return jsonDecode(block!.group(1)!) as Map<String, Object?>;
}

void main() {
  late InProcessPod pod;
  late DateTime clock;
  late http.Client browser;
  late JsonWebKey signing;
  Future<void> Function()? beforeSession;

  setUpAll(() => signing = JsonWebKey.generate('RS256', keyBitLength: 2048));

  setUp(() async {
    clock = DateTime.utc(2026, 12, 9, 10);
    beforeSession = null;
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
      final character = _codes[request.bodyFields['code']!]!;
      final key = JsonWebKey.fromJson({...signing.toJson(), 'kid': 'fixture'});
      final signer = JsonWebSignatureBuilder()
        ..stringContent = jsonEncode({
          'iss': 'login.eveonline.com',
          'aud': [_serverId, 'EVE Online'],
          'sub': 'CHARACTER:EVE:$character',
          'name': 'Pilot $character',
          'owner': _owner,
          'exp':
              clock.add(const Duration(minutes: 20)).millisecondsSinceEpoch ~/
              1000,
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
    final registration = CcpConfidential(_serverId, _redirect, _serverSecret);
    final verifier = CcpJwtVerifier(
      now: () => clock,
      loadKeys: oauth.loadSigningKeys,
    );
    final sessions = SsoSessions(
      now: () => clock,
      callLog: EsiCallLogStore(now: () => clock),
    );
    late final SsoRoute route;
    Future<T> withSession<T>(Future<T> Function(Session) action) =>
        pod.pod.withSession<T>((session) async {
          await beforeSession?.call();
          return action(session);
        }, enableLogging: false);
    pod = await InProcessPod.start(
      middleware: [
        (next) =>
            (request) => route.middleware(next)(request),
      ],
    );
    sessions.bind(pod.pod);
    addTearDown(pod.stop);
    MemberStateReader.install(
      pod.pod,
      readOrgTree(const {'KANAME_ORG_TREE': 'corporation:7001'}),
      const {'KANAME_MEMBER_STATE_RULES': 'tree=member,corporation:7002=guest'},
    );
    bindTestAccess(pod.pod);
    route = SsoRoute(
      registration: registration,
      allowLocalHttp: false,
      trustedProxies: TrustedProxies.parse('127.0.0.1,::1'),
      oauth: oauth,
      verifier: verifier,
      sessions: sessions,
      now: () => clock,
      withSession: withSession,
    );
  });

  Map<String, String> headers({String? cookie, String? session}) => {
    'x-forwarded-proto': 'https',
    'x-forwarded-host': 'kaname.test',
    'x-forwarded-for': '192.0.2.1',
    'origin': _origin,
    'content-type': 'application/json',
    if (session != null) 'x-serverpod-auth-mode': 'cookie',
    if (cookie != null || session != null)
      'cookie': [
        ?cookie,
        if (session != null) '$_sessionCookie=$session',
      ].join('; '),
  };

  Future<http.Response> viewer(String session) => browser.post(
    Uri.parse('${pod.baseUrl}auth/esi/viewer'),
    headers: headers(session: session),
    body: '{}',
  );

  Future<_Started> begin() async {
    final proof = newOAuthProof();
    final response = await browser.post(
      Uri.parse('${pod.baseUrl}auth/esi/begin'),
      headers: headers(),
      body: jsonEncode({
        'proofDigest': sha256.convert(utf8.encode(proof)).toString(),
        'native': false,
      }),
    );
    expect(response.statusCode, 200);
    final data = jsonDecode(response.body) as Map<String, Object?>;
    return (
      id: data['attemptId'] as String,
      state: Uri.parse(data['authorizationUrl'] as String)
          .queryParameters['state']!,
      cookie: response.headers['set-cookie']?.split(';').first,
      proof: proof,
    );
  }

  Future<http.Response> callback(String code) async {
    final start = await begin();
    return browser.get(
      Uri.parse(
        '${pod.baseUrl}auth/esi/callback?code=$code&state=${start.state}',
      ),
      headers: headers(cookie: start.cookie),
    );
  }

  String sessionOf(http.Response page) => page.headers['set-cookie']!
      .split(';')
      .first
      .substring('$_sessionCookie='.length);

  Future<void> sql(String statement) => pod.pod.withSession(
    (s) => s.db.unsafeExecute(statement),
    enableLogging: false,
  );

  /// Puts the signed-in character's identity into its corporation.
  Future<void> affiliate(int character) async {
    final corporation = _corporations[character];
    if (corporation == null) return;
    await sql('''
      INSERT INTO character_affiliation
        ("identityId", "corporationId", "observedAt", "lookupOrder")
      SELECT id, $corporation, now(), 1 FROM esi_identity
      WHERE "characterId" = $character
    ''');
  }

  /// Signs in and affiliates, so the viewer sees the account's standing.
  Future<String> signedIn(String code) async {
    final session = sessionOf(await callback(code));
    await affiliate(_codes[code]!);
    return session;
  }

  Future<Map<String, Object?>> viewerBody(String session) async {
    final reply = await viewer(session);
    expect(reply.statusCode, 200);
    return jsonDecode(reply.body) as Map<String, Object?>;
  }

  test('a member, a guest and an account with no access', () async {
    expect(
      (await viewerBody(await signedIn('member-code')))['standing'],
      'member',
    );
    expect(
      (await viewerBody(await signedIn('guest-code')))['standing'],
      'guest',
    );
    expect(
      (await viewerBody(await signedIn('none-code')))['standing'],
      'noAccess',
    );
  });

  test('the callback outcome follows the standing', () async {
    // A fresh install has no affiliation yet, so every account has no access.
    final page = await callback('none-code');
    expect(page.statusCode, 200);
    expect(_pageData(page.body)['outcome'], 'noAccess');
    final guest = await callback('guest-code');
    await affiliate(502);
    expect(_pageData(guest.body)['outcome'], 'noAccess');
    // A later sign-in of the now affiliated characters names their standing.
    final again = await callback('guest-code');
    expect(_pageData(again.body)['outcome'], 'guest');
    await callback('member-code');
    await affiliate(501);
    final member = await callback('member-code');
    expect(_pageData(member.body)['outcome'], 'signedIn');
  });

  test('the cookie lifetime is counted after the standing read', () async {
    final start = await begin();
    var calls = 0;
    // The second session the callback opens is the standing read: time passes
    // there, on the injected clock only.
    beforeSession = () async {
      if (++calls != 2) return;
      beforeSession = null;
      clock = clock.add(const Duration(seconds: 100));
    };
    final page = await browser.get(
      Uri.parse(
        '${pod.baseUrl}auth/esi/callback?code=member-code&state=${start.state}',
      ),
      headers: headers(cookie: start.cookie),
    );
    expect(page.statusCode, 200);
    expect(calls, 2);
    final maxAge = RegExp(r'Max-Age=(\d+)')
        .firstMatch(page.headers['set-cookie']!)!;
    // The session was made at the fixed clock and lasts a day: the cookie
    // keeps only what is left after the standing read.
    const lifetime = 24 * 60 * 60;
    expect(int.parse(maxAge.group(1)!), lifetime - 100);
  });

  test('complete stays pending while the standing read is held', () async {
    final start = await begin();
    final held = Completer<void>();
    final reached = Completer<void>();
    var calls = 0;
    // The second session the callback opens is the standing read: hold it
    // there, on a completer, with the attempt's write already done.
    beforeSession = () async {
      if (++calls != 2) return;
      beforeSession = null;
      reached.complete();
      await held.future;
    };
    final page = browser.get(
      Uri.parse(
        '${pod.baseUrl}auth/esi/callback?code=member-code&state=${start.state}',
      ),
      headers: headers(cookie: start.cookie),
    );
    await reached.future;
    Future<Map<String, Object?>> complete() async {
      final reply = await browser.post(
        Uri.parse('${pod.baseUrl}auth/esi/complete'),
        headers: headers(),
        body: jsonEncode({'attemptId': start.id, 'proof': start.proof}),
      );
      return jsonDecode(reply.body) as Map<String, Object?>;
    }

    expect((await complete())['status'], 'pending');
    held.complete();
    expect((await page).statusCode, 200);
    final settled = await complete();
    expect(settled['status'], 'settled');
    expect(settled['outcome'], 'noAccess');
  });

  test('a summary that denies the session gives 401', () async {
    final session = await signedIn('member-code');
    var calls = 0;
    // The second session the route opens is the standing read.
    beforeSession = () async {
      if (++calls != 2) return;
      beforeSession = null;
      await sql(
        "DELETE FROM esi_session WHERE digest = '${ssoDigest(session)}'",
      );
    };
    expect((await viewer(session)).statusCode, 401);
  });

  test('either read unavailable gives 503', () async {
    final session = await signedIn('member-code');
    await sql('ALTER TABLE character_affiliation RENAME TO held_affiliation');
    expect((await viewer(session)).statusCode, 503);
    await sql('ALTER TABLE held_affiliation RENAME TO character_affiliation');
    expect((await viewer(session)).statusCode, 200);
    await sql('ALTER TABLE access_group_member RENAME TO held_members');
    expect((await viewer(session)).statusCode, 503);
    await sql('ALTER TABLE held_members RENAME TO access_group_member');
    expect((await viewer(session)).statusCode, 200);
  });

  test(
    'the callback says plain signedIn when standing is unavailable',
    () async {
      await sql('ALTER TABLE character_affiliation RENAME TO held_affiliation');
      final page = await callback('guest-code');
      expect(page.statusCode, 200);
      expect(_pageData(page.body)['outcome'], 'signedIn');
      await sql('ALTER TABLE held_affiliation RENAME TO character_affiliation');
    },
  );

  test('the standing read denies a session that is gone', () async {
    final session = await signedIn('member-code');
    await sql("DELETE FROM esi_session WHERE digest = '${ssoDigest(session)}'");
    final result = await pod.pod.withSession(
      (s) =>
          CapabilityGate.forPod(s.serverpod)!.standing
              .read(s, SessionKey.of(session)),
      enableLogging: false,
    );
    expect(result, isA<CapabilityDenied<AccountStanding>>());
  });
}
