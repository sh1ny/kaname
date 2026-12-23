import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jose/jose.dart';
import 'package:kaname_esi_sso/kaname_esi_sso.dart';
import 'package:kaname_server/src/esi/esi_call_log_store.dart';
import 'package:kaname_server/src/esi/member_accounts.dart';
import 'package:kaname_server/src/esi/server_esi_vault.dart';
import 'package:kaname_server/src/esi/server_sso_grants.dart';
import 'package:kaname_server/src/esi/sso_route.dart';
import 'package:kaname_server/src/esi/sso_sessions.dart';
import 'package:kaname_server/src/network/trusted_proxies.dart';
import 'package:kaname_server/src/sharing/sharing_policy_store.dart';
import 'package:serverpod/serverpod.dart';
import 'package:test/test.dart';

import '../support/character_fixture.dart';
import '../support/in_process_pod.dart';
import '../support/test_access.dart';

const _serverId = 'fake-server';
const _serverSecret = 'fake-confidential-sentinel';
const _origin = 'https://kaname.test';
const _ccp = 'https://login.eveonline.com';
const _skills = 'esi-skills.read_skills.v1';
const _main = 'fixture-main-code';
const _scoped = 'fixture-scoped-code';
const _alt = 'fixture-alt-code';
const _third = 'fixture-third-code';
const _sessionCookie = '__Host-kaname-session';
const _ownerA = 'VEVTVCBPTkxZ';
const _ownerB = 'RElGRkVSRU5U';
final _key = base64Encode(List.filled(32, 123));
final _redirect = Uri.parse('$_origin/auth/esi/callback');

/// The character each fixture code signs in as.
const _characters = {_main: 410, _scoped: 410, _alt: 411, _third: 412};

typedef _Started = ({String id, String state, String? cookie, String proof});

/// The JSON a closing page carries for its script.
Map<String, Object?> _pageData(String html) {
  final block = RegExp(
    r'<script type="application/json" id="kaname-data">(.*?)</script>',
    dotAll: true,
  ).firstMatch(html);
  expect(block, isNotNull, reason: 'a closing page');
  return jsonDecode(block!.group(1)!) as Map<String, Object?>;
}

/// A character name with markup, to prove the page escapes it.
String _name(int character) => 'Pilot <$character> & Co';

String _escapedName(int character) => 'Pilot &lt;$character&gt; &amp; Co';

/// The visible result text of a closing page, outside its data block.
String _resultOf(String html) {
  final main = RegExp(r'<main[^>]*>(.*?)</main>', dotAll: true);
  final result = main.firstMatch(html);
  expect(result, isNotNull, reason: 'a visible result');
  return result!.group(1)!;
}

/// A refusal page names the verified character as escaped text and says the
/// tab can be closed.
void _expectRefusalPage(String html, int character) {
  final result = _resultOf(html);
  expect(result, contains(_escapedName(character)));
  expect(result, isNot(contains('<$character>')));
  expect(result, contains('You can close this tab.'));
}

void main() {
  group('existing attempts', _legacy);
  for (final label in [
    "An alt's permission finishes in a second tab",
    'The tab stops waiting before approval',
    "A completion may have changed another linked character's membership",
  ]) {
    test(label, () async {
      final f = CharacterFixture();
      await f.start(policy: ScopePolicy.personalSkills);
      final a = await f.begin();
      final transfer = label.startsWith('A completion');
      if (transfer) f.approvedOwner = 'new-owner';
      final page = await f.callback(a);
      expect(page.headers['set-cookie'], isNull);
      if (!label.startsWith('The tab')) {
        expect(await f.outcome(a), transfer ? 'ownershipChanged' : 'granted');
      }
      expect((await f.details(id: 409))['permission'], 'none');
      if (transfer) {
        expect(
          (await f.post('character-access', {'characterId': '410'})).statusCode,
          403,
        );
      } else {
        expect((await f.details())['canRead'], true);
      }
    });
  }
}

