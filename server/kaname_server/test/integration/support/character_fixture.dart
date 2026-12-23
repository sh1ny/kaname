import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jose/jose.dart';
import 'package:kaname_esi/kaname_esi.dart';
import 'package:kaname_esi_scheduler/kaname_esi_scheduler.dart';
import 'package:kaname_esi_sso/kaname_esi_sso.dart';
import 'package:kaname_esi_vault/kaname_esi_vault.dart';
import 'package:kaname_server/src/esi/esi_call_log_store.dart';
import 'package:kaname_server/src/esi/member_roster_endpoint.dart';
import 'package:kaname_server/src/esi/member_roster_store.dart';
import 'package:kaname_server/src/esi/proof_admission.dart';
import 'package:kaname_server/src/esi/server_esi_vault.dart';
import 'package:kaname_server/src/esi/server_sso_grants.dart';
import 'package:kaname_server/src/esi/sso_handoff.dart';
import 'package:kaname_server/src/esi/sso_route.dart';
import 'package:kaname_server/src/esi/sso_sessions.dart';
import 'package:kaname_server/src/esi/sso_skills.dart';
import 'package:kaname_server/src/generated/protocol.dart';
import 'package:kaname_server/src/network/trusted_proxies.dart';
import 'package:kaname_server/src/privacy/privacy_scope.dart';
import 'package:kaname_server/src/sharing/sharing_policy_store.dart';
import 'package:serverpod/serverpod.dart';
import 'package:test/test.dart';

import 'in_process_pod.dart';
import 'test_access.dart';

/// Proof and attempt cookie stay in the initiating app.
typedef Approval = ({
  String attempt,
  String proof,
  String state,
  String? cookie,
});

/// Live HTTP, Postgres and encrypted server grants without contacting CCP.
final class CharacterFixture {
  static const origin = 'https://kaname.test';
  static const scope = 'esi-skills.read_skills.v1';
  final main = newOAuthProof();
  final alt = newOAuthProof();
  final client = http.Client();
  late final InProcessPod pod;
  late final ServerEsiVault vault;
  late final SsoSessions sessions;
  late final ServerSsoGrants grants;
  late final EsiScheduler _scheduler;
  late final int account;
  DateTime now = DateTime.utc(2026, 12, 12);
  Future<void> Function()? beforeSession;

  /// Runs after a request holds a character's lock, such as to move the
  /// clock past a proof deadline.
  Future<void> Function(int character)? afterCharacterLock;

  /// Observes every live-session lookup the session store makes.
  void Function()? onLiveLookup;

  /// Runs after the Skills route's live-session lookup, before the gate.
  Future<void> Function()? afterSkillsViewer;

  /// Runs after handoff preparation's live-session lookup.
  Future<void> Function()? afterMoveLookup;
  void Function()? onSessionRead;
  int exchanges = 0;
  bool disabled = false;
  late void Function() restart;
  final wires = <(String, String?)>[];
  final receipts = <EsiCallLogEntry>[];
  Future<void> Function()? beforeWireReply;
  Future<void> Function()? beforeAppend;
  Future<void> Function()? beforeReservation;
  late final history = EsiCallLogStore(now: () => now);

  Future<http.Response> readSkills({
    String? bearer,
    int id = 410,
    String revision = '0',
  }) => post('character-skills', {
    'characterId': '$id',
    'revision': revision,
  }, bearer: bearer);

  /// Waits for admitted receipt writes and their hooks to finish.
  ///
  /// Call this before reading receipts or starting work that depends on a
  /// previous append. The HTTP response does not wait for the receipt.
  Future<void> drainReceipts() => _scheduler.drainCallLog();

  Future<List<int>> visible(String credential) => use((s) async {
    final viewer = (await sessions.viewerForRefresh(s, credential))!;
    // The request carries the bearer; authentication selects its session.
    s.updateAuthenticated(await sessions.authenticate(s, credential));
    final rows = await history.ownReceipts(s, (
      session: viewer.sessionId,
      account: viewer.accountId,
    ));
    return [for (final r in rows.rows) r.character];
  });

