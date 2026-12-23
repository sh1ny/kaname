import 'dart:async';
import 'dart:convert';
import 'dart:io' show WebSocket;
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jose/jose.dart';
import 'package:kaname_esi/kaname_esi.dart';
import 'package:kaname_esi_scheduler/kaname_esi_scheduler.dart';
import 'package:kaname_esi_sso/kaname_esi_sso.dart';
import 'package:kaname_esi_vault/kaname_esi_vault.dart';
import 'package:kaname_server/src/esi/esi_call_log_endpoint.dart';
import 'package:kaname_server/src/esi/esi_call_log_store.dart';
import 'package:kaname_server/src/esi/member_accounts.dart';
import 'package:kaname_server/src/esi/member_roster_endpoint.dart';
import 'package:kaname_server/src/esi/server_esi_vault.dart';
import 'package:kaname_server/src/esi/server_sso_grants.dart';
import 'package:kaname_server/src/esi/sso_handoff.dart';
import 'package:kaname_server/src/esi/sso_route.dart';
import 'package:kaname_server/src/esi/sso_sessions.dart';
import 'package:kaname_server/src/esi/sso_skills.dart';
import 'package:kaname_server/src/generated/protocol.dart';
import 'package:kaname_server/src/network/trusted_proxies.dart';
import 'package:kaname_server/src/privacy/privacy_scope.dart'
    show CharacterRead, LiveViewer;
import 'package:kaname_server/src/sharing/sharing_policy_store.dart';
import 'package:serverpod/serverpod.dart';
import 'package:test/test.dart';

import '../esi_call_log_test.dart' show seed;
import '../support/account_change.dart';
import '../support/in_process_pod.dart';
import '../support/observe_postgres_lock.dart';
import '../support/observed_database_session.dart';
import '../support/opener.dart';
import '../support/test_access.dart';
import '../support/unlink_snapshot.dart';

const _serverId = 'fake-server';
const _serverSecret = 'fake-confidential-sentinel';
const _origin = 'https://kaname.test';
const _ccp = 'https://login.eveonline.com';
const _skills = 'esi-skills.read_skills.v1';
const _identityCode = 'fixture-identity-code';
const _scopedCode = 'fixture-skills-code';
const _refresh = 'fixture-refresh-secret';
const _rotated = 'fixture-rotated-refresh-secret';
const _newOwner = 'RElGRkVSRU5U';
final _key = base64Encode(List.filled(32, 123));
final _redirect = Uri.parse('$_origin/auth/esi/callback');

typedef _Started = ({String id, String state, String? cookie, String proof});

