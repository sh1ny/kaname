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

abstract class SpikeActiveBuild
    implements _isd.TableRow<int?>, _isc.ProtocolSerialization {
  SpikeActiveBuild._({this.id, required this.buildId});

  factory SpikeActiveBuild({int? id, required int buildId}) =
      _SpikeActiveBuildImpl;

  factory SpikeActiveBuild.fromJson(Map<String, dynamic> jsonSerialization) {
    return SpikeActiveBuild(
      id: jsonSerialization['id'] as int?,
      buildId: jsonSerialization['buildId'] as int,
    );
  }

  static final t = SpikeActiveBuildTable();

  static const db = SpikeActiveBuildRepository._();

  @override
  int? id;

  int buildId;

  @override
  _isd.Table<int?> get table => t;

  /// Returns a shallow copy of this [SpikeActiveBuild]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  SpikeActiveBuild copyWith({int? id, int? buildId});
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'SpikeActiveBuild',
      if (id != null) 'id': id,
      'buildId': buildId,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'SpikeActiveBuild',
      if (id != null) 'id': id,
      'buildId': buildId,
    };
  }

  static SpikeActiveBuildInclude include() {
    return SpikeActiveBuildInclude._();
  }

  static SpikeActiveBuildIncludeList includeList({
    _isd.WhereExpressionBuilder<SpikeActiveBuildTable>? where,
    int? limit,
    int? offset,
    _isd.OrderByBuilder<SpikeActiveBuildTable>? orderBy,
    _isd.OrderByListBuilder<SpikeActiveBuildTable>? orderByList,
    SpikeActiveBuildInclude? include,
  }) {
    return SpikeActiveBuildIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(SpikeActiveBuild.t),
      orderByList: orderByList?.call(SpikeActiveBuild.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _SpikeActiveBuildImpl extends SpikeActiveBuild {
  _SpikeActiveBuildImpl({int? id, required int buildId})
    : super._(id: id, buildId: buildId);

  /// Returns a shallow copy of this [SpikeActiveBuild]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  SpikeActiveBuild copyWith({Object? id = _Undefined, int? buildId}) {
    return SpikeActiveBuild(
      id: id is int? ? id : this.id,
      buildId: buildId ?? this.buildId,
    );
  }
}

class SpikeActiveBuildUpdateTable
    extends _isd.UpdateTable<SpikeActiveBuildTable> {
  SpikeActiveBuildUpdateTable(super.table);

  _isd.ColumnValue<int, int> buildId(int value) =>
      _isd.ColumnValue(table.buildId, value);
}

class SpikeActiveBuildTable extends _isd.Table<int?> {
  SpikeActiveBuildTable({super.tableRelation})
    : super(tableName: 'spike_active_build') {
    updateTable = SpikeActiveBuildUpdateTable(this);
    buildId = _isd.ColumnInt('buildId', this);
  }

  late final SpikeActiveBuildUpdateTable updateTable;

  late final _isd.ColumnInt buildId;

  @override
  List<_isd.Column> get columns => [id, buildId];
}

class SpikeActiveBuildInclude extends _isd.IncludeObject {
  SpikeActiveBuildInclude._();

  @override
  Map<String, _isd.Include?> get includes => {};

  @override
  _isd.Table<int?> get table => SpikeActiveBuild.t;
}

class SpikeActiveBuildIncludeList extends _isd.IncludeList {
  SpikeActiveBuildIncludeList._({
    _isd.WhereExpressionBuilder<SpikeActiveBuildTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(SpikeActiveBuild.t);
  }

  @override
  Map<String, _isd.Include?> get includes => include?.includes ?? {};

  @override
  _isd.Table<int?> get table => SpikeActiveBuild.t;
}

class SpikeActiveBuildRepository {
  const SpikeActiveBuildRepository._();

  /// Returns a list of [SpikeActiveBuild]s matching the given query parameters.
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
  Future<List<SpikeActiveBuild>> find(
    _isd.DatabaseSession session, {
    _isd.WhereExpressionBuilder<SpikeActiveBuildTable>? where,
    int? limit,
    int? offset,
    _isd.OrderByBuilder<SpikeActiveBuildTable>? orderBy,
    _isd.OrderByListBuilder<SpikeActiveBuildTable>? orderByList,
    _isd.Transaction? transaction,
    _isd.LockMode? lockMode,
    _isd.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<SpikeActiveBuild>(
      where: where?.call(SpikeActiveBuild.t),
      orderBy: orderBy?.call(SpikeActiveBuild.t),
      orderByList: orderByList?.call(SpikeActiveBuild.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [SpikeActiveBuild]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `SpikeActiveBuild.t`.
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
  _ida.Stream<List<SpikeActiveBuild>> watch(
    _isd.DatabaseSession session, {
    _isd.WhereExpressionBuilder<SpikeActiveBuildTable>? where,
    int? limit,
    int? offset,
    _isd.OrderByBuilder<SpikeActiveBuildTable>? orderBy,
    _isd.OrderByListBuilder<SpikeActiveBuildTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_isd.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<SpikeActiveBuild>(
      where: where?.call(SpikeActiveBuild.t),
      orderBy: orderBy?.call(SpikeActiveBuild.t),
      orderByList: orderByList?.call(SpikeActiveBuild.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [SpikeActiveBuild] matching the given query parameters.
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
  Future<SpikeActiveBuild?> findFirstRow(
    _isd.DatabaseSession session, {
    _isd.WhereExpressionBuilder<SpikeActiveBuildTable>? where,
    int? offset,
    _isd.OrderByBuilder<SpikeActiveBuildTable>? orderBy,
    _isd.OrderByListBuilder<SpikeActiveBuildTable>? orderByList,
    _isd.Transaction? transaction,
    _isd.LockMode? lockMode,
    _isd.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<SpikeActiveBuild>(
      where: where?.call(SpikeActiveBuild.t),
      orderBy: orderBy?.call(SpikeActiveBuild.t),
      orderByList: orderByList?.call(SpikeActiveBuild.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [SpikeActiveBuild] by its [id] or null if no such row exists.
  Future<SpikeActiveBuild?> findById(
    _isd.DatabaseSession session,
    int id, {
    _isd.Transaction? transaction,
    _isd.LockMode? lockMode,
    _isd.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<SpikeActiveBuild>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [SpikeActiveBuild]s in the list and returns the inserted rows.
  ///
  /// The returned [SpikeActiveBuild]s will have their `id` fields set.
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
  Future<List<SpikeActiveBuild>> insert(
    _isd.DatabaseSession session,
    List<SpikeActiveBuild> rows, {
    _isd.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<SpikeActiveBuild>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [SpikeActiveBuild] and returns the inserted row.
  ///
  /// The returned [SpikeActiveBuild] will have its `id` field set.
  Future<SpikeActiveBuild> insertRow(
    _isd.DatabaseSession session,
    SpikeActiveBuild row, {
    _isd.Transaction? transaction,
  }) async {
    return session.db.insertRow<SpikeActiveBuild>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [SpikeActiveBuild]s in the list and returns the resulting rows.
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
  /// The returned [SpikeActiveBuild]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<SpikeActiveBuild>> upsert(
    _isd.DatabaseSession session,
    List<SpikeActiveBuild> rows, {
    required _isd.ColumnSelections<SpikeActiveBuildTable> conflictColumns,
    _isd.ColumnSelections<SpikeActiveBuildTable>? updateColumns,
    _isd.WhereExpressionBuilder<SpikeActiveBuildTable>? updateWhere,
    _isd.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<SpikeActiveBuild>(
      rows,
      conflictColumns: conflictColumns(SpikeActiveBuild.t),
      updateColumns: updateColumns?.call(SpikeActiveBuild.t),
      updateWhere: updateWhere?.call(SpikeActiveBuild.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [SpikeActiveBuild] and returns the resulting row.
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
  /// The returned [SpikeActiveBuild] will have its `id` field set.
  Future<SpikeActiveBuild?> upsertRow(
    _isd.DatabaseSession session,
    SpikeActiveBuild row, {
    required _isd.ColumnSelections<SpikeActiveBuildTable> conflictColumns,
    _isd.ColumnSelections<SpikeActiveBuildTable>? updateColumns,
    _isd.WhereExpressionBuilder<SpikeActiveBuildTable>? updateWhere,
    _isd.Transaction? transaction,
  }) async {
    return session.db.upsertRow<SpikeActiveBuild>(
      row,
      conflictColumns: conflictColumns(SpikeActiveBuild.t),
      updateColumns: updateColumns?.call(SpikeActiveBuild.t),
      updateWhere: updateWhere?.call(SpikeActiveBuild.t),
      transaction: transaction,
    );
  }

  /// Updates all [SpikeActiveBuild]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<SpikeActiveBuild>> update(
    _isd.DatabaseSession session,
    List<SpikeActiveBuild> rows, {
    _isd.ColumnSelections<SpikeActiveBuildTable>? columns,
    _isd.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<SpikeActiveBuild>(
      rows,
      columns: columns?.call(SpikeActiveBuild.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [SpikeActiveBuild]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<SpikeActiveBuild> updateRow(
    _isd.DatabaseSession session,
    SpikeActiveBuild row, {
    _isd.ColumnSelections<SpikeActiveBuildTable>? columns,
    _isd.Transaction? transaction,
  }) async {
    return session.db.updateRow<SpikeActiveBuild>(
      row,
      columns: columns?.call(SpikeActiveBuild.t),
      transaction: transaction,
    );
  }

  /// Updates a single [SpikeActiveBuild] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<SpikeActiveBuild?> updateById(
    _isd.DatabaseSession session,
    int id, {
    required _isd.ColumnValueListBuilder<SpikeActiveBuildUpdateTable>
    columnValues,
    _isd.Transaction? transaction,
  }) async {
    return session.db.updateById<SpikeActiveBuild>(
      id,
      columnValues: columnValues(SpikeActiveBuild.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [SpikeActiveBuild]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<SpikeActiveBuild>> updateWhere(
    _isd.DatabaseSession session, {
    required _isd.ColumnValueListBuilder<SpikeActiveBuildUpdateTable>
    columnValues,
    required _isd.WhereExpressionBuilder<SpikeActiveBuildTable> where,
    int? limit,
    int? offset,
    _isd.OrderByBuilder<SpikeActiveBuildTable>? orderBy,
    _isd.OrderByListBuilder<SpikeActiveBuildTable>? orderByList,
    _isd.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<SpikeActiveBuild>(
      columnValues: columnValues(SpikeActiveBuild.t.updateTable),
      where: where(SpikeActiveBuild.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(SpikeActiveBuild.t),
      orderByList: orderByList?.call(SpikeActiveBuild.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [SpikeActiveBuild]s in the list and returns the deleted rows.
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
  Future<List<SpikeActiveBuild>> delete(
    _isd.DatabaseSession session,
    List<SpikeActiveBuild> rows, {
    _isd.OrderByBuilder<SpikeActiveBuildTable>? orderBy,
    _isd.OrderByListBuilder<SpikeActiveBuildTable>? orderByList,
    _isd.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<SpikeActiveBuild>(
      rows,
      orderBy: orderBy?.call(SpikeActiveBuild.t),
      orderByList: orderByList?.call(SpikeActiveBuild.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [SpikeActiveBuild].
  Future<SpikeActiveBuild> deleteRow(
    _isd.DatabaseSession session,
    SpikeActiveBuild row, {
    _isd.Transaction? transaction,
  }) async {
    return session.db.deleteRow<SpikeActiveBuild>(
      row,
      transaction: transaction,
    );
  }

  /// Deletes all rows matching the [where] expression.
  ///
  /// To specify the order of the returned rows use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// If [noReturn] is set to `true`, the deleted rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<SpikeActiveBuild>> deleteWhere(
    _isd.DatabaseSession session, {
    required _isd.WhereExpressionBuilder<SpikeActiveBuildTable> where,
    _isd.OrderByBuilder<SpikeActiveBuildTable>? orderBy,
    _isd.OrderByListBuilder<SpikeActiveBuildTable>? orderByList,
    _isd.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<SpikeActiveBuild>(
      where: where(SpikeActiveBuild.t),
      orderBy: orderBy?.call(SpikeActiveBuild.t),
      orderByList: orderByList?.call(SpikeActiveBuild.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _isd.DatabaseSession session, {
    _isd.WhereExpressionBuilder<SpikeActiveBuildTable>? where,
    int? limit,
    _isd.Transaction? transaction,
  }) async {
    return session.db.count<SpikeActiveBuild>(
      where: where?.call(SpikeActiveBuild.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [SpikeActiveBuild] rows matching the [where] expression.
  Future<void> lockRows(
    _isd.DatabaseSession session, {
    required _isd.WhereExpressionBuilder<SpikeActiveBuildTable> where,
    required _isd.LockMode lockMode,
    required _isd.Transaction transaction,
    _isd.LockBehavior lockBehavior = _isd.LockBehavior.wait,
  }) async {
    return session.db.lockRows<SpikeActiveBuild>(
      where: where(SpikeActiveBuild.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
