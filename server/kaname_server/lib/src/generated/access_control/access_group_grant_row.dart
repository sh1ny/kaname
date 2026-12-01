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

import 'package:serverpod/serverpod.dart' as _is;

/// A grant assignment owned by the access-control module.
abstract class AccessGroupGrantRow
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  AccessGroupGrantRow._({
    this.id,
    required this.groupId,
    required this.capabilityId,
  });

  factory AccessGroupGrantRow({
    int? id,
    required int groupId,
    required String capabilityId,
  }) = _AccessGroupGrantRowImpl;

  factory AccessGroupGrantRow.fromJson(Map<String, dynamic> jsonSerialization) {
    return AccessGroupGrantRow(
      id: jsonSerialization['id'] as int?,
      groupId: jsonSerialization['groupId'] as int,
      capabilityId: jsonSerialization['capabilityId'] as String,
    );
  }

  static final t = AccessGroupGrantRowTable();

  static const db = AccessGroupGrantRowRepository._();

  @override
  int? id;

  int groupId;

  String capabilityId;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [AccessGroupGrantRow]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  AccessGroupGrantRow copyWith({int? id, int? groupId, String? capabilityId});
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'AccessGroupGrantRow',
      if (id != null) 'id': id,
      'groupId': groupId,
      'capabilityId': capabilityId,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static AccessGroupGrantRowInclude include() {
    return AccessGroupGrantRowInclude._();
  }

  static AccessGroupGrantRowIncludeList includeList({
    _is.WhereExpressionBuilder<AccessGroupGrantRowTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<AccessGroupGrantRowTable>? orderBy,
    _is.OrderByListBuilder<AccessGroupGrantRowTable>? orderByList,
    AccessGroupGrantRowInclude? include,
  }) {
    return AccessGroupGrantRowIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(AccessGroupGrantRow.t),
      orderByList: orderByList?.call(AccessGroupGrantRow.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _AccessGroupGrantRowImpl extends AccessGroupGrantRow {
  _AccessGroupGrantRowImpl({
    int? id,
    required int groupId,
    required String capabilityId,
  }) : super._(id: id, groupId: groupId, capabilityId: capabilityId);

  /// Returns a shallow copy of this [AccessGroupGrantRow]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  AccessGroupGrantRow copyWith({
    Object? id = _Undefined,
    int? groupId,
    String? capabilityId,
  }) {
    return AccessGroupGrantRow(
      id: id is int? ? id : this.id,
      groupId: groupId ?? this.groupId,
      capabilityId: capabilityId ?? this.capabilityId,
    );
  }
}

class AccessGroupGrantRowUpdateTable
    extends _is.UpdateTable<AccessGroupGrantRowTable> {
  AccessGroupGrantRowUpdateTable(super.table);

  _is.ColumnValue<int, int> groupId(int value) =>
      _is.ColumnValue(table.groupId, value);

  _is.ColumnValue<String, String> capabilityId(String value) =>
      _is.ColumnValue(table.capabilityId, value);
}

class AccessGroupGrantRowTable extends _is.Table<int?> {
  AccessGroupGrantRowTable({super.tableRelation})
    : super(tableName: 'access_group_grant') {
    updateTable = AccessGroupGrantRowUpdateTable(this);
    groupId = _is.ColumnInt('groupId', this);
    capabilityId = _is.ColumnString('capabilityId', this);
  }

  late final AccessGroupGrantRowUpdateTable updateTable;

  late final _is.ColumnInt groupId;

  late final _is.ColumnString capabilityId;

  @override
  List<_is.Column> get columns => [id, groupId, capabilityId];
}

class AccessGroupGrantRowInclude extends _is.IncludeObject {
  AccessGroupGrantRowInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => AccessGroupGrantRow.t;
}

