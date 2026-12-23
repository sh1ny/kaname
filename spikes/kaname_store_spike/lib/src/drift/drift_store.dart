/// The workload's store on drift.
library;

import 'package:drift/drift.dart';

import '../store.dart';
import 'connection_native.dart'
    if (dart.library.js_interop) 'connection_web.dart';
import 'generated/schema_v1.dart' as v1;
import 'spike_database.dart';

/// Opens drift databases.
final class DriftCandidate implements SpikeCandidate {
  /// Creates the candidate.
  const DriftCandidate();

  @override
  String get name => 'drift';

  @override
  Future<void> createVersion1(
    String database,
    List<SpikeRecord> records,
  ) async {
    final old = v1.DatabaseAtV1(await openDriftConnection(database));
    try {
      await old.batch(
        (batch) => batch.insertAll(old.records, [
          for (final record in records)
            v1.RecordsCompanion.insert(
              id: record.id,
              owner: record.owner,
              version: record.version,
              updatedAt: record.updatedAt.toIso8601String(),
              deletedAt: Value(record.deletedAt?.toIso8601String()),
              title: record.title,
              body: Value(record.body),
            ),
        ]),
      );
    } finally {
      await old.close();
    }
  }

  @override
  Future<SpikeStore> open(String database) async =>
      DriftStore(SpikeDatabase(await openDriftConnection(database)));
}

/// A [SpikeStore] on drift.
final class DriftStore implements SpikeStore {
  /// Creates a store on [database].
  DriftStore(this.database);

  /// The generated database.
  final SpikeDatabase database;

  RecordsCompanion _record(SpikeRecord record) => RecordsCompanion.insert(
    id: record.id,
    owner: record.owner,
    version: record.version,
    updatedAt: record.updatedAt,
    deletedAt: Value(record.deletedAt),
    title: record.title,
    body: Value(record.body),
    note: Value(record.note),
  );

  OutboxEntriesCompanion _entry(OutboxEntry entry) =>
      OutboxEntriesCompanion.insert(
        entryId: entry.entryId,
        recordId: entry.recordId,
        writer: entry.writer,
        payload: entry.payload,
        createdAt: entry.createdAt,
      );

  OutboxEntry _fromRow(OutboxRow row) => OutboxEntry(
    entryId: row.entryId,
    recordId: row.recordId,
    writer: row.writer,
    payload: row.payload,
    createdAt: row.createdAt,
  );

  @override
  Future<void> insertRecords(List<SpikeRecord> records) => database.batch(
    (batch) => batch.insertAll(database.records, records.map(_record)),
  );

  @override
  Future<void> editRecord(
    SpikeRecord record,
    OutboxEntry entry, {
    Object? failWith,
  }) => database.transaction(() async {
    final replaced = await database
        .update(database.records)
        .replace(_record(record));
    if (!replaced) throw StateError('No record ${record.id}');
    await database.into(database.outboxEntries).insert(_entry(entry));
    if (failWith != null) throw failWith;
  });

  @override
  Future<void> addOutboxEntry(OutboxEntry entry) => database.transaction(
    () => database.into(database.outboxEntries).insert(_entry(entry)),
  );

  @override
  Future<void> importBuild(
    int buildId,
    List<StaticRow> rows, {
    Future<void> Function()? halfway,
    Object? failWith,
  }) => database.transaction(() async {
    Future<void> insert(Iterable<StaticRow> part) => database.batch(
      (batch) => batch.insertAll(database.staticRows, [
        for (final row in part)
          StaticRowsCompanion.insert(
            buildId: row.buildId,
            typeId: row.typeId,
            name: row.name,
          ),
      ]),
    );

    final half = rows.length ~/ 2;
    await insert(rows.take(half));
    await halfway?.call();
    if (failWith != null) throw failWith;
    await insert(rows.skip(half));
    await database
        .into(database.activeBuilds)
        .insertOnConflictUpdate(
          ActiveBuildsCompanion.insert(id: const Value(1), buildId: buildId),
        );
  });

  @override
  Future<List<StaticRow>> activeBuildRows() async {
    final active = database.activeBuilds;
    final static = database.staticRows;
    final rows = await database.select(static).join([
      innerJoin(
        active,
        active.buildId.equalsExp(static.buildId),
        useColumns: false,
      ),
    ]).get();
    return [
      for (final row in rows.map((row) => row.readTable(static)))
        StaticRow(row.buildId, row.typeId, row.name),
    ];
  }

  @override
  Future<int?> activeBuildId() async {
    final row = await database.select(database.activeBuilds).getSingleOrNull();
    return row?.buildId;
  }

  @override
  Future<List<String>> recordPage({
    required int owner,
    required int limit,
  }) async {
    final query = database.select(database.records)
      ..where((r) => r.owner.equals(owner) & r.deletedAt.isNull())
      ..orderBy([(r) => OrderingTerm.desc(r.updatedAt)])
      ..limit(limit);
    return [for (final row in await query.get()) row.id];
  }

  @override
  Future<List<SpikeRecord>> records() async => [
    for (final row in await database.select(database.records).get())
      SpikeRecord(
        id: row.id,
        owner: row.owner,
        version: row.version,
        updatedAt: row.updatedAt,
        deletedAt: row.deletedAt,
        title: row.title,
        body: row.body,
        note: row.note,
      ),
  ];

  SimpleSelectStatement<$OutboxEntriesTable, OutboxRow> get _outboxQuery =>
      database.select(database.outboxEntries)
        ..orderBy([(entry) => OrderingTerm.asc(entry.id)]);

  @override
  Future<List<OutboxEntry>> outbox() async =>
      (await _outboxQuery.get()).map(_fromRow).toList();

  @override
  Stream<List<OutboxEntry>> watchOutbox() =>
      _outboxQuery.watch().map((rows) => rows.map(_fromRow).toList());

  @override
  Future<List<StaticRow>> staticRows() async => [
    for (final row in await database.select(database.staticRows).get())
      StaticRow(row.buildId, row.typeId, row.name),
  ];

  @override
  Future<void> close() => database.close();
}