void main() {
  late InProcessPod pod;
  late DateTime clock;
  late Duration identityLifetime;
  late http.Client browser;
  late int exchanges;
  late int refreshes;
  late int activityTransactions;
  late List<String> issued;
  late List<EsiCallLogEntry> receipts;
  late EsiScheduler scheduler;
  late bool rateLimited;
  late bool failViewerLookup;
  late String owner;
  late int characterId;
  late Future<void> Function(String bearer)? beforeRpcAuth;
  late Future<void> Function()? afterRpcAuth;
  late Future<void> Function()? beforeSkillsWire;
  Future<void> Function()? beforeSkillsAdmission;
  late Future<void> Function()? beforeRefresh;
  late Future<void> Function()? beforeLinkProofRecheck;
  Future<void> Function(int)? afterCharacterLock;
  var unboundedCharacterLock = false;
  var extendDriverWait = false;
  Future<void> Function()? afterVaultLock;
  Future<void> Function()? afterVaultWrite;
  Future<void> Function()? beforeGrantCommit;
  DateTime Function()? exclusionClock;
  Future<void> Function(Session, Transaction)? beforeViewerRead;
  Future<void> Function()? beforeViewerHolder;
  Future<void> Function()? beforeTransferCommit;
  Future<void> Function(Session, Transaction)? afterAccountLock;
  // Unlike afterAccountLock, offered to every session until the test ends.
  Future<void> Function(Session, Transaction)? anyAccountLock;
  Future<void> Function()? beforeViewerReply;
  late bool persistReceipts;
  late int expectedReader;
  late JsonWebKey signing;
  Future<void> Function()? beforeSession;
  Future<void> Function()? beforeReservation;
  Future<void> Function()? beforeTakeReply;
  late ServerSsoGrants grants;
  late EsiTokenVault vault;

  setUpAll(() => signing = JsonWebKey.generate('RS256', keyBitLength: 2048));

  setUp(() async {
    clock = DateTime.utc(2026, 11, 25, 10);
    identityLifetime = const Duration(minutes: 20);
    exchanges = 0;
    refreshes = 0;
    activityTransactions = 0;
    rateLimited = false;
    failViewerLookup = false;
    issued = [];
    receipts = [];
    owner = 'VEVTVCBPTkxZ';
    characterId = 410;
    beforeRpcAuth = null;
    afterRpcAuth = null;
    beforeSkillsWire = null;
    beforeSkillsAdmission = null;
    beforeRefresh = null;
    beforeLinkProofRecheck = null;
    afterCharacterLock = null;
    unboundedCharacterLock = false;
    extendDriverWait = false;
    afterVaultLock = null;
    afterVaultWrite = null;
    beforeGrantCommit = null;
    exclusionClock = null;
    beforeViewerRead = null;
    beforeViewerHolder = null;
    afterAccountLock = null;
    anyAccountLock = null;
    beforeTransferCommit = null;
    beforeViewerReply = null;
    beforeSession = null;
    beforeReservation = null;
    beforeTakeReply = null;
    persistReceipts = false;
    expectedReader = 410;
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
      expect(request.url.path, '/token');
      expect(
        request.headers['authorization'],
        'Basic ${base64.encode(utf8.encode('$_serverId:$_serverSecret'))}',
      );
      final form = request.bodyFields;
      final rotating = form['grant_type'] == 'refresh_token';
      if (rotating) {
        final hook = beforeRefresh;
        if (hook != null) await hook();
        expect(form['refresh_token'], _refresh);
        refreshes++;
      } else {
        expect(form['grant_type'], 'authorization_code');
        exchanges++;
      }
      final scoped = rotating || form['code'] == _scopedCode;
      final key = JsonWebKey.fromJson({...signing.toJson(), 'kid': 'fixture'});
      final signer = JsonWebSignatureBuilder()
        ..stringContent = jsonEncode({
          'iss': 'login.eveonline.com',
          'aud': [_serverId, 'EVE Online'],
          'sub': 'CHARACTER:EVE:$characterId',
          'name': 'Synthetic <Pilot>',
          'owner': owner,
          'exp': clock.add(identityLifetime).millisecondsSinceEpoch ~/ 1000,
          if (scoped) 'scp': [_skills],
        })
        ..addRecipient(key, algorithm: 'RS256');
      final token = signer.build().toCompactSerialization();
      issued.add(token);
      return http.Response(
        jsonEncode({
          'token_type': 'Bearer',
          'refresh_token': rotating ? _rotated : _refresh,
          'access_token': token,
        }),
        200,
      );
    });
    browser = http.Client();
    addTearDown(browser.close);
    addTearDown(upstream.close);
    final oauth = CcpOAuth(upstream, now: () => clock);
    final callLog = EsiCallLogStore(now: () => exclusionClock?.call() ?? clock);
    final sessions = SsoSessions(
      bootstrapCharacters: {409},
      callLog: callLog,
      afterCharacterLock: (id) async => await afterCharacterLock?.call(id),
      onActivityTransaction: () => activityTransactions++,
      now: () {
        if (failViewerLookup) {
          throw const FormatException('synthetic lookup failure');
        }
        return clock;
      },
    );
    final registration = CcpConfidential(_serverId, _redirect, _serverSecret);
    final verifier = CcpJwtVerifier(
      now: () => clock,
      loadKeys: oauth.loadSigningKeys,
    );
    late final SsoRoute route;
    pod = await InProcessPod.start(
      middleware: [
        (next) => (request) async {
          final response = await route.middleware(next)(request);
          if (request.url.path == '/auth/esi/viewer') {
            await beforeViewerReply?.call();
          }
          if (request.url.path == '/auth/esi/take-intent') {
            await beforeTakeReply?.call();
          }
          return response;
        },
        MemberRosterIngress().middleware,
      ],
      authenticationHandler: (session, bearer) async {
        if (!route.acceptsRpcSession(session)) return null;
        final beforeAuth = beforeRpcAuth;
        if (beforeAuth != null) await beforeAuth(bearer);
        final current = await sessions.authenticate(session, bearer);
        final afterAuth = afterRpcAuth;
        if (afterAuth != null) await afterAuth();
        return current;
      },
    );
    sessions.bind(pod.pod);
    EsiCallLogReads(EsiCallLogStore(now: () => clock)).bind(pod.pod);
    bindTestAccess(pod.pod);
    addTearDown(pod.stop);
    Future<T> withSession<T>(Future<T> Function(Session) action) =>
        pod.pod.withSession<T>((session) async {
          await beforeSession?.call();
          final probe = beforeViewerRead;
          final holder = beforeViewerHolder;
          final accountLock = afterAccountLock ?? anyAccountLock;
          final commit = beforeTransferCommit;
          final unbounded = unboundedCharacterLock;
          final driverWait = extendDriverWait;
          extendDriverWait = false;
          if (probe == null &&
              holder == null &&
              !unbounded &&
              accountLock == null &&
              commit == null) {
            return driverWait
                ? withPostgresWaitBarrier(() => action(session))
                : action(session);
          }
          beforeViewerRead = null;
          beforeViewerHolder = null;
          unboundedCharacterLock = false;
          afterAccountLock = null;
          beforeTransferCommit = null;
          final observed = ObservedDatabaseSession(
            session,
            afterBegin: probe == null ? null : (tx) => probe(session, tx),
            beforeCommit: commit,
            // The viewer's holder read follows its live lookup, the first
            // read in its transaction, through the privacy scope.
            afterFirstRead: holder,
            afterAccountLock: accountLock == null
                ? null
                : (tx) => accountLock(session, tx),
            unboundedFirstLock: unbounded,
          );
          try {
            return driverWait
                ? await withPostgresWaitBarrier(() => action(observed))
                : await action(observed);
          } finally {
            await observed.close();
          }
        }, enableLogging: false);
    final serverVault = createServerEsiVault(
      pod.pod,
      now: () => clock,
      readKey: () => _key,
      afterLock: () async => await afterVaultLock?.call(),
      afterWrite: () async => await afterVaultWrite?.call(),
      beforeGrantCommit: () async => await beforeGrantCommit?.call(),
      refresh: (authorization, token) => withSession(
        (session) => grants.refresh(session, authorization, token),
      ),
    );
    vault = serverVault.vault;
    SharingPolicyStore(
      ScopePolicy.parse(
        '{"revision":1,"enabledModules":["personalSkills"],"classes":{"characterSkills":"optional"}}',
      ),
    ).bind(pod.pod);
    grants = ServerSsoGrants(
      sessions: sessions,
      gate: sessions.gate,
      vault: serverVault,
      oauth: oauth,
      verifier: verifier,
      registration: registration,
    );
    scheduler = EsiScheduler(
      state: _AdmissionBarrier(() => beforeSkillsAdmission?.call()),
      key: List.filled(32, 11),
      now: () => clock,
      callLog: (receipt) async {
        receipts.add(receipt);
        if (persistReceipts) {
          await withSession(
            (s) => EsiCallLogStore(now: () => clock).append(s, receipt),
          );
        }
      },
      send: (request, token, _) async {
        expect(request.target.path, '/characters/$expectedReader/skills');
        expect(issued, contains(token));
        final beforeWire = beforeSkillsWire;
        if (beforeWire != null) await beforeWire();
        if (rateLimited) {
          return WireResponse(
            EsiResponse(status: 429, headers: const {'retry-after': '45'}),
          );
        }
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
        afterActorLock: (_, _) async => await beforeLinkProofRecheck?.call(),
      ),
      now: () => clock,
      grants: grants,
      handoff: SsoHandoff(
        sessions: sessions,
        vault: vault,
        now: () => clock,
        beforeReservation: () async => await beforeReservation?.call(),
      ),
      skills: ServerSsoSkills(
        sessions: sessions,
        grants: grants,
        vault: vault,
        clientId: _serverId,
        client: (principal) =>
            scheduler.client(EsiPriority.interactive, principal: principal),
      ),
      withSession: withSession,
    );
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
    String? bearer,
  }) => browser.post(
    Uri.parse('${pod.baseUrl}auth/esi/$path'),
    headers: {
      ...headers(cookie: cookie, ip: ip),
      if (bearer != null) 'authorization': 'Bearer $bearer',
    },
    body: jsonEncode(body),
  );

  /// Begins an attempt. A bearer credential only starts a native attempt, so
  /// [native] defaults to `true` with one and to `false` without.
  Future<_Started> begin({
    bool? native,
    String? bearer,
    bool link = false,
    String ip = '192.0.2.1',
  }) async {
    native ??= bearer != null;
    final proof = newOAuthProof();
    final response = await post(
      'begin',
      {
        'proofDigest': sha256.convert(utf8.encode(proof)).toString(),
        'native': native,
        if (native) ...{'nativeReturn': 1, 'delivery': 'code'},
        if (link) 'link': true else if (bearer != null) 'scoped': true,
      },
      bearer: bearer,
      ip: ip,
    );
    expect(response.statusCode, 200);
    final data = jsonDecode(response.body) as Map<String, Object?>;
    final url = Uri.parse(data['authorizationUrl'] as String);
    expect(url.origin, _ccp);
    expect(url.queryParameters['redirect_uri'], _redirect.toString());
    final setCookie = response.headers['set-cookie'];
    if (!native) {
      expect(setCookie, contains('Secure'));
      expect(setCookie, contains('HttpOnly'));
      expect(setCookie, contains('SameSite=Lax'));
      expect(setCookie, startsWith('__Host-'));
    }
    return (
      id: data['attemptId'] as String,
      state: url.queryParameters['state']!,
      cookie: setCookie?.split(';').first,
      proof: proof,
    );
  }

  Future<http.Response> rawCallback(
    _Started start, {
    bool withCookie = true,
    String? query,
    String? host,
    String? userAgent,
  }) {
    return browser.get(
      Uri.parse(
        '${pod.baseUrl}auth/esi/callback?${query ?? 'code=$_identityCode&state=${start.state}'}',
      ),
      headers: {
        ...headers(cookie: withCookie ? start.cookie : null),
        'x-forwarded-host': ?host,
        'user-agent': ?userAgent,
      },
    );
  }

  /// The typed code each native attempt's callback page showed, by attempt id.
  final shownCodes = <String, String>{};

  Future<http.Response> callback(
    _Started start, {
    bool withCookie = true,
    String? query,
    String? host,
  }) async {
    final reply = await rawCallback(
      start,
      withCookie: withCookie,
      query: query,
      host: host,
    );
    final shown = RegExp(r'<code>([A-Za-z0-9_-]+)</code>')
        .firstMatch(reply.body);
    if (shown != null) shownCodes[start.id] = shown.group(1)!;
    return reply;
  }

  Future<http.Response> complete(
    _Started start, {
    String? code,
    bool typed = true,
    bool withCookie = true,
    String? bearer,
    bool link = false,
    bool scoped = false,
    String? system,
  }) => post(
    'complete',
    {
      'attemptId': start.id,
      'proof': start.proof,
      'code': ?(code ?? (typed ? shownCodes[start.id] : null)),
      'system': ?system,
      if (link) 'link': true,
      if (scoped) 'scoped': true,
    },
    cookie: withCookie ? start.cookie : null,
    bearer: bearer,
  );

  /// The session a callback sets, read from its cookie.
  String sessionIn(http.Response reply) {
    final cookie = reply.headers['set-cookie']!;
    expect(cookie, startsWith('__Host-kaname-session='));
    expect(cookie, contains('HttpOnly'));
    return cookie.split(';').first.substring('__Host-kaname-session='.length);
  }

  /// The session a finished web callback set, described by its viewer.
  Future<Map<String, Object?>> sessionOf(http.Response page) async {
    expect(page.statusCode, 200);
    final session = sessionIn(page);
    final viewer = await post('viewer', {}, bearer: session);
    expect(viewer.statusCode, 200);
    return {
      ...(jsonDecode(viewer.body) as Map<String, Object?>),
      'session': session,
    };
  }

  /// Signs in on the web: the callback finishes it and sets the cookie, so
  /// the session value is read from that cookie and described by the viewer.
  Future<Map<String, Object?>> signIn() async {
    final start = await begin();
    return sessionOf(await callback(start));
  }

  Future<void> authorize(String session) async {
    expect(
      (await post('opt-in', {'enabled': true}, bearer: session)).statusCode,
      200,
    );
    final attempt = await begin(bearer: session);
    expect(
      (await callback(
        attempt,
        query: 'code=$_scopedCode&state=${attempt.state}',
      )).statusCode,
      200,
    );
    expect(
      (await complete(attempt, bearer: session, scoped: true)).statusCode,
      200,
    );
  }

  for (final phase in ['vault lock', 'vault write', 'holder write']) {
    test(
      'scope authorization expires at the $phase without replacing authority',
      () async {
        final bearer = (await signIn())['session'] as String;
        await authorize(bearer);

        Future<List<String>> persisted() => pod.pod.withSession((s) async {
          final rows = await s.db.unsafeQuery('''
          SELECT to_jsonb(v)::text FROM esi_token_vault v
          UNION ALL SELECT to_jsonb(h)::text FROM esi_holder_assignment h
          ORDER BY 1
        ''');
          return rows.map((row) => row.single as String).toList();
        }, enableLogging: false);

        final original = await persisted();
        expect(original, hasLength(2));
        final deadline = clock.add(const Duration(minutes: 5));
        final attempt = await begin(bearer: bearer);
        expect(
          (await callback(
            attempt,
            query: 'code=$_scopedCode&state=${attempt.state}',
          )).statusCode,
          200,
        );
        final reached = Completer<void>();
        final resume = Completer<void>();
        Future<void> barrier() async {
          reached.complete();
          await resume.future;
        }

        switch (phase) {
          case 'vault lock':
            afterVaultLock = barrier;
          case 'vault write':
            afterVaultWrite = barrier;
          case 'holder write':
            beforeGrantCommit = barrier;
        }
        final pending = complete(attempt, bearer: bearer, scoped: true);
        late http.Response reply;
        try {
          await Future.any<void>([
            reached.future,
            pending.then(
              (_) => fail('Scope activation did not reach the $phase.'),
            ),
          ]);
          final lock = await pod.pod.withSession(
            (s) => s.db.unsafeQuery(
              'SELECT pg_try_advisory_xact_lock(-2147483648, 410)',
            ),
            enableLogging: false,
          );
          expect(lock.single.single, isFalse);
          expect(await persisted(), original);
          clock = deadline;
        } finally {
          afterVaultLock = null;
          afterVaultWrite = null;
          beforeGrantCommit = null;
          resume.complete();
          reply = await pending;
        }
        expect(reply.statusCode, 403);
        expect(await persisted(), original);
        await authorize(bearer);
        expect(await persisted(), isNot(original));
        expect((await post('skills', {}, bearer: bearer)).statusCode, 200);
      },
      timeout: const Timeout(Duration(minutes: 3)),
    );
  }

  Future<String> prepare(String session) async {
    final reply = await post('take-intent', {
      'action': 'prepare',
    }, bearer: session);
    expect(reply.statusCode, 200);
    return (jsonDecode(reply.body) as Map<String, Object?>)['sourceEpoch']
        as String;
  }

  Future<http.Response> intent(
    String action,
    String session,
    String epoch,
    String proof,
  ) => post('take-intent', {
    'action': action,
    'sourceEpoch': epoch,
    'proof': proof,
  }, bearer: session);

  void expectClosed(http.Response reply, String epoch) {
    expect(reply.statusCode, 200);
    expect(jsonDecode(reply.body), {
      'status': 'notAccepted',
      'sourceEpoch': epoch,
    });
  }

  test(
    'Reconciliation prevents a delayed start from taking the holder',
    () async {
      final session = (await signIn())['session'] as String;
      await authorize(session);
      final epoch = await prepare(session);
      final proof = newOAuthProof();
      await intent(
        'reconcile',
        session,
        epoch,
        proof,
      ); // Simulate a lost reply.
      expectClosed(await intent('reconcile', session, epoch, proof), epoch);
      expectClosed(await intent('start', session, epoch, proof), epoch);
      expect((await post('skills', {}, bearer: session)).statusCode, 200);

      // An intentional second closure waits out the closure cooldown.
      clock = clock.add(const Duration(minutes: 1));
      final next = await prepare(session);
      expectClosed(
        await intent('reconcile', session, next, newOAuthProof()),
        next,
      );
      expect(
        (await intent('reconcile', session, epoch, proof)).statusCode,
        202,
      );
    },
  );

  test('A lost closure reply can be retried during the cooldown', () async {
    final session = (await signIn())['session'] as String;
    await authorize(session);
    final epoch = await prepare(session);
    final proof = newOAuthProof();
    Future<(int?, DateTime?)> closure() => pod.pod.withSession((db) async {
      final row = (await inOpener(
        db,
        (open) => ServerSsoGrants.assignment(open, 410),
      ))!;
      return (row.takeClosures, row.lastTakeClosureAt);
    }, enableLogging: false);

    final closedAt = clock;
    // Simulate a lost reply.
    expectClosed(await intent('reconcile', session, epoch, proof), epoch);
    final committed = await closure();
    expect(committed, (1, closedAt));

    clock = clock.add(const Duration(seconds: 30));
    expectClosed(await intent('reconcile', session, epoch, proof), epoch);
    expectClosed(await intent('start', session, epoch, proof), epoch);
    final next = await prepare(session);
    final throttled = await intent('reconcile', session, next, newOAuthProof());
    expect(throttled.statusCode, 202);
    expect(jsonDecode(throttled.body), {'status': 'pending'});
    expect(await closure(), committed);
  });

  test('An accepted start reconciles to the same reservation', () async {
    final session = (await signIn())['session'] as String;
    await authorize(session);
    final epoch = await prepare(session);
    final proof = newOAuthProof();
    final started = await intent('start', session, epoch, proof);
    expect(started.statusCode, 200);
    expect(
      (await post('take-intent', {
        'action': 'prepare',
      }, bearer: session)).statusCode,
      403,
    );
    final refused = await intent('reconcile', 'a' * 43, epoch, proof);
    expect(refused.statusCode, 403);
    expectClosed(
      await intent('reconcile', session, epoch, newOAuthProof()),
      epoch,
    );
    expectClosed(await intent('start', session, epoch, newOAuthProof()), epoch);
    final recovered = await intent('reconcile', session, epoch, proof);
    expect(recovered.statusCode, 200);
    expect(recovered.body == started.body, isTrue);
    final reservation = jsonDecode(recovered.body) as Map<String, Object?>;
    expect(reservation['sourceEpoch'], epoch);
    expect(reservation['generation'], isA<String>());
    expect((await post('skills', {}, bearer: session)).statusCode, 403);
  });

  test('A definitive rejection closes the epoch before a later start', () async {
    final session = (await signIn())['session'] as String;
    await authorize(session);
    final epoch = await prepare(session);
    final proof = newOAuthProof();
    await pod.pod.withSession((db) async {
      final row = (await inOpener(
        db,
        (open) => ServerSsoGrants.assignment(open, 410),
      ))!;
      await SsoHolderRow.db.updateRow(db, row.copyWith(vaultGeneration: null));
    }, enableLogging: false);

    expectClosed(await intent('start', session, epoch, proof), epoch);
    // The broken assignment allows no read until fresh signer proof repairs it.
    expect((await post('skills', {}, bearer: session)).statusCode, isNot(200));
    await authorize(session);
    expectClosed(await intent('start', session, epoch, proof), epoch);
    expect((await post('skills', {}, bearer: session)).statusCode, 200);
  });

  test('Return and reauthorization keep the closure cooldown', () async {
    final session = (await signIn())['session'] as String;
    await authorize(session);
    Future<(int?, DateTime?)> closure() => pod.pod.withSession((db) async {
      final row = (await inOpener(
        db,
        (open) => ServerSsoGrants.assignment(open, 410),
      ))!;
      return (row.takeClosures, row.lastTakeClosureAt);
    }, enableLogging: false);
    final closedAt = clock;
    final epoch = await prepare(session);
    expectClosed(
      await intent('reconcile', session, epoch, newOAuthProof()),
      epoch,
    );
    final closed = await closure();
    expect(closed, (1, closedAt));

    // An eligible take, its return and a fresh server authorization all
    // happen inside the cooldown and keep both closure fields.
    clock = clock.add(const Duration(seconds: 10));
    final proof = newOAuthProof();
    final taken = await post('take', {'proof': proof}, bearer: session);
    expect(taken.statusCode, 200);
    final generation =
        (jsonDecode(taken.body) as Map<String, Object?>)['generation'];
    expect(
      (await post('release', {
        'proof': proof,
        'generation': generation,
      }, bearer: session)).statusCode,
      200,
    );
    await authorize(session);
    expect(await closure(), closed);

    clock = clock.add(const Duration(seconds: 10));
    final next = await prepare(session);
    final throttled = await intent('reconcile', session, next, newOAuthProof());
    expect(throttled.statusCode, 202);
    expect(jsonDecode(throttled.body), {'status': 'pending'});
    expect(await closure(), closed);
  });

  for (final join in [false, true]) {
    test(
      'A closed take preserves a lost ${join ? 'join' : 'release'} acknowledgement',
      () async {
        final session = (await signIn())['session'] as String;
        final proof = newOAuthProof();
        final String action;
        final Map<String, Object?> payload;
        if (join) {
          action = 'join';
          payload = {
            'proof': proof,
            'ownerFingerprint': ssoDigest('410:$owner'),
          };
        } else {
          await authorize(session);
          final taken = await post('take', {'proof': proof}, bearer: session);
          expect(taken.statusCode, 200);
          final body = jsonDecode(taken.body) as Map<String, Object?>;
          action = 'release';
          payload = {'proof': proof, 'generation': body['generation']};
        }
        expect((await post(action, payload, bearer: session)).statusCode, 200);
        await authorize(session);
        final epoch = await prepare(session);
        expectClosed(
          await intent('reconcile', session, epoch, newOAuthProof()),
          epoch,
        );
        final retried = await post(action, payload, bearer: session);
        expect(retried.statusCode, 200);
        expect(jsonDecode(retried.body), {'status': 'released'});
      },
    );
  }

  test('A viewer lookup failure is unavailable, not sign-out', () async {
    final signedIn = await signIn();
    final bearer = signedIn['session']! as String;

    failViewerLookup = true;
    final unavailable = await post('viewer', const {}, bearer: bearer);
    expect(unavailable.statusCode, 503);
    expect(unavailable.body == '{"status":"unavailable"}', isTrue);

    failViewerLookup = false;
    final recovered = await post('viewer', const {}, bearer: bearer);
    expect(recovered.statusCode, 200);
    final viewer = jsonDecode(recovered.body) as Map<String, Object?>;
    expect(viewer['characterId'] == signedIn['characterId'], isTrue);
    expect(viewer['memberId'] == signedIn['memberId'], isTrue);

    expect((await post('sign-out', const {}, bearer: bearer)).statusCode, 200);
    final invalid = await post('viewer', const {}, bearer: bearer);
    expect(invalid.statusCode, 401);
    expect(invalid.body == '{"status":"signInRequired"}', isTrue);
  });

  test('viewer and holder come from one snapshot across revocation', () async {
    final signed = await signIn();
    final bearer = signed['session'] as String;
    await authorize(bearer);
    final holderLookup = Completer<void>();
    final resume = Completer<void>();
    beforeViewerHolder = () async {
      holderLookup.complete();
      await resume.future;
    };
    final pending = post('viewer', {}, bearer: bearer);
    late http.Response snapshot;
    try {
      await Future.any<void>([
        holderLookup.future,
        pending.then((_) => fail('The viewer skipped its holder lookup.')),
      ]);
      await pod.pod.withSession(
        (db) => db.db.transaction((tx) async {
          final row = (await withOpener(
            db,
            tx,
            (open) => ServerSsoGrants.assignment(open, 410),
          ))!;
          expect(row.phase, 'serverHeld');
          await SsoHolderRow.db.deleteRow(db, row, transaction: tx);
          await SsoSessionRow.db.deleteWhere(
            db,
            where: (t) => t.digest.equals(ssoDigest(bearer)),
            transaction: tx,
          );
        }),
        enableLogging: false,
      );
    } finally {
      beforeViewerHolder = null;
      resume.complete();
      snapshot = await pending;
    }
    // The session ended after the viewer's snapshot, so the standing read that
    // follows it denies the session (design D7): the ordinary 401.
    expect(snapshot.statusCode, 401);
    expect((await post('viewer', {}, bearer: bearer)).statusCode, 401);
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('Confidential browser sign-in with other cookies on the host', () async {
    final start = await begin();
    final browserCookies = (
      id: start.id,
      state: start.state,
      cookie: 'first=${'x' * 2100}; ${start.cookie}; last=${'y' * 2100}',
      proof: start.proof,
    );
    final response = await callback(browserCookies);
    expect(response.statusCode, 200);
    final data = await sessionOf(response);
    expect(exchanges, 1);
    expect(data['session'], isNotEmpty);
    expect(jsonEncode(data), isNot(contains(_serverSecret)));
    expect(jsonEncode(data), isNot(contains('fixture-refresh-secret')));
    expect(response.body, isNot(contains(_serverSecret)));
    expect(response.body, isNot(contains('fixture-refresh-secret')));
  });

  test('Skills refusals preserve their reasons and retry times', () async {
    final viewer = await signIn();
    final session = viewer['session']! as String;
    expect(
      (await post('opt-in', {'enabled': true}, bearer: session)).statusCode,
      200,
    );
    final attempt = await begin(bearer: session);
    expect(
      (await callback(
        attempt,
        query: 'code=$_scopedCode&state=${attempt.state}',
      )).statusCode,
      200,
    );
    expect(
      (await complete(attempt, bearer: session, scoped: true)).statusCode,
      200,
    );
    rateLimited = true;
    final upstream = await post('skills', {}, bearer: session);
    expect(jsonDecode(upstream.body), {'status': 'unavailable'});
    final refused = await post('skills', {}, bearer: session);
    expect(refused.statusCode, 503);
    expect(jsonDecode(refused.body), {
      'status': 'refused',
      'reason': 'budget',
      'retryAt': clock.add(const Duration(seconds: 45)).millisecondsSinceEpoch,
    });
    await scheduler.drainCallLog();
    expect(receipts.map((entry) => entry.status), [429, null]);
  });

  test('Successful login and later refresh', () async {
    final viewer = await signIn();
    final session = viewer['session']! as String;
    expect((await post('skills', {}, bearer: session)).statusCode, 403);
    expect(receipts, isEmpty);
    final optIn = await post('opt-in', {'enabled': true}, bearer: session);
    expect(optIn.statusCode, 200);
    expect(jsonDecode(optIn.body), {'status': 'recorded'});
    final attempt = await begin(bearer: session);
    final callbackReply = await callback(
      attempt,
      query: 'code=$_scopedCode&state=${attempt.state}',
    );
    expect(callbackReply.statusCode, 200);
    final granted = await complete(attempt, bearer: session, scoped: true);
    expect(granted.statusCode, 200);
    expect(jsonDecode(granted.body), {'status': 'authorized'});
    clock = clock.add(const Duration(minutes: 21));
    final read = await post('skills', {}, bearer: session);
    expect(read.statusCode, 200);
    expect(jsonDecode(read.body), {'skillCount': 0, 'totalSp': 1200});
    expect(refreshes, 1);
    await scheduler.drainCallLog();
    final receipt = receipts.single;
    expect(receipt.character, 410);
    expect(receipt.member.toString(), viewer['memberId'].toString());
    expect(receipt.route.operationId, 'GetCharactersCharacterIdSkills');
    expect(
      (await post('opt-in', {'enabled': false}, bearer: session)).statusCode,
      200,
    );
    expect((await post('skills', {}, bearer: session)).statusCode, 403);
    expect(receipts, hasLength(1));
    final rows = await pod.pod.withSession(
      (s) => s.db.unsafeQuery('''
      SELECT to_jsonb(v)::text FROM esi_token_vault AS v
      UNION ALL SELECT to_jsonb(s)::text FROM esi_session AS s
      UNION ALL SELECT to_jsonb(l)::text FROM serverpod_log AS l
      UNION ALL SELECT to_jsonb(q)::text FROM serverpod_query_log AS q
      UNION ALL SELECT to_jsonb(o)::text FROM serverpod_session_log AS o
    '''),
      enableLogging: false,
    );
    final persisted = rows.map((row) => row.single as String).join();
    for (final sentinel in [
      _serverSecret,
      _key,
      _identityCode,
      _scopedCode,
      _refresh,
      _rotated,
      ...issued,
    ]) {
      expect(persisted.contains(sentinel), isFalse);
      expect(jsonEncode(viewer).contains(sentinel), isFalse);
      expect(
        granted.body.contains(sentinel) ||
            read.body.contains(sentinel) ||
            callbackReply.body.contains(sentinel),
        isFalse,
      );
    }
    expect(persisted.contains(session), isFalse);
    expect(persisted.contains(attempt.proof), isFalse);
  });

  test('Replayed, misrouted or abandoned callback', () async {
    final start = await begin();
    expect(
      (await callback(
        start,
        query: 'code=x&state=${start.state}&state=other',
      )).statusCode,
      400,
    );
    expect((await callback(start, host: 'other.invalid')).statusCode, 400);
    expect(exchanges, 0);
    expect((await callback(start)).statusCode, 200);
    expect((await callback(start)).statusCode, 400);
    final abandoned = await begin();
    clock = clock.add(const Duration(minutes: 5));
    expect((await callback(abandoned)).statusCode, 400);
    expect(exchanges, 1);
  });

  test('Web and native connected completion', () async {
    // A web attempt finishes on the callback, with no completion request: the
    // session reaches the browser only as an HttpOnly cookie.
    final web = await begin();
    final webPage = await callback(web);
    expect(webPage.statusCode, 200);
    final cookie = webPage.headers['set-cookie']!;
    final session = sessionIn(webPage);
    expect(cookie, contains('HttpOnly'));
    expect(cookie, contains('SameSite=Strict'));
    expect(webPage.body, isNot(contains(session)));
    expect(webPage.request!.url.toString(), isNot(contains(session)));
    final webOutcome = jsonDecode((await complete(web)).body) as Map;
    // No member-state rule covers this account, so the sign-in names no access.
    expect(webOutcome['outcome'], 'noAccess');
    expect(jsonEncode(webOutcome), isNot(contains(session)));
    expect((await post('viewer', {}, bearer: session)).statusCode, 200);

    final start = await begin(native: true);
    final page = await callback(start);
    expect(page.statusCode, 200);
    expect(page.headers['cache-control'], 'no-store');
    expect(page.headers['referrer-policy'], 'no-referrer');
    expect(page.headers['set-cookie'], isNull);
    expect(page.body, contains('Synthetic &lt;Pilot&gt;'));
    final code = RegExp(r'<code>([A-Za-z0-9_-]+)</code>')
        .firstMatch(page.body)!
        .group(1)!;
    final response = await complete(start, code: code);
    expect(response.statusCode, 200);
    final data = jsonDecode(response.body) as Map<String, Object?>;
    expect(page.body, isNot(contains(data['session'] as String)));
    // A native reply keeps its fixed shape: no expiry field leaks into it.
    expect(data.containsKey('expiresAt'), isFalse);
    expect((await complete(start, code: code)).statusCode, 400);
  });

  test('A forwarded authorization link cannot yield a session', () async {
    Future<List<Object?>> counts() => pod.pod.withSession(
      (s) async => (await s.db.unsafeQuery(
        'SELECT (SELECT count(*) FROM esi_identity), '
        '(SELECT count(*) FROM esi_session)',
      )).single.toList(),
    );
    final web = await begin();
    expect((await callback(web, withCookie: false)).statusCode, 400);
    expect(exchanges, 0);
    // The initiator proving it started the attempt reads only "pending".
    expect((await complete(web)).statusCode, 202);
    final native = await begin(native: true);
    expect((await callback(native)).statusCode, 200);
    expect((await complete(native, typed: false)).statusCode, 400);
    expect((await complete(native, code: 'wrong')).statusCode, 400);
    expect(await counts(), [0, 0]);
    // The forwarded attempt stays live for the browser that started it, which
    // alone finishes it on the callback.
    final page = await callback(web);
    expect(page.statusCode, 200);
    expect(sessionIn(page), isNotEmpty);
    expect(await counts(), [1, 1]);
    expect((await callback(web, withCookie: false)).statusCode, 400);
    expect(await counts(), [1, 1]);
  });

  test('One client cannot fill the global attempt capacity', () async {
    for (var index = 0; index < 4; index++) {
      await begin(native: true);
    }
    final body = {
      'proofDigest': 'a' * 64,
      'native': true,
      'nativeReturn': 1,
      'delivery': 'code',
    };
    expect((await post('begin', body)).statusCode, 429);
    expect((await post('begin', body, ip: '192.0.2.2')).statusCode, 200);
  });

  test('A bearer begin that asks for a web attempt is refused', () async {
    final session = (await signIn())['session'] as String;
    for (final extra in [
      {'scoped': true},
      {'link': true},
    ]) {
      // More refusals than one client may hold attempts: none is kept.
      for (var index = 0; index < 6; index++) {
        final refused = await post('begin', {
          'proofDigest': 'a' * 64,
          'native': false,
          ...extra,
        }, bearer: session);
        expect(refused.statusCode, 400);
        expect(refused.headers['set-cookie'], isNull);
      }
    }
    for (var index = 0; index < 4; index++) {
      await begin(native: true);
    }
  });

  for (final global in [false, true]) {
    test(global ? 'expired completions hold global slots through settlement' : 'consumed completions hold per-client slots without blocking another client', () async {
      final starts = <_Started>[];
      final codes = <String, String>{};
      Future<http.Response> finish(_Started start) =>
          complete(start, code: codes[start.id]);
      for (var i = 0; i < (global ? 128 : 4); i++) {
        final attempt = await begin(native: true, ip: '192.0.2.${1 + i ~/ 4}');
        final page = await callback(attempt);
        expect(page.statusCode, 200);
        codes[attempt.id] = RegExp(r'<code>([A-Za-z0-9_-]+)</code>')
            .firstMatch(page.body)!
            .group(1)!;
        starts.add(attempt);
      }
      final firstEntered = Completer<void>();
      final restEntered = Completer<void>();
      final firstRelease = Completer<void>();
      final restRelease = Completer<void>();
      beforeSession = () async {
        firstEntered.complete();
        await firstRelease.future;
      };
      final first = finish(starts.first);
      Future<List<http.Response>>? rest;
      final beginBody = {
        'proofDigest': 'a' * 64,
        'native': true,
        'nativeReturn': 1,
        'delivery': 'code',
      };
      try {
        await Future.any([
          firstEntered.future,
          first.then((_) => fail('The first completion skipped admission.')),
        ]);
        var waiting = 0;
        beforeSession = () async {
          if (++waiting == starts.length - 1) restEntered.complete();
          await restRelease.future;
        };
        final pending = rest = Future.wait(starts.skip(1).map(finish));
        await Future.any([
          restEntered.future,
          pending.then(
            (_) => fail('The remaining completions skipped admission.'),
          ),
        ]);
        expect((await finish(starts.first)).statusCode, 400);
        final blockedIp = global ? '192.0.2.200' : '192.0.2.1';
        expect((await post('begin', beginBody, ip: blockedIp)).statusCode, 429);
        if (!global) {
          expect(
            (await post('begin', beginBody, ip: '192.0.2.200')).statusCode,
            200,
          );
        }
        clock = clock.add(const Duration(minutes: 5));
        expect((await post('begin', beginBody, ip: blockedIp)).statusCode, 429);

        firstRelease.complete();
        expect((await first).statusCode, 403);
        expect((await post('begin', beginBody, ip: blockedIp)).statusCode, 200);
        expect((await post('begin', beginBody, ip: blockedIp)).statusCode, 429);
      } finally {
        beforeSession = null;
        clock = clock.add(const Duration(minutes: 5));
        if (!firstRelease.isCompleted) firstRelease.complete();
        restRelease.complete();
        await first;
        await rest;
      }
      expect((await rest).map((reply) => reply.statusCode), everyElement(403));
      expect((await post('begin', beginBody)).statusCode, 200);
    }, timeout: const Timeout(Duration(minutes: 4)));
  }

  test(
    'first sign-in creates one account with the character as main',
    () async {
      final viewer = await signIn();
      final rows = await pod.pod.withSession(
        (session) => session.db.unsafeQuery('''
        SELECT a.id, main."characterId", i."characterId"
        FROM member_account AS a
        JOIN esi_identity AS main ON main.id = a."mainIdentityId"
        JOIN esi_identity AS i ON i."accountId" = a.id
      '''),
        enableLogging: false,
      );
      expect(rows.map((row) => row.toList()), [
        [int.parse(viewer['memberId'] as String), characterId, characterId],
      ]);
    },
  );

  test('matching owner hashes do not link characters', () async {
    final main = await signIn();
    characterId++;
    final other = await signIn();
    expect(other['memberId'], isNot(main['memberId']));
    final rows = await pod.pod.withSession(
      (session) => session.db.unsafeQuery('''
        SELECT main."characterId" FROM member_account AS a
        JOIN esi_identity AS main ON main.id = a."mainIdentityId"
        ORDER BY main."characterId"
      '''),
      enableLogging: false,
    );
    expect(rows.map((row) => row.single), [410, 411]);
  });

  Future<(http.Response, http.Response)> competeForCharacter(
    int character, {
    required Future<http.Response> Function() first,
    required Future<http.Response> Function() second,
    required void Function(Future<void> Function()? hold) installBarrier,
  }) async {
    final held = Completer<void>();
    final release = Completer<void>();
    installBarrier(() async {
      held.complete();
      await release.future;
    });
    unboundedCharacterLock = true;
    final pendingFirst = first();
    Future<http.Response>? pendingSecond;
    late http.Response firstReply;
    http.Response? secondReply;
    try {
      await Future.any<void>([
        held.future,
        pendingFirst.then((_) => fail('The first request skipped its lock.')),
      ]);
      installBarrier(null);
      final holder = await pod.pod.withSession((s) async {
        final rows = await s.db.unsafeQuery('''
          SELECT pid FROM pg_locks
          WHERE locktype = 'advisory' AND granted AND objsubid = 2
            AND database = (SELECT oid FROM pg_database WHERE datname = current_database())
            AND classid = 0 AND objid::bigint = @character::bigint
        ''', parameters: QueryParameters.named({'character': character}));
        return rows.single.single as int;
      }, enableLogging: false);
      unboundedCharacterLock = true;
      final competing = pendingSecond = second();
      await pod.pod.withSession(
        (s) => observePostgresLock(s, holder, competing),
        enableLogging: false,
      );
    } finally {
      installBarrier(null);
      unboundedCharacterLock = false;
      release.complete();
      firstReply = await pendingFirst;
      secondReply = await pendingSecond;
    }
    return (firstReply, secondReply!);
  }

  test('concurrent first sign-ins create only one account', () async {
    final first = await begin();
    final second = await begin();
    final (firstReply, secondReply) = await competeForCharacter(
      410,
      first: () => callback(first),
      second: () => callback(second),
      installBarrier: (hold) =>
          afterCharacterLock = hold == null ? null : (_) => hold(),
    );
    final responses = [firstReply, secondReply];
    expect(responses.map((response) => response.statusCode), [200, 200]);
    final viewers = [
      for (final response in responses) await sessionOf(response),
    ];
    expect(viewers.first['memberId'], viewers.last['memberId']);
    expect(viewers.first['session'], isNot(viewers.last['session']));
    final rows = await pod.pod.withSession(
      (session) => session.db.unsafeQuery('''
        SELECT (SELECT count(*) FROM member_account),
               (SELECT count(*) FROM esi_identity),
               (SELECT count(*) FROM esi_session)
      '''),
      enableLogging: false,
    );
    expect(rows.single.toList(), [1, 1, 2]);
  }, timeout: const Timeout(Duration(minutes: 3)));

  Future<http.Response> linkAlt(
    String bearer,
    int alt, {
    bool native = true,
  }) async {
    final attempt = await begin(native: native, bearer: bearer, link: true);
    characterId = alt;
    final confirmed = await callback(attempt);
    expect(confirmed.statusCode, 200);
    final code = RegExp(r'<code>([^<]+)</code>')
        .firstMatch(confirmed.body)
        ?.group(1);
    return complete(attempt, code: code, bearer: bearer, link: true);
  }

  Future<http.Response> accountRpc(
    String bearer,
    String method, [
    Map<String, Object?> arguments = const {},
  ]) => browser.post(
    Uri.parse(
      '${pod.baseUrl}${method == 'page' ? 'memberRoster' : 'memberAccount'}/$method',
    ),
    headers: {...headers(), 'authorization': 'Bearer $bearer'},
    body: jsonEncode(arguments),
  );

  Future<http.Response> unlinkRpc(String bearer, int character) async {
    final keep = await pod.pod.withSession(
      (s) => keepAccess(s, character),
      enableLogging: false,
    );
    return accountRpc(bearer, 'unlinkCharacter', {
      'characterId': '$character',
      'revision': '${keep.revision}',
      'assignmentGeneration': '${keep.generation}',
      'phase': keep.phase,
      'removePermissions': false,
    });
  }

  test(
    'signed-in browser proof adds an alt without a bearer or grant',
    () async {
      final main = await signIn();
      final bearer = main['session'] as String;
      final response = await linkAlt(bearer, 411);
      expect(response.statusCode, 200);
      expect(jsonDecode(response.body), {'status': 'linked'});
      final sessions = await pod.pod.withSession(
        (s) => s.db.unsafeQuery(
          'SELECT (SELECT count(*) FROM esi_session), (SELECT count(*) FROM esi_token_vault)',
        ),
        enableLogging: false,
      );
      expect(sessions.single.toList(), [1, 0]);
      expect((await post('viewer', {}, bearer: bearer)).statusCode, 200);
      final alt = await signIn();
      expect(alt['memberId'], main['memberId']);
      expect(alt['characterId'], '411');
    },
  );

  test('canceled stale revoked or mismatched link makes no change', () async {
    final main = await signIn();
    final bearer = main['session'] as String;
    final cancel = await begin(bearer: bearer, link: true);
    expect(
      (await callback(
        cancel,
        query: 'state=${cancel.state}&error=access_denied',
      )).statusCode,
      400,
    );
    characterId = 411;
    final expired = await begin(bearer: bearer, link: true);
    clock = clock.add(const Duration(minutes: 5));
    expect((await callback(expired)).statusCode, 400);
    final revoked = await begin(bearer: bearer, link: true);
    expect((await callback(revoked)).statusCode, 200);
    expect((await post('sign-out', {}, bearer: bearer)).statusCode, 200);
    expect(
      (await complete(revoked, bearer: bearer, link: true)).statusCode,
      403,
    );
    expect((await signIn())['memberId'], isNot(main['memberId']));
  });

  test('a verified link expires while held at its membership lock', () async {
    final main = await signIn();
    final bearer = main['session'] as String;
    characterId = 411;
    final alt = await signIn();
    final oldAltBearer = alt['session'] as String;

    final expires = clock.add(const Duration(minutes: 5));
    final attempt = await begin(bearer: bearer, link: true);
    expect((await callback(attempt)).statusCode, 200);

    final locked = Completer<void>();
    final finish = Completer<void>();
    beforeLinkProofRecheck = () async {
      locked.complete();
      await finish.future;
    };
    final pending = complete(attempt, bearer: bearer, link: true);
    late http.Response completion;
    try {
      await Future.any<void>([
        locked.future,
        pending.then((_) => fail('Link settled before the membership lock.')),
      ]);
      await expectLater(
        pod.pod.withSession(
          (s) => s.db.unsafeQuery(
            'SELECT id FROM member_account WHERE id = @id::bigint FOR UPDATE NOWAIT',
            parameters: QueryParameters.named({
              'id': int.parse(main['memberId'] as String),
            }),
          ),
          enableLogging: false,
        ),
        throwsA(
          isA<DatabaseQueryException>().having(
            (error) => error.code,
            'SQLSTATE',
            '55P03',
          ),
        ),
      );
      clock = expires;
    } finally {
      finish.complete();
      completion = await pending;
    }
    expect(completion.statusCode, 403);
    for (final (issued, session) in [(main, bearer), (alt, oldAltBearer)]) {
      final current = await post('viewer', {}, bearer: session);
      expect(current.statusCode, 200);
      expect(
        jsonDecode(current.body),
        containsPair('memberId', issued['memberId']),
      );
    }
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('sign-in and link proofs cannot cross purposes', () async {
    final main = await signIn();
    final bearer = main['session'] as String;
    final otherSession = (await signIn())['session'] as String;
    final link = await begin(bearer: bearer, link: true);
    characterId = 411;
    expect((await callback(link)).statusCode, 200);
    expect((await complete(link, bearer: bearer)).statusCode, 400);
    expect(
      (await complete(link, bearer: bearer, scoped: true)).statusCode,
      400,
    );
    expect(
      (await complete(link, bearer: otherSession, link: true)).statusCode,
      403,
    );
    final signInAttempt = await begin();
    expect(
      (await complete(signInAttempt, bearer: bearer, link: true)).statusCode,
      400,
    );
    expect(
      (await complete(signInAttempt, bearer: bearer, scoped: true)).statusCode,
      400,
    );
    expect((await callback(signInAttempt)).statusCode, 200);
    expect(
      (await complete(signInAttempt, bearer: bearer, link: true)).statusCode,
      400,
    );
    expect((await signIn())['memberId'], isNot(main['memberId']));
  });

  test('link refuses a verified token with unrequested scopes', () async {
    final main = await signIn();
    final bearer = main['session'] as String;
    characterId = 411;
    final alt = await signIn();
    final attempt = await begin(bearer: bearer, link: true);
    final callbackReply = await callback(
      attempt,
      query: 'code=$_scopedCode&state=${attempt.state}',
    );
    expect(callbackReply.statusCode, 403);
    expect(
      (await complete(attempt, bearer: bearer, link: true)).statusCode,
      400,
    );

    for (final account in [main, alt]) {
      final display = await accountRpc(account['session'] as String, 'page', {
        'after': null,
      });
      expect(display.statusCode, 200);
      final page = jsonDecode(display.body) as Map<String, Object?>;
      expect(page['status'], 'ok');
      expect(page['accountId'], account['memberId']);
      expect(
        (page['characters'] as List<Object?>).map(
          (row) => (row as Map<String, Object?>)['characterId'],
        ),
        [account['characterId']],
      );
    }
    final counts = await pod.pod.withSession(
      (s) => s.db.unsafeQuery('''
        SELECT (SELECT count(*) FROM esi_session),
               (SELECT count(*) FROM esi_token_vault),
               (SELECT count(*) FROM esi_holder_assignment)
      '''),
      enableLogging: false,
    );
    expect(counts.single.toList(), [2, 0, 0]);
  });

  test('conflicting purpose flags cannot consume a pending link', () async {
    final main = await signIn();
    final bearer = main['session'] as String;
    final attempt = await begin(bearer: bearer, link: true);
    characterId = 411;
    expect((await callback(attempt)).statusCode, 200);
    expect(
      (await complete(
        attempt,
        bearer: bearer,
        link: true,
        scoped: true,
      )).statusCode,
      400,
    );
    final unlinked = await signIn();
    expect(unlinked['memberId'], isNot(main['memberId']));
    expect(
      (await complete(attempt, bearer: bearer, link: true)).statusCode,
      200,
    );
    expect((await signIn())['memberId'], main['memberId']);
  });

  Future<int> revisionOfAlt() => pod.pod.withSession((s) async {
    final rows = await s.db.unsafeQuery(
      'SELECT "authorityRevision" FROM esi_identity WHERE "characterId" = 411',
    );
    return rows.single.single as int;
  }, enableLogging: false);

  test('An eligible direct move keeps Skills', () async {
    characterId = 409;
    final main = await signIn();
    final bearer = main['session'] as String;
    characterId = 411;
    final old = await signIn();
    final previous = old['session'] as String;
    persistReceipts = true;
    expectedReader = 411;
    final initial = await revisionOfAlt();
    await authorize(previous);
    expect(await revisionOfAlt(), greaterThan(initial));
    expect((await post('skills', {}, bearer: previous)).statusCode, 200);
    Future<List<String>> saved() => pod.pod.withSession((s) async {
      final rows = await s.db.unsafeQuery('''
        SELECT to_jsonb(o)::text FROM esi_scope_opt_in o
        UNION ALL SELECT to_jsonb(h)::text FROM esi_holder_assignment h
        UNION ALL SELECT to_jsonb(v)::text FROM esi_token_vault v
        UNION ALL SELECT to_jsonb(r)::text FROM esi_call_log_entry r
        WHERE "characterId" = 411
        ORDER BY 1
      ''');
      return rows.map((r) => r.single as String).toList();
    }, enableLogging: false);
    // A Skills response does not wait for the receipt's separate transaction.
    await scheduler.drainCallLog();
    final before = await saved();
    expect(before, hasLength(4));
    final prior = await revisionOfAlt();
    final pending = await begin(bearer: previous);
    expect(
      (await callback(
        pending,
        query: 'code=$_scopedCode&state=${pending.state}',
      )).statusCode,
      200,
    );
    expect((await linkAlt(bearer, 411)).statusCode, 200);
    final moved = await revisionOfAlt();
    expect(moved, greaterThan(prior));
    expect(await saved(), before);
    expect((await post('viewer', {}, bearer: previous)).statusCode, 401);
    expect((await linkAlt(bearer, 411)).statusCode, 200);
    expect(await revisionOfAlt(), moved);
    expect((await unlinkRpc(bearer, 411)).statusCode, 200);
    final detached = await revisionOfAlt();
    expect(detached, greaterThan(moved));
    expect((await linkAlt(bearer, 411)).statusCode, 200);
    expect(await revisionOfAlt(), greaterThan(detached));
    expect(await saved(), before);
    expect(
      (await complete(pending, bearer: previous, scoped: true)).statusCode,
      403,
    );
    final revision = '${await revisionOfAlt()}';
    final read = await post('character-skills', {
      'characterId': '411',
      'revision': revision,
    }, bearer: bearer);
    expect(read.statusCode, 200, reason: read.body);
    await scheduler.drainCallLog();
    expect(receipts.last.member.toString(), main['memberId']);
    expect(receipts.last.character, 411);
    expect(
      (await post('character-remove', {
        'characterId': '411',
        'revision': revision,
        'permission': 'skills',
      }, bearer: bearer)).statusCode,
      200,
    );
    expect(
      (await post('character-skills', {
        'characterId': '411',
        'revision': '${await revisionOfAlt()}',
      }, bearer: bearer)).statusCode,
      403,
    );
  });

  test('revision exhaustion rolls back a detach', () async {
    final main = await signIn();
    final bearer = main['session'] as String;
    expect((await linkAlt(bearer, 411)).statusCode, 200);
    final alt = (await signIn())['session'] as String;
    await pod.pod.withSession(
      (s) => s.db.unsafeExecute(
        'UPDATE esi_identity SET "authorityRevision" = 9223372036854775807 WHERE "characterId" = 411',
      ),
      enableLogging: false,
    );
    await unlinkRpc(bearer, 411);
    expect(await revisionOfAlt(), 9223372036854775807);
    expect((await post('viewer', {}, bearer: alt)).statusCode, 200);
  });

  test('absorbs an eligible singleton and revokes its sessions', () async {
    final main = await signIn();
    characterId = 411;
    final oldAlt = await signIn();
    final response = await linkAlt(
      main['session'] as String,
      411,
      native: true,
    );
    expect(response.statusCode, 200);
    expect(
      (await post(
        'viewer',
        {},
        bearer: oldAlt['session'] as String,
      )).statusCode,
      401,
    );
    final newAlt = await signIn();
    expect(newAlt['memberId'], main['memberId']);
    expect(newAlt['characterId'], '411');
  });

  test(
    'link refuses a character belonging to another multi-character account',
    () async {
      final first = await signIn();
      expect((await linkAlt(first['session'] as String, 411)).statusCode, 200);
      characterId = 412;
      final second = await signIn();
      expect((await linkAlt(second['session'] as String, 411)).statusCode, 403);
      expect((await signIn())['memberId'], first['memberId']);
    },
  );

  test('restrictive product reference prevents singleton absorption', () async {
    final first = await signIn();
    characterId = 411;
    final second = await signIn();
    await pod.pod.withSession((s) async {
      await s.db.unsafeExecute('''
        CREATE TABLE test_product_account (
          account bigint REFERENCES member_account(id) ON DELETE RESTRICT
        )
      ''');
      await s.db.unsafeExecute(
        'INSERT INTO test_product_account VALUES (@account::bigint)',
        parameters: QueryParameters.named({
          'account': int.parse(second['memberId'] as String),
        }),
      );
    }, enableLogging: false);
    expect((await linkAlt(first['session'] as String, 411)).statusCode, 403);
    final stillLive = await post(
      'viewer',
      {},
      bearer: second['session'] as String,
    );
    expect(stillLive.statusCode, 200);
    expect(
      (jsonDecode(stillLive.body) as Map<String, Object?>)['memberId'],
      second['memberId'],
    );
  });

  test('competing link transactions yield one membership', () async {
    final first = await signIn();
    characterId = 412;
    final second = await signIn();
    final firstKey = first['session'] as String;
    final secondKey = second['session'] as String;
    final a = await begin(bearer: firstKey, link: true);
    final b = await begin(bearer: secondKey, link: true);
    characterId = 411;
    expect((await callback(a)).statusCode, 200);
    expect((await callback(b)).statusCode, 200);
    final (firstReply, secondReply) = await competeForCharacter(
      411,
      first: () => complete(a, bearer: firstKey, link: true),
      second: () => complete(b, bearer: secondKey, link: true),
      installBarrier: (hold) => beforeLinkProofRecheck = hold,
    );
    expect(firstReply.statusCode, 200);
    expect(secondReply.statusCode, 403);
    expect((await signIn())['memberId'], first['memberId']);
    final stillLive = await post('viewer', {}, bearer: secondKey);
    expect(stillLive.statusCode, 200);
    expect(
      jsonDecode(stillLive.body),
      containsPair('memberId', second['memberId']),
    );
    final page = await accountRpc(secondKey, 'page', {'after': null});
    expect(page.statusCode, 200);
    final roster = jsonDecode(page.body) as Map<String, Object?>;
    expect(roster['accountId'], second['memberId']);
    expect(roster['main'], containsPair('characterId', '412'));
    final characters = roster['characters'] as List<Object?>;
    expect(characters.single, containsPair('characterId', '412'));
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('unlink removes only the alt and its sessions', () async {
    final main = await signIn();
    final bearer = main['session'] as String;
    expect((await linkAlt(bearer, 411)).statusCode, 200);
    final alt = await signIn();
    final oldAlt = alt['session'] as String;
    expect(alt['memberId'], main['memberId']);
    final response = await unlinkRpc(bearer, 411);
    expect(
      (jsonDecode(response.body) as Map<String, Object?>)['status'],
      'unlinked',
    );
    expect((await post('viewer', {}, bearer: oldAlt)).statusCode, 401);
    expect((await post('viewer', {}, bearer: bearer)).statusCode, 200);
    expect((await signIn())['memberId'], isNot(main['memberId']));
  });

  test('changing main keeps account ID and both sessions valid', () async {
    final main = await signIn();
    final bearer = main['session'] as String;
    expect((await linkAlt(bearer, 411)).statusCode, 200);
    final alt = await signIn();
    final response = await accountRpc(bearer, 'makeMain', {
      'characterId': '411',
    });
    expect(
      (jsonDecode(response.body) as Map<String, Object?>)['status'],
      'mainChanged',
    );
    for (final member in [main, alt]) {
      final page = await accountRpc(member['session'] as String, 'page', {
        'after': null,
      });
      final json = jsonDecode(page.body) as Map<String, Object?>;
      expect(json['accountId'], main['memberId']);
      expect(json['main'], containsPair('characterId', '411'));
      expect(
        json['signing'],
        containsPair('characterId', member['characterId']),
      );
    }
  });

  test(
    'self-unlink revokes the old bearer and a later sign-in is standalone',
    () async {
      final main = await signIn();
      expect((await linkAlt(main['session'] as String, 411)).statusCode, 200);
      final key = (await signIn())['session'] as String;
      final response = await unlinkRpc(key, 411);
      expect(
        (jsonDecode(response.body) as Map<String, Object?>)['status'],
        'selfUnlinked',
      );
      expect((await post('viewer', {}, bearer: key)).statusCode, 401);
      expect((await signIn())['memberId'], isNot(main['memberId']));
    },
  );

  test('main change refuses unknown unlinked or blocked character', () async {
    final main = await signIn();
    final key = main['session'] as String;
    expect((await linkAlt(key, 411)).statusCode, 200);
    await pod.pod.withSession(
      (s) => s.db.unsafeExecute(
        'UPDATE esi_identity SET blocked = TRUE WHERE "characterId" = 411',
      ),
      enableLogging: false,
    );
    for (final id in ['411', '999']) {
      final reply = await accountRpc(key, 'makeMain', {'characterId': id});
      expect(
        (jsonDecode(reply.body) as Map<String, Object?>)['status'],
        'refused',
      );
    }
    final page = await accountRpc(key, 'page', {'after': null});
    expect(
      (jsonDecode(page.body) as Map<String, Object?>)['main'],
      containsPair('characterId', '410'),
    );
  });

  test('unlink refuses the main without changing membership', () async {
    final key = (await signIn())['session'] as String;
    final reply = await unlinkRpc(key, 410);
    expect(
      (jsonDecode(reply.body) as Map<String, Object?>)['status'],
      'mainRequired',
    );
    expect((await post('viewer', {}, bearer: key)).statusCode, 200);
  });

  test(
    'roster pages resume in display order without hiding main or signer',
    () async {
      final account = await signIn();
      final key = account['session'] as String;
      await pod.pod.withSession(
        (s) => s.db.unsafeExecute(
          '''
      INSERT INTO esi_identity ("characterId", owner, "characterName", blocked, "accountId")
      SELECT n, 'fixture', 'Alt', false, @id::bigint
      FROM generate_series(411, 462) AS n
    ''',
          parameters: QueryParameters.named({
            'id': int.parse(account['memberId'] as String),
          }),
        ),
        enableLogging: false,
      );
      final first = jsonDecode(
        (await accountRpc(key, 'page', {'after': null})).body,
      ) as Map<String, Object?>;
      final second = jsonDecode(
        (await accountRpc(key, 'page', {'after': first['next']})).body,
      ) as Map<String, Object?>;
      expect(first['characters'], hasLength(50));
      expect(first['next'], '459');
      expect(second['characters'], hasLength(3));
      expect(
        (second['characters'] as List<Object?>).first,
        containsPair('characterId', '460'),
      );
      expect(second['next'], isNull);
      expect(second['main'], containsPair('characterId', '410'));
      expect(second['signing'], containsPair('characterId', '410'));
    },
  );

  test(
    'fifth roster RPC makes no bearer lookup on native or proxied web ingress',
    () async {
      final key = (await signIn())['session'] as String;
      final held = Completer<void>();
      final arrived = Completer<void>();
      var lookups = 0;
      beforeRpcAuth = (_) async {
        final position = ++lookups;
        if (position == 4) arrived.complete();
        if (position <= 4) await held.future;
      };
      Future<http.Response> native(
        String bearer, {
        String endpoint = 'memberRoster',
        String body = '{"method":"page","after":null}',
        String contentType = 'application/json',
      }) => browser.post(
        Uri.parse('${pod.baseUrl}$endpoint'),
        headers: {
          ...headers(),
          'content-type': contentType,
          'authorization': 'Bearer $bearer',
        },
        body: body,
      );

      Future<http.Response> web(String bearer) => native(
        bearer,
        endpoint: 'memberRoster/page',
        contentType: 'text/plain; charset=utf-8',
        body: '{"after":null}',
      );

      final pending = [
        for (var i = 0; i < 4; i++)
          i.isEven
              ? native('x' * 43)
              : accountRpc('x' * 43, 'page', {'after': null}),
      ];
      try {
        await Future.any([
          arrived.future,
          for (final response in pending)
            response.then((_) => fail('auth did not hold')),
        ]);
        expect((await native(key)).statusCode, 429);
        expect(
          (await native(key, endpoint: 'memberRoster%2Fpage')).statusCode,
          429,
        );
        expect(
          (await accountRpc(key, 'page', {'after': null})).statusCode,
          429,
        );
        expect((await web(key)).statusCode, 429);
        expect(
          (await native(
            key,
            body: '{"method":"ordered","after":null}',
          )).statusCode,
          429,
        );
        expect(
          (await native(
            key,
            endpoint: 'memberRoster/ordered',
            body: '{}',
          )).statusCode,
          429,
        );
        expect(lookups, 4);
        for (final (endpoint, body) in [
          ('memberRoster', '{'),
          ('memberRoster', '{"method":"notPage","after":null}'),
          ('memberRoster/page', '{"after":42}'),
          ('memberRoster/unknown', '{}'),
          ('memberRoster/page', '${' ' * 2049}{}'),
        ]) {
          final invalid = await native(key, endpoint: endpoint, body: body);
          expect(invalid.statusCode, 400, reason: endpoint);
        }
        expect(lookups, 4);
      } finally {
        held.complete();
      }
      final failures = await Future.wait(pending);
      expect(
        failures.map((response) => response.statusCode),
        everyElement(401),
      );
      expect((await native(key)).statusCode, 200);
      expect(
        (await native(
          key,
          endpoint: 'memberRoster?method=page',
          body: '',
        )).statusCode,
        200,
      );
      expect((await web(key)).statusCode, 200);
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  test(
    'the admitted roster bearer lookup has a database statement budget',
    () async {
      final bearer = (await signIn())['session'] as String;
      await pod.pod.withSession(
        (s) => s.db.transaction((tx) async {
          await s.db.unsafeExecute(
            'ALTER TABLE esi_session RENAME TO budgeted_session_fixture',
            transaction: tx,
          );
          await s.db.unsafeExecute('''
        CREATE VIEW esi_session AS SELECT * FROM budgeted_session_fixture
        WHERE current_setting('statement_timeout')::interval > interval '0'
          AND current_setting('statement_timeout')::interval <= interval '10 seconds'
      ''', transaction: tx);
        }),
        enableLogging: false,
      );
      final page = await accountRpc(bearer, 'page', {'after': null});
      expect(page.statusCode, 200);
      expect(jsonDecode(page.body), containsPair('status', 'ok'));
    },
  );

  test(
    'roster streaming is refused before the bearer database lookup',
    () async {
      final key = (await signIn())['session'] as String;
      var lookups = 0;
      beforeRpcAuth = (_) async => lookups++;
      final socket = await WebSocket.connect(
        'ws://127.0.0.1:${pod.port}/v1/websocket',
        headers: headers(),
      );
      addTearDown(socket.close);
      final connection = UuidValueJsonExtension.fromJson(
        '9f1f6a67-12cd-4ed2-866e-a3b5fd024164',
      );
      final protocol = Protocol();
      final response = socket
          .cast<String>()
          .map((message) => WebSocketMessage.fromJsonString(message, protocol))
          .firstWhere((message) => message is OpenMethodStreamResponse);
      socket.add(
        OpenMethodStreamCommand.buildMessage(
          endpoint: 'memberRoster',
          method: 'page',
          args: {'after': null},
          connectionId: connection,
          inputStreams: [],
          authentication: 'Bearer $key',
        ),
      );
      final refused = await response as OpenMethodStreamResponse;
      expect(lookups, 0);
      expect(refused.connectionId, connection);
      expect(
        refused.responseType,
        OpenMethodStreamResponseType.authenticationFailed,
      );
      expect((await accountRpc(key, 'page', {'after': null})).statusCode, 200);
      expect(lookups, 1);
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  test('unlink retains held grant opt-ins and holder assignment', () async {
    final main = await signIn();
    final bearer = main['session'] as String;
    expect((await linkAlt(bearer, 411)).statusCode, 200);
    final alt = (await signIn())['session'] as String;
    await authorize(alt);
    Future<List<String>> state() => pod.pod.withSession((s) async {
      final rows = await s.db.unsafeQuery('''
        SELECT to_jsonb(t)::text FROM esi_scope_opt_in t
        UNION ALL SELECT to_jsonb(h)::text FROM esi_holder_assignment h
        UNION ALL SELECT to_jsonb(v)::text FROM esi_token_vault v
      ''');
      return rows.map((r) => r.single as String).toList()..sort();
    }, enableLogging: false);
    final before = await state();
    expect(before, hasLength(3));
    expect((await unlinkRpc(bearer, 411)).statusCode, 200);
    expect(await state(), before);
    expect((await post('skills', {}, bearer: alt)).statusCode, 401);
  });

  test('detached alts cannot qualify by founding fresh accounts', () async {
    final main = await signIn();
    final bearer = main['session'] as String;
    final founded = <int>[];
    for (var alt = 411; alt <= 415; alt++) {
      expect((await linkAlt(bearer, alt)).statusCode, 200);
      expect((await unlinkRpc(bearer, alt)).statusCode, 200);
      founded.add(int.parse((await signIn())['memberId'] as String));
    }
    final rows = await pod.pod.withSession(
      (s) => s.db.unsafeQuery('SELECT id FROM esi_call_log_exclusion'),
      enableLogging: false,
    );
    expect(rows.map((row) => row.single), unorderedEquals(founded));
    expect(founded.toSet(), hasLength(5));

    final end = DateTime.utc(2090, 1, 15);
    final recorded = end.subtract(const Duration(hours: 1));
    final released = await pod.pod.withSession((s) async {
      for (var i = 0; i < founded.length; i++) {
        await EsiCallLogRow.db.insertRow(
          s,
          EsiCallLogRow(
            recordedAt: recorded,
            operation: 'GetCharactersCharacterIdSkills',
            outcome: 'success',
            latencyMicros: 1,
            memberId: founded[i],
            characterId: 411 + i,
          ),
        );
      }
      final accounts = await s.db.unsafeQuery(
        'SELECT "memberId" FROM esi_call_log_entry',
      );
      expect(accounts.map((row) => row.single), unorderedEquals(founded));
      return EsiCallLogStore(now: () => end.add(const Duration(minutes: 1)))
          .routeCountsWithWindow(s, await totalsFixture(s));
    }, enableLogging: false);
    expect(released.window, end);
    expect(released.rows, isEmpty);
  });

  test('detached character excludes the account it joins including after absorption', () async {
    final main = await signIn();
    final key = main['session'] as String;
    expect((await linkAlt(key, 411)).statusCode, 200);
    expect((await unlinkRpc(key, 411)).statusCode, 200);
    final detached = await signIn();
    expect((await linkAlt(key, 411)).statusCode, 200);
    final result = await pod.pod.withSession(
      (s) => s.db.unsafeQuery('''
        SELECT e.id, EXISTS (SELECT 1 FROM member_account a WHERE a.id = e.id)
        FROM esi_call_log_exclusion e
      '''),
      enableLogging: false,
    );
    expect(
      result.map((row) => row.toList()),
      unorderedEquals([
        [int.parse(main['memberId'] as String), true],
        [int.parse(detached['memberId'] as String), false],
      ]),
    );
  });

  test(
    'a detached link expires after taking the shared release lock',
    () async {
      final main = await signIn();
      final source = main['session'] as String;
      expect((await linkAlt(source, 411)).statusCode, 200);
      final unlink = await unlinkRpc(source, 411);
      expect(jsonDecode(unlink.body), containsPair('status', 'unlinked'));
      final detached = await signIn();

      final deadline = clock.add(const Duration(minutes: 5));
      final attempt = await begin(bearer: source, link: true);
      expect((await callback(attempt)).statusCode, 200);

      var reachedReleaseLock = false;
      exclusionClock = () {
        // The store samples the exclusion clock only after taking the real
        // shared release lock. Advance the proof clock at that boundary.
        reachedReleaseLock = true;
        return clock = deadline;
      };
      final response = await complete(attempt, bearer: source, link: true);
      expect(reachedReleaseLock, isTrue);
      expect(response.statusCode, 403);
      for (final account in [main, detached]) {
        final current = await post(
          'viewer',
          {},
          bearer: account['session'] as String,
        );
        expect(current.statusCode, 200);
        expect(
          jsonDecode(current.body),
          containsPair('memberId', account['memberId']),
        );
      }
      final exclusions = await pod.pod.withSession(
        (s) => s.db.unsafeQuery('SELECT id FROM esi_call_log_exclusion'),
        enableLogging: false,
      );
      expect(exclusions.map((row) => row.single), [
        int.parse(detached['memberId'] as String),
      ]);
    },
  );

  Future<http.Response> expireAtCharacterLock(
    Future<http.Response> Function() send,
    DateTime deadline,
  ) async {
    final locked = Completer<int>();
    final resume = Completer<void>();
    afterCharacterLock = (id) async {
      locked.complete(id);
      await resume.future;
    };
    final pending = send();
    late http.Response response;
    try {
      final character = await Future.any<int>([
        locked.future,
        pending.then(
          (_) => fail('The request did not take the character lock.'),
        ),
      ]);
      final rows = await pod.pod.withSession(
        (s) => s.db.unsafeQuery(
          'SELECT pg_try_advisory_xact_lock(0, @character::int)',
          parameters: QueryParameters.named({'character': character}),
        ),
        enableLogging: false,
      );
      expect(rows.single.single, isFalse);
      clock = deadline;
    } finally {
      afterCharacterLock = null;
      resume.complete();
      response = await pending;
    }
    return response;
  }

  test(
    'sign-in checks the attempt deadline after the character lock',
    () async {
      final original = await signIn();
      final attempt = await begin();
      final deadline = clock.add(const Duration(minutes: 5));
      final response = await expireAtCharacterLock(
        () => callback(attempt),
        deadline,
      );
      expect(response.statusCode, 403);
      final bearer = original['session'] as String;
      expect((await post('viewer', {}, bearer: bearer)).statusCode, 200);
      final sessions = await pod.pod.withSession(
        (s) => SsoSessionRow.db.count(s),
        enableLogging: false,
      );
      expect(sessions, 1);
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  for (final refreshing in [false, true]) {
    final operation = refreshing ? 'refresh' : 'scope activation';
    test(
      '$operation does not block an identity on expired conflict proof',
      () async {
        final bearer = (await signIn())['session'] as String;
        if (refreshing) {
          await authorize(bearer);
          clock = clock.add(const Duration(minutes: 21));
        } else {
          expect(
            (await post('opt-in', {
              'enabled': true,
            }, bearer: bearer)).statusCode,
            200,
          );
        }
        identityLifetime = const Duration(minutes: 2);
        owner = 'RElGRkVSRU5U';
        final deadline = clock.add(identityLifetime);
        final http.Response refused;
        if (refreshing) {
          refused = await expireAtCharacterLock(
            () => post('skills', {}, bearer: bearer),
            deadline,
          );
        } else {
          final attempt = await begin(bearer: bearer);
          expect(
            (await callback(
              attempt,
              query: 'code=$_scopedCode&state=${attempt.state}',
            )).statusCode,
            200,
          );
          refused = await expireAtCharacterLock(
            () => complete(attempt, bearer: bearer, scoped: true),
            deadline,
          );
        }
        expect(refused.statusCode, 403);
        expect((await post('viewer', {}, bearer: bearer)).statusCode, 200);
      },
      timeout: const Timeout(Duration(minutes: 3)),
    );
  }

  test(
    'detached sign-in rolls back when CCP proof expires at release',
    () async {
      final main = await signIn();
      final bearer = main['session'] as String;
      expect((await linkAlt(bearer, 411)).statusCode, 200);
      final unlink = await unlinkRpc(bearer, 411);
      expect(jsonDecode(unlink.body), containsPair('status', 'unlinked'));

      Future<List<Object?>> persisted() => pod.pod.withSession((s) async {
        final rows = await s.db.unsafeQuery('''
        SELECT
          (SELECT "accountId" FROM esi_identity WHERE "characterId" = 411),
          (SELECT count(*) FROM member_account),
          (SELECT count(*) FROM esi_session),
          (SELECT count(*) FROM esi_call_log_exclusion)
      ''');
        return rows.single.toList();
      }, enableLogging: false);

      identityLifetime = const Duration(minutes: 2);
      final deadline = clock.add(identityLifetime);
      final attempt = await begin();
      var reachedReleaseLock = false;
      exclusionClock = () {
        reachedReleaseLock = true;
        return clock = deadline;
      };
      final reply = await callback(attempt);
      expect(reachedReleaseLock, isTrue);
      expect(reply.statusCode, 403);
      expect(await persisted(), [null, 1, 1, 0]);

      exclusionClock = null;
      final retry = await signIn();
      expect(retry['memberId'], isNot(main['memberId']));
      expect(
        (await post(
          'viewer',
          {},
          bearer: retry['session'] as String,
        )).statusCode,
        200,
      );
      expect(await persisted(), [
        int.parse(retry['memberId'] as String),
        2,
        2,
        1,
      ]);
    },
  );

  test('exact revocation orders with unlink in either lock order', () async {
    final main = await signIn();
    final acting = main['session'] as String;
    final retained = (await signIn())['session'] as String;
    final keeper = (await signIn())['session'] as String;
    expect((await linkAlt(acting, 411)).statusCode, 200);
    final waiting = Completer<void>();
    final revoked = Completer<void>();
    afterRpcAuth = () async {
      waiting.complete();
      await revoked.future;
    };
    final pending = unlinkRpc(acting, 411);
    try {
      await Future.any([
        waiting.future,
        pending.then((_) => fail('RPC skipped auth')),
      ]);
      final a = await post('sign-out', {}, bearer: acting);
      expect(jsonDecode(a.body), {'status': 'signedOut'});
    } finally {
      revoked.complete();
      afterRpcAuth = null;
    }
    expect(
      (jsonDecode((await pending).body) as Map<String, Object?>)['status'],
      'denied',
    );
    final alt = await signIn();
    expect(alt['memberId'], main['memberId']);
    final locked = Completer<int>();
    final settle = Completer<void>();
    final write = pod.pod.withSession((s) async {
      final sessions = SsoSessions.forPod(s.serverpod)!;
      final viewer = (await sessions.viewerForRefresh(s, retained))!;
      final accounts = MemberAccounts(
        sessions,
        EsiCallLogStore(),
        afterActorLock: (session, tx) async {
          final pid = await session.db.unsafeQuery(
            'SELECT pg_backend_pid()',
            transaction: tx,
          );
          locked.complete(pid.single.single as int);
          await settle.future;
        },
      );
      return statusOf(
        accounts.unlink(
          s,
          SessionById(LiveViewer.forTest(viewer.accountId, viewer.sessionId)),
          411,
          await keepAccess(s, 411),
        ),
      );
    }, enableLogging: false);
    late final Future<http.Response> revocation;
    var replied = false;
    try {
      final holder = await Future.any<int>([
        locked.future,
        write.then(
          (_) => fail('Unlink settled before taking the acting lock.'),
        ),
      ]);
      extendDriverWait = true;
      revocation = post('sign-out', {}, bearer: retained).whenComplete(() {
        replied = true;
      });
      await pod.pod.withSession(
        (s) => observePostgresLock(s, holder, revocation),
        enableLogging: false,
      );
      expect(replied, isFalse, reason: 'Unlink still holds the session lock.');
    } finally {
      extendDriverWait = false;
      settle.complete();
      expect(await write, MemberAccountStatus.unlinked);
    }
    final first = await revocation;
    expect(first.statusCode, 200);
    expect(jsonDecode(first.body), {'status': 'signedOut'});
    // Simulate losing that acknowledgment before retrying the same bearer.
    expect((await post('viewer', {}, bearer: retained)).statusCode, 401);
    final retried = await post('sign-out', {}, bearer: retained);
    expect(retried.statusCode, 200);
    expect(jsonDecode(retried.body), {'status': 'signedOut'});
    expect(
      (await post('viewer', {}, bearer: alt['session'] as String)).statusCode,
      401,
    );
    expect((await post('viewer', {}, bearer: keeper)).statusCode, 200);
    expect((await signIn())['memberId'], isNot(main['memberId']));
  }, timeout: const Timeout(Duration(minutes: 3)));

  Future<List<EsiCallLogReceipt>> ownReceipts(
    String bearer, {
    Object? after,
  }) async {
    final reply = await browser.post(
      Uri.parse('${pod.baseUrl}esiCallLog/ownRows'),
      headers: {...headers(), 'authorization': 'Bearer $bearer'},
      body: jsonEncode({'after': after}),
    );
    final page = EsiCallLogPage.fromJson(
      jsonDecode(reply.body) as Map<String, Object?>,
    );
    expect(page.status, 'ok');
    return page.rows;
  }

  Future<List<String>> ownCharacters(String bearer, {Object? after}) async => [
    for (final receipt in await ownReceipts(bearer, after: after))
      receipt.characterId,
  ];

  Future<void> history(String ownerAccount, int character) async {
    await pod.pod.withSession(
      (session) => EsiCallLogRow.db.insertRow(
        session,
        EsiCallLogRow(
          recordedAt: clock,
          operation: 'GetCharactersCharacterIdSkills',
          outcome: 'success',
          latencyMicros: 1,
          memberId: int.parse(ownerAccount),
          characterId: character,
        ),
      ),
      enableLogging: false,
    );
  }

  test('a live account reads its linked unblocked characters only', () async {
    final main = await signIn();
    final bearer = main['session'] as String;
    final account = main['memberId'] as String;
    expect((await linkAlt(bearer, 411)).statusCode, 200);
    expect((await linkAlt(bearer, 412)).statusCode, 200);
    final alt = (await signIn())['session'] as String;
    await pod.pod.withSession(
      (s) => s.db.unsafeExecute(
        'UPDATE esi_identity SET blocked = TRUE WHERE "characterId" = 411',
      ),
      enableLogging: false,
    );
    await history(account, 410);
    await history(account, 411);
    await history(account, 412);
    await history(account, 999);
    await history('999', 410);
    expect(await ownCharacters(alt), unorderedEquals(['410', '412']));
    expect(await ownCharacters(bearer), unorderedEquals(['410', '412']));
  });

  test(
    'membership changes neither move receipts nor grant prior-account reads',
    () async {
      final main = await signIn();
      final bearer = main['session'] as String;
      characterId = 411;
      final former = await signIn();
      await history(former['memberId'] as String, 411);
      expect((await linkAlt(bearer, 411)).statusCode, 200);
      await history(main['memberId'] as String, 410);
      expect(await ownCharacters(bearer), ['410']);
      await history(main['memberId'] as String, 411);
      expect(await ownCharacters(bearer), unorderedEquals(['410', '411']));
      final reply = await unlinkRpc(bearer, 411);
      expect(
        (jsonDecode(reply.body) as Map<String, Object?>)['status'],
        'unlinked',
      );
      expect(await ownCharacters(bearer), ['410']);
      final detached = await signIn();
      expect(await ownCharacters(detached['session'] as String), isEmpty);
    },
  );

  test(
    'delayed append keeps its admitted account character and exclusion stamp',
    () async {
      final main = await signIn();
      final bearer = main['session'] as String;
      persistReceipts = true;
      await authorize(bearer);
      expect((await linkAlt(bearer, 411)).statusCode, 200);
      await unlinkRpc(bearer, 411);
      final wire = Completer<void>();
      final settle = Completer<void>();
      beforeSkillsWire = () async {
        wire.complete();
        await settle.future;
      };
      final read = post('skills', {}, bearer: bearer);
      try {
        await Future.any([
          wire.future,
          read.then((_) => fail('skills did not reach wire')),
        ]);
        expect((await linkAlt(bearer, 411)).statusCode, 200);
      } finally {
        beforeSkillsWire = null;
        settle.complete();
      }
      expect((await read).statusCode, 200);
      await scheduler.drainCallLog();
      expect(receipts.single.member, int.parse(main['memberId'] as String));
      expect(receipts.single.character, 410);
      expect((await post('skills', {}, bearer: bearer)).statusCode, 200);
      await scheduler.drainCallLog();
      expect(receipts, hasLength(2));
      final stamps = await pod.pod.withSession(
        (s) => s.db.unsafeQuery(
          'SELECT "accountExcluded" FROM esi_call_log_entry ORDER BY id',
        ),
        enableLogging: false,
      );
      expect(stamps.map((row) => row.single), [false, true]);
    },
  );

  Future<(String, String)> mainAndSkillsAlt() async {
    characterId = 409;
    final main = (await signIn())['session'] as String;
    expect((await linkAlt(main, 410)).statusCode, 200);
    final alt = (await signIn())['session'] as String;
    await authorize(alt);
    return (main, alt);
  }

  test('character opt-in and holder do not follow the account main', () async {
    final (main, alt) = await mainAndSkillsAlt();
    expect((await post('skills', {}, bearer: main)).statusCode, 403);
    expect((await post('skills', {}, bearer: alt)).statusCode, 200);
    await accountRpc(main, 'makeMain', {'characterId': '410'});
    expect((await post('skills', {}, bearer: main)).statusCode, 403);
    expect((await post('skills', {}, bearer: alt)).statusCode, 200);
  });

  test('unlisted alt uses account capabilities without inheriting main ESI authority', () async {
    final (main, alt) = await mainAndSkillsAlt();
    for (final bearer in [main, alt]) {
      final viewer = await post('viewer', {}, bearer: bearer);
      expect(
        (jsonDecode(viewer.body) as Map<String, Object?>)['admin'],
        isFalse,
      );
      final totals = await browser.post(
        Uri.parse('${pod.baseUrl}esiCallLog/routeCounts'),
        headers: {...headers(), 'authorization': 'Bearer $bearer'},
        body: '{}',
      );
      expect((jsonDecode(totals.body) as Map<String, Object?>)['status'], 'ok');
    }
    expect((await post('skills', {}, bearer: main)).statusCode, 403);
    expect((await post('skills', {}, bearer: alt)).statusCode, 200);
  });

  test(
    'admitted skills request finishes with its original attribution',
    () async {
      final (main, alt) = await mainAndSkillsAlt();
      final account =
          (jsonDecode((await post('viewer', {}, bearer: main)).body)
                  as Map<String, Object?>)['memberId']
              as String;
      final entered = Completer<void>();
      final finish = Completer<void>();
      beforeSkillsWire = () async {
        entered.complete();
        await finish.future;
      };
      final pending = post('skills', {}, bearer: alt);
      try {
        await Future.any([
          entered.future,
          pending.then((_) => fail('wire skipped')),
        ]);
        final unlink = await unlinkRpc(main, 410);
        expect(
          (jsonDecode(unlink.body) as Map<String, Object?>)['status'],
          'unlinked',
        );
      } finally {
        finish.complete();
        beforeSkillsWire = null;
      }
      expect((await pending).statusCode, 200);
      await scheduler.drainCallLog();
      expect(
        (receipts.single.member, receipts.single.character),
        (int.parse(account), 410),
      );
      expect((await post('skills', {}, bearer: alt)).statusCode, 401);
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  test(
    'a delayed refresh transfers a detached character without reattaching it',
    () async {
      final (main, alt) = await mainAndSkillsAlt();
      clock = clock.add(const Duration(minutes: 21));
      final entered = Completer<void>();
      final finish = Completer<void>();
      beforeRefresh = () async {
        entered.complete();
        await finish.future;
      };
      Future<Object?> membership() async => (await pod.pod.withSession(
        (s) => s.db.unsafeQuery(
          'SELECT "membershipRevision" FROM esi_identity '
          'WHERE "characterId" = 410',
        ),
        enableLogging: false,
      )).single.single;
      final pending = post('skills', {}, bearer: alt);
      Object? unlinked;
      try {
        await Future.any([
          entered.future,
          pending.then((_) => fail('refresh skipped')),
        ]);
        final unlink = await unlinkRpc(main, 410);
        expect(
          (jsonDecode(unlink.body) as Map<String, Object?>)['status'],
          'unlinked',
        );
        unlinked = await membership();
        owner = 'RElGRkVSRU5U';
      } finally {
        finish.complete();
      }
      expect((await pending).statusCode, 403);
      final status = await pod.pod.withSession(
        (s) => s.db.unsafeQuery('''
      SELECT owner, blocked, "accountId", "wasDetached", "awaitingSignIn",
             "ownershipGeneration" FROM esi_identity WHERE "characterId" = 410
    '''),
        enableLogging: false,
      );
      expect(status.single.toList(), [_newOwner, false, null, true, true, 1]);
      // Design D13: the transfer moved no account, so membership stays.
      expect(await membership(), unlinked);
      expect((await post('viewer', {}, bearer: main)).statusCode, 200);
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  test(
    'failed transfer commit still retires a definitively rejected refresh',
    () async {
      final bearer = (await signIn())['session'] as String;
      await authorize(bearer);
      await pod.pod.withSession((s) async {
        await s.db.unsafeExecute('CREATE SEQUENCE transfer_attempt');
        await s.db.unsafeExecute(r'''
        CREATE FUNCTION refuse_transfer_commit()
        RETURNS trigger LANGUAGE plpgsql AS $$
        BEGIN
          PERFORM nextval('transfer_attempt');
          RAISE EXCEPTION 'Intentional transfer commit failure';
        END
        $$
      ''');
        await s.db.unsafeExecute('''
        CREATE CONSTRAINT TRIGGER refuse_transfer_commit
        AFTER UPDATE OF owner ON esi_identity
        DEFERRABLE INITIALLY DEFERRED FOR EACH ROW
        WHEN (NEW.owner <> OLD.owner)
        EXECUTE FUNCTION refuse_transfer_commit()
      ''');
      }, enableLogging: false);

      owner = 'RElGRkVSRU5U';
      clock = clock.add(const Duration(minutes: 21));
      final denied = await post('skills', {}, bearer: bearer);
      expect(denied.statusCode, 403);
      expect(jsonDecode(denied.body), {'status': 'esiReauthorize'});
      expect((await post('viewer', {}, bearer: bearer)).statusCode, 200);
      final rows = await pod.pod.withSession(
        (s) => s.db.unsafeQuery('''
        SELECT
          (SELECT is_called FROM transfer_attempt),
          (SELECT "ownershipGeneration" FROM esi_identity WHERE "characterId" = 410),
          status, "sealedCredential" IS NULL
        FROM esi_token_vault WHERE "characterId" = 410
      '''),
        enableLogging: false,
      );
      expect(rows.single.toList(), [true, 0, 'dead', true]);

      final repeated = await post('skills', {}, bearer: bearer);
      expect(repeated.statusCode, 403);
      expect(jsonDecode(repeated.body), {'status': 'esiReauthorize'});
      expect(refreshes, 1);
      expect(receipts, isEmpty);
    },
  );

  test('transfer before scheduler dispatch refuses an already admitted skills read', () async {
    final old = (await signIn())['session'] as String;
    await authorize(old);
    final waiting = Completer<void>();
    final resume = Completer<void>();
    var sent = false;
    beforeSkillsWire = () async {
      sent = true;
    };
    beforeSkillsAdmission = () {
      waiting.complete();
      return resume.future;
    };
    final read = post('skills', {}, bearer: old);
    try {
      await Future.any([
        waiting.future,
        read.then((_) => fail('Skills settled without reaching admission.')),
      ]);
      owner = _newOwner;
      await signIn();
    } finally {
      beforeSkillsAdmission = null;
      resume.complete();
      await read;
    }
    final denied = await read;
    expect(denied.statusCode, 503);
    expect(jsonDecode(denied.body), {
      'status': 'refused',
      'reason': 'invalidContext',
    });
    expect(sent, isFalse);
    expect((await post('viewer', {}, bearer: old)).statusCode, 401);
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('Valid identity signs in again', () async {
    final first = await signIn();
    final second = await signIn();
    expect(first['memberId'], second['memberId']);
    expect(first['session'], isNot(second['session']));
    expect(second['admin'], isFalse);
  });

  test('Known character presents another owner', () async {
    final first = await signIn();
    owner = 'RElGRkVSRU5U';
    final next = await begin();
    final current = await sessionOf(await callback(next));
    expect(current['memberId'], isNot(first['memberId']));
    expect(current['characterId'], first['characterId']);
    expect((await signIn())['memberId'], current['memberId']);
    final old = first['session'] as String;
    expect(
      await pod.pod.withSession(
        (s) => SsoSessions(now: () => clock).authenticate(s, old),
      ),
      isNull,
    );
  });

  test(
    'link detects transfer but cannot claim before ordinary sign-in',
    () async {
      final initiating = await signIn();
      final actor = initiating['session'] as String;
      characterId = 411;
      final target = await signIn();
      final second = await signIn();
      expect(target['memberId'], isNot(initiating['memberId']));
      final targetAccount = int.parse(target['memberId'] as String);
      final originalAccount = int.parse(initiating['memberId'] as String);

      owner = 'RElGRkVSRU5U';
      expect((await linkAlt(actor, 411)).statusCode, 403);
      Future<DatabaseResult> evidence() => pod.pod.withSession(
        (s) => s.db.unsafeQuery('''
      SELECT i."characterId", i."accountId", i.owner, i.blocked, i."awaitingSignIn",
             (SELECT count(*) FROM esi_session s WHERE s."identityId" = i.id)
      FROM esi_identity i ORDER BY i."characterId"
    '''),
        enableLogging: false,
      );
      expect((await evidence()).map((row) => row.toList()), [
        [410, originalAccount, 'VEVTVCBPTkxZ', false, false, 1],
        [411, null, _newOwner, false, true, 0],
      ]);
      for (final before in [target, second]) {
        expect(
          (await post(
            'viewer',
            {},
            bearer: before['session'] as String,
          )).statusCode,
          401,
        );
      }
      final retained = await post('viewer', {}, bearer: actor);
      expect(retained.statusCode, 200);
      expect(
        jsonDecode(retained.body),
        containsPair('memberId', initiating['memberId']),
      );
      // The next proof matches the new owner, but the character is unclaimed.
      expect((await linkAlt(actor, 411)).statusCode, 403);
      expect((await evidence()).last.toList(), [
        411,
        null,
        _newOwner,
        false,
        true,
        0,
      ]);
      final claimed = await signIn();
      expect(claimed['memberId'], isNot(targetAccount.toString()));
      expect(claimed['memberId'], isNot(initiating['memberId']));
      expect((await linkAlt(actor, 411)).statusCode, 200);
    },
  );

  test('transfer revokes the session with both database deadlines', () async {
    final signed = await signIn();
    final bearer = signed['session'] as String;
    await pod.pod.withSession((s) async {
      await s.db.unsafeExecute(r'''
        CREATE FUNCTION require_transfer_deadlines() RETURNS trigger LANGUAGE plpgsql AS $$
        BEGIN
          IF current_setting('lock_timeout')::interval <> interval '1 second'
             OR current_setting('statement_timeout')::interval <> interval '10 seconds'
          THEN
            RAISE EXCEPTION 'Transfer update lacks its database deadlines';
          END IF;
          RETURN NEW;
        END
        $$
      ''');
      await s.db.unsafeExecute('''
        CREATE TRIGGER require_transfer_deadlines BEFORE UPDATE OF owner
        ON esi_identity FOR EACH ROW WHEN (NEW.owner <> OLD.owner)
        EXECUTE FUNCTION require_transfer_deadlines()
      ''');
    }, enableLogging: false);
    owner = _newOwner;
    expect((await signIn())['memberId'], isNot(signed['memberId']));
    expect((await post('viewer', {}, bearer: bearer)).statusCode, 401);
  });

  Future<DatabaseResult> rows(String sql) =>
      pod.pod.withSession((s) => s.db.unsafeQuery(sql), enableLogging: false);

  Future<SsoHolderRow> holderRow() => pod.pod.withSession(
    (s) async => (await inOpener<SsoHolderRow?>(
      s,
      (open) => ServerSsoGrants.assignment(open, 410),
    ))!,
    enableLogging: false,
  );

  Future<List<Object?>> ownership() async => (await rows('''
    SELECT owner, "ownershipGeneration", "accountId", "awaitingSignIn"
    FROM esi_identity WHERE "characterId" = 410
  ''')).single.toList();

  Future<List<String>> authoritySnapshot() async => (await rows('''
    SELECT 'identity:' || to_jsonb(i)::text FROM esi_identity i
    UNION ALL SELECT 'account:' || to_jsonb(a)::text FROM member_account a
    UNION ALL SELECT 'session:' || to_jsonb(s)::text FROM esi_session s
    UNION ALL SELECT 'opt-in:' || to_jsonb(o)::text FROM esi_scope_opt_in o
    UNION ALL SELECT 'vault:' || to_jsonb(v)::text FROM esi_token_vault v
    UNION ALL SELECT 'holder:' || to_jsonb(h)::text FROM esi_holder_assignment h
    UNION ALL SELECT 'exclusion:' || to_jsonb(e)::text FROM esi_call_log_exclusion e
    ORDER BY 1
  ''')).map((row) => row.single as String).toList();

  Future<_Started> scopedAttempt(String bearer) async {
    final attempt = await begin(bearer: bearer);
    expect(
      (await callback(
        attempt,
        query: 'code=$_scopedCode&state=${attempt.state}',
      )).statusCode,
      200,
    );
    return attempt;
  }

  Future<bool> sessionExists(String bearer) => pod.pod.withSession(
    (s) async =>
        (await SsoSessionRow.db.findFirstRow(
          s,
          where: (t) => t.digest.equals(ssoDigest(bearer)),
        )) !=
        null,
    enableLogging: false,
  );

  test('transfer retires opt-ins and the vault without carrying ESI authority over', () async {
    final old = (await signIn())['session'] as String;
    await authorize(old);
    final holder = await holderRow();
    final before = await rows('SELECT generation FROM esi_token_vault');
    owner = _newOwner;
    final fresh = (await signIn())['session'] as String;
    expect((await post('skills', {}, bearer: old)).statusCode, 401);
    expect((await post('skills', {}, bearer: fresh)).statusCode, 403);
    expect((await rows('SELECT 1 FROM esi_scope_opt_in')), isEmpty);
    expect(
      (await rows('''
        SELECT status, generation, "sealedCredential", "leaseUntil" FROM esi_token_vault
      ''')).single.toList(),
      ['parked', (before.single.single as int) + 1, null, null],
    );
    expect((await holderRow()).toJson(), holder.toJson());
    await authorize(fresh);
    expect((await post('skills', {}, bearer: fresh)).statusCode, 200);
  });

  for (final refresh in [false, true]) {
    final path = refresh ? 'refresh' : 'scope';
    test('scope and refresh can transfer but cannot claim: $path', () async {
      final signed = await signIn();
      final old = signed['session'] as String;
      await authorize(old);
      owner = _newOwner;
      if (refresh) clock = clock.add(const Duration(minutes: 21));
      final proof = refresh ? null : await scopedAttempt(old);
      final denied = refresh
          ? await post('skills', {}, bearer: old)
          : await complete(proof!, bearer: old, scoped: true);
      expect(denied.statusCode, 403);
      expect(await ownership(), [_newOwner, 1, null, true]);
      expect(
        (await rows('SELECT id, "mainIdentityId" FROM member_account')).single
            .toList(),
        [int.parse(signed['memberId'] as String), null],
      );
      expect((await post('viewer', {}, bearer: old)).statusCode, 401);
      final fresh = await signIn();
      expect(fresh['memberId'], isNot(signed['memberId']));
    });
  }

  Future<int> membershipRevision() async =>
      (await rows(
            'SELECT "membershipRevision" FROM esi_identity WHERE "characterId" = 410',
          )).single.single!
          as int;

  for (final refresh in [false, true]) {
    final path = refresh ? 'refresh' : 'grant approval';
    test('$path transfer advances the membership revision once', () async {
      final signed = await signIn();
      final old = signed['session'] as String;
      await authorize(old);
      final before = await membershipRevision();
      owner = _newOwner;
      if (refresh) clock = clock.add(const Duration(minutes: 21));
      final proof = refresh ? null : await scopedAttempt(old);
      final denied = refresh
          ? await post('skills', {}, bearer: old)
          : await complete(proof!, bearer: old, scoped: true);
      expect(denied.statusCode, 403);
      expect((await ownership())[2], isNull);
      expect(await membershipRevision(), before + 1);
    });
  }

  // A3 (privacy-scope D4): a send-time check takes the account row FOR SHARE,
  // so it waits for every writer that changes a subject. The probe below is
  // that exact statement; it must queue behind the writer's account lock.
  for (final refresh in [false, true]) {
    final path = refresh ? 'refresh' : 'grant approval';
    test('the send-time account lock waits for $path transfer', () async {
      final signed = await signIn();
      final old = signed['session'] as String;
      final account = int.parse(signed['memberId'] as String);
      await authorize(old);
      owner = _newOwner;
      if (refresh) clock = clock.add(const Duration(minutes: 21));
      final proof = refresh ? null : await scopedAttempt(old);
      final held = Completer<int>();
      final release = Completer<void>();
      anyAccountLock = (session, tx) async {
        final result = await session.db.unsafeQuery(
          'SELECT pg_backend_pid()',
          transaction: tx,
        );
        if (held.isCompleted) return;
        held.complete(result.single.single as int);
        await release.future;
      };
      unboundedCharacterLock = true;
      extendDriverWait = true;
      final writer = refresh
          ? post('skills', {}, bearer: old)
          : complete(proof!, bearer: old, scoped: true);
      Future<Object?>? check;
      try {
        final holder = await Future.any([
          held.future,
          writer.then<int>((_) => fail('The writer did not lock the account')),
        ]);
        await pod.pod.withSession((observer) async {
          await pod.pod.withSession((probe) async {
            final waiting = check = probe.db.transaction(
              (tx) => probe.db.unsafeQuery(
                'SELECT id FROM member_account WHERE id = @account FOR SHARE',
                parameters: QueryParameters.named({'account': account}),
                transaction: tx,
              ),
            );
            await observePostgresLock(observer, holder, waiting);
            release.complete();
            await waiting;
          }, enableLogging: false);
        }, enableLogging: false);
      } finally {
        if (!release.isCompleted) release.complete();
      }
      expect((await writer).statusCode, 403);
      await check;
      expect((await ownership())[2], isNull);
    }, timeout: const Timeout(Duration(minutes: 3)));
  }

  test('legacy block needs a fresh mismatching proof to transfer', () async {
    final signed = await signIn();
    await rows('UPDATE esi_identity SET blocked = true RETURNING id');
    final same = await begin();
    expect((await callback(same)).statusCode, 403);
    expect(await ownership(), [
      owner,
      0,
      int.parse(signed['memberId'] as String),
      false,
    ]);
    owner = _newOwner;
    expect((await signIn())['memberId'], isNot(signed['memberId']));
  });

  test("transfer of an alt revokes only that signer's sessions", () async {
    final (main, alt) = await mainAndSkillsAlt();
    final anotherAlt = (await signIn())['session'] as String;
    owner = _newOwner;
    final copied = await signIn();
    expect((await post('viewer', {}, bearer: main)).statusCode, 200);
    for (final old in [alt, anotherAlt]) {
      expect((await post('viewer', {}, bearer: old)).statusCode, 401);
    }
    expect(
      (await post(
        'viewer',
        {},
        bearer: copied['session'] as String,
      )).statusCode,
      200,
    );
  });

  test(
    'one signing identity revokes every verifier, including expired rows',
    () async {
      final (main, alt) = await mainAndSkillsAlt();
      await rows('''
      INSERT INTO esi_session (digest, "accountId", "identityId", "expiresAt")
      SELECT 'expired-' || n, "accountId", id, '2020-01-01'
      FROM esi_identity CROSS JOIN generate_series(1, 129) n
      WHERE "characterId" = 410 RETURNING id
    ''');
      owner = _newOwner;
      await signIn();
      expect(
        (await rows('''
        SELECT count(*) FROM esi_session s JOIN esi_identity i ON i.id = s."identityId"
        WHERE i."characterId" = 410 AND s."expiresAt" < '2026-11-25'
      ''')).single.single,
        0,
      );
      expect(await sessionExists(alt), isFalse);
      expect(await sessionExists(main), isTrue);
    },
  );

  for (final allBlocked in [false, true]) {
    test(
      'transfer promotes the lowest eligible CCP ID: all blocked=$allBlocked',
      () async {
        final old = await signIn();
        final key = old['session'] as String;
        await rows('''
        INSERT INTO esi_identity ("characterId", "accountId", owner, "characterName", blocked)
        SELECT ccp, "accountId", owner, 'Alt', true
        FROM esi_identity CROSS JOIN generate_series(411, 1010) AS g(ccp)
        WHERE "characterId" = 410 RETURNING "characterId"
      ''');
        if (!allBlocked) {
          await rows(
            'UPDATE esi_identity SET blocked = false WHERE "characterId" IN (1008, 1010) RETURNING id',
          );
        }
        owner = _newOwner;
        await signIn();
        expect(
          (await rows('''
          SELECT i."characterId" FROM member_account a
          JOIN esi_identity i ON i.id = a."mainIdentityId"
          WHERE i."characterId" <> 410
        ''')).single.single,
          allBlocked ? 411 : 1008,
        );
        expect((await post('viewer', {}, bearer: key)).statusCode, 401);
      },
    );
  }

  test(
    'transfer retains the empty account and its product references',
    () async {
      final signed = await signIn();
      await rows(
        'CREATE TABLE transfer_product_fixture (account bigint REFERENCES member_account(id))',
      );
      await rows(
        'INSERT INTO transfer_product_fixture (account) SELECT id FROM member_account',
      );
      owner = _newOwner;
      final buyer = await signIn();
      expect(buyer['memberId'], isNot(signed['memberId']));
      expect(
        (await rows('''
        SELECT a.id, a."mainIdentityId", count(i.id)
        FROM transfer_product_fixture p JOIN member_account a ON a.id = p.account
        LEFT JOIN esi_identity i ON i."accountId" = a.id GROUP BY a.id
      ''')).single.toList(),
        [int.parse(signed['memberId'] as String), null, 0],
      );
    },
  );

  for (final transferFirst in [false, true]) {
    test(
      'main selection orders with transfer: transfer first=$transferFirst',
      () async {
        final signed = await signIn();
        final key = signed['session'] as String;
        expect((await linkAlt(key, 411)).statusCode, 200);
        expect((await linkAlt(key, 412)).statusCode, 200);
        final account = int.parse(signed['memberId'] as String);
        Future<Object?> mainCharacter() async => (await rows('''
          SELECT i."characterId" FROM member_account a
          JOIN esi_identity i ON i.id = a."mainIdentityId" WHERE a.id = $account
        ''')).single.single;

        final atAuth = Completer<void>();
        final settle = Completer<void>();
        afterRpcAuth = () async {
          atAuth.complete();
          await settle.future;
        };
        final selection = accountRpc(key, 'makeMain', {'characterId': '412'});
        try {
          await Future.any([
            atAuth.future,
            selection.then((_) => fail('RPC auth skipped')),
          ]);
          characterId = 412;
          owner = _newOwner;
          if (transferFirst) await signIn();
        } finally {
          afterRpcAuth = null;
          settle.complete();
        }
        expect(
          jsonDecode((await selection).body),
          containsPair('status', transferFirst ? 'refused' : 'mainChanged'),
        );
        if (!transferFirst) {
          expect(await mainCharacter(), 412);
          await signIn();
        }
        expect(await mainCharacter(), 410);
        final surviving = await post('viewer', {}, bearer: key);
        expect(surviving.statusCode, 200);
        expect(
          jsonDecode(surviving.body),
          containsPair('memberId', '$account'),
        );
      },
      timeout: const Timeout(Duration(minutes: 3)),
    );
  }

  for (final transferFirst in [false, true]) {
    test(
      'writes for different characters serialize at the account row: transfer first=$transferFirst',
      () async {
        final initial = await signIn();
        final former = initial['session'] as String;
        expect((await linkAlt(former, 411)).statusCode, 200);
        final survivor = (await signIn())['session'] as String;
        expect((await linkAlt(survivor, 412)).statusCode, 200);
        characterId = 410;
        owner = _newOwner;
        final proof = await begin();

        final held = Completer<int>();
        final release = Completer<void>();
        Future<void> hold(Session session, Transaction tx) async {
          final result = await session.db.unsafeQuery(
            'SELECT pg_backend_pid()',
            transaction: tx,
          );
          held.complete(result.single.single as int);
          await release.future;
        }

        Future<http.Response> transfer({required bool first}) {
          unboundedCharacterLock = true;
          extendDriverWait = true;
          if (first) afterAccountLock = hold;
          return callback(proof);
        }

        Future<MemberAccountStatus> select({required bool first}) =>
            withPostgresWaitBarrier(
              () => pod.pod.withSession((s) async {
                final sessions = SsoSessions.forPod(s.serverpod)!;
                final live = (await sessions.viewer(s, survivor))!;
                final observed = ObservedDatabaseSession(
                  s,
                  unboundedFirstLock: true,
                  afterAccountLock: first ? (tx) => hold(s, tx) : null,
                );
                try {
                  return await statusOf(
                    MemberAccounts(sessions, EsiCallLogStore()).makeMain(
                      observed,
                      SessionById(
                        LiveViewer.forTest(live.accountId, live.sessionId),
                      ),
                      412,
                    ),
                  );
                } finally {
                  await observed.close();
                }
              }, enableLogging: false),
            );

        final first = transferFirst
            ? transfer(first: true)
            : select(first: true);
        Future<Object>? second;
        late Object firstResult;
        Object? secondResult;
        try {
          final blocker = await Future.any([
            held.future,
            first.then(
              (_) => fail('The first writer did not lock the account.'),
            ),
          ]);
          final waiting = second = transferFirst
              ? select(first: false)
              : transfer(first: false);
          await pod.pod.withSession((observer) async {
            await observePostgresLock(observer, blocker, waiting);
            final waits = await observer.db.unsafeQuery('''
            SELECT query FROM pg_stat_activity
            WHERE @blocker::int = ANY(pg_blocking_pids(pid))
          ''', parameters: QueryParameters.named({'blocker': blocker}));
            expect(
              waits.single.single,
              allOf(contains('FROM member_account'), contains('FOR UPDATE')),
            );
          }, enableLogging: false);
        } finally {
          release.complete();
          firstResult = await first;
          secondResult = await second;
        }
        final transferReply =
            (transferFirst ? firstResult : secondResult) as http.Response;
        expect(transferReply.statusCode, 200);
        expect(
          transferFirst ? secondResult : firstResult,
          MemberAccountStatus.mainChanged,
        );
        final oldAccount = int.parse(initial['memberId'] as String);
        expect(
          (await rows('''
        SELECT i."characterId" FROM member_account a
        JOIN esi_identity i ON i.id = a."mainIdentityId"
        WHERE a.id = $oldAccount AND i."accountId" = a.id
      ''')).single.single,
          412,
        );
        expect((await post('viewer', {}, bearer: survivor)).statusCode, 200);
        expect((await post('viewer', {}, bearer: former)).statusCode, 401);
      },
      timeout: const Timeout(Duration(minutes: 3)),
    );
  }

  for (final delayCallback in [false, true]) {
    test(
      'an old browser attempt cannot reverse transfer: delayed callback=$delayCallback',
      () async {
        await signIn();
        final former = owner;
        final delayed = await begin();
        final other = await begin();
        final next = await begin();
        owner = _newOwner;
        expect((await callback(next)).statusCode, 200);
        final priorAccount = (await ownership())[2];
        // Even a matching proof cannot claim authority from an old attempt.
        if (!delayCallback) owner = former;
        expect((await callback(delayed)).statusCode, 403);
        expect(await ownership(), [_newOwner, 1, priorAccount, false]);
        characterId = 411;
        final unaffected = await sessionOf(await callback(other));
        expect(unaffected, containsPair('characterId', '411'));
      },
    );
  }

  test(
    'transfer fence orders browser starts on both sides of its sample',
    () async {
      final former = owner;
      final first = await signIn();
      final winner = await begin();
      final earlier = await begin();
      owner = _newOwner;
      final sampled = Completer<void>();
      final settle = Completer<void>();
      beforeTransferCommit = () async {
        sampled.complete();
        await settle.future;
      };
      extendDriverWait = true;
      final pending = callback(winner);
      late _Started later;
      try {
        await Future.any([
          sampled.future,
          pending.then(
            (_) => fail('Transfer reply arrived before commit barrier'),
          ),
        ]);
        expect(await ownership(), [
          former,
          0,
          int.parse(first['memberId'] as String),
          false,
        ]);
        later = await begin();
      } finally {
        settle.complete();
        await pending;
      }
      final second = await sessionOf(await pending);
      owner = former;
      expect((await callback(earlier)).statusCode, 403);
      expect(await ownership(), [
        _newOwner,
        1,
        int.parse(second['memberId'] as String),
        false,
      ]);

      final third = await sessionOf(await callback(later));
      expect({
        first['memberId'],
        second['memberId'],
        third['memberId'],
      }, hasLength(3));
      expect(await ownership(), [
        former,
        2,
        int.parse(third['memberId'] as String),
        false,
      ]);
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  test(
    'a delayed link with a live signer cannot reverse the target transfer',
    () async {
      final former = (await signIn())['session'] as String;
      await authorize(former);
      characterId = 411;
      final actor = (await signIn())['session'] as String;
      final delayed = await begin(bearer: actor, link: true);
      characterId = 410;
      expect((await callback(delayed)).statusCode, 200);

      owner = _newOwner;
      final current = (await signIn())['session'] as String;
      await authorize(current);
      final before = await authoritySnapshot();
      expect(
        (await complete(delayed, bearer: actor, link: true)).statusCode,
        403,
      );
      expect(await authoritySnapshot(), before);
      expect((await post('viewer', {}, bearer: actor)).statusCode, 200);
      expect((await post('skills', {}, bearer: current)).statusCode, 200);
    },
  );
  test(
    'a later signed return to a prior owner starts another account',
    () async {
      final firstOwner = owner;
      final first = await signIn();
      owner = _newOwner;
      final second = await signIn();
      owner = firstOwner;
      final third = await signIn();
      expect({
        first['memberId'],
        second['memberId'],
        third['memberId'],
      }, hasLength(3));
      expect(await ownership(), [
        firstOwner,
        2,
        int.parse(third['memberId'] as String),
        false,
      ]);
    },
  );

  for (final kind in ['former owner', 'new owner', 'superseded grant']) {
    test(
      'a stale refresh cannot change the current owner or vault: $kind',
      () async {
        final old = await signIn();
        final bearer = old['session'] as String;
        await authorize(bearer);
        clock = clock.add(const Duration(minutes: 21));
        final original = owner;
        final reached = Completer<void>();
        final settle = Completer<void>();
        beforeRefresh = () async {
          reached.complete();
          await settle.future;
        };
        final refresh = pod.pod.withSession((s) async {
          final current = (await SsoSessions.forPod(s.serverpod)!
              .viewer(s, bearer))!;
          final grant = (await inOpener(
            s,
            (open) => grants.liveAuthorization(open, current.identity),
          ))!;
          return CharacterRead.forTest(
            1,
            grant.character,
          ).vault(() => vault.bearer(grant));
        }, enableLogging: false);
        late List<String> after;
        late final String active;
        try {
          await Future.any([
            reached.future,
            refresh.then((_) => fail('CCP refresh skipped')),
          ]);
          if (kind == 'superseded grant') {
            // Supersede the grant only after the actual vault lease expires.
            final lease = await rows(
              'SELECT "leaseUntil" FROM esi_token_vault',
            );
            clock = (lease.single.single as DateTime).toUtc();
            active = bearer;
            await authorize(bearer);
          } else {
            owner = _newOwner;
            active = (await signIn())['session'] as String;
            await authorize(active);
          }
          after = await authoritySnapshot();
          owner = kind == 'former owner' ? original : _newOwner;
        } finally {
          beforeRefresh = null;
          settle.complete();
          await refresh;
        }
        expect(
          await refresh,
          isA<VaultFailure<VaultBearer>>().having(
            (failure) => failure.reason,
            'reason',
            VaultFailureReason.notHolder,
          ),
        );
        expect(await authoritySnapshot(), after);
        expect((await post('skills', {}, bearer: active)).statusCode, 200);
      },
      timeout: const Timeout(Duration(minutes: 3)),
    );
  }

  test('scoped transfer cannot use a signer that signs out during the account lock wait', () async {
    final signed = await signIn();
    final actor = signed['session'] as String;
    final remaining = (await signIn())['session'] as String;
    await authorize(actor);
    owner = _newOwner;
    final proof = await scopedAttempt(actor);
    final reached = Completer<int>();
    final release = Completer<void>();
    final accountLock = pod.pod.withSession(
      (s) => s.db.transaction((tx) async {
        final locked = await s.db.unsafeQuery(
          'SELECT pg_backend_pid() FROM member_account WHERE id = @id::bigint FOR UPDATE',
          parameters: QueryParameters.named({
            'id': int.parse(signed['memberId'] as String),
          }),
          transaction: tx,
        );
        reached.complete(locked.single.single as int);
        await release.future;
      }),
      enableLogging: false,
    );
    Future<http.Response>? completion;
    late List<String> before;
    try {
      final holder = await Future.any([
        reached.future,
        accountLock.then((_) => fail('Account lock skipped')),
      ]);
      unboundedCharacterLock = true;
      extendDriverWait = true;
      completion = complete(proof, bearer: actor, scoped: true);
      await pod.pod.withSession(
        (s) => observePostgresLock(s, holder, completion!),
        enableLogging: false,
      );
      expect((await post('sign-out', {}, bearer: actor)).statusCode, 200);
      before = await authoritySnapshot();
    } finally {
      release.complete();
      await accountLock;
      await completion;
    }
    expect((await completion).statusCode, 403);
    expect(await authoritySnapshot(), before);
    expect((await post('skills', {}, bearer: remaining)).statusCode, 200);
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('failed transfer commit rolls back account and authorization', () async {
    final old = (await signIn())['session'] as String;
    await authorize(old);
    final before = await authoritySnapshot();
    await rows(r'''
      CREATE FUNCTION refuse_transfer_commit() RETURNS trigger LANGUAGE plpgsql AS $$
      BEGIN RAISE EXCEPTION 'intentional transfer commit failure'; END
      $$;
    ''');
    await rows('''
      CREATE CONSTRAINT TRIGGER refuse_transfer_commit AFTER UPDATE OF owner ON esi_identity
      DEFERRABLE INITIALLY DEFERRED FOR EACH ROW WHEN (NEW.owner <> OLD.owner)
      EXECUTE FUNCTION refuse_transfer_commit()
    ''');
    owner = _newOwner;
    final proof = await begin();
    expect((await callback(proof)).statusCode, 503);
    expect(await authoritySnapshot(), before);
    expect((await post('skills', {}, bearer: old)).statusCode, 200);
  });

  for (final action in ['start', 'reconcile']) {
    test('Take $action writes use both database deadlines', () async {
      final bearer = (await signIn())['session'] as String;
      await authorize(bearer);
      final epoch = await prepare(bearer);
      await rows(r'''
        CREATE FUNCTION require_take_deadlines() RETURNS trigger LANGUAGE plpgsql AS $$
        BEGIN
          IF current_setting('lock_timeout')::interval <> interval '1 second'
             OR current_setting('statement_timeout')::interval <> interval '10 seconds'
          THEN
            RAISE EXCEPTION 'Take update lacks its database deadlines';
          END IF;
          RETURN NEW;
        END
        $$;
      ''');
      await rows('''
        CREATE TRIGGER require_take_deadlines BEFORE UPDATE ON esi_holder_assignment
        FOR EACH ROW WHEN (NEW.phase IN ('toDevice', 'deviceReserved')
          OR NEW."takeClosures" IS DISTINCT FROM OLD."takeClosures")
        EXECUTE FUNCTION require_take_deadlines()
      ''');

      final reply = await intent(action, bearer, epoch, newOAuthProof());
      expect(reply.statusCode, 200);
      final row = await holderRow();
      if (action == 'start') {
        expect(row.phase, 'deviceReserved');
        expect(jsonDecode(reply.body), {
          'sourceEpoch': epoch,
          'generation': '${row.generation}',
          'ownerFingerprint': ssoDigest('410:$owner'),
        });
      } else {
        expect(jsonDecode(reply.body), {
          'status': 'notAccepted',
          'sourceEpoch': epoch,
        });
        expect(row.takeClosures, 1);
      }
    });
  }

  Future<void> oldConsentRefused(String current) async {
    final before = await holderRow();
    Future<int> revision() => pod.pod.withSession(
      (s) async => (await SsoIdentityRow.db.findFirstRow(
        s,
        where: (t) => t.characterId.equals(410),
      ))!.authorityRevision,
      enableLogging: false,
    );
    final initial = await revision();
    expect(
      (await post('opt-in', {'enabled': true}, bearer: current)).statusCode,
      403,
    );
    expect(
      (await post('character-allow', {
        'proofDigest': ssoDigest(newOAuthProof()),
        'native': true,
        'nativeReturn': 1,
        'delivery': 'code',
        'characterId': '410',
        'permission': 'skills',
        'revision': '$initial',
      }, bearer: current)).statusCode,
      403,
    );
    expect(
      await pod.pod.withSession(
        (s) => SsoOptInRow.db.count(s),
        enableLogging: false,
      ),
      0,
    );
    expect((await holderRow()).toJson(), before.toJson());
    expect(await revision(), initial);
  }

  test(
    'new owner signs in without taking the existing device holder',
    () async {
      final old = (await signIn())['session'] as String;
      await authorize(old);
      final proof = newOAuthProof();
      expect(
        (await intent('start', old, await prepare(old), proof)).statusCode,
        200,
      );
      final before = (await holderRow()).toJson();
      owner = _newOwner;
      final current = (await signIn())['session'] as String;
      expect((await holderRow()).toJson(), before);
      expect((await post('skills', {}, bearer: current)).statusCode, 403);
      await oldConsentRefused(current);
      expect(
        (await post('begin', {
          'proofDigest': ssoDigest(newOAuthProof()),
          'native': true,
          'nativeReturn': 1,
          'delivery': 'code',
          'scoped': true,
        }, bearer: current)).statusCode,
        403,
      );
      expect(
        (await post('join', {
          'proof': newOAuthProof(),
          'ownerFingerprint': ssoDigest('410:$owner'),
        }, bearer: current)).statusCode,
        403,
      );
      expect((await holderRow()).toJson(), before);
    },
  );

  for (final saved in [false, true]) {
    test(
      saved
          ? 'ordinary Return after transfer requires saved proof and fresh scope'
          : 'a lost Take reply cannot be recovered across ownership',
      () async {
        final old = (await signIn())['session'] as String;
        await authorize(old);
        final epoch = await prepare(old);
        final proof = newOAuthProof();
        Map<String, Object?>? reservation;
        if (saved) {
          final taken = await intent('start', old, epoch, proof);
          expect(taken.statusCode, 200);
          reservation = jsonDecode(taken.body) as Map<String, Object?>;
        } else {
          final committed = Completer<void>();
          final discard = Completer<void>();
          final resume = Completer<void>();
          beforeTakeReply = () async {
            committed.complete();
            await resume.future;
          };
          final request =
              http.AbortableRequest(
                  'POST',
                  Uri.parse('${pod.baseUrl}auth/esi/take-intent'),
                  abortTrigger: discard.future,
                )
                ..headers.addAll({...headers(), 'authorization': 'Bearer $old'})
                ..body = jsonEncode({
                  'action': 'start',
                  'sourceEpoch': epoch,
                  'proof': proof,
                });
          final lost = expectLater(
            browser.send(request),
            throwsA(isA<http.RequestAbortedException>()),
          );
          try {
            await Future.any([
              committed.future,
              lost.then(
                (_) => fail('Take response settled before the commit barrier'),
              ),
            ]);
            expect((await holderRow()).phase, 'deviceReserved');
          } finally {
            beforeTakeReply = null;
            discard.complete();
            try {
              await lost;
            } finally {
              resume.complete();
            }
          }
        }
        final before = await holderRow();
        owner = _newOwner;
        final current = (await signIn())['session'] as String;
        final retry = await intent('reconcile', current, epoch, proof);
        expect(retry.statusCode, 202);
        expect(jsonDecode(retry.body), {'status': 'pending'});
        expect((await holderRow()).toJson(), before.toJson());
        if (reservation == null) {
          final legacy = await post('take', {'proof': proof}, bearer: current);
          expect(legacy.statusCode, 202);
          expect(jsonDecode(legacy.body), {'status': 'pending'});
          expect((await holderRow()).toJson(), before.toJson());
          await oldConsentRefused(current);
          expect(
            (await post('begin', {
              'proofDigest': ssoDigest(newOAuthProof()),
              'native': true,
              'nativeReturn': 1,
              'delivery': 'code',
              'scoped': true,
            }, bearer: current)).statusCode,
            403,
          );
          expect((await post('skills', {}, bearer: current)).statusCode, 403);
          return;
        }
        final generation = reservation['generation'];
        expect(
          (await post('release', {
            'proof': newOAuthProof(),
            'generation': generation,
          }, bearer: current)).statusCode,
          403,
        );
        final returnRequest = {'proof': proof, 'generation': generation};
        expect(
          (await post('release', returnRequest, bearer: old)).statusCode,
          403,
        );
        final returned = await post('release', returnRequest, bearer: current);
        expect(returned.statusCode, 200);
        expect(jsonDecode(returned.body), {'status': 'released'});
        expect((await post('skills', {}, bearer: current)).statusCode, 403);
        await authorize(current);
        expect((await post('skills', {}, bearer: current)).statusCode, 200);
      },
      timeout: const Timeout(Duration(minutes: 3)),
    );
  }

  test(
    'saved Take confirmation requires current assignment and ownership',
    () async {
      final originalOwner = owner;
      final old = (await signIn())['session'] as String;
      await authorize(old);
      final proof = newOAuthProof();
      final taken = await intent('start', old, await prepare(old), proof);
      expect(taken.statusCode, 200);
      final assignment = await holderRow();
      final request = {
        'action': 'confirm',
        'proof': proof,
        'generation': '${assignment.generation}',
        'ownerFingerprint': ssoDigest('410:$originalOwner'),
      };
      final before = await authoritySnapshot();
      final confirmed = await post('take-intent', request, bearer: old);
      expect(confirmed.statusCode, 200);
      expect(jsonDecode(confirmed.body), {'status': 'confirmed'});
      for (final field in [
        {'proof': newOAuthProof()},
        {'generation': '${assignment.generation + 1}'},
        {'ownerFingerprint': ssoDigest('410:$_newOwner')},
      ]) {
        expect(
          (await post('take-intent', {
            ...request,
            ...field,
          }, bearer: old)).statusCode,
          403,
        );
      }
      expect(await authoritySnapshot(), before);

      owner = _newOwner;
      final next = (await signIn())['session'] as String;
      expect((await post('take-intent', request, bearer: old)).statusCode, 403);
      expect(
        (await post('take-intent', request, bearer: next)).statusCode,
        403,
      );
      owner = originalOwner;
      final again = (await signIn())['session'] as String;
      expect(
        (await post('take-intent', request, bearer: again)).statusCode,
        403,
      );
      expect((await holderRow()).toJson(), assignment.toJson());
      final returned = await post('release', {
        'proof': proof,
        'generation': '${assignment.generation}',
      }, bearer: again);
      expect(returned.statusCode, 200);
      expect(jsonDecode(returned.body), {'status': 'released'});
    },
  );

  test('a returned Take cannot confirm under the same owner', () async {
    final bearer = (await signIn())['session'] as String;
    await authorize(bearer);
    final proof = newOAuthProof();
    final taken = await intent('start', bearer, await prepare(bearer), proof);
    expect(taken.statusCode, 200);
    final reservation = jsonDecode(taken.body) as Map<String, Object?>;
    final release = {'proof': proof, 'generation': reservation['generation']};
    final confirmation = {
      ...release,
      'action': 'confirm',
      'ownerFingerprint': reservation['ownerFingerprint'],
    };
    expect(
      (await post('take-intent', confirmation, bearer: bearer)).statusCode,
      200,
    );
    expect((await post('release', release, bearer: bearer)).statusCode, 200);
    expect(
      (await post('take-intent', confirmation, bearer: bearer)).statusCode,
      403,
    );
  });

  test('transfer before final Take leaves no returnable reservation', () async {
    final old = (await signIn())['session'] as String;
    await authorize(old);
    final epoch = await prepare(old);
    final proof = newOAuthProof();
    final parked = Completer<void>();
    final settle = Completer<void>();
    beforeReservation = () async {
      parked.complete();
      await settle.future;
    };
    final taking = intent('start', old, epoch, proof);
    late String current;
    late SsoHolderRow before;
    try {
      await Future.any([
        parked.future,
        taking.then((_) => fail('Source park skipped')),
      ]);
      before = await holderRow();
      expect(before.phase, 'toDevice');
      owner = _newOwner;
      current = (await signIn())['session'] as String;
    } finally {
      beforeReservation = null;
      settle.complete();
      await taking;
    }
    expect((await taking).statusCode, 202);
    expect((await holderRow()).toJson(), before.toJson());
    final retry = await intent('reconcile', current, epoch, proof);
    expect(retry.statusCode, 202);
    expect(jsonDecode(retry.body), {'status': 'pending'});
    expect(
      (await post('release', {
        'proof': proof,
        'generation': '${before.generation}',
      }, bearer: current)).statusCode,
      403,
    );
  }, timeout: const Timeout(Duration(minutes: 3)));

  for (final reauthorize in [false, true]) {
    test(
      reauthorize
          ? 'old Take cannot authorize a device or park a refreshed server grant'
          : 'ownership change alone cannot prove Take non-acceptance',
      () async {
        final old = (await signIn())['session'] as String;
        await authorize(old);
        final epoch = await prepare(old);
        final proof = newOAuthProof();
        owner = _newOwner;
        final current = (await signIn())['session'] as String;
        if (reauthorize) await authorize(current);
        final before = await authoritySnapshot();
        for (final action in ['start', 'reconcile']) {
          final reply = await intent(action, current, epoch, proof);
          expect(reply.statusCode, 202);
          expect(jsonDecode(reply.body), {'status': 'pending'});
        }
        final legacy = await post('take', {'proof': proof}, bearer: current);
        expect(legacy.statusCode, 202);
        expect(jsonDecode(legacy.body), {'status': 'pending'});
        expect(await authoritySnapshot(), before);
        if (reauthorize) {
          expect((await post('skills', {}, bearer: current)).statusCode, 200);
          final next = await prepare(current);
          expect(int.parse(next), greaterThan(int.parse(epoch)));
          final accepted = await intent(
            'start',
            current,
            next,
            newOAuthProof(),
          );
          expect(accepted.statusCode, 200);
          expect(
            jsonDecode(accepted.body),
            containsPair('ownerFingerprint', ssoDigest('410:$owner')),
          );
        }
      },
    );
  }

  for (final mode in ['sign-in', 'link', 'scope', 'refresh']) {
    test('expired transfer proof rolls back its writes: $mode', () async {
      late final String old;
      late final String? actor;
      if (mode == 'link') {
        final (main, alt) = await mainAndSkillsAlt();
        old = alt;
        actor = main;
      } else {
        old = (await signIn())['session'] as String;
        await authorize(old);
        actor = null;
      }
      if (mode == 'refresh') clock = clock.add(const Duration(minutes: 21));
      final before = await authoritySnapshot();
      await rows(r'''
        CREATE FUNCTION wait_after_transfer_write() RETURNS trigger LANGUAGE plpgsql AS $$
        BEGIN PERFORM pg_advisory_xact_lock(7781209); RETURN NEW; END
        $$;
      ''');
      await rows('''
        CREATE TRIGGER wait_after_transfer_write AFTER UPDATE OF owner ON esi_identity
        FOR EACH ROW WHEN (NEW.owner <> OLD.owner) EXECUTE FUNCTION wait_after_transfer_write()
      ''');
      owner = _newOwner;
      identityLifetime = const Duration(minutes: 2);
      final expires = clock.add(identityLifetime);
      final start = switch (mode) {
        'refresh' => null,
        'scope' => await scopedAttempt(old),
        _ => await begin(bearer: actor, link: actor != null),
      };
      if (mode == 'link') {
        expect((await callback(start!)).statusCode, 200);
      }
      final acquired = Completer<int>();
      final release = Completer<void>();
      final held = pod.pod.withSession(
        (s) => s.db.transaction((tx) async {
          final lock = await s.db.unsafeQuery(
            'SELECT pg_backend_pid(), pg_advisory_xact_lock(7781209)',
            transaction: tx,
          );
          acquired.complete(lock.single.first as int);
          await release.future;
        }),
        enableLogging: false,
      );
      Future<http.Response>? pending;
      try {
        final holder = await Future.any([
          acquired.future,
          held.then((_) => fail('Did not acquire write barrier')),
        ]);
        // Pause the actual write without letting a driver's timer stand in
        // for the fake proof clock. Refresh enters through a nested session.
        beforeSession = () async {
          unboundedCharacterLock = true;
          extendDriverWait = true;
        };
        pending = mode == 'refresh'
            ? post('skills', {}, bearer: old)
            : mode == 'sign-in'
            ? callback(start!)
            : complete(
                start!,
                bearer: mode == 'scope' ? old : actor,
                link: actor != null,
                scoped: mode == 'scope',
              );
        await pod.pod.withSession(
          (s) => observePostgresLock(s, holder, pending!),
          enableLogging: false,
        );
        clock = expires;
      } finally {
        beforeSession = null;
        release.complete();
        await held;
        await pending;
      }
      expect((await pending).statusCode, 403);
      if (mode == 'refresh') {
        final after = await authoritySnapshot();
        bool notVault(String row) => !row.startsWith('vault:');
        expect(after.where(notVault), before.where(notVault));
        expect(
          (await rows(
            'SELECT status, "sealedCredential", "leaseUntil" FROM esi_token_vault',
          )).single.toList(),
          ['dead', null, null],
        );
      } else {
        expect(await authoritySnapshot(), before);
      }
      expect((await post('viewer', {}, bearer: old)).statusCode, 200);
    }, timeout: const Timeout(Duration(minutes: 3)));
  }

  for (final scoped in [false, true]) {
    for (final transferFirst in [false, true]) {
      test(
        'transfer orders with old opt-in and scope writes: scoped=$scoped, transfer first=$transferFirst',
        () async {
          final old = (await signIn())['session'] as String;
          if (scoped) await authorize(old);
          final grant = scoped ? await scopedAttempt(old) : null;
          owner = _newOwner;
          final transferProof = await begin();
          final reached = Completer<void>();
          final release = Completer<void>();
          afterCharacterLock = (_) async {
            afterCharacterLock = null;
            reached.complete();
            await release.future;
          };
          Future<http.Response> transfer() => callback(transferProof);
          Future<http.Response> write() => scoped
              ? complete(grant!, bearer: old, scoped: true)
              : post('opt-in', {'enabled': true}, bearer: old);
          final first = transferFirst ? transfer() : write();
          Future<http.Response>? second;
          try {
            await Future.any([
              reached.future,
              first.then((_) => fail('Character write lock skipped')),
            ]);
            final blocker =
                (await rows('''
              SELECT pid FROM pg_locks WHERE locktype = 'advisory'
                AND classid = 0 AND objid = 410 AND granted
                AND database = (SELECT oid FROM pg_database WHERE datname = current_database())
            ''')).single.single
                    as int;
            unboundedCharacterLock = true;
            second = transferFirst ? write() : transfer();
            await pod.pod.withSession(
              (s) => observePostgresLock(s, blocker, second!),
              enableLogging: false,
            );
          } finally {
            afterCharacterLock = null;
            release.complete();
            await first;
            await second;
          }
          expect((await first).statusCode, 200);
          expect((await second).statusCode, transferFirst ? 403 : 200);
          expect(await rows('SELECT id FROM esi_scope_opt_in'), isEmpty);
          if (scoped) {
            expect(
              (await rows(
                'SELECT status, "sealedCredential" FROM esi_token_vault',
              )).single.toList(),
              ['parked', null],
            );
          }
        },
        timeout: const Timeout(Duration(minutes: 3)),
      );
    }
  }

  test(
    "new owner reads current receipts but never the former account's receipts",
    () async {
      final (main, alt) = await mainAndSkillsAlt();
      persistReceipts = true;
      expect((await post('skills', {}, bearer: alt)).statusCode, 200);
      await scheduler.drainCallLog();
      expect(await ownCharacters(main), ['410']);
      owner = _newOwner;
      final current = (await signIn())['session'] as String;
      expect(await ownCharacters(current), isEmpty);
      expect(await ownCharacters(main), isEmpty);
      clock = clock.add(const Duration(seconds: 1));
      await authorize(current);
      expect((await post('skills', {}, bearer: current)).statusCode, 200);
      await scheduler.drainCallLog();
      expect(await ownCharacters(current), ['410']);
      expect(await ownCharacters(main), isEmpty);
    },
  );

  test(
    'late receipt keeps the admission generation through transfer and relink',
    () async {
      final (main, alt) = await mainAndSkillsAlt();
      persistReceipts = true;
      final oldAccount = (await rows(
        'SELECT "accountId" FROM esi_identity WHERE "characterId" = 410',
      )).single.single;
      final entered = Completer<void>();
      final settle = Completer<void>();
      beforeSkillsWire = () async {
        entered.complete();
        await settle.future;
      };
      final pending = post('skills', {}, bearer: alt);
      try {
        await Future.any([
          entered.future,
          pending.then((_) => fail('Wire send skipped')),
        ]);
        owner = _newOwner;
        await signIn();
        expect((await linkAlt(main, 410)).statusCode, 200);
      } finally {
        beforeSkillsWire = null;
        settle.complete();
        await pending;
      }
      expect((await pending).statusCode, 200);
      await scheduler.drainCallLog();
      expect(await ownCharacters(main), isEmpty);
      final history = await rows(
        'SELECT "memberId", "characterId", "accountExcluded", '
        '"ownershipGeneration" FROM esi_call_log_entry',
      );
      expect(history.single.toList(), [oldAccount, 410, false, 0]);
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  test(
    'transfer detachment records first exclusions without rewriting receipts',
    () async {
      final (main, alt) = await mainAndSkillsAlt();
      persistReceipts = true;
      expect((await post('skills', {}, bearer: alt)).statusCode, 200);
      await scheduler.drainCallLog();
      final before = (await rows(
        'SELECT to_jsonb(r)::text FROM esi_call_log_entry r',
      )).single.single;
      owner = _newOwner;
      final claimed = await signIn();
      expect((await linkAlt(main, 410)).statusCode, 200);
      expect(
        (await rows('SELECT id FROM esi_call_log_exclusion'))
            .map((row) => row.single),
        unorderedEquals([
          receipts.single.member,
          int.parse(claimed['memberId'] as String),
        ]),
      );
      expect(
        (await rows('SELECT to_jsonb(r)::text FROM esi_call_log_entry r'))
            .single
            .single,
        before,
      );
    },
  );

  test('a sealed aggregate survives transfer, relink and restart', () async {
    final (main, alt) = await mainAndSkillsAlt();
    persistReceipts = true;
    expect((await post('skills', {}, bearer: alt)).statusCode, 200);
    await scheduler.drainCallLog();
    final recordedAt = clock;
    final route = receipts.single.route.operationId;
    final viewer = await pod.pod.withSession((s) => totalsFixture(s));
    final window = DateTime.utc(clock.year, clock.month, clock.day + 1);
    clock = window.add(const Duration(minutes: 1));
    final store = EsiCallLogStore(now: () => clock);
    final published = await pod.pod.withSession((s) async {
      for (var id = 1000; id < 1004; id++) {
        await seed(
          s,
          recordedAt,
          route: route,
          owner: id,
          character: id + 1000,
        );
      }
      return store.routeCountsWithWindow(s, viewer);
    }, enableLogging: false);
    expect(published.window, window);
    expect(published.rows, [(operation: route, total: 5, errors: 0)]);

    // The contributing account acquires its first exclusion after the seal,
    // even though the database clock has stepped back before the cutoff.
    clock = recordedAt;
    owner = _newOwner;
    await signIn();
    expect((await linkAlt(main, 410)).statusCode, 200);

    final restarted = await pod.restart();
    addTearDown(restarted.shutdown);
    final coldStore = EsiCallLogStore(now: () => clock);
    final after = await restarted.pod.withSession(
      (s) => coldStore.routeCountsWithWindow(s, viewer),
      enableLogging: false,
    );
    expect(after.window, published.window);
    expect(after.rows, published.rows);
  });

  test('after relink only current-generation rows are visible on the former account', () async {
    final (main, alt) = await mainAndSkillsAlt();
    persistReceipts = true;
    expect((await post('skills', {}, bearer: alt)).statusCode, 200);
    await scheduler.drainCallLog();
    owner = _newOwner;
    final claimed = await signIn();
    expect((await linkAlt(main, 410)).statusCode, 200);
    final current = (await signIn())['session'] as String;
    expect(await ownCharacters(main), isEmpty);
    await authorize(current);
    clock = clock.add(const Duration(seconds: 1));
    expect((await post('skills', {}, bearer: current)).statusCode, 200);
    await scheduler.drainCallLog();
    expect(await ownCharacters(main), ['410']);
    final records = await rows(
      'SELECT "memberId", "ownershipGeneration", "accountExcluded" FROM esi_call_log_entry ORDER BY id',
    );
    expect(records.map((row) => row.toList()), [
      [receipts.first.member, 0, false],
      [receipts.first.member, 1, true],
    ]);
    expect(
      (await rows('SELECT id FROM esi_call_log_exclusion'))
          .map((row) => row.single),
      unorderedEquals([
        receipts.first.member,
        int.parse(claimed['memberId'] as String),
      ]),
    );
  });

  test(
    'after transfer away and back own history excludes the first ownership',
    () async {
      final (main, alt) = await mainAndSkillsAlt();
      final originalOwner = owner;
      persistReceipts = true;
      expect((await post('skills', {}, bearer: alt)).statusCode, 200);
      await scheduler.drainCallLog();
      final original = (await ownReceipts(main)).single;

      owner = _newOwner;
      await signIn();
      owner = originalOwner;
      await signIn();
      expect((await linkAlt(main, 410)).statusCode, 200);
      final returned = (await signIn())['session'] as String;
      expect(await ownReceipts(main), isEmpty);
      await authorize(returned);
      clock = clock.add(const Duration(seconds: 1));
      expect((await post('skills', {}, bearer: returned)).statusCode, 200);
      await scheduler.drainCallLog();

      final byGeneration = await rows('''
      SELECT id, "ownershipGeneration" FROM esi_call_log_entry ORDER BY id
    ''');
      expect(byGeneration.map((row) => row[1]), [0, 2]);
      expect('${byGeneration.first[0]}', original.cursor.id);
      expect(
        (await ownReceipts(main)).single.cursor.id,
        '${byGeneration.last[0]}',
      );
    },
  );

  Future<String> nativeLogin({String? system}) async {
    final attempt = await begin(native: true);
    await callback(attempt);
    final response = await complete(attempt, system: system);
    expect(response.statusCode, 200);
    return (jsonDecode(response.body) as Map<String, Object?>)['session']
        as String;
  }

  Future<List<Object?>> metadata(String token) => pod.pod.withSession(
    (s) async => (await s.db.unsafeQuery(
      '''SELECT client, system, "lastUsedAt", "expiresAt" FROM esi_session
         WHERE digest = @digest''',
      parameters: QueryParameters.named({'digest': ssoDigest(token)}),
    )).single.toList(),
    enableLogging: false,
  );

  test(
    'An attempt already open at EVE survives signing out everywhere else',
    () async {
      final active = await nativeLogin();
      final victim = await nativeLogin();
      final pending = await begin();
      final reply = await post('revoke-others', {}, bearer: active);
      expect(reply.statusCode, 200);
      expect(await sessionExists(victim), isFalse);
      final later = sessionIn(await rawCallback(pending));
      expect((await post('viewer', {}, bearer: later)).statusCode, 200);
      expect((await post('viewer', {}, bearer: active)).statusCode, 200);
    },
  );

  test('Restart a connected native app', () async {
    final token = await nativeLogin();
    final before = await metadata(token);
    final initial = clock;
    Future<Object?> count() => pod.pod.withSession(
      (s) async =>
          (await s.db.unsafeQuery('SELECT count(*) FROM esi_session'))
              .single
              .first,
      enableLogging: false,
    );
    final issued = await count();
    for (final minutes in [1, 5, 6]) {
      clock = initial.add(Duration(minutes: minutes));
      final reply = await post('viewer', {}, bearer: token);
      expect(reply.statusCode, 200);
      expect(
        jsonDecode(reply.body),
        containsPair('sessionRef', ssoSessionRef(ssoDigest(token))),
      );
      expect(await count(), issued);
      final current = await metadata(token);
      expect(current[3], before[3]);
      expect(
        current[2],
        minutes < 5 ? before[2] : initial.add(const Duration(minutes: 5)),
      );
    }
  });

  test('An active browser and app both reach expiry', () async {
    final start = clock;
    final web = (await signIn())['session'] as String;
    clock = clock.add(const Duration(seconds: 1));
    final app = await nativeLogin();
    clock = start.add(const Duration(days: 30, microseconds: -1));
    for (final token in [web, app]) {
      expect((await post('viewer', {}, bearer: token)).statusCode, 200);
      clock = clock.add(const Duration(microseconds: 1));
      expect((await post('viewer', {}, bearer: token)).statusCode, 401);
      clock = clock.add(const Duration(microseconds: 999999));
    }
  });

  test('Another sign-in reaches the limit', () async {
    final main = (await signIn())['session'] as String;
    expect((await linkAlt(main, 411)).statusCode, 200);
    final alt = await nativeLogin();
    characterId = 410;
    final others = [for (var i = 0; i < 7; i++) await nativeLogin()];
    clock = clock.add(const Duration(minutes: 6));
    expect((await post('viewer', {}, bearer: main)).statusCode, 200);
    final latest = await nativeLogin();
    expect(await sessionExists(others.first), isFalse);
    for (final token in [main, alt, latest, ...others.skip(1)]) {
      expect(await sessionExists(token), isTrue);
    }
  });

  test('An active browser survives native restarts', () async {
    final web = (await signIn())['session'] as String;
    final apps = <String>[];
    for (var day = 0; day < 8; day++) {
      clock = clock.add(const Duration(days: 1));
      expect((await post('viewer', {}, bearer: web)).statusCode, 200);
      apps.add(await nativeLogin());
    }
    expect(await sessionExists(web), isTrue);
    expect(await sessionExists(apps.first), isFalse);
    expect(await sessionExists(apps.last), isTrue);
  });

  test('Unknown activity and equal times', () async {
    final logins = [for (var i = 0; i < 8; i++) await nativeLogin()];
    await pod.pod.withSession((s) async {
      await s.db.unsafeExecute(
        '''UPDATE esi_session SET "lastUsedAt" = NULL
           WHERE digest IN (@one, @two)''',
        parameters: QueryParameters.named({
          'one': ssoDigest(logins[2]),
          'two': ssoDigest(logins[4]),
        }),
      );
    }, enableLogging: false);
    for (final victim in [2, 4, 0]) {
      await nativeLogin();
      expect(await sessionExists(logins[victim]), isFalse);
      expect(await sessionExists(logins[1]), isTrue);
      if (victim == 2) expect(await sessionExists(logins[4]), isTrue);
    }
  });

  test('RPCs skip the sampling transaction in an active bucket', () async {
    final token = await nativeLogin();
    final initial = clock;
    final baseline = activityTransactions;
    Future<void> read() async {
      expect(
        (await accountRpc(token, 'page', {'after': null})).statusCode,
        200,
      );
    }

    clock = initial.add(const Duration(minutes: 5, microseconds: -1));
    await read();
    expect(activityTransactions, baseline);
    clock = initial.add(const Duration(minutes: 5));
    await read();
    expect(activityTransactions, baseline + 1);
    expect((await metadata(token))[2], clock);
    clock = initial.add(const Duration(minutes: 9));
    await read();
    expect(activityTransactions, baseline + 1);

    await pod.pod.withSession((s) async {
      await s.db.unsafeExecute(
        'UPDATE esi_session SET "lastUsedAt" = NULL WHERE digest = @digest',
        parameters: QueryParameters.named({'digest': ssoDigest(token)}),
      );
    }, enableLogging: false);
    await read();
    expect(activityTransactions, baseline + 2);
    expect((await metadata(token))[2], initial.add(const Duration(minutes: 5)));
  });

  test('Activity cannot be recorded', () async {
    final token = await nativeLogin();
    final initial = await metadata(token);
    await pod.pod.withSession((s) async {
      await s.db.unsafeExecute(r'''
        CREATE FUNCTION refuse_sample() RETURNS trigger LANGUAGE plpgsql AS $$
        BEGIN RAISE EXCEPTION 'sample failed'; END
        $$
      ''');
      await s.db.unsafeExecute('''
        CREATE TRIGGER reject_sample BEFORE UPDATE ON esi_session
        FOR EACH ROW EXECUTE FUNCTION refuse_sample()
      ''');
    }, enableLogging: false);
    clock = clock.add(const Duration(minutes: 10));
    expect((await post('viewer', {}, bearer: token)).statusCode, 200);
    final beforeRpc = activityTransactions;
    expect((await accountRpc(token, 'page', {'after': null})).statusCode, 200);
    expect(activityTransactions, beforeRpc + 1);
    expect((await post('sessions', {}, bearer: token)).statusCode, 200);
    expect(await metadata(token), initial);
  });

  test('Browser and connected app use the same character', () async {
    final start = clock;
    final web = sessionIn(
      await rawCallback(
        await begin(),
        userAgent:
            'Mozilla/5.0 (Windows NT 10.0) Chrome/141 Safari/537 Edg/141',
      ),
    );
    clock = start.add(const Duration(minutes: 2));
    final app = await nativeLogin(system: 'linux');
    clock = start.add(const Duration(minutes: 9));
    expect((await accountRpc(app, 'page', {'after': null})).statusCode, 200);
    expect(await metadata(web), [
      'edge',
      'windows',
      start,
      start.add(const Duration(days: 30)),
    ]);
    final used = await metadata(app);
    expect(used, [
      'app',
      'linux',
      start.add(const Duration(minutes: 5)),
      start.add(const Duration(days: 30, minutes: 2)),
    ]);
    clock = start.add(const Duration(minutes: 1));
    expect((await post('viewer', {}, bearer: app)).statusCode, 200);
    expect(await metadata(app), used);
  });

  test('Old or unrecognised client', () async {
    final attempt = await begin(native: true);
    await callback(attempt);
    expect(
      (await complete(attempt, system: 'PRIVATE-DEVICE-123')).statusCode,
      400,
    );
    final app = await nativeLogin();
    expect((await metadata(app)).take(2), ['app', null]);
    for (final ua in [
      'Mystery/42',
      'Firefox/123 Chrome/42',
      'Chrome/9 ${'x' * 1024}',
      'WebView/4.0',
    ]) {
      final token = sessionIn(await rawCallback(await begin(), userAgent: ua));
      expect((await metadata(token)).take(2), ['browser', null]);
      expect((await post('viewer', {}, bearer: token)).statusCode, 200);
    }
  });

  test('A session is denied', () async {
    final old = await nativeLogin();
    final current = await nativeLogin();
    final original = await metadata(current);
    expect((await post('sign-out', {}, bearer: old)).statusCode, 200);
    clock = clock.add(const Duration(minutes: 10));
    final response = await browser.post(
      Uri.parse('${pod.baseUrl}auth/esi/viewer'),
      headers: {
        ...headers(cookie: '__Host-kaname-session=$current'),
        'x-serverpod-auth-mode': 'cookie',
        'x-kaname-session': ssoSessionRef(ssoDigest(old)),
      },
      body: '{}',
    );
    expect(response.statusCode, 409);
    expect((await post('viewer', {}, bearer: old)).statusCode, 401);
    expect(await sessionExists(old), isFalse);
    expect(await metadata(current), original);
  });

  test('expiry stays permanent after a lost reply and restart', () async {
    final first = clock;
    final expired = (await signIn())['session'] as String;
    clock = first.add(const Duration(hours: 1));
    final live = (await signIn())['session'] as String;
    expect((await post('viewer', {}, bearer: expired)).statusCode, 200);
    clock = first.add(const Duration(days: 30));
    final committed = Completer<void>();
    final release = Completer<void>();
    final abort = Completer<void>();
    beforeViewerReply = () async {
      committed.complete();
      await release.future;
    };
    final request =
        http.AbortableRequest(
            'POST',
            Uri.parse('${pod.baseUrl}auth/esi/viewer'),
            abortTrigger: abort.future,
          )
          ..headers.addAll({...headers(), 'authorization': 'Bearer $expired'})
          ..body = '{}';
    final pending = browser.send(request);
    final lost = expectLater(
      pending,
      throwsA(isA<http.RequestAbortedException>()),
    );
    try {
      await Future.any<void>([
        committed.future,
        lost.then((_) => fail('reply ended before the commit barrier')),
      ]);
      expect(await sessionExists(expired), isFalse);
    } finally {
      beforeViewerReply = null;
      abort.complete();
      try {
        await lost;
      } finally {
        release.complete();
      }
    }
    clock = first.add(const Duration(days: 29, hours: 23));
    final restarted = await pod.restart();
    addTearDown(restarted.shutdown);
    await restarted.pod.withSession((s) async {
      final authority = SsoSessions(now: () => clock);
      expect(await authority.viewerForRefresh(s, expired), isNull);
      expect(await authority.viewerForRefresh(s, live), isNotNull);
    }, enableLogging: false);
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('an unobserved clock crossing does not expire a session', () async {
    final first = clock;
    final bearer = (await signIn())['session'] as String;
    clock = first.add(const Duration(days: 30));
    expect(await sessionExists(bearer), isTrue);
    clock = first.add(const Duration(days: 29, hours: 23));
    expect((await post('viewer', {}, bearer: bearer)).statusCode, 200);
  });

  test('a failed expiry commit is unavailable and keeps the session', () async {
    final first = clock;
    final bearer = (await signIn())['session'] as String;
    await authorize(bearer);
    var skillsSends = 0;
    beforeSkillsWire = () async {
      skillsSends++;
    };
    await pod.pod.withSession((s) async {
      await s.db.unsafeExecute(r'''
        CREATE FUNCTION refuse_expiry_commit() RETURNS trigger LANGUAGE plpgsql AS $$
        BEGIN RAISE EXCEPTION 'Intentional expiry commit failure'; END
        $$
      ''');
      await s.db.unsafeExecute('''
        CREATE CONSTRAINT TRIGGER refuse_expiry_commit AFTER DELETE ON esi_session
        DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION refuse_expiry_commit()
      ''');
    }, enableLogging: false);
    clock = first.add(const Duration(days: 30));
    for (final route in ['skills', 'viewer']) {
      final reply = await post(route, {}, bearer: bearer);
      expect(reply.statusCode, 503, reason: route);
      expect(jsonDecode(reply.body), {'status': 'unavailable'}, reason: route);
    }
    expect(skillsSends, 0);
    expect(await sessionExists(bearer), isTrue);
    clock = first.add(const Duration(days: 29, hours: 23));
    expect((await post('viewer', {}, bearer: bearer)).statusCode, 200);
    final resumed = await post('skills', {}, bearer: bearer);
    expect(resumed.statusCode, 200);
    expect(jsonDecode(resumed.body), {'skillCount': 0, 'totalSp': 1200});
    expect(skillsSends, 1);
  });

  test(
    'a concurrent expiry delete makes an older snapshot unavailable',
    () async {
      final first = clock;
      final bearer = (await signIn())['session'] as String;
      final sampled = Completer<void>();
      final resume = Completer<void>();
      beforeViewerRead = (session, tx) async {
        final rows = await session.db.unsafeQuery(
          'SELECT id FROM esi_session',
          transaction: tx,
        );
        expect(rows, hasLength(1));
        sampled.complete();
        await resume.future;
      };
      final older = post('viewer', {}, bearer: bearer);
      late http.Response answer;
      try {
        await Future.any<void>([
          sampled.future,
          older.then((_) => fail('The older viewer did not hold a snapshot.')),
        ]);
        clock = first.add(const Duration(days: 30));
        expect((await post('viewer', {}, bearer: bearer)).statusCode, 401);
      } finally {
        resume.complete();
        answer = await older;
      }
      expect(answer.statusCode, 503);
      expect(jsonDecode(answer.body), {'status': 'unavailable'});
      clock = first.add(const Duration(days: 29, hours: 23));
      expect((await post('viewer', {}, bearer: bearer)).statusCode, 401);
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  for (final roster in [true, false]) {
    test(
      '${roster ? 'roster' : 'own history'} expiry after authentication commits exact revocation',
      () async {
        final first = clock;
        final signed = await signIn();
        final acting = signed['session'] as String;
        // Keep the entry inside the seven-day history window across expiry.
        clock = first.add(const Duration(days: 29));
        await history(signed['memberId'] as String, 410);
        expect(await ownCharacters(acting), ['410']);
        final keeper = (await signIn())['session'] as String;
        final authenticated = Completer<void>();
        final resume = Completer<void>();
        afterRpcAuth = () async {
          authenticated.complete();
          await resume.future;
        };
        final pending = roster
            ? accountRpc(acting, 'page', {'after': null})
            : browser.post(
                Uri.parse('${pod.baseUrl}esiCallLog/ownRows'),
                headers: {...headers(), 'authorization': 'Bearer $acting'},
                body: '{"after":null}',
              );
        try {
          await Future.any<void>([
            authenticated.future,
            pending.then((_) => fail('request finished before live admission')),
          ]);
          clock = first.add(const Duration(days: 30));
        } finally {
          afterRpcAuth = null;
          resume.complete();
        }
        final refused = await pending;
        expect(refused.statusCode, 200);
        final body = jsonDecode(refused.body) as Map<String, Object?>;
        expect(body['status'], 'denied');
        expect(body[roster ? 'characters' : 'rows'], isEmpty);
        expect(await sessionExists(acting), isFalse);
        clock = first.add(const Duration(days: 29, hours: 23));
        expect((await post('viewer', {}, bearer: acting)).statusCode, 401);
        expect(await ownCharacters(keeper), ['410']);
      },
      timeout: const Timeout(Duration(minutes: 3)),
    );
  }

  test(
    'expiry after the acting-session lock commits only revocation',
    () async {
      final first = clock;
      final acting = (await signIn())['session'] as String;
      expect((await linkAlt(acting, 411)).statusCode, 200);
      clock = first.add(const Duration(hours: 1));
      characterId = 410;
      final keeper = (await signIn())['session'] as String;

      final result = await pod.pod.withSession((s) async {
        final authority = SsoSessions.forPod(s.serverpod)!;
        final viewer = (await authority.viewerForRefresh(s, acting))!;
        final mutations = MemberAccounts(
          authority,
          EsiCallLogStore(),
          afterActorLock: (_, _) async {
            await expectLater(
              pod.pod.withSession(
                (observer) => observer.db.unsafeQuery(
                  'SELECT id FROM esi_session WHERE id = @id::bigint FOR UPDATE NOWAIT',
                  parameters: QueryParameters.named({'id': viewer.sessionId}),
                ),
                enableLogging: false,
              ),
              throwsA(
                isA<DatabaseQueryException>().having(
                  (error) => error.code,
                  'SQLSTATE',
                  '55P03',
                ),
              ),
            );
            clock = first.add(const Duration(days: 30));
          },
        );
        return statusOf(
          mutations.unlink(
            s,
            SessionById(LiveViewer.forTest(viewer.accountId, viewer.sessionId)),
            411,
            await keepAccess(s, 411),
          ),
        );
      }, enableLogging: false);
      expect(result, MemberAccountStatus.denied);
      expect(await sessionExists(acting), isFalse);
      clock = first.add(const Duration(days: 29, hours: 23));
      expect((await post('viewer', {}, bearer: acting)).statusCode, 401);
      final roster = await accountRpc(keeper, 'page', {'after': null});
      expect(roster.statusCode, 200);
      final page = jsonDecode(roster.body) as Map<String, Object?>;
      expect(
        (page['characters'] as List<Object?>).map(
          (row) => (row as Map<String, Object?>)['characterId'],
        ),
        ['410', '411'],
      );
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  test('same-bucket viewer lookup does not lock or write the session', () async {
    final bearer = (await signIn())['session'] as String;
    await pod.pod.withSession((s) async {
      await s.db.unsafeExecute(r'''
        CREATE FUNCTION reject_live_session_write() RETURNS trigger LANGUAGE plpgsql AS $$
        BEGIN RAISE EXCEPTION 'A live viewer must not write sessions'; END
        $$
      ''');
      await s.db.unsafeExecute('''
        CREATE TRIGGER reject_live_session_write BEFORE INSERT OR UPDATE OR DELETE
        ON esi_session FOR EACH ROW EXECUTE FUNCTION reject_live_session_write()
      ''');
      await s.db.transaction((tx) async {
        final holder =
            (await s.db.unsafeQuery(
                  'SELECT pg_backend_pid()',
                  transaction: tx,
                )).single.single
                as int;
        await s.db.unsafeQuery(
          'SELECT id FROM esi_session WHERE digest = @digest::text FOR UPDATE',
          parameters: QueryParameters.named({'digest': ssoDigest(bearer)}),
          transaction: tx,
        );
        final read = post('viewer', {}, bearer: bearer);
        final reply = await Future.any<http.Response>([
          read,
          pod.pod
              .withSession(
                (observer) => observePostgresLock(observer, holder, read),
                enableLogging: false,
              )
              .then(
                (_) => fail('The live viewer waited for a session row lock'),
                onError: (Object _, StackTrace _) => read,
              ),
        ]);
        expect(reply.statusCode, 200);
      });
    }, enableLogging: false);
  }, timeout: const Timeout(Duration(minutes: 3)));
}

final class _AdmissionBarrier implements SchedulerState {
  _AdmissionBarrier(this.before);

  final Future<void>? Function() before;
  final _state = MemorySchedulerState();

  @override
  FutureOr<Admission> admit(SchedulerRequest request, int nowMs) {
    final wait = before();
    return wait == null
        ? _state.admit(request, nowMs)
        : wait.then((_) => _state.admit(request, nowMs));
  }

  @override
  FutureOr<Admission> advance(int id, int nowMs) => _state.advance(id, nowMs);

  @override
  void complete(int id, int nowMs, Observation observation) =>
      _state.complete(id, nowMs, observation);
}
