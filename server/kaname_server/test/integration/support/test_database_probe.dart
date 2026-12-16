import 'dart:convert';
import 'dart:io';

import 'package:postgres/postgres.dart' as pg;
import 'package:serverpod_embedded_postgres/serverpod_embedded_postgres.dart';
import 'package:serverpod_test/serverpod_test.dart';
import 'package:test/test.dart';

/// Runs a test file against the postmaster that the launcher handed it.
void probePostgres({bool failAfterReading = false, int? readyPort}) {
  test('inspect the running embedded Postgres', () async {
    final directory = Directory.current;
    final database = (await EphemeralTestDatabase.create(
      runMode: 'test',
      databaseName: TestDatabaseManager.generateDatabaseName(),
      serverDirectory: directory,
    ))!;
    addTearDown(database.drop);
    final dataPath = Platform.environment['SERVERPOD_DATABASE_DATA_PATH'];
    final cluster = await EmbeddedPostgres.attach(Directory(dataPath!));
    final connection = await pg.Connection.open(
      pg.Endpoint(
        host: cluster.endpoint.host,
        isUnixSocket: true,
        database: database.name,
        username: 'postgres',
      ),
      settings: const pg.ConnectionSettings(sslMode: pg.SslMode.disable),
    );
    addTearDown(connection.close);
    final rows = await connection.execute('''
      SELECT extract(epoch FROM pg_postmaster_start_time())::text,
             current_database(),
             current_setting('data_directory'),
             current_setting('fsync'),
             current_setting('full_page_writes')
    ''');
    print('POSTGRES_PROBE ${jsonEncode(rows.single.toList())}');
    if (readyPort != null) {
      final stopped = ProcessSignal.sigterm.watch().first;
      final ready = await Socket.connect(
        InternetAddress.loopbackIPv4,
        readyPort,
      );
      ready.writeln(dataPath);
      await ready.flush();
      await ready.close();
      await stopped;
    }
    if (failAfterReading) fail('Deliberate failure from the Postgres probe.');
  });
}
