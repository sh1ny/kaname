/// Opens drift in a browser.
library;

import 'package:drift/drift.dart';
import 'package:drift/wasm.dart';

String? _storage;

/// How the browser stores the last opened database, as drift reports it.
String? get driftStorage => _storage;

/// Opens the database [name] with the storage that drift picks.
Future<QueryExecutor> openDriftConnection(String name) async {
  final result = await WasmDatabase.open(
    databaseName: name,
    sqlite3Uri: Uri.parse('drift_sqlite3.wasm'),
    driftWorkerUri: Uri.parse('drift_worker.js'),
  );
  _storage = result.chosenImplementation.name;
  return result.resolvedExecutor;
}
