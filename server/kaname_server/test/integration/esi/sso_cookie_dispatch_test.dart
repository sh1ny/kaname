import 'dart:convert';

import 'package:kaname_client/kaname_client.dart' as wire;
import 'package:kaname_server/src/esi/sso_sessions.dart';
import 'package:serverpod/serverpod.dart';
import 'package:test/test.dart';

import '../support/cookie_session_pod.dart';

const _hangGuard = Timeout(Duration(minutes: 3));

/// One generated-client call per endpoint whose stale answer is under test.
typedef _Call = ({String name, Future<Object?> Function(wire.Client) call});

final _calls = <_Call>[
  (name: 'roster', call: (c) => c.memberRoster.page(null)),
  (name: 'access', call: (c) => c.accessControl.summary()),
  (name: 'call history', call: (c) => c.esiCallLog.ownRows(null)),
  (
    name: 'static-data admin',
    call: (c) => c.staticDataAdmin.updateNow('0' * 32),
  ),
];

Matcher _http(int status) => isA<wire.ServerpodClientHttpException>().having(
  (e) => e.statusCode,
  'statusCode',
  status,
);

void main() {
  late CookiePod cookies;

  setUp(() async {
    cookies = await CookiePod.start();
    addTearDown(cookies.stop);
    addTearDown(cookies.close);
  });

  group('Given another tab signed in as the same character', () {
    for (final (:name, :call) in _calls) {
      test('another tab signs in as the same character: $name', () async {
        final old = await cookies.signIn(410);
        final replacement = await cookies.signIn(410);
        // The browser now holds the replacement; this tab still shows `old`.
        final headers = cookies.browserHeaders(replacement, named: old.ref);
        await expectLater(call(cookies.client(headers)), throwsA(_http(409)));
        expect(await cookies.sessionExists(old), isTrue);
        expect(await cookies.sessionExists(replacement), isTrue);
      }, timeout: _hangGuard);

      test('and as another account: $name', () async {
        final old = await cookies.signIn(410);
        final other = await cookies.signIn(411, owner: 'other');
        final headers = cookies.browserHeaders(other, named: old.ref);
        await expectLater(call(cookies.client(headers)), throwsA(_http(409)));
      }, timeout: _hangGuard);
    }

    test('a route names the same rule', () async {
      final old = await cookies.signIn(410);
      final replacement = await cookies.signIn(410);
      final headers = cookies.browserHeaders(replacement, named: old.ref);
      final reply = await cookies.send('auth/esi/sign-out', headers: headers);
      expect(reply.status, 409);
      expect(jsonDecode(reply.body), {'status': 'sessionChanged'});
      expect(await cookies.sessionExists(replacement), isTrue);
      expect(await cookies.sessionExists(old), isTrue);
    }, timeout: _hangGuard);
  });

  group('Given a session that is gone or expired', () {
    for (final (:name, :call) in _calls) {
      test('a revoked session gets 401: $name', () async {
        final pilot = await cookies.signIn(410);
        await cookies.end(pilot);
        final headers = cookies.browserHeaders(pilot);
        await expectLater(call(cookies.client(headers)), throwsA(_http(401)));
      }, timeout: _hangGuard);

      test('an expired session gets 401: $name', () async {
        final pilot = await cookies.signIn(410);
        cookies.now = cookies.now.add(const Duration(days: 30));
        final headers = cookies.browserHeaders(pilot);
        await expectLater(call(cookies.client(headers)), throwsA(_http(401)));
      }, timeout: _hangGuard);

      test('a named session with no cookie gets 401: $name', () async {
        final pilot = await cookies.signIn(410);
        final headers = cookies.browserHeaders(pilot)..remove('cookie');
        await expectLater(call(cookies.client(headers)), throwsA(_http(401)));
      }, timeout: _hangGuard);
    }

    for (final (:name, :call) in _calls) {
      test('a cookie that names no session gets 401: $name', () async {
        final pilot = await cookies.signIn(410);
        final headers = cookies.browserHeaders(pilot, namePilot: false);
        await expectLater(call(cookies.client(headers)), throwsA(_http(401)));
        expect(await cookies.sessionExists(pilot), isTrue);
      }, timeout: _hangGuard);
    }

    test('a gone session is checked after the reference', () async {
      final old = await cookies.signIn(410);
      final replacement = await cookies.signIn(410);
      await cookies.end(replacement);
      final headers = cookies.browserHeaders(replacement, named: old.ref);
      await expectLater(
        cookies.client(headers).memberRoster.page(null),
        throwsA(_http(409)),
      );
    }, timeout: _hangGuard);
  });

  group('Given calls that need no session', () {
    test('a public read with no cookie and no name still answers', () async {
      final headers = cookies.browserHeaders(null);
      expect(await cookies.client(headers).health.check(), isNotNull);
      final typed = await cookies.client(headers).esiCallLog.ownRows(null);
      expect(typed.status, 'denied');
    }, timeout: _hangGuard);

    test('a native bearer call is not examined', () async {
      final pilot = await cookies.signIn(410);
      final client = cookies.client({
        'authorization': ['Bearer ${pilot.bearer}'],
        'x-forwarded-proto': ['https'],
        'x-forwarded-host': ['kaname.test'],
        'x-forwarded-for': ['192.0.2.1'],
        'x-kaname-session': ['f' * 32],
      });
      expect((await client.esiCallLog.ownRows(null)).status, 'ok');
    }, timeout: _hangGuard);

    test('a capability refusal keeps its typed denial', () async {
      final pilot = await cookies.signIn(410);
      final client = cookies.client(cookies.browserHeaders(pilot));
      expect((await client.esiCallLog.routeCounts()).status, 'denied');
      expect((await client.esiCallLog.ownRows(null)).status, 'ok');
    }, timeout: _hangGuard);
  });

  group('Given the admission guards', () {
    test('roster and access guards refuse before the lookup', () async {
      final pilot = await cookies.signIn(410);
      await cookies.end(pilot);
      for (final path in ['memberRoster/page', 'accessControl/summary']) {
        final headers = cookies.browserHeaders(pilot)
          ..['content-type'] = ['text/html'];
        final reply = await cookies.send(path, headers: headers);
        expect(reply.status, 400, reason: path);
        final fine = cookies.browserHeaders(pilot);
        expect((await cookies.send(path, headers: fine)).status, 401);
      }
    }, timeout: _hangGuard);

    test(
      'the lookup stays within the statement budget of its endpoint',
      () async {
        final pilot = await cookies.signIn(410);
        Future<List<String>> statements(String? endpoint) =>
            cookies.pod.pod.withSession((session) async {
              final recording = RecordingSession(session);
              expect(
                await cookies.sessions.cookieSessionLive(
                  recording,
                  pilot.bearer,
                  endpoint: endpoint,
                ),
                isTrue,
              );
              return recording.statements;
            }, enableLogging: false);

        final roster = await statements('memberRoster');
        expect(roster.first, SsoSessions.rosterStatementBudget);
        final access = await statements('accessControl');
        expect(access.first, "SET LOCAL statement_timeout = '5s'");
        for (final other in [null, 'esiCallLog', 'staticDataAdmin']) {
          final recorded = await statements(other);
          expect(
            recorded.where((sql) => sql.contains('statement_timeout')),
            isEmpty,
            reason: '$other',
          );
        }
      },
      timeout: _hangGuard,
    );
  });
}