void _legacy() {
  late InProcessPod pod;
  late DateTime clock;
  late http.Client browser;
  late Map<int, String> owners;
  late JsonWebKey signing;
  Future<void> Function()? beforeSession;
  Future<void> Function()? afterVaultLock;
  Future<void> Function()? afterActorLock;

  setUpAll(() => signing = JsonWebKey.generate('RS256', keyBitLength: 2048));

  setUp(() async {
    clock = DateTime.utc(2026, 12, 9, 10);
    owners = {};
    beforeSession = null;
    afterVaultLock = null;
    afterActorLock = null;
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
      final code = request.bodyFields['code']!;
      final character = _characters[code]!;
      final key = JsonWebKey.fromJson({...signing.toJson(), 'kid': 'fixture'});
      final signer = JsonWebSignatureBuilder()
        ..stringContent = jsonEncode({
          'iss': 'login.eveonline.com',
          'aud': [_serverId, 'EVE Online'],
          'sub': 'CHARACTER:EVE:$character',
          'name': _name(character),
          'owner': owners[character] ?? _ownerA,
          'exp':
              clock.add(const Duration(minutes: 20)).millisecondsSinceEpoch ~/
              1000,
          if (code == _scoped) 'scp': [_skills],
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
    final callLog = EsiCallLogStore(now: () => clock);
    final sessions = SsoSessions(now: () => clock, callLog: callLog);
    late final ServerSsoGrants grants;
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
    bindTestAccess(pod.pod);
    addTearDown(pod.stop);
    final vault = createServerEsiVault(
      pod.pod,
      now: () => clock,
      readKey: () => _key,
      afterLock: () async => await afterVaultLock?.call(),
      refresh: (authorization, token) =>
          withSession((s) => grants.refresh(s, authorization, token)),
    );
    SharingPolicyStore(
      ScopePolicy.parse(
        '{"revision":1,"enabledModules":["personalSkills"],"classes":{"characterSkills":"optional"}}',
      ),
    ).bind(pod.pod);
    grants = ServerSsoGrants(
      sessions: sessions,
      gate: sessions.gate,
      vault: vault,
      oauth: oauth,
      verifier: verifier,
      registration: registration,
    );
    route = SsoRoute(
      registration: registration,
      allowLocalHttp: false,
      trustedProxies: TrustedProxies.parse('127.0.0.1,::1'),
      oauth: oauth,
      verifier: verifier,
      sessions: sessions,
      memberAccounts: MemberAccounts(
        sessions,
        callLog,
        afterActorLock: (_, _) async => await afterActorLock?.call(),
      ),
      now: () => clock,
      grants: grants,
      withSession: withSession,
    );
  });

  Map<String, String> headers({
    String? cookie,
    String? session,
    bool name = true,
  }) => {
    'x-forwarded-proto': 'https',
    'x-forwarded-host': 'kaname.test',
    'x-forwarded-for': '192.0.2.1',
    'origin': _origin,
    'content-type': 'application/json',
    if (session != null) 'x-serverpod-auth-mode': 'cookie',
    if (session != null && name)
      'x-kaname-session': ssoSessionRef(ssoDigest(session)),
    if (cookie != null || session != null)
      'cookie': [
        ?cookie,
        if (session != null) '$_sessionCookie=$session',
      ].join('; '),
  };

  Future<http.Response> post(
    String path,
    Object body, {
    String? session,
    bool name = true,
  }) => browser.post(
    Uri.parse('${pod.baseUrl}auth/esi/$path'),
    headers: headers(session: session, name: name),
    body: jsonEncode(body),
  );

  /// Begins a web attempt; a cookie call when [session] is given.
  Future<_Started> begin({
    String? session,
    bool link = false,
    bool scoped = false,
  }) async {
    final proof = newOAuthProof();
    final response = await post('begin', {
      'proofDigest': sha256.convert(utf8.encode(proof)).toString(),
      'native': false,
      if (link) 'link': true,
      if (scoped) 'scoped': true,
    }, session: session);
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

  Future<http.Response> callback(_Started start, String code) => browser.get(
    Uri.parse(
      '${pod.baseUrl}auth/esi/callback?code=$code&state=${start.state}',
    ),
    headers: headers(cookie: start.cookie),
  );

  /// The settled outcome kind the starting tab reads.
  Future<String> outcomeOf(_Started start) async {
    final reply = await post('complete', {
      'attemptId': start.id,
      'proof': start.proof,
    });
    expect(reply.statusCode, 200);
    final body = jsonDecode(reply.body) as Map<String, Object?>;
    expect(body['status'], 'settled');
    return body['outcome'] as String;
  }

  Future<String> signIn(String code) async {
    final page = await callback(await begin(), code);
    expect(page.statusCode, 200);
    return page.headers['set-cookie']!
        .split(';')
        .first
        .substring('$_sessionCookie='.length);
  }

  Future<void> revoke(String session) => pod.pod.withSession(
    (s) => s.db.unsafeExecute(
      'DELETE FROM esi_session WHERE digest = @d',
      parameters: QueryParameters.named({'d': ssoDigest(session)}),
    ),
    enableLogging: false,
  );

  Future<List<List<Object?>>> rows(String sql) => pod.pod.withSession(
    (s) async => [for (final r in await s.db.unsafeQuery(sql)) r.toList()],
    enableLogging: false,
  );

  Future<int?> accountOf(int character) async {
    final found = await rows(
      'SELECT "accountId" FROM esi_identity WHERE "characterId" = $character',
    );
    return found.isEmpty ? null : found.single.single as int?;
  }

  Future<int> holders() async =>
      (await rows('SELECT count(*) FROM esi_holder_assignment')).single.single
          as int;

  Future<String> permit() async {
    final session = await signIn(_main);
    expect(
      (await post('opt-in', {'enabled': true}, session: session)).statusCode,
      200,
    );
    return session;
  }

  test('the starting session ends before the write is admitted', () async {
    final session = await permit();
    final linking = await begin(session: session, link: true);
    final granting = await begin(session: session, scoped: true);
    // The session ends after the exchange, at the write's own session.
    beforeSession = () async {
      beforeSession = null;
      await revoke(session);
    };
    final added = await callback(linking, _alt);
    expect(_pageData(added.body)['outcome'], 'notLinked');
    _expectRefusalPage(added.body, 411);
    expect(await outcomeOf(linking), 'notLinked');
    expect(await accountOf(411), isNull);
    beforeSession = () async {
      beforeSession = null;
    };
    final denied = await callback(granting, _scoped);
    expect(_pageData(denied.body)['outcome'], 'notGranted');
    _expectRefusalPage(denied.body, 410);
    expect(await outcomeOf(granting), 'notGranted');
    expect(await holders(), 0);
  });

  test('the starting session ends after the write is admitted', () async {
    final session = await permit();
    final granting = await begin(session: session, scoped: true);
    Future<void>? revocation;
    afterVaultLock = () async {
      afterVaultLock = null;
      revocation = revoke(session);
    };
    final granted = await callback(granting, _scoped);
    await revocation;
    expect(_pageData(granted.body)['outcome'], 'granted');
    expect(await outcomeOf(granting), 'granted');
    expect(await holders(), 1);
    // The revoked session admits nothing more.
    expect((await post('viewer', {}, session: session)).statusCode, 401);

    final other = await signIn(_alt);
    final linking = await begin(session: other, link: true);
    Future<void>? revoked;
    afterActorLock = () async {
      afterActorLock = null;
      // The write holds the session row, so the revoke waits for its commit.
      revoked = revoke(other);
    };
    final linked = await callback(linking, _third);
    expect(_pageData(linked.body)['outcome'], 'linked');
    await revoked;
    expect(await outcomeOf(linking), 'linked');
    expect(await accountOf(412), await accountOf(411));
    expect((await post('viewer', {}, session: other)).statusCode, 401);
  });

  test('the character changed EVE accounts', () async {
    final session = await permit();
    // Permission: the character's owner changed since sign-in.
    final granting = await begin(session: session, scoped: true);
    owners[410] = _ownerB;
    final denied = await callback(granting, _scoped);
    expect(_pageData(denied.body)['outcome'], 'ownershipChanged');
    _expectRefusalPage(denied.body, 410);
    expect(await outcomeOf(granting), 'ownershipChanged');
    expect(await holders(), 0);

    // Add-character: an unlinked character whose owner changed.
    owners[410] = _ownerA;
    await signIn(_alt);
    final actor = await signIn(_third);
    final linking = await begin(session: actor, link: true);
    owners[411] = _ownerB;
    final added = await callback(linking, _alt);
    expect(_pageData(added.body)['outcome'], 'ownershipChanged');
    _expectRefusalPage(added.body, 411);
    expect(await outcomeOf(linking), 'ownershipChanged');
    expect(await accountOf(411), isNot(await accountOf(412)));
    // The transfer is recorded: the character awaits its own sign-in.
    expect(
      await rows(
        'SELECT "awaitingSignIn" FROM esi_identity WHERE "characterId" = 411',
      ),
      [
        [true],
      ],
    );
  });

  test('a signed-in member links an unlinked alt', () async {
    final session = await signIn(_main);
    final account = await accountOf(410);
    final linking = await begin(session: session, link: true);
    final page = await callback(linking, _alt);
    expect(page.statusCode, 200);
    expect(await outcomeOf(linking), 'linked');
    expect(await accountOf(411), account);
    // The linking session keeps its bearer and signing character.
    final viewer = await post('viewer', {}, session: session);
    expect(viewer.statusCode, 200);
    expect(
      (jsonDecode(viewer.body) as Map<String, Object?>)['characterId'],
      '410',
    );
    expect(page.headers['set-cookie'], isNull);
  });

  test('the pilot adds a character', () async {
    final session = await signIn(_main);
    final linking = await begin(session: session, link: true);
    final page = await callback(linking, _alt);
    expect(page.statusCode, 200);
    final data = _pageData(page.body);
    expect(data['outcome'], 'linked');
    expect(data['name'], _name(411));
    expect(_resultOf(page.body), contains(_escapedName(411)));
    expect(await outcomeOf(linking), 'linked');
  });

  test('the pilot grants the skills permission', () async {
    final session = await permit();
    final granting = await begin(session: session, scoped: true);
    final page = await callback(granting, _scoped);
    expect(page.statusCode, 200);
    expect(_pageData(page.body)['outcome'], 'granted');
    expect(_pageData(page.body)['name'], _name(410));
    expect(_resultOf(page.body), contains(_escapedName(410)));
    expect(_resultOf(page.body), isNot(contains('<410>')));
    expect(await outcomeOf(granting), 'granted');
    expect(await rows('SELECT phase FROM esi_holder_assignment'), [
      ['serverHeld'],
    ]);
  });

  test('session/end before a late EVE reply refuses both writes', () async {
    final session = await permit();
    final linking = await begin(session: session, link: true);
    final granting = await begin(session: session, scoped: true);
    final viewer = await post('viewer', {}, session: session);
    final ref = (jsonDecode(viewer.body) as Map<String, Object?>)['sessionRef'];
    expect(
      (await post('session/end', {
        'sessionRef': ref,
      }, session: session)).statusCode,
      200,
    );
    await callback(linking, _alt);
    await callback(granting, _scoped);
    expect(await outcomeOf(linking), 'notLinked');
    expect(await outcomeOf(granting), 'notGranted');
    expect(await accountOf(411), isNull);
    expect(await holders(), 0);
  });
  test('the starting session signed out first', () async {
    final session = await signIn(_main);
    final linking = await begin(session: session, link: true);
    await revoke(session);
    final page = await callback(linking, _alt);
    expect(_pageData(page.body)['outcome'], 'notLinked');
    _expectRefusalPage(page.body, 411);
    expect(await outcomeOf(linking), 'notLinked');
    expect(await accountOf(411), isNull);
  });

  test('already on another account', () async {
    final first = await signIn(_alt);
    final joining = await begin(session: first, link: true);
    await callback(joining, _third);
    expect(await outcomeOf(joining), 'linked');
    final session = await signIn(_main);
    final linking = await begin(session: session, link: true);
    final page = await callback(linking, _alt);
    expect(_pageData(page.body)['outcome'], 'onAnotherAccount');
    _expectRefusalPage(page.body, 411);
    expect(await outcomeOf(linking), 'onAnotherAccount');
    expect(await accountOf(411), isNot(await accountOf(410)));
    expect(await accountOf(412), await accountOf(411));
  });

  group('Given a cookie call that names no session', () {
    test('a protected route does not act as the cookie', () async {
      final session = await permit();
      for (final body in [
        {'scoped': true},
        {'link': true},
      ]) {
        final reply = await post(
          'begin',
          {
            'proofDigest': sha256
                .convert(utf8.encode(newOAuthProof()))
                .toString(),
            'native': false,
            ...body,
          },
          session: session,
          name: false,
        );
        expect(reply.statusCode, 401, reason: '$body');
      }
      final optIn = await post(
        'opt-in',
        {'enabled': false},
        session: session,
        name: false,
      );
      expect(optIn.statusCode, 401);
      // Nothing changed: the opt-in is still on, so a scoped begin works.
      expect((await begin(session: session, scoped: true)).id, isNotEmpty);
      final signOut = await post('sign-out', {}, session: session, name: false);
      expect(signOut.statusCode, 401);
      expect((await post('viewer', {}, session: session)).statusCode, 200);
    });

    test(
      'the viewer check, plain sign-in and the outcome read need none',
      () async {
        final session = await signIn(_main);
        expect(
          (await post('viewer', {}, session: session, name: false)).statusCode,
          200,
        );
        final start = await begin();
        final read = await post(
          'complete',
          {'attemptId': start.id, 'proof': start.proof},
          session: session,
          name: false,
        );
        expect(read.statusCode, isNot(401));
        expect(jsonDecode(read.body), {'status': 'pending'});
      },
    );
  });

  group('Given a session the server no longer holds', () {
    Map<String, Object?> beginBody(Map<String, Object?> kind) => {
      'proofDigest': sha256.convert(utf8.encode(newOAuthProof())).toString(),
      'native': false,
      ...kind,
    };

    test('opt-in and scoped and link begin answer 401', () async {
      final session = await permit();
      await revoke(session);
      expect(
        (await post('opt-in', {'enabled': true}, session: session)).statusCode,
        401,
      );
      for (final kind in [
        {'scoped': true},
        {'link': true},
      ]) {
        final reply = await post('begin', beginBody(kind), session: session);
        expect(reply.statusCode, 401, reason: '$kind');
      }
    });

    test('a live session without permission keeps 403', () async {
      final session = await signIn(_main);
      final reply = await post(
        'begin',
        beginBody({'scoped': true}),
        session: session,
      );
      expect(reply.statusCode, 403);
    });

    test('an inconclusive lookup answers 503', () async {
      final session = await permit();
      beforeSession = () async {
        beforeSession = null;
        throw StateError('database unavailable');
      };
      final reply = await post('opt-in', {'enabled': true}, session: session);
      expect(reply.statusCode, 503);
    });
  });

  test('a write that throws is reported as unconfirmed', () async {
    final session = await permit();
    final linking = await begin(session: session, link: true);
    beforeSession = () async {
      beforeSession = null;
      throw StateError('the write lost its connection');
    };
    final page = await callback(linking, _alt);
    expect(page.statusCode, 503);
    expect(_pageData(page.body)['outcome'], 'unconfirmed');
    // The starting tab is told the same: nothing is known.
    final reply = await post('complete', {
      'attemptId': linking.id,
      'proof': linking.proof,
    });
    expect(jsonDecode(reply.body), {'status': 'unknown'});
  });
}