  static final _signing = JsonWebKey.generate('RS256', keyBitLength: 2048);
  int approvedCharacter = 410;
  String approvedOwner = 'alt-owner';
  String approvedName = 'Name in JWT';
  bool skills = true;
  Future<void> Function()? beforeExchange;
  Future<void> Function()? beforeGrantCommit;

  /// Sends an expired token through the real refresh; off, every refresh
  /// comes back unverified.
  bool refreshes = false;

  /// Runs after a read was admitted, just before its token refresh starts.
  Future<void> Function()? beforeRefresh;

  /// Lets EVE answer a refresh with a real rejection.
  bool rejectsRefresh = false;

  Future<http.Response> _eve(http.Request request) async {
    const host = 'https://login.eveonline.com';
    if (request.url.path.startsWith('/.well-known/')) {
      return http.Response(
        jsonEncode({
          'authorization_endpoint': '$host/authorize',
          'token_endpoint': '$host/token',
          'jwks_uri': '$host/jwks',
        }),
        200,
      );
    }
    if (request.url.path == '/jwks') {
      final jwk = _signing.toJson();
      return http.Response(
        jsonEncode({
          'keys': [
            {
              'kty': 'RSA',
              'kid': 'fixture',
              'use': 'sig',
              'alg': 'RS256',
              for (final k in ['n', 'e'])
                k: (jwk[k] as String).replaceAll('=', ''),
            },
          ],
        }),
        200,
      );
    }
    exchanges++;
    await beforeExchange?.call();
    if (rejectsRefresh && request.bodyFields['grant_type'] == 'refresh_token') {
      return http.Response(jsonEncode({'error': 'invalid_grant'}), 400);
    }
    final signer = JsonWebSignatureBuilder()
      ..stringContent = jsonEncode({
        'iss': 'login.eveonline.com',
        'aud': ['server', 'EVE Online'],
        'sub': 'CHARACTER:EVE:$approvedCharacter',
        'name': approvedName,
        'owner': approvedOwner,
        'exp':
            now.add(const Duration(minutes: 10)).millisecondsSinceEpoch ~/ 1000,
        if (skills) 'scp': [scope],
      })
      ..addRecipient(
        JsonWebKey.fromJson({..._signing.toJson(), 'kid': 'fixture'}),
        algorithm: 'RS256',
      );
    return http.Response(
      jsonEncode({
        'token_type': 'Bearer',
        'refresh_token': 'refresh-secret',
        'access_token': signer.build().toCompactSerialization(),
      }),
      200,
    );
  }

  Map<String, String> cookie(String session) => headers()
    ..remove('authorization')
    ..addAll({
      'cookie': '__Host-kaname-session=$session',
      'x-serverpod-auth-mode': 'cookie',
      'x-kaname-session': ssoSessionRef(ssoDigest(session)),
    });

  Future<Approval> begin({
    bool native = false,
    String revision = '0',
    int id = 410,
  }) async {
    final proof = newOAuthProof();
    final response = await post('character-allow', {
      'characterId': '$id',
      'revision': revision,
      'permission': 'skills',
      'proofDigest': ssoDigest(proof),
      'native': native,
      if (native) ...{'nativeReturn': 1, 'delivery': 'code'},
      if (!native) 'returnTo': '/settings',
    }, custom: native ? headers() : cookie(main));
    expect(response.statusCode, 200, reason: response.body);
    final body = jsonDecode(response.body) as Map<String, Object?>;
    final url = Uri.parse(body['authorizationUrl']! as String);
    expect(url.queryParameters['scope'], scope);
    return (
      attempt: body['attemptId']! as String,
      proof: proof,
      state: url.queryParameters['state']!,
      cookie: response.headers['set-cookie']?.split(';').first,
    );
  }

  Future<http.Response> callback(Approval a) => client.get(
    uri('callback?code=fixture&state=${a.state}'),
    headers: headers()
      ..remove('authorization')
      ..addAll({'cookie': ?a.cookie}),
  );

