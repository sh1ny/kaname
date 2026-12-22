/// The drift schema: the same tables as the Serverpod models.
library;

import 'package:drift/drift.dart';

import 'generated/schema_steps.dart';

part 'spike_database.g.dart';

/// Records with the columns every synced record has (ADR 0008).
@TableIndex(name: 'record_owner', columns: {#owner, #updatedAt})
@DataClassName('RecordRow')
class Records extends Table {
  /// The record's UUID.
  TextColumn get id => text()();

  /// The owner's number.
  IntColumn get owner => integer()();

  /// The record's version.
  IntColumn get version => integer()();

  /// When the record last changed.
  DateTimeColumn get updatedAt => dateTime()();

  /// When the record was deleted, if it was.
  DateTimeColumn get deletedAt => dateTime().nullable()();

  /// A required text.
  TextColumn get title => text()();

  /// An optional text.
  TextColumn get body => text().nullable()();

  /// Another optional text, new in version 2.
  TextColumn get note => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Rows of the static-data builds.
@TableIndex(name: 'static_build', columns: {#buildId, #typeId}, unique: true)
@DataClassName('StaticDataRow')
class StaticRows extends Table {
  /// The row's own number.
  IntColumn get id => integer().autoIncrement()();

  /// The build the row belongs to.
  IntColumn get buildId => integer()();

  /// The row's number within its build.
  IntColumn get typeId => integer()();

  /// A name.
  TextColumn get name => text()();
}

/// The marker that says which build readers use. It has one row.
class ActiveBuilds extends Table {
  /// Always 1.
  IntColumn get id => integer().autoIncrement()();

  /// The active build.
  IntColumn get buildId => integer()();
}

/// The unsent edits, new in version 2.
@TableIndex(name: 'outbox_entry', columns: {#entryId}, unique: true)
@DataClassName('OutboxRow')
class OutboxEntries extends Table {
  /// The row's own number, in the order of insertion.
  IntColumn get id => integer().autoIncrement()();

  /// The entry's UUID.
  TextColumn get entryId => text()();

  /// The UUID of the record it belongs to.
  TextColumn get recordId => text()();

  /// Which writer added it.
  TextColumn get writer => text()();

  /// The edit.
  TextColumn get payload => text()();

  /// When the edit was made.
  DateTimeColumn get createdAt => dateTime()();
}

/// The database, at version 2.
@DriftDatabase(tables: [Records, StaticRows, ActiveBuilds, OutboxEntries])
class SpikeDatabase extends _$SpikeDatabase {
  /// Creates the database on [e].
  SpikeDatabase(super.e);

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: stepByStep(
      from1To2: (m, schema) async {
        await m.addColumn(schema.records, schema.records.note);
        await m.createTable(schema.outboxEntries);
        await m.createIndex(schema.outboxEntry);
      },
    ),
  );
}
