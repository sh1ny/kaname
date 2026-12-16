import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:postgres/postgres.dart' as pg;
import 'package:serverpod/serverpod.dart' show PostgresDatabaseConfig;
import 'package:serverpod_embedded_postgres/serverpod_embedded_postgres.dart';
import 'package:serverpod_test/serverpod_test.dart' show EphemeralTestDatabase;

const _dataPathEnv = 'SERVERPOD_DATABASE_DATA_PATH';
const _databaseName = 'kaname_test';
const _settings = ['fsync', 'full_page_writes'];

/// Runs the server tests or browser check on a new, test-only Postgres cluster.
Future<void> main(List<String> args) async {
  final serverDirectory = File.fromUri(Platform.script).parent.parent.path;
  final (executable, arguments, workingDirectory) = switch (args) {
    ['test', ...] => ('dart', args, serverDirectory),
    ['browser', ...final rest] => (
      'node',
      [
        p.join(serverDirectory, 'test', 'browser', 'sign_in_browser_test.mjs'),
        ...rest,
      ],
      Directory.current.path,
    ),
    _ => throw ArgumentError(
      'Expected test or browser followed by its arguments.',
    ),
  };
  if (!Platform.isLinux) {
    throw UnsupportedError('Server tests require Linux.');
  }
  final config = EphemeralTestDatabase.resolveProjectDatabaseConfig(
    runMode: 'test',
    serverDirectory: serverDirectory,
  );
  if (config is! PostgresDatabaseConfig ||
      config.dataPath != '.serverpod/test/pgdata' ||
      config.host != 'localhost' ||
      config.port != 0 ||
      config.name != _databaseName ||
      config.user != 'postgres') {
    throw StateError(
      'This command requires the embedded kaname_test database from config/test.yaml.',
    );
  }

  // Each invocation owns both PGDATA and the sibling socket directory. Use
  // system temp so absolute socket paths fit even in a deep checkout.
  final root = await Directory.systemTemp.createTemp('kaname-test-');
  final data = Directory(p.join(await root.resolveSymbolicLinks(), 'pgdata'));
  var keepDirectory = false;
  ProcessSignal? interrupted;
  Process? child;
  final terminal = stdin.hasTerminal;
  final signals = [
    for (final signal in [ProcessSignal.sigint, ProcessSignal.sigterm])
      signal.watch().listen((_) {
        interrupted ??= signal;
        // A terminal sends Ctrl+C to the whole foreground process group.
        // Forward targeted signals, including a second request to stop.
        if (signal != ProcessSignal.sigint || !terminal) child?.kill(signal);
      }),
  ];
  try {
    final socket = p.join(data.parent.path, 'run', '.s.PGSQL.5432');
    if (utf8.encode(socket).length > 107) {
      throw StateError(
        'The test Postgres socket path is too long. Set TMPDIR to a shorter path.',
      );
    }
    final options = EmbeddedPostgresOptions(
      dataDir: data,
      databaseName: _databaseName,
      transport: const UnixTransport(),
      // Let this launcher handle signals so it can also wait for the test child.
      detach: true,
    );
    Future<void> runPostgres(
      Future<void> Function(EmbeddedPostgres) action,
    ) async {
      final cluster = await EmbeddedPostgres.start(options);
      final pid = cluster.pid!;
      try {
        await action(cluster);
      } finally {
        keepDirectory = true;
        await cluster.stop();
        if (await Directory('/proc/$pid').exists()) {
          throw StateError(
            'Test Postgres process $pid did not exit. Kept ${data.parent.path}.',
          );
        }
        keepDirectory = false;
      }
    }

    await runPostgres((cluster) => _configure(cluster, data));
    if (interrupted == null) {
      await runPostgres((cluster) async {
        await _checkSettings(cluster);
        if (interrupted != null) return;
        final process = child = await Process.start(
          executable,
          arguments,
          workingDirectory: workingDirectory,
          environment: {_dataPathEnv: data.path},
          mode: ProcessStartMode.inheritStdio,
        );
        // A signal can arrive while Process.start is waiting for the child.
        if (interrupted case final signal?) process.kill(signal);
        exitCode = await process.exitCode;
        child = null;
      });
    }
  } finally {
    try {
      // A failed start may not return a handle. Keep PGDATA if a postmaster
      // still has a lock there rather than deleting files it may be using.
      if (!keepDirectory &&
          !await File(p.join(data.path, 'postmaster.pid')).exists()) {
        await root.delete(recursive: true);
      } else {
        stderr.writeln(
          'Test Postgres left its data directory at ${root.path}.',
        );
      }
    } finally {
      for (final subscription in signals) {
        await subscription.cancel();
      }
    }
  }
  if (interrupted case final signal?) exitCode = 128 + signal.signalNumber;
}

Future<pg.Connection> _connect(EmbeddedPostgres cluster) => pg.Connection.open(
  cluster.endpoint,
  settings: const pg.ConnectionSettings(sslMode: pg.SslMode.disable),
);

Future<void> _configure(EmbeddedPostgres cluster, Directory data) async {
  final connection = await _connect(cluster);
  try {
    final location = await connection.execute('SHOW data_directory');
    if (!await FileSystemEntity.identical(
      location.single.single! as String,
      data.path,
    )) {
      throw StateError(
        'Refusing to change durability outside the disposable test cluster.',
      );
    }
    for (final setting in _settings) {
      await connection.execute('ALTER SYSTEM SET $setting TO off');
    }
    // The launcher restarts Postgres before publishing the path. Reloading
    // configuration would only send a signal, not wait for the settings.
  } finally {
    await connection.close();
  }
}

Future<void> _checkSettings(EmbeddedPostgres cluster) async {
  final connection = await _connect(cluster);
  try {
    for (final setting in _settings) {
      final rows = await connection.execute('SHOW $setting');
      if (rows.single.single != 'off') {
        throw StateError(
          'Expected $setting=off on the disposable test cluster.',
        );
      }
    }
  } finally {
    await connection.close();
  }
}