  Future<http.Response> complete(Approval a, {String? code, String? bearer}) =>
      post(
        'complete',
        {
          'attemptId': a.attempt,
          'proof': a.proof,
          'scoped': true,
          'code': ?code,
        },
        bearer: bearer,
        custom: a.cookie == null ? null : (headers()..remove('authorization')),
      );

  Future<String> outcome(Approval a) async {
    final reply = await complete(a);
    expect(reply.statusCode, 200, reason: reply.body);
    return (jsonDecode(reply.body) as Map<String, Object?>)['outcome']!
        as String;
  }

  Future<T> use<T>(Future<T> Function(Session) action) =>
      pod.pod.withSession(action, enableLogging: false);

  /// Runs [action] signed in as the pilot the fixture starts with.
  Future<T> signedIn<T>(Future<T> Function(Session) action) => use((s) async {
    s.updateAuthenticated(await sessions.authenticate(s, main));
    return action(s);
  });

  Future<void> start({ScopePolicy? policy, bool admin = true}) async {
    late SsoRoute route;
    pod = await InProcessPod.start(
      authenticationHandler: (session, bearer) =>
          sessions.authenticate(session, bearer),
      middleware: [
        MemberRosterIngress().middleware,
        (next) =>
            (request) => (disabled
            ? SsoRoute.disabledMiddleware
            : route.middleware)(next)(request),
      ],
    );
    addTearDown(pod.stop);
    addTearDown(client.close);
    MemberRosterStore.install(pod.pod, null);
    SharingPolicyStore(policy, now: () => now, report: (_) {}).bind(pod.pod);
    sessions = SsoSessions(
      now: () {
        onSessionRead?.call();
        return now;
      },
      onLiveLookup: () => onLiveLookup?.call(),
      afterCharacterLock: (id) async => await afterCharacterLock?.call(id),
    )..bind(pod.pod);
    await use((s) async {
      final info = await addTestSigner(
        s,
        character: 409,
        digest: ssoDigest(main),
        admin: admin,
      );
      account = int.parse(info.userIdentifier);
      final target = await SsoIdentityRow.db.insertRow(
        s,
        SsoIdentityRow(
          characterId: 410,
          accountId: account,
          owner: 'alt-owner',
          characterName: 'Linked pilot',
          blocked: false,
        ),
      );
      await SsoSessionRow.db.insertRow(
        s,
        SsoSessionRow(
          identityId: target.id!,
          accountId: account,
          digest: ssoDigest(alt),
          expiresAt: now.add(const Duration(days: 1)),
        ),
      );
    });
    final upstream = MockClient(_eve);
    addTearDown(upstream.close);
    final oauth = CcpOAuth(upstream, now: () => now);
    final registration = CcpConfidential(
      'server',
      Uri.parse('$origin/auth/esi/callback'),
      'test',
    );
    final verifier = CcpJwtVerifier(
      now: () => now,
      loadKeys: oauth.loadSigningKeys,
    );
    vault = createServerEsiVault(
      pod.pod,
      now: () => now,
      beforeGrantCommit: () async => await beforeGrantCommit?.call(),
      readKey: () => base64Encode(List.filled(32, 18)),
      refresh: (authorization, token) async {
        if (!refreshes) return const VaultRefreshUnverifiedGrant();
        await beforeRefresh?.call();
        return use((s) => grants.refresh(s, authorization, token));
      },
    );
    grants = ServerSsoGrants(
      sessions: sessions,
      gate: sessions.gate,
      vault: vault,
      oauth: oauth,
      verifier: verifier,
      registration: registration,
    );
    _scheduler = EsiScheduler(
      state: MemorySchedulerState(),
      key: List.filled(32, 11),
      now: () => now,
      callLog: (entry) async {
        await beforeAppend?.call();
        receipts.add(entry);
        await use((s) => history.append(s, entry));
      },
      send: (request, token, _) async {
        wires.add((request.target.path, token));
        await beforeWireReply?.call();
        return WireResponse(
          EsiResponse(
            status: 200,
            body: Uint8List.fromList(
              utf8.encode('{"skills":[],"total_sp":1200}'),
            ),
          ),
        );
      },
    );
    restart = () {
      route = SsoRoute(
        handoff: SsoHandoff(
          sessions: sessions,
          vault: vault.vault,
          now: () => now,
          grants: grants,
          beforeReservation: () async => await beforeReservation?.call(),
        ),
        skills: ServerSsoSkills(
          sessions: sessions,
          grants: grants,
          vault: vault.vault,
          clientId: 'server',
          client: (principal) =>
              _scheduler.client(EsiPriority.interactive, principal: principal),
          afterViewerLookup: () async => await afterSkillsViewer?.call(),
        ),
        afterMoveLookup: () async => await afterMoveLookup?.call(),
        registration: registration,
        allowLocalHttp: false,
        trustedProxies: TrustedProxies.parse('127.0.0.1,::1'),
        oauth: oauth,
        verifier: verifier,
        sessions: sessions,
        grants: grants,
        now: () => now,
        withSession: <T>(Future<T> Function(Session) action) async {
          await beforeSession?.call();
          return use(action);
        },
      );
    };
    restart();
  }

