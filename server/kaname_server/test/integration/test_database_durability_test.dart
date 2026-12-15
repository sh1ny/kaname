import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  test('the default command uses one fresh postmaster for parallel test files', () async {
    final scratch = await Directory.systemTemp.createTemp('kt-');
    addTearDown(() => scratch.delete(recursive: true));
    final root = await scratch.resolveSymbolicLinks();
    final old = p.join(root, 'kaname-test-damaged');
    final control = File(p.join(old, 'pgdata', 'global', 'pg_control'));
    await control.parent.create(recursive: true);
    await control.writeAsString('damaged cluster');
    final fixture = File(
      p.join('test', 'integration', 'support', 'test_database_probe.dart'),
    );
    final a = await fixture.copy(p.join(root, 'probe_a_test.dart'));
    final b = await fixture.copy(p.join(root, 'probe_b_test.dart'));

    final result = await Process.run(
      'mise',
      [
        'run',
        'test:server:server',
        '--',
        '--concurrency=2',
        '--reporter=expanded',
        a.path,
        b.path,
      ],
      workingDirectory: p.normalize(p.join(Directory.current.path, '..', '..')),
      includeParentEnvironment: false,
      environment: {...Platform.environment, 'TMPDIR': root}
        ..remove('SERVERPOD_DATABASE_DATA_PATH'),
    );
    final stdout = result.stdout as String;
    expect(result.exitCode, 0, reason: '$stdout\n${result.stderr}');
    const prefix = 'POSTGRES_PROBE ';
    final rows = [
      for (final line in const LineSplitter().convert(stdout))
        if (line.startsWith(prefix)) jsonDecode(line.substring(prefix.length)),
    ];
    expect(rows, hasLength(2));
    switch (rows) {
      case [
        [
          final String startedA,
          final String dbA,
          final String pathA,
          'off',
          'off',
        ],
        [
          final String startedB,
          final String dbB,
          final String pathB,
          'off',
          'off',
        ],
      ]:
        expect((startedA, pathA), (startedB, pathB));
        expect(dbA, isNot(dbB));
        final invocation = p.dirname(pathA);
        expect(p.dirname(invocation), root);
        expect(invocation, isNot(old));
        expect(await Directory(invocation).exists(), isFalse);
      default:
        fail(
          'Expected both test files to see fsync and full_page_writes off: $rows',
        );
    }
    expect(await control.readAsString(), 'damaged cluster');
  }, timeout: const Timeout(Duration(minutes: 3)));

  for (final (label, overrides) in [
    (
      'development',
      {'SERVERPOD_DATABASE_DATA_PATH': '.serverpod/development/pgdata'},
    ),
    (
      'external',
      {
        'SERVERPOD_DATABASE_DATA_PATH': '.serverpod/test/pgdata',
        'SERVERPOD_DATABASE_HOST': 'external.invalid',
      },
    ),
  ]) {
    test('rejects a $label database override before running tests', () async {
      final result = await Process.run('dart', [
        'run',
        'tool/test_database.dart',
        'test',
        '--help',
      ], environment: overrides);
      expect(result.exitCode, isNot(0));
      expect(
        result.stderr,
        contains('requires the embedded kaname_test database'),
      );
      expect(result.stdout, isNot(contains('Usage: dart test')));
    }, timeout: const Timeout(Duration(minutes: 3)));
  }
}
