/// The interface both candidates implement, and the values it carries.
library;

import 'dart:convert';

/// A record with the columns every synced record has (ADR 0008).
final class SpikeRecord {
  /// Creates a record.
  const SpikeRecord({
    required this.id,
    required this.owner,
    required this.version,
    required this.updatedAt,
    required this.title,
    this.deletedAt,
    this.body,
    this.note,
  });

  /// The record's UUID.
  final String id;

  /// The owner's number.
  final int owner;

  /// The record's version.
  final int version;

  /// When the record last changed.
  final DateTime updatedAt;

  /// When the record was deleted, if it was.
  final DateTime? deletedAt;

  /// A required text.
  final String title;

  /// An optional text.
  final String? body;

  /// An optional text that version 1 of the schema does not have.
  final String? note;

  /// Every value as one line, so that two records can be compared and shown.
  String get line => jsonEncode([
    'record',
    id,
    owner,
    version,
    updatedAt.toIso8601String(),
    deletedAt?.toIso8601String(),
    title,
    body,
    note,
  ]);
}

/// An unsent edit.
final class OutboxEntry {
  /// Creates an entry.
  const OutboxEntry({
    required this.entryId,
    required this.recordId,
    required this.writer,
    required this.payload,
    required this.createdAt,
  });

  /// The entry's UUID.
  final String entryId;

  /// The UUID of the record it belongs to.
  final String recordId;

  /// Which writer added it.
  final String writer;

  /// The edit.
  final String payload;

  /// When the edit was made.
  final DateTime createdAt;

  /// Every value as one line.
  String get line => jsonEncode([
    'outbox',
    entryId,
    recordId,
    writer,
    payload,
    createdAt.toIso8601String(),
  ]);
}

/// One row of a static-data build.
final class StaticRow {
  /// Creates a row.
  const StaticRow(this.buildId, this.typeId, this.name);

  /// The build the row belongs to.
  final int buildId;

  /// The row's number within its build.
  final int typeId;

  /// A name.
  final String name;

  /// Every value as one line.
  String get line => jsonEncode(['static', buildId, typeId, name]);
}

/// An open database at version 2 of the schema.
abstract interface class SpikeStore {
  /// Adds [records].
  Future<void> insertRecords(List<SpikeRecord> records);

  /// Saves [record] over its earlier version and adds [entry], in one
  /// transaction.
  ///
  /// If [failWith] is given, throws it inside the transaction after both
  /// writes.
  Future<void> editRecord(
    SpikeRecord record,
    OutboxEntry entry, {
    Object? failWith,
  });

  /// Adds [entry] in a transaction of its own.
  Future<void> addOutboxEntry(OutboxEntry entry);

  /// Imports [rows] as build [buildId] and makes it the active build, in one
  /// transaction.
  ///
  /// After half of the rows, awaits [halfway] and then throws [failWith] if
  /// it is given.
  Future<void> importBuild(
    int buildId,
    List<StaticRow> rows, {
    Future<void> Function()? halfway,
    Object? failWith,
  });

  /// Reads the rows of the active build in one statement.
  Future<List<StaticRow>> activeBuildRows();

  /// The number of the active build, or `null` when there is none.
  Future<int?> activeBuildId();

  /// The IDs of the newest [limit] records of [owner] that are not deleted,
  /// newest first.
  Future<List<String>> recordPage({required int owner, required int limit});

  /// Every record.
  Future<List<SpikeRecord>> records();

  /// Every outbox entry, in the order of insertion.
  Future<List<OutboxEntry>> outbox();

  /// Every static row of every build.
  Future<List<StaticRow>> staticRows();

  /// Reports the outbox now and after each change to it.
  Stream<List<OutboxEntry>> watchOutbox();

  /// Closes the database.
  Future<void> close();
}

/// Whether the browser can save, and how the page found out.
typedef SaveAnswer = ({bool canSave, String how});

/// One of the two databases under comparison.
abstract interface class SpikeCandidate {
  /// The name used in result files.
  String get name;

  /// Creates [database] at version 1 of the schema with [records] and closes
  /// it.
  Future<void> createVersion1(String database, List<SpikeRecord> records);

  /// Opens [database] at version 2, upgrading or creating it as needed.
  Future<SpikeStore> open(String database);
}
