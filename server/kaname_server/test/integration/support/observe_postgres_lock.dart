import 'dart:async';

import 'package:postgres/postgres.dart' as pg;
import 'package:serverpod/serverpod.dart';
import 'package:test/test.dart';

/// Lets the test's outer timeout guard a deliberate Postgres wait.
///
/// Serverpod does not expose the driver's deadline for ORM queries or COMMIT.
/// In this test operation only, put the driver's timer beyond the hang guard.
Future<T> withPostgresWaitBarrier<T>(Future<T> Function() operation) =>
    runZoned(
      operation,
      zoneSpecification: ZoneSpecification(
        createTimer: (self, parent, zone, duration, callback) =>
            parent.createTimer(
              zone,
              duration >= const Duration(minutes: 1) &&
                      duration < const Duration(minutes: 10) &&
                      StackTrace.current.toString().contains(
                        'package:postgres/',
                      )
                  ? const Duration(minutes: 10)
                  : duration,
              callback,
            ),
      ),
    );

/// Waits for Postgres to report that [operation] is blocked by [holder].
/// Fails if the operation settles before the lock wait is observed.
/// Restrict the observation to a statement with [queryPrefix] when supplied.
Future<void> observePostgresLock(
  Session observer,
  int holder,
  Future<Object?> operation, {
  String? queryPrefix,
}) => _observePostgres(
  () async {
    final result = await observer.db.unsafeQuery(
      '''
      SELECT EXISTS (
        SELECT FROM pg_stat_activity
        WHERE datname = current_database()
          AND @holder::int = ANY(pg_blocking_pids(pid))
          AND (@prefix::text IS NULL OR starts_with(ltrim(query), @prefix::text))
      )
      ''',
      parameters: QueryParameters.named({
        'holder': holder,
        'prefix': queryPrefix,
      }),
    );
    return result.single.single == true;
  },
  operation,
  'the expected lock wait',
);

/// Observes a test-owned Postgres activity [predicate] on a direct connection.
///
/// Fails if [operation] settles before the expected activity is observed.
/// The caller must supply a whole-test hang guard.
Future<void> observeDirectPostgresActivity(
  pg.Connection observer,
  Future<Object?> operation, {
  required String predicate,
  required Map<String, Object?> parameters,
  required String expected,
}) => _observePostgres(
  () async {
    final result = await observer.execute(
      pg.Sql.named(
        'SELECT EXISTS (SELECT FROM pg_stat_activity '
        'WHERE datname = current_database() AND ($predicate))',
      ),
      parameters: parameters,
    );
    return result.single.single == true;
  },
  operation,
  expected,
);

Future<void> _observePostgres(
  Future<bool> Function() check,
  Future<Object?> operation,
  String expected,
) async {
  var settled = false;
  unawaited(
    operation.then<void>(
      (_) => settled = true,
      onError: (Object error, StackTrace stack) => settled = true,
    ),
  );
  while (!settled) {
    if (await check()) return;
  }
  fail('The operation settled before Postgres reported $expected.');
}
