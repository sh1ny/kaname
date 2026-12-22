import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jose/jose.dart';
import 'package:kaname_client/kaname_client.dart' as wire;
import 'package:kaname_esi_sso/kaname_esi_sso.dart';
import 'package:kaname_server/src/access_control/access_control_ingress.dart';
import 'package:kaname_server/src/esi/member_roster_endpoint.dart';
import 'package:kaname_server/src/esi/server_sso.dart';
import 'package:kaname_server/src/esi/sso_route.dart';
import 'package:kaname_server/src/esi/sso_sessions.dart';
import 'package:kaname_server/src/network/trusted_proxies.dart';
import 'package:serverpod/serverpod.dart';

import 'in_process_pod.dart';
import 'observe_postgres_lock.dart';
import 'observed_database_session.dart';
import 'test_access.dart';

/// The install origin of the cookie fixtures.
const cookieOrigin = 'https://kaname.test';

/// The session cookie's name.
const cookieName = '__Host-kaname-session';

/// Serverpod's cookie-mode marker header.
const cookieMarker = 'x-serverpod-auth-mode';

/// One signed-in session, with the value a browser holds in its cookie.
typedef CookiePilot = ({
  int accountId,
  int character,
  String bearer,
  String ref,
});

/// A raw HTTP reply.
typedef CookieReply = ({
  int status,
  Map<String, List<String>> headers,
  String body,
});

/// A running server wired as production wires it: the SSO route first, then
/// the roster and access admission guards, then the stale-session middleware,
/// with the cookie settings derived from the registered callback.
final class CookiePod {
  CookiePod._(this.pod, this.sessions, this.route, this._clock, this.handled);

  /// The running server.
  final InProcessPod pod;

  /// The session store behind the route and the authentication handler.
  final SsoSessions sessions;

  /// The route under test.
  final SsoRoute route;

  /// What the authentication handler decided for each key it was given.
  final List<({bool stream, bool authenticated})> handled;

  final _Clock _clock;

  /// The fixed time the sessions and the route read.
  DateTime get now => _clock.now;

  set now(DateTime value) => _clock.now = value;

  /// Makes each read of the clock call [script] until it is set to `null`.
  set clockScript(DateTime Function()? script) => _clock.script = script;

  /// Claims the verifier would accept for [character] and [owner].
  Future<CcpVerifiedIdentity> claims(int character, {String owner = 'owner'}) =>
      _claims(character, owner);

  /// Starts the server on a scratch database.
  ///
  /// [onLiveLookup] observes every live-session lookup the session store
  /// makes, so a test can count them per request.
  static Future<CookiePod> start({void Function()? onLiveLookup}) async {
    final clock = _Clock(DateTime.utc(2026, 12, 9, 10));
    final sessions = SsoSessions(
      now: () => clock.now,
      onLiveLookup: onLiveLookup,
    );
    final upstream = MockClient((_) async => http.Response('unused', 500));
    final oauth = CcpOAuth(upstream, now: () => clock.now);
    final verifier = CcpJwtVerifier(
      now: () => clock.now,
      loadKeys: () async => [_publicKey],
    );
    late final CookiePod result;
    final route = SsoRoute(
      registration: CcpConfidential(
        'fixture-app',
        Uri.parse('$cookieOrigin/auth/esi/callback'),
        'fixture-secret',
      ),
      allowLocalHttp: false,
      trustedProxies: TrustedProxies.parse('127.0.0.1,::1'),
      oauth: oauth,
      verifier: verifier,
      sessions: sessions,
      now: () => clock.now,
      withSession: <T>(Future<T> Function(Session) action) =>
          result._run(action),
    );
    final handled = <({bool stream, bool authenticated})>[];
    final started = await InProcessPod.start(
      configOverride: ServerSso.webSessionConfig({
        'KANAME_ESI_SSO_REDIRECT_URI': '$cookieOrigin/auth/esi/callback',
      }),
      middleware: [
        route.middleware,
        MemberRosterIngress().middleware,
        AccessControlIngress().middleware,
        route.staleSession,
      ],
      authenticationHandler: (session, key) async {
        final info = route.acceptsRpcSession(session, bearer: key)
            ? await sessions.authenticate(session, key)
            : null;
        handled.add((
          stream: session is MethodStreamSession,
          authenticated: info != null,
        ));
        return info;
      },
    );
    sessions.bind(started.pod);
    bindTestAccess(started.pod);
    result = CookiePod._(started, sessions, route, clock, handled);
    return result;
  }

  /// Admission and transaction barriers for tests that force lock order.
  Future<void> Function()? beforeAcquire;
  Future<void> Function()? afterCommit;
  ObservedDatabaseSession Function(Session)? observe;

  Future<T> _run<T>(Future<T> Function(Session) action) async {
    await beforeAcquire?.call();
    final result = await pod.pod.withSession<T>((s) async {
      final probe = observe?.call(s);
      if (probe == null) return action(s);
      try {
        return await withPostgresWaitBarrier(() => action(probe));
      } finally {
        await probe.close();
      }
    }, enableLogging: false);
    await afterCommit?.call();
    return result;
  }

