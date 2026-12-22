// The server half of the browser check (design "Tests", browser row).
//
// Runs the server in this process, wired as production wires it for a web
// sign-in (the SSO route first, then the roster and access guards, then the
// stale-session middleware, with the cookie settings derived from the
// registered callback `http://localhost/auth/esi/callback`), with a CCP
// stand-in injected through the same seams the integration tests use: the
// OAuth transport is a hand-written fake, so discovery, the token exchange and
// the signing keys never leave the process.
//
// The authorization page is the one thing the server cannot move: it always
// points at CCP's own address. The Node driver redirects the browser's
// request for that address to the stand-in below, which listens on
// `http://127.0.0.1`, a different site from `http://localhost`, so the
// callback it redirects to is a real cross-site navigation.
//
// Run from `server/kaname_server`: `dart run test/browser/harness.dart`. The
// API listener takes port 8080, the upstream the shipped Caddyfile names
// (`server:8080`). Two more listeners bind to the loopback address:
//
// * the stand-in, which the browser talks to: `GET /authorize`, held until
//   the driver releases it with the character to sign in as;
// * the control listener, which only the driver talks to: `GET /events` (a
//   long poll that answers when the log has an entry past `after`),
//   `POST /release` (`{state, character}`), `POST /advance-report-clock`
//   and `POST /quit`.
//
// The first stdout line that starts with `{"ready"` names both ports. Nothing
// here waits on a duration: every answer is an event the driver asked for.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jose/jose.dart';
import 'package:kaname_esi/kaname_esi.dart';
import 'package:kaname_esi_scheduler/kaname_esi_scheduler.dart';
import 'package:kaname_esi_sso/kaname_esi_sso.dart';
import 'package:kaname_esi_vault/kaname_esi_vault.dart';
import 'package:kaname_server/src/access_control/access_control_ingress.dart';
import 'package:kaname_server/src/esi/member_roster_endpoint.dart';
import 'package:kaname_server/src/esi/server_esi_vault.dart';
import 'package:kaname_server/src/esi/server_sso.dart';
import 'package:kaname_server/src/esi/server_sso_grants.dart';
import 'package:kaname_server/src/esi/sso_route.dart';
import 'package:kaname_server/src/esi/sso_sessions.dart';
import 'package:kaname_server/src/esi/sso_skills.dart';
import 'package:kaname_server/src/network/trusted_proxies.dart';
import 'package:kaname_server/src/sharing/sharing_policy_store.dart';
import 'package:kaname_server/src/static_data/read_work_tokens.dart';
import 'package:kaname_server/src/static_data/report_route.dart';
import 'package:kaname_server/src/static_data/static_data_report_reader.dart';
import 'package:serverpod/serverpod.dart';

import '../integration/support/announcer_support.dart';
import '../integration/support/in_process_pod.dart';
import '../integration/support/test_access.dart';

const _origin = 'http://localhost';
const _callback = '$_origin/auth/esi/callback';
const _ccp = 'https://login.eveonline.com';
const _clientId = 'browser-fixture-app';
const _skillsScope = 'esi-skills.read_skills.v1';
const _sessionCookie = '__Host-kaname-session';

/// The character the bootstrap setting makes an admin, so a first sign-in
/// has the capabilities the roster needs.
const _admin = 410;

