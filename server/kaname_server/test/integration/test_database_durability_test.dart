import 'dart:io';

import 'package:test/test.dart';

import 'test_tools/serverpod_test_tools.dart';

void main() {
  withServerpod('Test database', (sessions, _) {
    test('uses the expected durability on the running postmaster', () async {
      final db = sessions.build().db;
      final dataPath = Platform.environment['SERVERPOD_DATABASE_DATA_PATH'];
      final expected = dataPath == null ? 'on' : 'off';
      final fsync = await db.unsafeQuery('SHOW fsync');
      final fullPageWrites = await db.unsafeQuery('SHOW full_page_writes');
      expect(fsync.single.single, expected);
      expect(fullPageWrites.single.single, expected);
      if (dataPath != null) {
        final location = await db.unsafeQuery('SHOW data_directory');
        expect(
          await FileSystemEntity.identical(
            location.single.single! as String,
            dataPath,
          ),
          isTrue,
        );
      }
    });
  });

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
