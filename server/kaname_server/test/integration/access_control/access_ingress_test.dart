import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:kaname_esi_sso/kaname_esi_sso.dart';
import 'package:kaname_server/src/access_control/access_control_ingress.dart';
import 'package:kaname_server/src/esi/sso_route.dart';
import 'package:kaname_server/src/esi/sso_sessions.dart';
import 'package:kaname_server/src/network/trusted_proxies.dart';
import 'package:serverpod/serverpod.dart';
import 'package:test/test.dart';

import '../support/in_process_pod.dart';
import '../support/scratch_database.dart';
import 'access_test_install.dart';

const _hang = Timeout(Duration(minutes: 3));

void main() {
  test('both HTTP spellings enforce the byte limit, credentials and scoped references', () async {
    final install = AccessTestInstall(await ScratchDatabase.create());
    addTearDown(install.database.drop);
    await install.start();
    addTearDown(install.stop);
    final admin = await install.signIn(11);
    final other = await install.signIn(11);
    await install.db(
      (s) => s.db.unsafeExecute(
        "INSERT INTO access_group (id,label) VALUES (10,'Team')",
      ),
    );
    final ref = await install.selection(admin, 11);
    for (final slash in [true, false]) {
      Future<http.Response> send(
        String method,
        Map<String, Object?> args, {
        String? bearer,
        int? bytes,
      }) {
        final body = jsonEncode({if (!slash) 'method': method, ...args});
        return http.post(
          Uri.parse(
            '${install.baseUrl}accessControl${slash ? '/$method' : ''}',
          ),
          headers: {
            'content-type': 'application/json',
            'authorization': 'Bearer ${bearer ?? admin.bearer}',
          },
          body: body.padRight(bytes ?? body.length),
        );
      }

      const assignment = {
        'groupId': '10',
        'role': 'member',
        'admin': true,
        'add': true,
        'revision': '0',
      };
      for (final entry in <String, Map<String, Object?>>{
        'groupIndex': {'groupId': null, 'after': null},
        'groupPeople': {'groupId': '10', 'role': 'member', 'after': null},
        'groupSearch': {
          'groupId': '10',
          'role': 'member',
          'admin': true,
          'query': 'Pilot',
        },
        'groupAssignment': {...assignment, 'reference': ref},
        'groupAssignmentCheck': {...assignment, 'reference': ref},
        'groupCheck': {'groupId': '10', 'request': null, 'revision': '0'},
        'groupCreate': {'label': 'Test', 'request': '0' * 32, 'revision': '0'},
        'groupRename': {'label': 'Changed', 'groupId': '10', 'revision': '0'},
        'groupRight': {
          'right': 'static-data.admin',
          'groupId': '10',
          'enabled': true,
          'revision': '0',
        },
        'groupArchive': {'groupId': '10', 'revision': '0'},
        'sharingPolicy': <String, Object?>{},
        'sharingPolicyVersions': {'before': null},
        'sharingPolicyGroups': {'after': null},
      }.entries) {
        final denied = await send(entry.key, entry.value, bearer: 'b' * 43);
        expect(denied.statusCode, 200, reason: entry.key);
        expect(jsonDecode(denied.body), containsPair('status', 'denied'));
      }
      for (final key in ['groupAssignment', 'groupAssignmentCheck']) {
        for (final bad in ['0', 'broken', ref, 'x' * 1025]) {
          final reply = await send(key, {
            ...assignment,
            'reference': bad,
          }, bearer: other.bearer);
          expect(jsonDecode(reply.body), containsPair('status', 'invalid'));
        }
      }
      final args = {'groupId': '10', 'after': null};
      final accepted = await send('groupIndex', args, bytes: 8192);
      expect(jsonDecode(accepted.body), containsPair('status', 'ok'));
      expect((await send('groupIndex', args, bytes: 8193)).statusCode, 400);
    }
    expect(await install.assignments('10'), 0);
  }, timeout: _hang);

  test('old methods raw numbers and swapped sealed references cannot read or write', () async {
    final install = AccessTestInstall(await ScratchDatabase.create());
    addTearDown(install.database.drop);
    await install.start();
    addTearDown(install.stop);
    final actor = await install.signIn(11), other = await install.signIn(11);
    await install.db(
      (s) => s.db.unsafeExecute("""
      INSERT INTO access_group (id,label) VALUES (10,'Team');
      INSERT INTO member_account (id) SELECT i FROM generate_series(100,150) i;
      INSERT INTO access_group_member ("groupId","accountId") SELECT 10,i FROM generate_series(100,150) i;
    """),
    );
    const people = {'groupId': '10', 'role': 'member', 'after': null};
    final page = await install.rpc(actor, 'groupPeople', people);
    final remove =
        ((page['people'] as List<Object?>).first!
                as Map<String, Object?>)['remove']!
            as String;
    final choice = await install.selection(actor, 11);
    final original = await install.revision(actor);
    final add = {
      'groupId': '10',
      'role': 'member',
      'admin': true,
      'add': true,
      'reference': choice,
      'revision': original,
    };
    for (final method in ['groupAssignment', 'groupAssignmentCheck']) {
      for (final payload in [
        {...add, 'reference': actor.account},
        {...add, 'reference': remove},
        {...add, 'reference': '?'},
        {...add, 'role': 'manager'},
        {...add, 'add': false},
      ]) {
        final answer = await install.rpc(actor, method, payload);
        expect(answer['status'], 'invalid');
        expect(answer['person'], isNull);
      }
      expect((await install.rpc(other, method, add))['status'], 'invalid');
    }
    expect(page['next'], isA<String>());
    final wrong = await install.rpc(actor, 'groupPeople', {
      ...people,
      'role': 'manager',
      'after': page['next'],
    });
    expect(wrong['status'], 'invalid');
    expect(wrong['people'], isEmpty);
    expect(
      (await install.rpc(actor, 'groupAssignment', add))['inserted'],
      isTrue,
    );
    expect(
      (await install.rpc(actor, 'groupAssignment', add))['issue'],
      'stale',
    );
    expect(await install.assignments('10'), 52);
    final id = {'accountId': actor.account, 'assigned': false};
    final edit = {'label': 'Retired', 'grants': <String>[]};
    final calls = {
      'assignments': {'groupId': '10', 'kind': 'member', 'after': null},
      'groups': {'after': null},
      'create': edit,
      'edit': {...edit, 'groupId': '10'},
      'setMember': {...id, 'groupId': '10'},
      'setManager': {...id, 'groupId': '10'},
      'setAdministrator': id,
      'archive': {'groupId': '10'},
    };
    for (final slash in [true, false]) {
      for (final MapEntry(:key, :value) in calls.entries) {
        final result = await http.post(
          Uri.parse('${install.baseUrl}accessControl${slash ? '/$key' : ''}'),
          headers: {
            'content-type': 'application/json',
            'authorization': 'Bearer ${actor.bearer}',
          },
          body: jsonEncode({if (!slash) 'method': key, ...value}),
        );
        expect(
          result.statusCode,
          anyOf(400, 404),
          reason: 'retired method: $key slash=$slash',
        );
        expect(result.body, isNot(contains('accountIds')));
      }
    }
    expect(await install.assignments('10'), 52);
  }, timeout: _hang);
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
      for (final path in [
        'accessControl/summary',
        'accessControl%2Fsummary',
        'accessControl/groupAssignment',
        'accessControl/groupSearch',
        'accessControl',
      ]) {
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
        Uri.parse('${server.baseUrl}accessControl/groupCreate'),
        headers: {'content-type': 'application/json'},
        body: jsonEncode({
          'label': sentinel,
          'request': 'a' * 32,
          'revision': '0',
        }),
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