class AccessGroupGrantRowIncludeList extends _is.IncludeList {
  AccessGroupGrantRowIncludeList._({
    _is.WhereExpressionBuilder<AccessGroupGrantRowTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(AccessGroupGrantRow.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => AccessGroupGrantRow.t;
}

class AccessGroupGrantRowRepository {
  const AccessGroupGrantRowRepository._();

  /// Returns a list of [AccessGroupGrantRow]s matching the given query parameters.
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
  Future<List<AccessGroupGrantRow>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<AccessGroupGrantRowTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<AccessGroupGrantRowTable>? orderBy,
    _is.OrderByListBuilder<AccessGroupGrantRowTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<AccessGroupGrantRow>(
      where: where?.call(AccessGroupGrantRow.t),
      orderBy: orderBy?.call(AccessGroupGrantRow.t),
      orderByList: orderByList?.call(AccessGroupGrantRow.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [AccessGroupGrantRow]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `AccessGroupGrantRow.t`.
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
  _ida.Stream<List<AccessGroupGrantRow>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<AccessGroupGrantRowTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<AccessGroupGrantRowTable>? orderBy,
    _is.OrderByListBuilder<AccessGroupGrantRowTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<AccessGroupGrantRow>(
      where: where?.call(AccessGroupGrantRow.t),
      orderBy: orderBy?.call(AccessGroupGrantRow.t),
      orderByList: orderByList?.call(AccessGroupGrantRow.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [AccessGroupGrantRow] matching the given query parameters.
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
  Future<AccessGroupGrantRow?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<AccessGroupGrantRowTable>? where,
    int? offset,
    _is.OrderByBuilder<AccessGroupGrantRowTable>? orderBy,
    _is.OrderByListBuilder<AccessGroupGrantRowTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<AccessGroupGrantRow>(
      where: where?.call(AccessGroupGrantRow.t),
      orderBy: orderBy?.call(AccessGroupGrantRow.t),
      orderByList: orderByList?.call(AccessGroupGrantRow.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [AccessGroupGrantRow] by its [id] or null if no such row exists.
  Future<AccessGroupGrantRow?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<AccessGroupGrantRow>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [AccessGroupGrantRow]s in the list and returns the inserted rows.
  ///
  /// The returned [AccessGroupGrantRow]s will have their `id` fields set.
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
  Future<List<AccessGroupGrantRow>> insert(
    _is.DatabaseSession session,
    List<AccessGroupGrantRow> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<AccessGroupGrantRow>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [AccessGroupGrantRow] and returns the inserted row.
  ///
  /// The returned [AccessGroupGrantRow] will have its `id` field set.
  Future<AccessGroupGrantRow> insertRow(
    _is.DatabaseSession session,
    AccessGroupGrantRow row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<AccessGroupGrantRow>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [AccessGroupGrantRow]s in the list and returns the resulting rows.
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
  /// The returned [AccessGroupGrantRow]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<AccessGroupGrantRow>> upsert(
    _is.DatabaseSession session,
    List<AccessGroupGrantRow> rows, {
    required _is.ColumnSelections<AccessGroupGrantRowTable> conflictColumns,
    _is.ColumnSelections<AccessGroupGrantRowTable>? updateColumns,
    _is.WhereExpressionBuilder<AccessGroupGrantRowTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<AccessGroupGrantRow>(
      rows,
      conflictColumns: conflictColumns(AccessGroupGrantRow.t),
      updateColumns: updateColumns?.call(AccessGroupGrantRow.t),
      updateWhere: updateWhere?.call(AccessGroupGrantRow.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [AccessGroupGrantRow] and returns the resulting row.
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
  /// The returned [AccessGroupGrantRow] will have its `id` field set.
  Future<AccessGroupGrantRow?> upsertRow(
    _is.DatabaseSession session,
    AccessGroupGrantRow row, {
    required _is.ColumnSelections<AccessGroupGrantRowTable> conflictColumns,
    _is.ColumnSelections<AccessGroupGrantRowTable>? updateColumns,
    _is.WhereExpressionBuilder<AccessGroupGrantRowTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<AccessGroupGrantRow>(
      row,
      conflictColumns: conflictColumns(AccessGroupGrantRow.t),
      updateColumns: updateColumns?.call(AccessGroupGrantRow.t),
      updateWhere: updateWhere?.call(AccessGroupGrantRow.t),
      transaction: transaction,
    );
  }

  /// Updates all [AccessGroupGrantRow]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<AccessGroupGrantRow>> update(
    _is.DatabaseSession session,
    List<AccessGroupGrantRow> rows, {
    _is.ColumnSelections<AccessGroupGrantRowTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<AccessGroupGrantRow>(
      rows,
      columns: columns?.call(AccessGroupGrantRow.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [AccessGroupGrantRow]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<AccessGroupGrantRow> updateRow(
    _is.DatabaseSession session,
    AccessGroupGrantRow row, {
    _is.ColumnSelections<AccessGroupGrantRowTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<AccessGroupGrantRow>(
      row,
      columns: columns?.call(AccessGroupGrantRow.t),
      transaction: transaction,
    );
  }

  /// Updates a single [AccessGroupGrantRow] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<AccessGroupGrantRow?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<AccessGroupGrantRowUpdateTable>
    columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<AccessGroupGrantRow>(
      id,
      columnValues: columnValues(AccessGroupGrantRow.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [AccessGroupGrantRow]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<AccessGroupGrantRow>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<AccessGroupGrantRowUpdateTable>
    columnValues,
    required _is.WhereExpressionBuilder<AccessGroupGrantRowTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<AccessGroupGrantRowTable>? orderBy,
    _is.OrderByListBuilder<AccessGroupGrantRowTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<AccessGroupGrantRow>(
      columnValues: columnValues(AccessGroupGrantRow.t.updateTable),
      where: where(AccessGroupGrantRow.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(AccessGroupGrantRow.t),
      orderByList: orderByList?.call(AccessGroupGrantRow.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [AccessGroupGrantRow]s in the list and returns the deleted rows.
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
  Future<List<AccessGroupGrantRow>> delete(
    _is.DatabaseSession session,
    List<AccessGroupGrantRow> rows, {
    _is.OrderByBuilder<AccessGroupGrantRowTable>? orderBy,
    _is.OrderByListBuilder<AccessGroupGrantRowTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<AccessGroupGrantRow>(
      rows,
      orderBy: orderBy?.call(AccessGroupGrantRow.t),
      orderByList: orderByList?.call(AccessGroupGrantRow.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [AccessGroupGrantRow].
  Future<AccessGroupGrantRow> deleteRow(
    _is.DatabaseSession session,
    AccessGroupGrantRow row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<AccessGroupGrantRow>(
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
  Future<List<AccessGroupGrantRow>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<AccessGroupGrantRowTable> where,
    _is.OrderByBuilder<AccessGroupGrantRowTable>? orderBy,
    _is.OrderByListBuilder<AccessGroupGrantRowTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<AccessGroupGrantRow>(
      where: where(AccessGroupGrantRow.t),
      orderBy: orderBy?.call(AccessGroupGrantRow.t),
      orderByList: orderByList?.call(AccessGroupGrantRow.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<AccessGroupGrantRowTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<AccessGroupGrantRow>(
      where: where?.call(AccessGroupGrantRow.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [AccessGroupGrantRow] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<AccessGroupGrantRowTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<AccessGroupGrantRow>(
      where: where(AccessGroupGrantRow.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
