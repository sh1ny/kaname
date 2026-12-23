/* AUTOMATICALLY GENERATED CODE DO NOT MODIFY */
/*   To generate run: "serverpod generate"    */

// ignore_for_file: implementation_imports
// ignore_for_file: library_private_types_in_public_api
// ignore_for_file: non_constant_identifier_names
// ignore_for_file: public_member_api_docs
// ignore_for_file: type_literal_in_constant_pattern
// ignore_for_file: use_super_parameters
// ignore_for_file: invalid_use_of_internal_member

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'dart:async' as _ida;

import 'package:serverpod_client/serverpod_client.dart' as _isc;
import 'package:serverpod_database/serverpod_database.dart' as _isd;

abstract class SpikeOutboxRow
    implements _isd.TableRow<int?>, _isc.ProtocolSerialization {
  SpikeOutboxRow._({
    this.id,
    required this.entryId,
    required this.recordId,
    required this.writer,
    required this.payload,
    required this.createdAt,
  });

  factory SpikeOutboxRow({
    int? id,
    required _isc.UuidValue entryId,
    required _isc.UuidValue recordId,
    required String writer,
    required String payload,
    required DateTime createdAt,
  }) = _SpikeOutboxRowImpl;

  factory SpikeOutboxRow.fromJson(Map<String, dynamic> jsonSerialization) {
    return SpikeOutboxRow(
      id: jsonSerialization['id'] as int?,
      entryId: _isc.UuidValueJsonExtension.fromJson(
        jsonSerialization['entryId'],
      ),
      recordId: _isc.UuidValueJsonExtension.fromJson(
        jsonSerialization['recordId'],
      ),
      writer: jsonSerialization['writer'] as String,
      payload: jsonSerialization['payload'] as String,
      createdAt: _isc.DateTimeJsonExtension.fromJson(
        jsonSerialization['createdAt'],
      ),
    );
  }

  static final t = SpikeOutboxRowTable();

  static const db = SpikeOutboxRowRepository._();

  @override
  int? id;

  _isc.UuidValue entryId;

  _isc.UuidValue recordId;

  String writer;

  String payload;

  DateTime createdAt;

  @override
  _isd.Table<int?> get table => t;

  /// Returns a shallow copy of this [SpikeOutboxRow]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  SpikeOutboxRow copyWith({
    int? id,
    _isc.UuidValue? entryId,
    _isc.UuidValue? recordId,
    String? writer,
    String? payload,
    DateTime? createdAt,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'SpikeOutboxRow',
      if (id != null) 'id': id,
      'entryId': entryId.toJson(),
      'recordId': recordId.toJson(),
      'writer': writer,
      'payload': payload,
      'createdAt': createdAt.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'SpikeOutboxRow',
      if (id != null) 'id': id,
      'entryId': entryId.toJson(),
      'recordId': recordId.toJson(),
      'writer': writer,
      'payload': payload,
      'createdAt': createdAt.toJson(),
    };
  }

  static SpikeOutboxRowInclude include() {
    return SpikeOutboxRowInclude._();
  }

  static SpikeOutboxRowIncludeList includeList({
    _isd.WhereExpressionBuilder<SpikeOutboxRowTable>? where,
    int? limit,
    int? offset,
    _isd.OrderByBuilder<SpikeOutboxRowTable>? orderBy,
    _isd.OrderByListBuilder<SpikeOutboxRowTable>? orderByList,
    SpikeOutboxRowInclude? include,
  }) {
    return SpikeOutboxRowIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(SpikeOutboxRow.t),
      orderByList: orderByList?.call(SpikeOutboxRow.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _SpikeOutboxRowImpl extends SpikeOutboxRow {
  _SpikeOutboxRowImpl({
    int? id,
    required _isc.UuidValue entryId,
    required _isc.UuidValue recordId,
    required String writer,
    required String payload,
    required DateTime createdAt,
  }) : super._(
         id: id,
         entryId: entryId,
         recordId: recordId,
         writer: writer,
         payload: payload,
         createdAt: createdAt,
       );

  /// Returns a shallow copy of this [SpikeOutboxRow]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  SpikeOutboxRow copyWith({
    Object? id = _Undefined,
    _isc.UuidValue? entryId,
    _isc.UuidValue? recordId,
    String? writer,
    String? payload,
    DateTime? createdAt,
  }) {
    return SpikeOutboxRow(
      id: id is int? ? id : this.id,
      entryId: entryId ?? this.entryId,
      recordId: recordId ?? this.recordId,
      writer: writer ?? this.writer,
      payload: payload ?? this.payload,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}

class SpikeOutboxRowUpdateTable extends _isd.UpdateTable<SpikeOutboxRowTable> {
  SpikeOutboxRowUpdateTable(super.table);

  _isd.ColumnValue<_isc.UuidValue, _isc.UuidValue> entryId(
    _isc.UuidValue value,
  ) => _isd.ColumnValue(table.entryId, value);

  _isd.ColumnValue<_isc.UuidValue, _isc.UuidValue> recordId(
    _isc.UuidValue value,
  ) => _isd.ColumnValue(table.recordId, value);

  _isd.ColumnValue<String, String> writer(String value) =>
      _isd.ColumnValue(table.writer, value);

  _isd.ColumnValue<String, String> payload(String value) =>
      _isd.ColumnValue(table.payload, value);

  _isd.ColumnValue<DateTime, DateTime> createdAt(DateTime value) =>
      _isd.ColumnValue(table.createdAt, value);
}

class SpikeOutboxRowTable extends _isd.Table<int?> {
  SpikeOutboxRowTable({super.tableRelation})
    : super(tableName: 'spike_outbox') {
    updateTable = SpikeOutboxRowUpdateTable(this);
    entryId = _isd.ColumnUuid('entryId', this);
    recordId = _isd.ColumnUuid('recordId', this);
    writer = _isd.ColumnString('writer', this);
    payload = _isd.ColumnString('payload', this);
    createdAt = _isd.ColumnDateTime('createdAt', this);
  }

  late final SpikeOutboxRowUpdateTable updateTable;

  late final _isd.ColumnUuid entryId;

  late final _isd.ColumnUuid recordId;

  late final _isd.ColumnString writer;

  late final _isd.ColumnString payload;

  late final _isd.ColumnDateTime createdAt;

  @override
  List<_isd.Column> get columns => [
    id,
    entryId,
    recordId,
    writer,
    payload,
    createdAt,
  ];
}

class SpikeOutboxRowInclude extends _isd.IncludeObject {
  SpikeOutboxRowInclude._();

  @override
  Map<String, _isd.Include?> get includes => {};

  @override
  _isd.Table<int?> get table => SpikeOutboxRow.t;
}

class SpikeOutboxRowIncludeList extends _isd.IncludeList {
  SpikeOutboxRowIncludeList._({
    _isd.WhereExpressionBuilder<SpikeOutboxRowTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(SpikeOutboxRow.t);
  }

  @override
  Map<String, _isd.Include?> get includes => include?.includes ?? {};

  @override
  _isd.Table<int?> get table => SpikeOutboxRow.t;
}

class SpikeOutboxRowRepository {
  const SpikeOutboxRowRepository._();

  /// Returns a list of [SpikeOutboxRow]s matching the given query parameters.
  ///
  /// Use [where] to specify which items to include in the return value.
  /// If none is specified, all items will be returned.
  ///
  /// To specify the order of the items use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// The maximum number of items can be set by [limit]. If no limit is set,
  /// all items matching the query will be returned.
  ///
  /// [offset] defines how many items to skip, after which [limit] (or all)
  /// items are read from the database.
  ///
  /// ```dart
  /// var persons = await Persons.db.find(
  ///   session,
  ///   where: (t) => t.lastName.equals('Jones'),
  ///   orderBy: (t) => t.firstName,
  ///   limit: 100,
  /// );
  /// ```
  Future<List<SpikeOutboxRow>> find(
    _isd.DatabaseSession session, {
    _isd.WhereExpressionBuilder<SpikeOutboxRowTable>? where,
    int? limit,
    int? offset,
    _isd.OrderByBuilder<SpikeOutboxRowTable>? orderBy,
    _isd.OrderByListBuilder<SpikeOutboxRowTable>? orderByList,
    _isd.Transaction? transaction,
    _isd.LockMode? lockMode,
    _isd.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<SpikeOutboxRow>(
      where: where?.call(SpikeOutboxRow.t),
      orderBy: orderBy?.call(SpikeOutboxRow.t),
      orderByList: orderByList?.call(SpikeOutboxRow.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [SpikeOutboxRow]s matching the given query parameters every time the
  /// source tables are modified.
  ///
  /// Use [where] to specify which items to include in the return value.
  /// If none is specified, all items will be returned.
  ///
  /// To specify the order of the items use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// The maximum number of items can be set by [limit]. If no limit is set,
  /// all items matching the query will be returned.
  ///
  /// [offset] defines how many items to skip, after which [limit] (or all)
  /// items are read from the database.
  ///
  /// Use [throttle] to specify the minimum interval between queries. It can
  /// also be set to `null`, in which case the stream will only be throttled
  /// when its subscription is paused.
  ///
  /// Source tables are collected from the queried table, [where], [orderBy],
  /// [orderByList], and the [include] graph. [alsoTriggerOnTables] is added
  /// to that set. Pass [Table] instances such as `SpikeOutboxRow.t`.
  ///
  /// Raw [Expression] SQL is not inspected. Tables referenced only in raw
  /// SQL must be passed via [alsoTriggerOnTables].
  ///
  /// The stream always reads committed state and never joins an ambient
  /// [Transaction]. Emissions for a write fire after that write commits.
  ///
  /// Currently only supported on SQLite. Calling this method on PostgreSQL
  /// throws an [UnsupportedError].
  ///
  /// ```dart
  /// var subscription = Persons.db.watch(
  ///   session,
  ///   where: (t) => t.lastName.equals('Jones'),
  ///   orderBy: (t) => t.firstName,
  ///   limit: 100,
  /// ).listen((persons) {
  ///   // Handle the latest matching rows.
  /// });
  /// ```
  _ida.Stream<List<SpikeOutboxRow>> watch(
    _isd.DatabaseSession session, {
    _isd.WhereExpressionBuilder<SpikeOutboxRowTable>? where,
    int? limit,
    int? offset,
    _isd.OrderByBuilder<SpikeOutboxRowTable>? orderBy,
    _isd.OrderByListBuilder<SpikeOutboxRowTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_isd.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<SpikeOutboxRow>(
      where: where?.call(SpikeOutboxRow.t),
      orderBy: orderBy?.call(SpikeOutboxRow.t),
      orderByList: orderByList?.call(SpikeOutboxRow.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [SpikeOutboxRow] matching the given query parameters.
  ///
  /// Use [where] to specify which items to include in the return value.
  /// If none is specified, all items will be returned.
  ///
  /// To specify the order use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// [offset] defines how many items to skip, after which the next one will be picked.
  ///
  /// ```dart
  /// var youngestPerson = await Persons.db.findFirstRow(
  ///   session,
  ///   where: (t) => t.lastName.equals('Jones'),
  ///   orderBy: (t) => t.age,
  /// );
  /// ```
  Future<SpikeOutboxRow?> findFirstRow(
    _isd.DatabaseSession session, {
    _isd.WhereExpressionBuilder<SpikeOutboxRowTable>? where,
    int? offset,
    _isd.OrderByBuilder<SpikeOutboxRowTable>? orderBy,
    _isd.OrderByListBuilder<SpikeOutboxRowTable>? orderByList,
    _isd.Transaction? transaction,
    _isd.LockMode? lockMode,
    _isd.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<SpikeOutboxRow>(
      where: where?.call(SpikeOutboxRow.t),
      orderBy: orderBy?.call(SpikeOutboxRow.t),
      orderByList: orderByList?.call(SpikeOutboxRow.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [SpikeOutboxRow] by its [id] or null if no such row exists.
  Future<SpikeOutboxRow?> findById(
    _isd.DatabaseSession session,
    int id, {
    _isd.Transaction? transaction,
    _isd.LockMode? lockMode,
    _isd.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<SpikeOutboxRow>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [SpikeOutboxRow]s in the list and returns the inserted rows.
  ///
  /// The returned [SpikeOutboxRow]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// insert, none of the rows will be inserted.
  ///
  /// If [ignoreConflicts] is set to `true`, rows that conflict with existing
  /// rows are silently skipped, and only the successfully inserted rows are
  /// returned.
  ///
  /// If [noReturn] is set to `true`, the inserted rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<SpikeOutboxRow>> insert(
    _isd.DatabaseSession session,
    List<SpikeOutboxRow> rows, {
    _isd.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<SpikeOutboxRow>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [SpikeOutboxRow] and returns the inserted row.
  ///
  /// The returned [SpikeOutboxRow] will have its `id` field set.
  Future<SpikeOutboxRow> insertRow(
    _isd.DatabaseSession session,
    SpikeOutboxRow row, {
    _isd.Transaction? transaction,
  }) async {
    return session.db.insertRow<SpikeOutboxRow>(row, transaction: transaction);
  }

  /// Upserts all [SpikeOutboxRow]s in the list and returns the resulting rows.
  ///
  /// If a row conflicts on the given [conflictColumns], the existing row is
  /// updated with the new values. Otherwise, a new row is inserted.
  ///
  /// If [updateColumns] is provided, only those columns will be updated on
  /// conflict. If null, all non-conflict, non-id columns are updated.
  ///
  /// If [updateWhere] is provided, the update only applies to rows matching the
  /// given expression. Conflicting rows that don't match are skipped and not
  /// returned, so the resulting list may be shorter than [rows].
  ///
  /// The returned [SpikeOutboxRow]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<SpikeOutboxRow>> upsert(
    _isd.DatabaseSession session,
    List<SpikeOutboxRow> rows, {
    required _isd.ColumnSelections<SpikeOutboxRowTable> conflictColumns,
    _isd.ColumnSelections<SpikeOutboxRowTable>? updateColumns,
    _isd.WhereExpressionBuilder<SpikeOutboxRowTable>? updateWhere,
    _isd.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<SpikeOutboxRow>(
      rows,
      conflictColumns: conflictColumns(SpikeOutboxRow.t),
      updateColumns: updateColumns?.call(SpikeOutboxRow.t),
      updateWhere: updateWhere?.call(SpikeOutboxRow.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [SpikeOutboxRow] and returns the resulting row.
  ///
  /// If the row conflicts on the given [conflictColumns], the existing row is
  /// updated. Otherwise, a new row is inserted.
  ///
  /// If [updateColumns] is provided, only those columns will be updated on
  /// conflict. If null, all non-conflict, non-id columns are updated.
  ///
  /// If [updateWhere] is provided, the update only applies when the existing
  /// row matches the expression. Returns `null` if no row was affected — for
  /// example when [updateWhere] does not match the conflicting row.
  ///
  /// The returned [SpikeOutboxRow] will have its `id` field set.
  Future<SpikeOutboxRow?> upsertRow(
    _isd.DatabaseSession session,
    SpikeOutboxRow row, {
    required _isd.ColumnSelections<SpikeOutboxRowTable> conflictColumns,
    _isd.ColumnSelections<SpikeOutboxRowTable>? updateColumns,
    _isd.WhereExpressionBuilder<SpikeOutboxRowTable>? updateWhere,
    _isd.Transaction? transaction,
  }) async {
    return session.db.upsertRow<SpikeOutboxRow>(
      row,
      conflictColumns: conflictColumns(SpikeOutboxRow.t),
      updateColumns: updateColumns?.call(SpikeOutboxRow.t),
      updateWhere: updateWhere?.call(SpikeOutboxRow.t),
      transaction: transaction,
    );
  }

  /// Updates all [SpikeOutboxRow]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<SpikeOutboxRow>> update(
    _isd.DatabaseSession session,
    List<SpikeOutboxRow> rows, {
    _isd.ColumnSelections<SpikeOutboxRowTable>? columns,
    _isd.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<SpikeOutboxRow>(
      rows,
      columns: columns?.call(SpikeOutboxRow.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [SpikeOutboxRow]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<SpikeOutboxRow> updateRow(
    _isd.DatabaseSession session,
    SpikeOutboxRow row, {
    _isd.ColumnSelections<SpikeOutboxRowTable>? columns,
    _isd.Transaction? transaction,
  }) async {
    return session.db.updateRow<SpikeOutboxRow>(
      row,
      columns: columns?.call(SpikeOutboxRow.t),
      transaction: transaction,
    );
  }

  /// Updates a single [SpikeOutboxRow] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<SpikeOutboxRow?> updateById(
    _isd.DatabaseSession session,
    int id, {
    required _isd.ColumnValueListBuilder<SpikeOutboxRowUpdateTable>
    columnValues,
    _isd.Transaction? transaction,
  }) async {
    return session.db.updateById<SpikeOutboxRow>(
      id,
      columnValues: columnValues(SpikeOutboxRow.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [SpikeOutboxRow]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<SpikeOutboxRow>> updateWhere(
    _isd.DatabaseSession session, {
    required _isd.ColumnValueListBuilder<SpikeOutboxRowUpdateTable>
    columnValues,
    required _isd.WhereExpressionBuilder<SpikeOutboxRowTable> where,
    int? limit,
    int? offset,
    _isd.OrderByBuilder<SpikeOutboxRowTable>? orderBy,
    _isd.OrderByListBuilder<SpikeOutboxRowTable>? orderByList,
    _isd.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<SpikeOutboxRow>(
      columnValues: columnValues(SpikeOutboxRow.t.updateTable),
      where: where(SpikeOutboxRow.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(SpikeOutboxRow.t),
      orderByList: orderByList?.call(SpikeOutboxRow.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [SpikeOutboxRow]s in the list and returns the deleted rows.
  ///
  /// To specify the order of the returned rows use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// This is an atomic operation, meaning that if one of the rows fail to
  /// be deleted, none of the rows will be deleted.
  ///
  /// If [noReturn] is set to `true`, the deleted rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<SpikeOutboxRow>> delete(
    _isd.DatabaseSession session,
    List<SpikeOutboxRow> rows, {
    _isd.OrderByBuilder<SpikeOutboxRowTable>? orderBy,
    _isd.OrderByListBuilder<SpikeOutboxRowTable>? orderByList,
    _isd.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<SpikeOutboxRow>(
      rows,
      orderBy: orderBy?.call(SpikeOutboxRow.t),
      orderByList: orderByList?.call(SpikeOutboxRow.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [SpikeOutboxRow].
  Future<SpikeOutboxRow> deleteRow(
    _isd.DatabaseSession session,
    SpikeOutboxRow row, {
    _isd.Transaction? transaction,
  }) async {
    return session.db.deleteRow<SpikeOutboxRow>(row, transaction: transaction);
  }

  /// Deletes all rows matching the [where] expression.
  ///
  /// To specify the order of the returned rows use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// If [noReturn] is set to `true`, the deleted rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<SpikeOutboxRow>> deleteWhere(
    _isd.DatabaseSession session, {
    required _isd.WhereExpressionBuilder<SpikeOutboxRowTable> where,
    _isd.OrderByBuilder<SpikeOutboxRowTable>? orderBy,
    _isd.OrderByListBuilder<SpikeOutboxRowTable>? orderByList,
    _isd.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<SpikeOutboxRow>(
      where: where(SpikeOutboxRow.t),
      orderBy: orderBy?.call(SpikeOutboxRow.t),
      orderByList: orderByList?.call(SpikeOutboxRow.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _isd.DatabaseSession session, {
    _isd.WhereExpressionBuilder<SpikeOutboxRowTable>? where,
    int? limit,
    _isd.Transaction? transaction,
  }) async {
    return session.db.count<SpikeOutboxRow>(
      where: where?.call(SpikeOutboxRow.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [SpikeOutboxRow] rows matching the [where] expression.
  Future<void> lockRows(
    _isd.DatabaseSession session, {
    required _isd.WhereExpressionBuilder<SpikeOutboxRowTable> where,
    required _isd.LockMode lockMode,
    required _isd.Transaction transaction,
    _isd.LockBehavior lockBehavior = _isd.LockBehavior.wait,
  }) async {
    return session.db.lockRows<SpikeOutboxRow>(
      where: where(SpikeOutboxRow.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
