/// Downloads the SQLite and worker files that both candidates need on the web
/// into the spike's `web/` folder (design D7), and copies the app's bootstrap.
library;

import 'dart:io';

import 'package:path/path.dart' as p;

import 'src/checked_download.dart';

const _files = [
  // Serverpod looks for this name, and gives no way to change it. The release
  // must fit db_worker.js: from 3.8.0 on, sqlite3.wasm imports a function that
  // this worker does not have.
  (
    'sqlite3.wasm',
    'simolus3/sqlite3.dart/releases/download/sqlite3-3.7.0/sqlite3.wasm',
    'fbcd2e8214f9231ea961e1b7706a22dd1194cfbfe6f26f13841b5aa7a0be1a1f',
  ),
  (
    'drift_sqlite3.wasm',
    'simolus3/sqlite3.dart/releases/download/sqlite3-3.9.3/sqlite3.wasm',
    'e7451780e78c56ff864fe9317a0fbcd6aeb2e8de3beba7f5efd963202f7ec3d9',
  ),
  (
    'drift_worker.js',
    'simolus3/drift/releases/download/drift-2.35.4/drift_worker.js',
    '48c950cd8e3bc3cddb34816c860e228be8832bef07a297c27e9907c057ff8162',
  ),
  (
    'db_worker.js',
    'powersync-ja/sqlite_async.dart/releases/download/'
        'sqlite_async-v0.14.5/db_worker.js',
    'c28b6a65e7d62fc5da157a82da1506cf856d81613ea0cf385fdfe24e6827313e',
  ),
];

Future<void> main() async {
  final package = p.dirname(p.dirname(Platform.script.toFilePath()));
  final web = p.join(package, 'web');
  for (final (name, path, sha256) in _files) {
    final file = File(p.join(web, name));
    await downloadChecked(Uri.https('github.com', path), file, sha256);
    stdout.writeln('$name: ${file.lengthSync()} bytes');
  }
  // The page must start the way the app does, because this file decides which
  // browsers run the wasm build (requirement H8).
  File(p.join(package, '..', '..', 'app', 'web', 'flutter_bootstrap.js'))
      .copySync(p.join(web, 'flutter_bootstrap.js'));
}
