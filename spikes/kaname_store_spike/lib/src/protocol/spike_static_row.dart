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

abstract class SpikeStaticRow
    implements _isd.TableRow<int?>, _isc.ProtocolSerialization {
  SpikeStaticRow._({
    this.id,
    required this.buildId,
    required this.typeId,
    required this.name,
  });

  factory SpikeStaticRow({
    int? id,
    required int buildId,
    required int typeId,
    required String name,
  }) = _SpikeStaticRowImpl;

  factory SpikeStaticRow.fromJson(Map<String, dynamic> jsonSerialization) {
    return SpikeStaticRow(
      id: jsonSerialization['id'] as int?,
      buildId: jsonSerialization['buildId'] as int,
      typeId: jsonSerialization['typeId'] as int,
      name: jsonSerialization['name'] as String,
    );
  }

  static final t = SpikeStaticRowTable();

  static const db = SpikeStaticRowRepository._();

  @override
  int? id;

  int buildId;

  int typeId;

  String name;

  @override
  _isd.Table<int?> get table => t;

  /// Returns a shallow copy of this [SpikeStaticRow]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  SpikeStaticRow copyWith({int? id, int? buildId, int? typeId, String? name});
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'SpikeStaticRow',
      if (id != null) 'id': id,
      'buildId': buildId,
      'typeId': typeId,
      'name': name,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'SpikeStaticRow',
      if (id != null) 'id': id,
      'buildId': buildId,
      'typeId': typeId,
      'name': name,
    };
  }

  static SpikeStaticRowInclude include() {
    return SpikeStaticRowInclude._();
  }

  static SpikeStaticRowIncludeList includeList({
    _isd.WhereExpressionBuilder<SpikeStaticRowTable>? where,
    int? limit,
    int? offset,
    _isd.OrderByBuilder<SpikeStaticRowTable>? orderBy,
    _isd.OrderByListBuilder<SpikeStaticRowTable>? orderByList,
    SpikeStaticRowInclude? include,
  }) {
    return SpikeStaticRowIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(SpikeStaticRow.t),
      orderByList: orderByList?.call(SpikeStaticRow.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _SpikeStaticRowImpl extends SpikeStaticRow {
  _SpikeStaticRowImpl({
    int? id,
    required int buildId,
    required int typeId,
    required String name,
  }) : super._(id: id, buildId: buildId, typeId: typeId, name: name);

  /// Returns a shallow copy of this [SpikeStaticRow]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  SpikeStaticRow copyWith({
    Object? id = _Undefined,
    int? buildId,
    int? typeId,
    String? name,
  }) {
    return SpikeStaticRow(
      id: id is int? ? id : this.id,
      buildId: buildId ?? this.buildId,
      typeId: typeId ?? this.typeId,
      name: name ?? this.name,
    );
  }
}

class SpikeStaticRowUpdateTable extends _isd.UpdateTable<SpikeStaticRowTable> {
  SpikeStaticRowUpdateTable(super.table);

  _isd.ColumnValue<int, int> buildId(int value) =>
      _isd.ColumnValue(table.buildId, value);

  _isd.ColumnValue<int, int> typeId(int value) =>
      _isd.ColumnValue(table.typeId, value);

  _isd.ColumnValue<String, String> name(String value) =>
      _isd.ColumnValue(table.name, value);
}

class SpikeStaticRowTable extends _isd.Table<int?> {
  SpikeStaticRowTable({super.tableRelation})
    : super(tableName: 'spike_static_row') {
    updateTable = SpikeStaticRowUpdateTable(this);
    buildId = _isd.ColumnInt('buildId', this);
    typeId = _isd.ColumnInt('typeId', this);
    name = _isd.ColumnString('name', this);
  }

  late final SpikeStaticRowUpdateTable updateTable;

  late final _isd.ColumnInt buildId;

  late final _isd.ColumnInt typeId;

  late final _isd.ColumnString name;

  @override
  List<_isd.Column> get columns => [id, buildId, typeId, name];
}

class SpikeStaticRowInclude extends _isd.IncludeObject {
  SpikeStaticRowInclude._();

  @override
  Map<String, _isd.Include?> get includes => {};

  @override
  _isd.Table<int?> get table => SpikeStaticRow.t;
}

class SpikeStaticRowIncludeList extends _isd.IncludeList {
  SpikeStaticRowIncludeList._({
    _isd.WhereExpressionBuilder<SpikeStaticRowTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(SpikeStaticRow.t);
  }

  @override
  Map<String, _isd.Include?> get includes => include?.includes ?? {};

  @override
  _isd.Table<int?> get table => SpikeStaticRow.t;
}

class SpikeStaticRowRepository {
  const SpikeStaticRowRepository._();

