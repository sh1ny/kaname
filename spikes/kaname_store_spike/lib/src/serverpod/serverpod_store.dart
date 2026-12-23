/// The workload's store on Serverpod's client-side database.
library;

import 'package:kaname_store_spike/migrations/migration_registry.dart';
import 'package:serverpod_client/serverpod_client.dart';
import 'package:serverpod_database/serverpod_database.dart' hide Protocol;

import '../protocol/protocol.dart';
import '../store.dart';

/// Opens Serverpod client-side databases.
final class ServerpodCandidate implements SpikeCandidate {
  /// Creates the candidate.
  const ServerpodCandidate();

  @override
  String get name => 'serverpod';

  @override
  Future<void> createVersion1(
    String database,
    List<SpikeRecord> records,
  ) async {
    final session = await ClientDatabaseSession.open(
      database,
      Protocol(),
      clientMigrations: MigrationRegistry.migrations.take(1).toList(),
    );
    try {
      // The generated classes match version 2 only, so version 1 rows need
      // SQL. The values have the types that the migration gives the columns:
      // a UUID is a BLOB and a time is in milliseconds.
      await session.db.transaction((transaction) async {
        for (final record in records) {
          await session.db.unsafeExecute(
            'INSERT INTO "spike_record" ("id", "owner", "version", '
            r'"updatedAt", "deletedAt", "title", "body") '
            r'VALUES ($1, $2, $3, $4, $5, $6, $7)',
            parameters: QueryParameters.positional([
              UuidValue.fromString(record.id).toBytes(),
              record.owner,
              record.version,
              record.updatedAt.millisecondsSinceEpoch,
              record.deletedAt?.millisecondsSinceEpoch,
              record.title,
              record.body,
            ]),
            transaction: transaction,
          );
        }
      });
    } finally {
      await session.close();
    }
  }

  @override
  Future<SpikeStore> open(String database) async {
    // The client only carries the generated protocol; nothing calls a server.
    final client = Client('http://localhost/');
    try {
      return ServerpodStore(await client.createSession(database));
    } finally {
      client.close();
    }
  }
}

/// A [SpikeStore] on a [ClientDatabaseSession].
final class ServerpodStore implements SpikeStore {
  /// Creates a store on [session].
  ServerpodStore(this.session);

  /// The open session.
  final ClientDatabaseSession session;

  SpikeRecordRow _record(SpikeRecord record) => SpikeRecordRow(
    id: UuidValue.fromString(record.id),
    owner: record.owner,
    version: record.version,
    updatedAt: record.updatedAt,
    deletedAt: record.deletedAt,
    title: record.title,
    body: record.body,
    note: record.note,
  );

  SpikeOutboxRow _entry(OutboxEntry entry) => SpikeOutboxRow(
    entryId: UuidValue.fromString(entry.entryId),
    recordId: UuidValue.fromString(entry.recordId),
    writer: entry.writer,
    payload: entry.payload,
    createdAt: entry.createdAt,
  );

  OutboxEntry _fromRow(SpikeOutboxRow row) => OutboxEntry(
    entryId: row.entryId.uuid,
    recordId: row.recordId.uuid,
    writer: row.writer,
    payload: row.payload,
    createdAt: row.createdAt,
  );

  @override
  Future<void> insertRecords(List<SpikeRecord> records) => SpikeRecordRow.db
      .insert(session, records.map(_record).toList(), noReturn: true);

  @override
  Future<void> editRecord(
    SpikeRecord record,
    OutboxEntry entry, {
    Object? failWith,
  }) => session.db.transaction((transaction) async {
    await SpikeRecordRow.db.updateRow(
      session,
      _record(record),
      transaction: transaction,
    );
    await SpikeOutboxRow.db.insertRow(
      session,
      _entry(entry),
      transaction: transaction,
    );
    if (failWith != null) throw failWith;
  });

  @override
  Future<void> addOutboxEntry(OutboxEntry entry) => session.db.transaction(
    (transaction) => SpikeOutboxRow.db.insertRow(
      session,
      _entry(entry),
      transaction: transaction,
    ),
  );

  @override
  Future<void> importBuild(
    int buildId,
    List<StaticRow> rows, {
    Future<void> Function()? halfway,
    Object? failWith,
  }) => session.db.transaction((transaction) async {
    Future<void> insert(Iterable<StaticRow> part) => SpikeStaticRow.db.insert(
      session,
      [
        for (final row in part)
          SpikeStaticRow(
            buildId: row.buildId,
            typeId: row.typeId,
            name: row.name,
          ),
      ],
      transaction: transaction,
      noReturn: true,
    );

    final half = rows.length ~/ 2;
    await insert(rows.take(half));
    await halfway?.call();
    if (failWith != null) throw failWith;
    await insert(rows.skip(half));
    final marker = SpikeActiveBuild(id: 1, buildId: buildId);
    final updated = await SpikeActiveBuild.db.updateWhere(
      session,
      where: (t) => t.id.equals(1),
      columnValues: (t) => [t.buildId(buildId)],
      transaction: transaction,
    );
    if (updated.isEmpty) {
      await SpikeActiveBuild.db.insertRow(
        session,
        marker,
        transaction: transaction,
      );
    }
  });

  @override
  Future<List<StaticRow>> activeBuildRows() async {
    // The generated queries cannot join tables without a relation, and two
    // queries in one read could see two states.
    final rows = await session.db.unsafeQuery(
      'SELECT s."buildId", s."typeId", s."name" FROM "spike_static_row" s '
      'JOIN "spike_active_build" a ON a."buildId" = s."buildId"',
    );
    return [
      for (final row in rows)
        StaticRow(row[0] as int, row[1] as int, row[2] as String),
    ];
  }

  @override
  Future<int?> activeBuildId() async =>
      (await SpikeActiveBuild.db.find(session)).singleOrNull?.buildId;

  @override
  Future<List<String>> recordPage({
    required int owner,
    required int limit,
  }) async {
    final rows = await SpikeRecordRow.db.find(
      session,
      where: (t) => t.owner.equals(owner) & t.deletedAt.equals(null),
      orderBy: (t) => t.updatedAt.desc(),
      limit: limit,
    );
    return [for (final row in rows) row.id.uuid];
  }

  @override
  Future<List<SpikeRecord>> records() async => [
    for (final row in await SpikeRecordRow.db.find(session))
      SpikeRecord(
        id: row.id.uuid,
        owner: row.owner,
        version: row.version,
        updatedAt: row.updatedAt,
        deletedAt: row.deletedAt,
        title: row.title,
        body: row.body,
        note: row.note,
      ),
  ];

  @override
  Future<List<OutboxEntry>> outbox() async => (await SpikeOutboxRow.db.find(
    session,
    orderBy: (t) => t.id,
  )).map(_fromRow).toList();

  @override
  Stream<List<OutboxEntry>> watchOutbox() => SpikeOutboxRow.db
      .watch(session, orderBy: (t) => t.id)
      .map((rows) => rows.map(_fromRow).toList());

  @override
  Future<List<StaticRow>> staticRows() async => [
    for (final row in await SpikeStaticRow.db.find(session))
      StaticRow(row.buildId, row.typeId, row.name),
  ];

  @override
  Future<void> close() => session.close();
}
