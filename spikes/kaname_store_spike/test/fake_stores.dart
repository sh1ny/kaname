/// Stores that show what the workload does with a faulty database.
library;

import 'dart:async';

import 'package:kaname_store_spike/src/store.dart';

/// A database that accepts everything and keeps nothing.
final class EmptyCandidate implements SpikeCandidate {
  @override
  String get name => 'empty';

  @override
  Future<void> createVersion1(
    String database,
    List<SpikeRecord> records,
  ) async {}

  @override
  Future<SpikeStore> open(String database) async => _EmptyStore();
}

final class _EmptyStore implements SpikeStore {
  @override
  Future<void> insertRecords(List<SpikeRecord> records) async {}

  @override
  Future<void> editRecord(
    SpikeRecord record,
    OutboxEntry entry, {
    Object? failWith,
  }) async {}

  @override
  Future<void> addOutboxEntry(OutboxEntry entry) async {}

  @override
  Future<void> importBuild(
    int buildId,
    List<StaticRow> rows, {
    Future<void> Function()? halfway,
    Object? failWith,
  }) async => halfway?.call();

  @override
  Future<List<StaticRow>> activeBuildRows() async => [];

  @override
  Future<int?> activeBuildId() async => null;

  @override
  Future<List<String>> recordPage({
    required int owner,
    required int limit,
  }) async => [];

  @override
  Future<List<SpikeRecord>> records() async => [];

  @override
  Future<List<OutboxEntry>> outbox() async => [];

  @override
  Future<List<StaticRow>> staticRows() async => [];

  @override
  Stream<List<OutboxEntry>> watchOutbox() => Stream.value([]);

  @override
  Future<void> close() async {}
}

/// A database in memory that works, apart from the faults it is given.
final class MemoryCandidate implements SpikeCandidate {
  /// Creates the candidate.
  ///
  /// With [failUpgrade] it cannot make a version 1 database. With [mixBuilds]
  /// readers see the rows of an import before it is done.
  MemoryCandidate({this.failUpgrade = false, this.mixBuilds = false});

  /// Whether [createVersion1] fails.
  final bool failUpgrade;

  /// Whether readers see unfinished imports.
  final bool mixBuilds;

  final _stores = <String, _MemoryStore>{};

  @override
  String get name => 'memory';

  @override
  Future<void> createVersion1(
    String database,
    List<SpikeRecord> records,
  ) async {
    if (failUpgrade) throw StateError('upgrade refused');
    await (await open(database)).insertRecords(records);
  }

  @override
  Future<SpikeStore> open(String database) async =>
      _stores.putIfAbsent(database, () => _MemoryStore(mixBuilds));
}

final class _MemoryStore extends _EmptyStore {
  _MemoryStore(this._mixBuilds);

  final bool _mixBuilds;
  final _records = <String, SpikeRecord>{};
  final _outbox = <OutboxEntry>[];
  final _static = <StaticRow>[];
  final _changes = StreamController<void>.broadcast();
  int? _active;

  @override
  Future<void> addOutboxEntry(OutboxEntry entry) async {
    _outbox.add(entry);
    _changes.add(null);
  }

  @override
  Stream<List<OutboxEntry>> watchOutbox() => Stream.multi((listener) {
    listener.add([..._outbox]);
    final changes = _changes.stream.listen((_) => listener.add([..._outbox]));
    listener.onCancel = changes.cancel;
  });

  @override
  Future<void> insertRecords(List<SpikeRecord> records) async {
    for (final record in records) {
      _records[record.id] = record;
    }
  }

  @override
  Future<void> editRecord(
    SpikeRecord record,
    OutboxEntry entry, {
    Object? failWith,
  }) async {
    if (failWith != null) throw failWith;
    _records[record.id] = record;
    _outbox.add(entry);
  }

  @override
  Future<void> importBuild(
    int buildId,
    List<StaticRow> rows, {
    Future<void> Function()? halfway,
    Object? failWith,
  }) async {
    if (_mixBuilds) {
      _static.addAll(rows.take(rows.length ~/ 2));
      _active = buildId;
    }
    await halfway?.call();
    if (failWith != null) throw failWith;
    _static.addAll(_mixBuilds ? rows.skip(rows.length ~/ 2) : rows);
    _active = buildId;
  }

  @override
  Future<List<StaticRow>> activeBuildRows() async => [
    for (final row in _static)
      if (row.buildId == _active) row,
  ];

  @override
  Future<List<SpikeRecord>> records() async => [..._records.values];

  @override
  Future<List<OutboxEntry>> outbox() async => [..._outbox];

  @override
  Future<List<String>> recordPage({
    required int owner,
    required int limit,
  }) async {
    final found = [
      for (final record in _records.values)
        if (record.owner == owner && record.deletedAt == null) record,
    ]..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return [for (final record in found.take(limit)) record.id];
  }
}
