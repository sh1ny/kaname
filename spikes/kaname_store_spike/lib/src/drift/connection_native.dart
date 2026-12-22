/// Opens drift on native targets.
library;

import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';

/// Opens the database file [path] on a background isolate.
///
/// Sets the journal and sync modes that sqlite_async uses by default, so that
/// the timings of both candidates compare like with like.
Future<QueryExecutor> openDriftConnection(String path) async =>
    NativeDatabase.createInBackground(
      File(path),
      setup: (database) {
        database
          ..execute('PRAGMA journal_mode = WAL')
          ..execute('PRAGMA synchronous = NORMAL');
      },
    );

/// Unused on native targets, where a file always saves.
String? get driftStorage => null;