  /// Stops the server and drops its database.
  Future<void> stop() => pod.stop();

  /// Signs a character in through the real sign-in write.
  Future<CookiePilot> signIn(int character, {String owner = 'owner'}) async {
    final identity = await _claims(character, owner);
    final reply = await _run(
      (s) => sessions.signIn(
        s,
        identity,
        identity.expiresAt,
        sessions.registerBrowserAttempt(),
      ),
    );
    final bearer = reply!['session']! as String;
    return (
      accountId: int.parse(reply['memberId']! as String),
      character: character,
      bearer: bearer,
      ref: ssoSessionRef(ssoDigest(bearer)),
    );
  }

  Future<CcpVerifiedIdentity> _claims(int id, String owner) async {
    final signer = JsonWebSignatureBuilder()
      ..stringContent = jsonEncode({
        'iss': 'login.eveonline.com',
        'aud': ['fixture-app', 'EVE Online'],
        'sub': 'CHARACTER:EVE:$id',
        'name': 'Pilot $id',
        'owner': owner,
        'exp': now.add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000,
      })
      ..addRecipient(
        JsonWebKey.fromJson({..._key.toJson(), 'kid': 'cookie-test'}),
        algorithm: 'RS256',
      );
    return await verifier.verify(
      signer.build().toCompactSerialization(),
      clientId: 'fixture-app',
    ) as CcpVerifiedIdentity;
  }

  CcpJwtVerifier get verifier =>
      CcpJwtVerifier(now: () => now, loadKeys: () async => [_publicKey]);

  /// The headers a browser sends for the app's own cookie call.
  Map<String, List<String>> browserHeaders(
    CookiePilot? pilot, {
    String? named,
    bool namePilot = true,
  }) => {
    'x-forwarded-proto': ['https'],
    'x-forwarded-host': ['kaname.test'],
    'x-forwarded-for': ['192.0.2.1'],
    'origin': [cookieOrigin],
    'content-type': ['application/json'],
    cookieMarker: ['cookie'],
    if (pilot != null) 'cookie': ['$cookieName=${pilot.bearer}'],
    if (named != null)
      'x-kaname-session': [named]
    else if (pilot != null && namePilot)
      'x-kaname-session': [pilot.ref],
  };

  final _http = HttpClient();

  /// Sends a raw request with exactly the given header values.
  Future<CookieReply> send(
    String path, {
    String method = 'POST',
    String body = '{}',
    required Map<String, List<String>> headers,
  }) async {
    final request = await _http.openUrl(
      method,
      Uri.parse('${pod.baseUrl}$path'),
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

  /// Closes the raw client.
  void close() => _http.close(force: true);

  /// The real generated client, with the headers a browser would add.
  wire.Client client(Map<String, List<String>> headers) {
    final built = wire.Client(
      pod.baseUrl,
      httpClientOverride: _HeaderClient({
        for (final MapEntry(:key, :value) in headers.entries)
          if (key != 'content-type') key: value.single,
      }),
    );
    return built;
  }

  /// Whether the session row for [pilot] still exists.
  Future<bool> sessionExists(CookiePilot pilot) => pod.pod.withSession(
    (s) async => (await s.db.unsafeQuery(
      'SELECT 1 FROM esi_session WHERE ref = @ref::text',
      parameters: QueryParameters.named({'ref': pilot.ref}),
    )).isNotEmpty,
    enableLogging: false,
  );

  /// Removes the session row, as a sign-out or revocation would.
  Future<void> end(CookiePilot pilot) => pod.pod.withSession(
    (s) => s.db.unsafeExecute(
      'DELETE FROM esi_session WHERE ref = @ref::text',
      parameters: QueryParameters.named({'ref': pilot.ref}),
    ),
    enableLogging: false,
  );
}

final class _Clock {
  _Clock(this._now);
  DateTime _now;

  /// Replaces every read when set, so a test can step the clock back at an
  /// exact read.
  DateTime Function()? script;

  DateTime get now => script?.call() ?? _now;
  set now(DateTime value) => _now = value;
}

final _key = JsonWebKey.generate('RS256', keyBitLength: 2048);
final Map<String, Object?> _publicKey = {
  'kty': 'RSA',
  'kid': 'cookie-test',
  'use': 'sig',
  'alg': 'RS256',
  'e': (_key.toJson()['e']! as String).replaceAll('=', ''),
  'n': (_key.toJson()['n']! as String).replaceAll('=', ''),
};

/// Adds fixed headers to every request, as the browser does for the app.
final class _HeaderClient extends http.BaseClient {
  _HeaderClient(this._headers);

  final Map<String, String> _headers;
  final _inner = http.Client();

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers.addAll(_headers);
    return _inner.send(request);
  }

  @override
  void close() => _inner.close();
}