/// Records the SQL a lookup sends, forwarding it to the real session.
final class RecordingSession extends Session {
  /// Wraps [source].
  RecordingSession(Session source)
    : _source = source,
      super(server: source.server, enableLogging: false, endpoint: 'Test');

  final Session _source;

  /// Every statement sent, in order.
  final statements = <String>[];

  @override
  Database get db => _RecordingDatabase(_source.db, statements);
}

final class _RecordingDatabase implements Database {
  _RecordingDatabase(this._real, this._statements);

  final Database _real;
  final List<String> _statements;

  @override
  Future<R> transaction<R>(
    Future<R> Function(Transaction) action, {
    TransactionSettings? settings,
  }) => _real.transaction(action, settings: settings);

  @override
  Future<int> unsafeExecute(
    String query, {
    int? timeoutInSeconds,
    Transaction? transaction,
    QueryParameters? parameters,
  }) {
    _statements.add(query);
    return _real.unsafeExecute(
      query,
      timeoutInSeconds: timeoutInSeconds,
      transaction: transaction,
      parameters: parameters,
    );
  }

  @override
  Future<DatabaseResult> unsafeQuery(
    String query, {
    int? timeoutInSeconds,
    Transaction? transaction,
    QueryParameters? parameters,
  }) {
    _statements.add(query);
    return _real.unsafeQuery(
      query,
      timeoutInSeconds: timeoutInSeconds,
      transaction: transaction,
      parameters: parameters,
    );
  }

  @override
  Object? noSuchMethod(Invocation invocation) =>
      throw StateError('Unexpected access: ${invocation.memberName}.');
}
