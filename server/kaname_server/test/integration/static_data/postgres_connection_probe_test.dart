import 'dart:async';

import 'package:kaname_server/src/static_data/postgres_connection_settings.dart';
import 'package:postgres/postgres.dart' as pg;
import 'package:serverpod/serverpod.dart';
import 'package:test/test.dart';

import '../support/in_process_pod.dart';
import '../support/migrated_database.dart';
import '../support/observe_postgres_lock.dart';
import '../support/tcp_proxy.dart';
import '../test_tools/serverpod_test_tools.dart';

const _connectTimeout = Duration(seconds: 3);
const _probeDeadline = Duration(seconds: 5);
const _softQueryTimeout = Duration(seconds: 60);
const _hardQueryTimeout = Duration(seconds: 75);

// A11 (postgres 3.6.0): a withheld handshake timed out at about 3 s.
// Graceful close was still pending after 200 ms with the reply held;
// forced close ended the query and close within the same reporter second
// without releasing the reply.

void main() {
  withServerpod('Postgres connection assumptions', (sessions, _) {
    late PostgresConnectionSettings database;
    late TcpProxy proxy;

    setUp(() async {
      database = await migratedDatabaseSettings(sessions.build());
      proxy = await _proxyTo(database);
      addTearDown(proxy.close);
    });

    test('A11: a silent handshake is bounded by connectTimeout', () async {
      proxy.holdTargetReads();
      final clock = Stopwatch()..start();
      await expectLater(
        _open(database, proxy),
        throwsA(isA<TimeoutException>()),
      );
      expect(proxy.connections, 1);
      expect(clock.elapsed, greaterThanOrEqualTo(_connectTimeout));
      expect(clock.elapsed, lessThan(_probeDeadline));
    });

    for (final force in [false, true]) {
      test('A11: force=$force with a withheld query reply', () async {
        final connection = await _open(database, proxy);
        addTearDown(() => connection.close(force: true));
        proxy.holdTargetReads();
        final before = proxy.bytesFromClients;
        final query = connection.execute('SELECT 42');
        final result = query.then<Object>(
          (rows) => rows,
          onError: (Object error) => error,
        );
        await _until(() => proxy.bytesFromClients > before);

        final close = connection.close(force: force);
        if (force) {
          expect(await result.timeout(_probeDeadline), isA<pg.PgException>());
        } else {
          const hold = Duration(milliseconds: 200);
          await expectLater(
            close.timeout(hold),
            throwsA(isA<TimeoutException>()),
          );
          proxy.releaseTargetReads();
          final rows = await result.timeout(_probeDeadline) as pg.Result;
          expect(rows.single.single, 42);
        }
        await close.timeout(_probeDeadline);
      });
    }

    test(
      'A12: statement_timeout ends a query and resets for the next borrower',
      () async {
        final pool = pg.Pool<void>.withEndpoints(
          [_endpoint(database, proxy)],
          settings: const pg.PoolSettings(
            maxConnectionCount: 1,
            sslMode: pg.SslMode.disable,
          ),
        );
        addTearDown(pool.close);
        const backend =
            "SELECT pg_backend_pid(), current_setting('statement_timeout')";
        final initial = (await pool.execute(backend)).single;
        final clock = Stopwatch();
        await expectLater(
          pool.runTx((tx) async {
            expect((await tx.execute(backend)).single, initial);
            await tx.execute("SET LOCAL statement_timeout = '1s'");
            clock.start();
            await tx.execute('SELECT pg_sleep(30)');
          }),
          throwsA(
            isA<pg.ServerException>().having(
              (error) => error.message,
              'message',
              contains('statement timeout'),
            ),
          ),
        );
        expect(clock.elapsed, greaterThanOrEqualTo(const Duration(seconds: 1)));
        expect(clock.elapsed, lessThan(_probeDeadline));
        expect((await pool.execute(backend)).single, initial);
      },
    );

    test('A12: cutting a socket during a query fails the caller', () async {
      final connection = await _open(database, proxy);
      addTearDown(() => connection.close(force: true));
      final observer = sessions.build();
      final pid = (await connection.execute('SELECT pg_backend_pid()'))
          .single
          .single;
      Future<bool> sleeping() async {
        final rows = await observer.db.unsafeQuery(
          "SELECT count(*) FROM pg_stat_activity "
          "WHERE pid = @pid AND state = 'active' AND query = 'SELECT pg_sleep(30)'",
          parameters: QueryParameters.named({'pid': pid}),
        );
        return rows.single.single == 1;
      }

      final result = expectLater(
        connection.runTx((tx) async {
          await tx.execute("SET LOCAL statement_timeout = '1s'");
          await tx.execute('SELECT pg_sleep(30)');
        }),
        throwsA(isA<pg.PgException>()),
      );
      await _until(sleeping);
      final clock = Stopwatch()..start();
      await proxy.close();
      await result.timeout(_probeDeadline);
      await _until(() async => !await sleeping());
      expect(clock.elapsed, lessThan(const Duration(seconds: 2)));
    });

    for (final holdReplies in [false, true]) {
      test(
        'A13: next borrower sees clean state after '
        '${holdReplies ? 'a lost reply' : 'a clean cancellation'}',
        () => _probePooledTimeout(database, proxy, holdReplies: holdReplies),
        timeout: const Timeout(Duration(minutes: 4)),
      );
    }

    test(
      'A14: a read-only repeatable-read transaction rejects writes',
      () async {
        final session = sessions.build();
        await session.db.unsafeExecute('CREATE TABLE read_only_probe (id int)');
        await expectLater(
          session.db.transaction(
            (tx) async {
              await session.db.unsafeExecute(
                'SET TRANSACTION READ ONLY',
                transaction: tx,
              );
              final isolation = await session.db.unsafeQuery(
                'SHOW transaction_isolation',
                transaction: tx,
              );
              expect(isolation.single.single, 'repeatable read');
              await session.db.unsafeExecute(
                'INSERT INTO read_only_probe VALUES (1)',
                transaction: tx,
              );
            },
            settings: const TransactionSettings(
              isolationLevel: IsolationLevel.repeatableRead,
            ),
          ),
          throwsA(
            isA<DatabaseQueryException>().having(
              (error) => error.code,
              'SQLSTATE',
              '25006',
            ),
          ),
        );
        expect(
          await session.db.unsafeQuery('SELECT id FROM read_only_probe'),
          isEmpty,
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}

const _backendSnapshot = '''
SELECT pid, backend_start, current_setting('transaction_read_only'),
       nullif(current_setting('kaname.probe', true), ''),
       EXISTS (
         SELECT FROM pg_locks
         WHERE pid = pg_backend_pid() AND locktype = 'advisory'
       )
FROM pg_stat_activity WHERE pid = pg_backend_pid()
''';

const _sessionLock = 1813;
const _blockingLock = 1814;
const _blockedQuery = 'SELECT pg_advisory_xact_lock($_blockingLock)';

/// Checks the next borrower and independent release of the interrupted lock.
///
/// Backend identity and reset commands are diagnostic, not pass criteria (A13).
Future<void> _probePooledTimeout(
  PostgresConnectionSettings database,
  TcpProxy proxy, {
  required bool holdReplies,
}) async {
  late String databaseName;
  final server = await InProcessPod.start(
    configOverride: (config) {
      databaseName = config.database!.name;
      return config.copyWith(
        // The next new wire connection during the stalled query belongs to
        // the driver, not the framework's health check or future call poller.
        healthCheckInterval: Duration.zero,
        futureCallExecutionEnabled: false,
        sessionLogs: config.sessionLogs.copyWith(consoleEnabled: false),
        database: PostgresDatabaseConfig(
          host: '127.0.0.1',
          port: proxy.port,
          user: database.user,
          password: database.password ?? '',
          name: databaseName,
          maxConnectionCount: 16,
        ),
      );
    },
  );
  addTearDown(server.stop);
  final observer = await pg.Connection.open(
    pg.Endpoint(
      host: database.host,
      port: database.port,
      database: databaseName,
      username: database.user,
      password: database.password,
      isUnixSocket: database.isUnixSocket,
    ),
    settings: const pg.ConnectionSettings(
      sslMode: pg.SslMode.disable,
      queryTimeout: Duration(minutes: 10),
    ),
  );
  var waitingForSessionLock = false;
  addTearDown(() async {
    if (waitingForSessionLock) {
      print(
        'A13: still waiting to acquire session advisory lock $_sessionLock.',
      );
    }
    await observer.close(force: true);
  });
  final holder =
      (await observer.execute(
            'SELECT pg_backend_pid(), pg_advisory_lock($_blockingLock)',
          )).single[0]
          as int;

  Future<DatabaseResultRow> snapshot() => server.pod.withSession(
    (session) async => (await session.db.unsafeQuery(_backendSnapshot)).single,
  );

  final idle = await snapshot();
  expect(idle.skip(2), orderedEquals(['off', null, false]));
  final clock = Stopwatch();
  final softTimeout = _QueryTimeoutGate(_softQueryTimeout);
  final hardTimeout = _QueryTimeoutGate(_hardQueryTimeout);
  final cancelReplyTimeout = _QueryTimeoutGate(
    _hardQueryTimeout - _softQueryTimeout,
    driverFrame: 'PgConnectionImplementation.cancelPendingStatement',
  );
  void releaseFault() {
    softTimeout.release();
    hardTimeout.release();
    cancelReplyTimeout.release();
    proxy.releaseTargetReads();
  }

  addTearDown(releaseFault);
  final dispatch =
      Completer<({DatabaseResultRow backend, Future<Duration> cancel})>();
  final call = server.pod
      .withSession((session) async {
        await session.db.transaction((tx) async {
          await session.db.unsafeExecute(
            'SET TRANSACTION READ ONLY',
            transaction: tx,
          );
          await session.db.unsafeExecute(
            'SET LOCAL statement_timeout = 0',
            transaction: tx,
          );
          await session.db.unsafeExecute(
            "SET LOCAL kaname.probe = 'interrupted'",
            transaction: tx,
          );
          // This lock survives rollback. A reused connection has to clear it.
          await session.db.unsafeQuery(
            'SELECT pg_advisory_lock($_sessionLock)',
            transaction: tx,
          );
          final active = (await session.db.unsafeQuery(
            _backendSnapshot,
            transaction: tx,
          )).single;
          expect(active.skip(2), orderedEquals(['on', 'interrupted', true]));
          final cancellation = proxy.observeCancelRequest(active[0] as int);
          if (holdReplies) proxy.holdTargetReads();
          clock.start();
          dispatch.complete((
            backend: active,
            cancel: cancellation.then((_) => clock.elapsed),
          ));
          Future<DatabaseResult> blockedQuery() =>
              session.db.unsafeQuery(_blockedQuery, transaction: tx);
          await softTimeout.run(
            () => hardTimeout.run(() => cancelReplyTimeout.run(blockedQuery)),
          );
        });
      })
      .whenComplete(clock.stop)
      .then<Object?>((_) => null, onError: (Object error) => error);

  const sameStatement =
      'pid = @pid AND backend_start = @started '
      'AND query = @statement';
  late final Map<String, Object?> interrupted;
  try {
    final (:backend, :cancel) = await Future.any([
      dispatch.future,
      call.then((error) => fail('Transaction ended before dispatch: $error')),
    ]);
    interrupted = {'pid': backend[0], 'started': backend[1]};
    final statement = {...interrupted, 'statement': _blockedQuery};
    await observeDirectPostgresActivity(
      observer,
      call,
      predicate: '$sameStatement AND @holder::int = ANY(pg_blocking_pids(pid))',
      parameters: {...statement, 'holder': holder},
      expected: 'the interrupted backend waiting on the probe lock',
    );
    // The blocked query has reached Postgres. Check for a changed driver
    // timer before waiting on its callback; elapsed time is not an assertion.
    softTimeout.expectArmed();
    hardTimeout.expectArmed();
    await Future.any<void>([
      softTimeout.due,
      cancel.then((_) => fail('Soft cancellation was not held.')),
      call.then(
        (error) => fail('Transaction ended before cancellation: $error'),
      ),
    ]);
    softTimeout.release();
    final cancelAt = await Future.any([
      cancel,
      call.then(
        (error) => fail('Transaction ended before CancelRequest: $error'),
      ),
    ]);
    if (holdReplies) {
      // Keep both closing callbacks gated until Postgres records cancellation.
      // The 75 s query budget and the 15 s cancel-reply budget can expire
      // together; the driver or Serverpod can report either failure.
      await observeDirectPostgresActivity(
        observer,
        call,
        predicate: "$sameStatement AND state = 'idle in transaction (aborted)'",
        parameters: statement,
        expected: 'the same statement cancelled while replies were held',
      );
      hardTimeout.release();
      cancelReplyTimeout.release();
    }
    final error = await call;
    print(
      'A13 (held=$holdReplies): cancel $cancelAt, end ${clock.elapsed}, '
      'error $error',
    );
    expect(
      error,
      holdReplies
          ? anyOf(
              isA<TimeoutException>().having(
                (error) => error.duration,
                'reported budget',
                _hardQueryTimeout,
              ),
              isA<DatabaseQueryException>().having(
                (error) => error.message,
                'message',
                'Query cancellation failed; connection closed.',
              ),
            )
          : isA<DatabaseQueryException>().having(
              (error) => error.code,
              'SQLSTATE',
              '57014',
            ),
    );
  } finally {
    releaseFault();
  }

  // A session advisory lock triggers an immediate reset on return, so the
  // observer can see the command before a new borrower overwrites it.
  final last = await observer.execute(
    pg.Sql.named('''
SELECT state, query FROM pg_stat_activity
WHERE pid = @pid AND backend_start = @started
'''),
    parameters: interrupted,
  );
  // Recover the exact lock independently before borrowing: checkout must not
  // be what releases it. The outer hang guard catches a lock left behind.
  waitingForSessionLock = true;
  await observer.execute('SELECT pg_advisory_xact_lock($_sessionLock)');
  waitingForSessionLock = false;
  final borrower = await snapshot();
  print(
    'A13 (held=$holdReplies): interrupted $interrupted, '
    'last $last, next $borrower',
  );
  expect(borrower.skip(2), orderedEquals(idle.skip(2)));
}

// The driver still owns cancellation even after the real timer is due.
final class _QueryTimeoutGate implements Timer {
  _QueryTimeoutGate(this.budget, {this.driverFrame});

  final Duration budget;
  final String? driverFrame;
  final _due = Completer<void>();
  final _released = Completer<void>();
  Timer? _timer;
  var _cancelled = false;
  var _fired = false;

  Future<void> get due => _due.future;

  @override
  bool get isActive => _timer != null && !_cancelled && !_fired;

  @override
  int get tick => _timer?.tick ?? 0;

  @override
  void cancel() {
    _cancelled = true;
    _timer?.cancel();
  }

  void expectArmed() {
    expect(
      _timer,
      isNotNull,
      reason: 'No $budget Postgres query timer was armed.',
    );
  }

  Future<DatabaseResult> run(Future<DatabaseResult> Function() query) =>
      runZoned(
        query,
        zoneSpecification: ZoneSpecification(
          createTimer: (self, parent, zone, duration, callback) {
            if (_timer != null || duration != budget) {
              return parent.createTimer(zone, duration, callback);
            }
            final frame = StackTrace.current
                .toString()
                .split('\n')
                .where((line) => line.contains('(package:postgres/'))
                .firstOrNull;
            final expected = driverFrame;
            if (frame == null ||
                (expected != null && !frame.contains(expected))) {
              return parent.createTimer(zone, duration, callback);
            }
            _timer = parent.createTimer(zone, duration, () {
              _due.complete();
              unawaited(
                _released.future.then((_) {
                  if (_cancelled) return;
                  _fired = true;
                  callback();
                }),
              );
            });
            return this;
          },
        ),
      );

  void release() {
    if (!_released.isCompleted) _released.complete();
  }
}

Future<TcpProxy> _proxyTo(PostgresConnectionSettings database) =>
    database.isUnixSocket
    ? TcpProxy.startToUnixSocket(database.host)
    : TcpProxy.start(database.host, database.port);

Future<pg.Connection> _open(
  PostgresConnectionSettings database,
  TcpProxy proxy,
) => pg.Connection.open(
  _endpoint(database, proxy),
  settings: const pg.ConnectionSettings(
    sslMode: pg.SslMode.disable,
    connectTimeout: _connectTimeout,
  ),
);

pg.Endpoint _endpoint(PostgresConnectionSettings database, TcpProxy proxy) =>
    pg.Endpoint(
      host: '127.0.0.1',
      port: proxy.port,
      database: database.database,
      username: database.user,
      password: database.password,
    );

Future<void> _until(
  FutureOr<bool> Function() condition, {
  Duration timeout = _probeDeadline,
  Duration interval = const Duration(milliseconds: 10),
}) async {
  final clock = Stopwatch()..start();
  while (!await condition()) {
    if (clock.elapsed >= timeout) fail('Probe condition never became true');
    await Future<void>.delayed(interval);
  }
}
