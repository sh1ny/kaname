import 'dart:async';

import 'package:http/http.dart' as http;
import 'package:kaname_esi_sso/kaname_esi_sso.dart';
import 'package:kaname_server/src/access_control/access_control_ingress.dart';
import 'package:kaname_server/src/esi/sso_route.dart';
import 'package:kaname_server/src/esi/sso_sessions.dart';
import 'package:kaname_server/src/network/trusted_proxies.dart';
import 'package:serverpod/serverpod.dart';
import 'package:test/test.dart';

import '../support/in_process_pod.dart';

const _hang = Timeout(Duration(minutes: 3));

void main() {
  test('All access request slots are held', () async {
    final fourStarted = Completer<void>();
    final release = Completer<void>();
    var authCalls = 0;
    final server = await InProcessPod.start(
      middleware: [AccessControlIngress().middleware],
      configOverride: (config) => config.copyWith(
        redis: RedisConfig(enabled: false, host: 'localhost', port: 8091),
      ),
      authenticationHandler: (s, token) async {
        final entered = ++authCalls;
        if (entered == 4) fourStarted.complete();
        if (entered <= 4) await release.future;
        return AuthenticationInfo('1', {}, authId: '4');
      },
    );
    addTearDown(server.stop);
    Future<http.Response> send(String path, String body) => http.post(
      Uri.parse(server.baseUrl + path),
      headers: {
        'authorization': 'Bearer ${'b' * 43}',
        'content-type': 'application/json',
      },
      body: body,
    );
    final held = [
      send('accessControl/summary', '{}'),
      send('accessControl', '{"method":"summary"}'),
      send('accessControl/affiliationSweep', '{}'),
      send('accessControl', '{"method":"installedPolicy","kind":"tree"}'),
    ];
    try {
      await Future.any([
        fourStarted.future,
        for (final request in held)
          request.then(
            (r) => fail(
              'A held request settled before all slots filled: ${r.statusCode}',
            ),
          ),
      ]);
      for (final path in ['accessControl/summary', 'accessControl%2Fsummary']) {
        final extra = await send(path, '{}');
        expect(extra.statusCode, 429);
        expect(extra.body, '{"status":"busy"}');
      }
      expect(authCalls, 4);
    } finally {
      release.complete();
      await Future.wait(held);
    }
    expect((await send('accessControl/summary', '{}')).statusCode, 200);
    expect(authCalls, 5);
    expect(
      (await send(
        'accessControl/summary',
        '{"secret":"${'x' * 8192}"}',
      )).statusCode,
      400,
    );
    expect(authCalls, 5);
  }, timeout: _hang);

  test(
    'Private access commands do not persist a Serverpod session log',
    () async {
      const sentinel = 'synthetic-access-command-label';
      final server = await InProcessPod.start(
        middleware: [AccessControlIngress().middleware],
        configOverride: (config) => config.copyWith(
          sessionLogs: config.sessionLogs.copyWith(persistentEnabled: true),
        ),
      );
      addTearDown(server.stop);
      final settings = server.pod.runtimeSettings;
      await server.pod.updateRuntimeSettings(
        settings.copyWith(
          logSettings: settings.logSettings.copyWith(
            logAllSessions: true,
            logAllQueries: true,
          ),
        ),
      );
      final response = await http.post(
        Uri.parse('${server.baseUrl}accessControl/create'),
        headers: {'content-type': 'application/json'},
        body: '{"label":"$sentinel","grants":[]}',
      );
      expect(response.statusCode, 200);
      expect(response.body, isNot(contains(sentinel)));
      final logged = await server.pod.withSession(
        (s) => s.db.unsafeQuery(
          "SELECT count(*) FROM serverpod_session_log WHERE endpoint = 'accessControl'",
        ),
        enableLogging: false,
      );
      expect(logged.single.single, 0);
    },
  );

  test('An access endpoint is named in a streaming request', () async {
    late Request observed;
    final server = await InProcessPod.start(
      middleware: [
        (next) => (request) {
          observed = request;
          return Response.ok();
        },
      ],
    );
    addTearDown(server.stop);
    final request = await http.get(
      Uri.parse(server.baseUrl),
      headers: {'host': 'localhost'},
    );
    expect(request.statusCode, 200);
    final client = http.Client();
    addTearDown(client.close);
    final clock = DateTime.now;
    final route = SsoRoute(
      registration: CcpConfidential(
        'example',
        Uri.parse('http://localhost/auth/esi/callback'),
        'test',
      ),
      allowLocalHttp: true,
      trustedProxies: TrustedProxies.none,
      oauth: CcpOAuth(client, now: clock),
      verifier: CcpJwtVerifier(now: clock, loadKeys: () async => []),
      sessions: SsoSessions(),
      now: clock,
      withSession: server.pod.withSession,
    );
    final stream = _StreamCall(server.pod.server, observed);
    addTearDown(stream.close);
    expect(route.acceptsOrigin(observed), isTrue);
    expect(route.acceptsRpcSession(stream), isFalse);
  });
}

final class _StreamCall extends Session implements MethodStreamSession {
  _StreamCall(Server server, Request request)
    : super(
        server: server,
        enableLogging: false,
        endpoint: 'accessControl',
        request: request,
      );

  @override
  String get method => 'summary';

  @override
  Request get request => super.request!;

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