  /// Returns a list of [SpikeStaticRow]s matching the given query parameters.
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
  Future<List<SpikeStaticRow>> find(
    _isd.DatabaseSession session, {
    _isd.WhereExpressionBuilder<SpikeStaticRowTable>? where,
    int? limit,
    int? offset,
    _isd.OrderByBuilder<SpikeStaticRowTable>? orderBy,
    _isd.OrderByListBuilder<SpikeStaticRowTable>? orderByList,
    _isd.Transaction? transaction,
    _isd.LockMode? lockMode,
    _isd.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<SpikeStaticRow>(
      where: where?.call(SpikeStaticRow.t),
      orderBy: orderBy?.call(SpikeStaticRow.t),
      orderByList: orderByList?.call(SpikeStaticRow.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [SpikeStaticRow]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `SpikeStaticRow.t`.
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
  _ida.Stream<List<SpikeStaticRow>> watch(
    _isd.DatabaseSession session, {
    _isd.WhereExpressionBuilder<SpikeStaticRowTable>? where,
    int? limit,
    int? offset,
    _isd.OrderByBuilder<SpikeStaticRowTable>? orderBy,
    _isd.OrderByListBuilder<SpikeStaticRowTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_isd.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<SpikeStaticRow>(
      where: where?.call(SpikeStaticRow.t),
      orderBy: orderBy?.call(SpikeStaticRow.t),
      orderByList: orderByList?.call(SpikeStaticRow.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [SpikeStaticRow] matching the given query parameters.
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
  Future<SpikeStaticRow?> findFirstRow(
    _isd.DatabaseSession session, {
    _isd.WhereExpressionBuilder<SpikeStaticRowTable>? where,
    int? offset,
    _isd.OrderByBuilder<SpikeStaticRowTable>? orderBy,
    _isd.OrderByListBuilder<SpikeStaticRowTable>? orderByList,
    _isd.Transaction? transaction,
    _isd.LockMode? lockMode,
    _isd.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<SpikeStaticRow>(
      where: where?.call(SpikeStaticRow.t),
      orderBy: orderBy?.call(SpikeStaticRow.t),
      orderByList: orderByList?.call(SpikeStaticRow.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [SpikeStaticRow] by its [id] or null if no such row exists.
  Future<SpikeStaticRow?> findById(
    _isd.DatabaseSession session,
    int id, {
    _isd.Transaction? transaction,
    _isd.LockMode? lockMode,
    _isd.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<SpikeStaticRow>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [SpikeStaticRow]s in the list and returns the inserted rows.
  ///
  /// The returned [SpikeStaticRow]s will have their `id` fields set.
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
  Future<List<SpikeStaticRow>> insert(
    _isd.DatabaseSession session,
    List<SpikeStaticRow> rows, {
    _isd.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<SpikeStaticRow>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [SpikeStaticRow] and returns the inserted row.
  ///
  /// The returned [SpikeStaticRow] will have its `id` field set.
  Future<SpikeStaticRow> insertRow(
    _isd.DatabaseSession session,
    SpikeStaticRow row, {
    _isd.Transaction? transaction,
  }) async {
    return session.db.insertRow<SpikeStaticRow>(row, transaction: transaction);
  }

  /// Upserts all [SpikeStaticRow]s in the list and returns the resulting rows.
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
  /// The returned [SpikeStaticRow]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<SpikeStaticRow>> upsert(
    _isd.DatabaseSession session,
    List<SpikeStaticRow> rows, {
    required _isd.ColumnSelections<SpikeStaticRowTable> conflictColumns,
    _isd.ColumnSelections<SpikeStaticRowTable>? updateColumns,
    _isd.WhereExpressionBuilder<SpikeStaticRowTable>? updateWhere,
    _isd.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<SpikeStaticRow>(
      rows,
      conflictColumns: conflictColumns(SpikeStaticRow.t),
      updateColumns: updateColumns?.call(SpikeStaticRow.t),
      updateWhere: updateWhere?.call(SpikeStaticRow.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [SpikeStaticRow] and returns the resulting row.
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
  /// The returned [SpikeStaticRow] will have its `id` field set.
  Future<SpikeStaticRow?> upsertRow(
    _isd.DatabaseSession session,
    SpikeStaticRow row, {
    required _isd.ColumnSelections<SpikeStaticRowTable> conflictColumns,
    _isd.ColumnSelections<SpikeStaticRowTable>? updateColumns,
    _isd.WhereExpressionBuilder<SpikeStaticRowTable>? updateWhere,
    _isd.Transaction? transaction,
  }) async {
    return session.db.upsertRow<SpikeStaticRow>(
      row,
      conflictColumns: conflictColumns(SpikeStaticRow.t),
      updateColumns: updateColumns?.call(SpikeStaticRow.t),
      updateWhere: updateWhere?.call(SpikeStaticRow.t),
      transaction: transaction,
    );
  }

  /// Updates all [SpikeStaticRow]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<SpikeStaticRow>> update(
    _isd.DatabaseSession session,
    List<SpikeStaticRow> rows, {
    _isd.ColumnSelections<SpikeStaticRowTable>? columns,
    _isd.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<SpikeStaticRow>(
      rows,
      columns: columns?.call(SpikeStaticRow.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [SpikeStaticRow]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<SpikeStaticRow> updateRow(
    _isd.DatabaseSession session,
    SpikeStaticRow row, {
    _isd.ColumnSelections<SpikeStaticRowTable>? columns,
    _isd.Transaction? transaction,
  }) async {
    return session.db.updateRow<SpikeStaticRow>(
      row,
      columns: columns?.call(SpikeStaticRow.t),
      transaction: transaction,
    );
  }

  /// Updates a single [SpikeStaticRow] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<SpikeStaticRow?> updateById(
    _isd.DatabaseSession session,
    int id, {
    required _isd.ColumnValueListBuilder<SpikeStaticRowUpdateTable>
    columnValues,
    _isd.Transaction? transaction,
  }) async {
    return session.db.updateById<SpikeStaticRow>(
      id,
      columnValues: columnValues(SpikeStaticRow.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [SpikeStaticRow]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<SpikeStaticRow>> updateWhere(
    _isd.DatabaseSession session, {
    required _isd.ColumnValueListBuilder<SpikeStaticRowUpdateTable>
    columnValues,
    required _isd.WhereExpressionBuilder<SpikeStaticRowTable> where,
    int? limit,
    int? offset,
    _isd.OrderByBuilder<SpikeStaticRowTable>? orderBy,
    _isd.OrderByListBuilder<SpikeStaticRowTable>? orderByList,
    _isd.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<SpikeStaticRow>(
      columnValues: columnValues(SpikeStaticRow.t.updateTable),
      where: where(SpikeStaticRow.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(SpikeStaticRow.t),
      orderByList: orderByList?.call(SpikeStaticRow.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [SpikeStaticRow]s in the list and returns the deleted rows.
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
  Future<List<SpikeStaticRow>> delete(
    _isd.DatabaseSession session,
    List<SpikeStaticRow> rows, {
    _isd.OrderByBuilder<SpikeStaticRowTable>? orderBy,
    _isd.OrderByListBuilder<SpikeStaticRowTable>? orderByList,
    _isd.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<SpikeStaticRow>(
      rows,
      orderBy: orderBy?.call(SpikeStaticRow.t),
      orderByList: orderByList?.call(SpikeStaticRow.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [SpikeStaticRow].
  Future<SpikeStaticRow> deleteRow(
    _isd.DatabaseSession session,
    SpikeStaticRow row, {
    _isd.Transaction? transaction,
  }) async {
    return session.db.deleteRow<SpikeStaticRow>(row, transaction: transaction);
  }

  /// Deletes all rows matching the [where] expression.
  ///
  /// To specify the order of the returned rows use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// If [noReturn] is set to `true`, the deleted rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<SpikeStaticRow>> deleteWhere(
    _isd.DatabaseSession session, {
    required _isd.WhereExpressionBuilder<SpikeStaticRowTable> where,
    _isd.OrderByBuilder<SpikeStaticRowTable>? orderBy,
    _isd.OrderByListBuilder<SpikeStaticRowTable>? orderByList,
    _isd.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<SpikeStaticRow>(
      where: where(SpikeStaticRow.t),
      orderBy: orderBy?.call(SpikeStaticRow.t),
      orderByList: orderByList?.call(SpikeStaticRow.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _isd.DatabaseSession session, {
    _isd.WhereExpressionBuilder<SpikeStaticRowTable>? where,
    int? limit,
    _isd.Transaction? transaction,
  }) async {
    return session.db.count<SpikeStaticRow>(
      where: where?.call(SpikeStaticRow.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [SpikeStaticRow] rows matching the [where] expression.
  Future<void> lockRows(
    _isd.DatabaseSession session, {
    required _isd.WhereExpressionBuilder<SpikeStaticRowTable> where,
    required _isd.LockMode lockMode,
    required _isd.Transaction transaction,
    _isd.LockBehavior lockBehavior = _isd.LockBehavior.wait,
  }) async {
    return session.db.lockRows<SpikeStaticRow>(
      where: where(SpikeStaticRow.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