  /// Seeds an independent, committed grant without exercising the approval API.
  Future<void> seed({
    int id = 410,
    ScopePolicy? requiredPolicy,
    bool consentOnly = false,
  }) => use(
    (s) => s.db.transaction((tx) async {
      final identity = (await SsoIdentityRow.db.findFirstRow(
        s,
        where: (t) => t.characterId.equals(id),
        transaction: tx,
      ))!;
      final policy = requiredPolicy ?? ScopePolicy.personalSkills;
      var fingerprint = policy.fingerprint;
      if (requiredPolicy == null) {
        final consent = await SsoOptInRow.db.insertRow(
          s,
          SsoOptInRow(
            identityId: identity.id!,
            owner: identity.owner,
            scopeClass: ScopeClass.characterSkills.name,
            policyFingerprint: fingerprint,
          ),
          transaction: tx,
        );
        fingerprint = '$fingerprint:${consent.id}';
      }
      if (consentOnly) return;
      final activated = await vault.activateScoped(
        Opener.forTest(s, tx),
        character: id,
        holder: ServerSsoGrants.holder,
        refreshToken: 'test-refresh-$id',
        bearer: VaultBearer(
          'test-access-$id',
          now.add(const Duration(hours: 1)),
        ),
        admit: ProofAdmission(DateTime.utc(9999), () => now),
      );
      expect(activated, isA<VaultActivated>());
      await SsoHolderRow.db.insertRow(
        s,
        SsoHolderRow(
          characterId: id,
          generation: 7,
          phase: 'serverHeld',
          vaultGeneration:
              (activated as VaultActivated).authorization.generation,
          grantFingerprint: fingerprint,
          requestedScopes: [scope],
          proofDigest: ssoDigest('saved proof'),
          takeClosures: 3,
        ),
        transaction: tx,
      );
    }),
  );

  Future<void> sql(String statement) => use((s) async {
    await s.db.unsafeExecute(statement);
  });

  Map<String, String> headers({String? bearer}) => {
    'content-type': 'application/json',
    'origin': origin,
    'x-forwarded-proto': 'https',
    'x-forwarded-host': 'kaname.test',
    'authorization': 'Bearer ${bearer ?? main}',
  };

  Uri uri(String action) => Uri.parse('${pod.baseUrl}auth/esi/$action');

  Future<http.Response> post(
    String action,
    Object input, {
    String? bearer,
    Map<String, String>? custom,
  }) => client.post(
    uri(action),
    headers: custom ?? headers(bearer: bearer),
    body: input is String ? input : jsonEncode(input),
  );

  Future<Map<String, Object?>> details({int id = 410, String? bearer}) async {
    final reply = await post('character-access', {
      'characterId': '$id',
    }, bearer: bearer);
    expect(reply.statusCode, 200, reason: reply.body);
    return jsonDecode(reply.body) as Map<String, Object?>;
  }

  Future<http.Response> remove({
    int id = 410,
    String revision = '0',
    String? bearer,
  }) => post('character-remove', {
    'characterId': '$id',
    'revision': revision,
    'permission': 'skills',
  }, bearer: bearer);
}