Future<void> main() async {
  final events = <Map<String, Object?>>[];
  final changed = <Completer<void>>[];
  void emit(Map<String, Object?> event) {
    events.add(event);
    final waiting = List.of(changed);
    changed.clear();
    for (final each in waiting) {
      each.complete();
    }
  }

  final signing = JsonWebKey.generate('RS256', keyBitLength: 2048);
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
    String unpadded(String key) =>
        (signing.toJson()[key] as String).replaceAll('=', '');
    if (request.url.path == '/jwks') {
      return http.Response(
        jsonEncode({
          'keys': [
            {
              'kty': 'RSA',
              'kid': 'browser',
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
    final character = int.parse(request.bodyFields['code']!.split('-').last);
    final key = JsonWebKey.fromJson({...signing.toJson(), 'kid': 'browser'});
    final signer = JsonWebSignatureBuilder()
      ..stringContent = jsonEncode({
        'iss': 'login.eveonline.com',
        'aud': [_clientId, 'EVE Online'],
        'sub': 'CHARACTER:EVE:$character',
        'name': 'Pilot $character',
        'owner': 'browser-owner',
        if (request.bodyFields['code']!.startsWith('skills-'))
          'scp': [_skillsScope],
        'exp':
            DateTime.now()
                .add(const Duration(minutes: 20))
                .millisecondsSinceEpoch ~/
            1000,
      })
      ..addRecipient(key, algorithm: 'RS256');
    return http.Response(
      jsonEncode({
        'token_type': 'Bearer',
        'refresh_token': 'browser-refresh-fixture',
        'access_token': signer.build().toCompactSerialization(),
      }),
      200,
    );
  });

  final sessions = SsoSessions(bootstrapCharacters: {_admin});
  final oauth = CcpOAuth(upstream, now: DateTime.now);
  late final InProcessPod started;
  final reportClock = FakeClock();
  final report = StaticDataReportReader(
    withSession: <T>(Future<T> Function(Session) action) =>
        started.pod.withSession(action, enableLogging: false),
    tokens: ReadWorkTokens(clock: reportClock),
    clock: reportClock,
  );
  final registration = CcpConfidential(
    _clientId,
    Uri.parse(_callback),
    'browser-fixture-secret',
  );
  final verifier = CcpJwtVerifier(
    now: DateTime.now,
    loadKeys: oauth.loadSigningKeys,
  );
  late final vault = createServerEsiVault(
    started.pod,
    now: DateTime.now,
    readKey: () => base64Encode(List.filled(32, 18)),
    refresh: (_, _) async => const VaultRefreshUnverifiedGrant(),
  );
  late final grants = ServerSsoGrants(
    sessions: sessions,
    gate: sessions.gate,
    vault: vault,
    oauth: oauth,
    verifier: verifier,
    registration: registration,
  );
  final scheduler = EsiScheduler(
    state: MemorySchedulerState(),
    key: List.filled(32, 11),
    now: DateTime.now,
    send: (request, token, _) async {
      if (!request.target.path.contains('/characters/411/skills')) {
        throw StateError('unexpected Skills target');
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
  // The vault needs the running pod. The listeners start before the driver
  // receives the ready event, but no browser request arrives until then.
  late final route = SsoRoute(
    registration: registration,
    verifier: verifier,
    allowLocalHttp: true,
    trustedProxies: TrustedProxies.parse('127.0.0.1,::1'),
    oauth: oauth,
    sessions: sessions,
    grants: grants,
    skills: ServerSsoSkills(
      sessions: sessions,
      grants: grants,
      vault: vault.vault,
      clientId: _clientId,
      client: (principal) =>
          scheduler.client(EsiPriority.interactive, principal: principal),
    ),
    now: DateTime.now,
    withSession: <T>(Future<T> Function(Session) action) =>
        started.pod.withSession<T>(action, enableLogging: false),
  );

  Handler logging(Handler next) => (request) async {
    final result = await next(request);
    final path = request.url.path;
    if (result is Response) {
      emit({
        'type': 'request',
        'method': request.method.name.toUpperCase(),
        'path': path.startsWith('/') ? path : '/$path',
        'secFetchSite': request.headers['sec-fetch-site']?.join(','),
        'cookie': request.headers['cookie']?.any(
          (header) => header.contains('$_sessionCookie='),
        ),
        'named': request.headers['x-kaname-session'] != null,
        'status': result.statusCode,
        'setCookie': result.headers['set-cookie']?.join(','),
      });
    }
    return result;
  };

  started = await InProcessPod.start(
    configOverride: (config) =>
        ServerSso.webSessionConfig({
          'KANAME_ESI_SSO_REDIRECT_URI': _callback,
          'KANAME_ESI_SSO_ALLOW_LOCAL_HTTP': 'true',
        })(config).copyWith(
          apiServer: ServerConfig(
            port: 8080,
            publicHost: 'localhost',
            publicPort: 80,
            publicScheme: 'http',
          ),
        ),
    middleware: [
      logging,
      (next) =>
          (r) => route.middleware(next)(r),
      MemberRosterIngress().middleware,
      AccessControlIngress().middleware,
      (next) =>
          (r) => route.staleSession(next)(r),
      ReportRoute(read: report.read, clock: reportClock).middleware,
    ],
    authenticationHandler: (session, key) async =>
        route.acceptsRpcSession(session, bearer: key)
        ? await sessions.authenticate(session, key)
        : null,
  );
  sessions.bind(started.pod);
  SharingPolicyStore(ScopePolicy.personalSkills).bind(started.pod);
  bindTestAccess(started.pod);

  // The stand-in's held authorization pages, by the attempt's state.
  final held = <String, Completer<int>>{};
  final standin = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  standin.listen((request) async {
    final response = request.response;
    try {
      final query = request.uri.queryParameters;
      final state = query['state'];
      if (request.uri.path != '/authorize' ||
          query['redirect_uri'] != _callback ||
          query['client_id'] != _clientId ||
          state == null) {
        response.statusCode = HttpStatus.badRequest;
        return;
      }
      final release = held[state] = Completer<int>();
      final skills = query['scope']?.split(' ').contains(_skillsScope) ?? false;
      emit({'type': 'authorize', 'state': state, 'skills': skills});
      final character = await release.future;
      held.remove(state);
      response
        ..statusCode = HttpStatus.found
        ..headers.set(
          HttpHeaders.locationHeader,
          Uri.parse(_callback)
              .replace(
                queryParameters: {
                  'code': skills ? 'skills-$character' : 'code-$character',
                  'state': state,
                },
              )
              .toString(),
        );
    } finally {
      try {
        await response.close();
      } on Object {
        // The tab was closed first.
      }
    }
  });

  final quit = Completer<void>();
  final control = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  control.listen((request) async {
    final response = request.response;
    try {
      switch ((request.method, request.uri.path)) {
        case ('GET', '/events'):
          final after = int.parse(request.uri.queryParameters['after']!);
          while (events.length <= after) {
            final next = Completer<void>();
            changed.add(next);
            await next.future;
          }
          response.write(
            jsonEncode({
              'events': events.sublist(after),
              'next': events.length,
            }),
          );
        case ('POST', '/release'):
          final body = jsonDecode(
            await utf8.decoder.bind(request).join(),
          ) as Map<String, Object?>;
          held[body['state']! as String]!.complete(body['character']! as int);
          response.write('{}');
        case ('POST', '/advance-report-clock'):
          // The browser has finished reading. Clear the statement-timeout
          // grace before the next page visit without waiting on the runner.
          reportClock.elapse(const Duration(seconds: 10));
          response.write('{}');
        case ('POST', '/quit'):
          response.write('{}');
          if (!quit.isCompleted) quit.complete();
        default:
          response.statusCode = HttpStatus.notFound;
      }
    } finally {
      await response.close();
    }
  });

  for (final signal in [ProcessSignal.sigterm, ProcessSignal.sigint]) {
    signal.watch().listen((_) {
      if (!quit.isCompleted) quit.complete();
    });
  }
  stdout.writeln(
    jsonEncode({
      'ready': {'standin': standin.port, 'control': control.port},
    }),
  );
  await quit.future;
  await standin.close(force: true);
  await control.close(force: true);
  await started.stop();
  exit(0);
}
