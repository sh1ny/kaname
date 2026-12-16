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

/// A manager assignment owned by the access-control module.
abstract class AccessGroupManagerRow
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  AccessGroupManagerRow._({
    this.id,
    required this.groupId,
    required this.accountId,
    this.addedIdentityId,
  });

  factory AccessGroupManagerRow({
    int? id,
    required int groupId,
    required int accountId,
    int? addedIdentityId,
  }) = _AccessGroupManagerRowImpl;

  factory AccessGroupManagerRow.fromJson(
    Map<String, dynamic> jsonSerialization,
  ) {
    return AccessGroupManagerRow(
      id: jsonSerialization['id'] as int?,
      groupId: jsonSerialization['groupId'] as int,
      accountId: jsonSerialization['accountId'] as int,
      addedIdentityId: jsonSerialization['addedIdentityId'] as int?,
    );
  }

  static final t = AccessGroupManagerRowTable();

  static const db = AccessGroupManagerRowRepository._();

  @override
  int? id;

  int groupId;

  int accountId;

  /// Never infer a character for assignments predating name search.
  int? addedIdentityId;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [AccessGroupManagerRow]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  AccessGroupManagerRow copyWith({
    int? id,
    int? groupId,
    int? accountId,
    int? addedIdentityId,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'AccessGroupManagerRow',
      if (id != null) 'id': id,
      'groupId': groupId,
      'accountId': accountId,
      if (addedIdentityId != null) 'addedIdentityId': addedIdentityId,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static AccessGroupManagerRowInclude include() {
    return AccessGroupManagerRowInclude._();
  }

  static AccessGroupManagerRowIncludeList includeList({
    _is.WhereExpressionBuilder<AccessGroupManagerRowTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<AccessGroupManagerRowTable>? orderBy,
    _is.OrderByListBuilder<AccessGroupManagerRowTable>? orderByList,
    AccessGroupManagerRowInclude? include,
  }) {
    return AccessGroupManagerRowIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(AccessGroupManagerRow.t),
      orderByList: orderByList?.call(AccessGroupManagerRow.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _AccessGroupManagerRowImpl extends AccessGroupManagerRow {
  _AccessGroupManagerRowImpl({
    int? id,
    required int groupId,
    required int accountId,
    int? addedIdentityId,
  }) : super._(
         id: id,
         groupId: groupId,
         accountId: accountId,
         addedIdentityId: addedIdentityId,
       );

  /// Returns a shallow copy of this [AccessGroupManagerRow]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  AccessGroupManagerRow copyWith({
    Object? id = _Undefined,
    int? groupId,
    int? accountId,
    Object? addedIdentityId = _Undefined,
  }) {
    return AccessGroupManagerRow(
      id: id is int? ? id : this.id,
      groupId: groupId ?? this.groupId,
      accountId: accountId ?? this.accountId,
      addedIdentityId: addedIdentityId is int?
          ? addedIdentityId
          : this.addedIdentityId,
    );
  }
}

class AccessGroupManagerRowUpdateTable
    extends _is.UpdateTable<AccessGroupManagerRowTable> {
  AccessGroupManagerRowUpdateTable(super.table);

  _is.ColumnValue<int, int> groupId(int value) =>
      _is.ColumnValue(table.groupId, value);

  _is.ColumnValue<int, int> accountId(int value) =>
      _is.ColumnValue(table.accountId, value);

  _is.ColumnValue<int, int> addedIdentityId(int? value) =>
      _is.ColumnValue(table.addedIdentityId, value);
}

class AccessGroupManagerRowTable extends _is.Table<int?> {
  AccessGroupManagerRowTable({super.tableRelation})
    : super(tableName: 'access_group_manager') {
    updateTable = AccessGroupManagerRowUpdateTable(this);
    groupId = _is.ColumnInt('groupId', this);
    accountId = _is.ColumnInt('accountId', this);
    addedIdentityId = _is.ColumnInt('addedIdentityId', this);
  }

  late final AccessGroupManagerRowUpdateTable updateTable;

  late final _is.ColumnInt groupId;

  late final _is.ColumnInt accountId;

  /// Never infer a character for assignments predating name search.
  late final _is.ColumnInt addedIdentityId;

  @override
  List<_is.Column> get columns => [id, groupId, accountId, addedIdentityId];
}

class AccessGroupManagerRowInclude extends _is.IncludeObject {
  AccessGroupManagerRowInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => AccessGroupManagerRow.t;
}

class AccessGroupManagerRowIncludeList extends _is.IncludeList {
  AccessGroupManagerRowIncludeList._({
    _is.WhereExpressionBuilder<AccessGroupManagerRowTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(AccessGroupManagerRow.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => AccessGroupManagerRow.t;
}

class AccessGroupManagerRowRepository {
  const AccessGroupManagerRowRepository._();

  /// Returns a list of [AccessGroupManagerRow]s matching the given query parameters.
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
  Future<List<AccessGroupManagerRow>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<AccessGroupManagerRowTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<AccessGroupManagerRowTable>? orderBy,
    _is.OrderByListBuilder<AccessGroupManagerRowTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<AccessGroupManagerRow>(
      where: where?.call(AccessGroupManagerRow.t),
      orderBy: orderBy?.call(AccessGroupManagerRow.t),
      orderByList: orderByList?.call(AccessGroupManagerRow.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [AccessGroupManagerRow]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `AccessGroupManagerRow.t`.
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
  _ida.Stream<List<AccessGroupManagerRow>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<AccessGroupManagerRowTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<AccessGroupManagerRowTable>? orderBy,
    _is.OrderByListBuilder<AccessGroupManagerRowTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<AccessGroupManagerRow>(
      where: where?.call(AccessGroupManagerRow.t),
      orderBy: orderBy?.call(AccessGroupManagerRow.t),
      orderByList: orderByList?.call(AccessGroupManagerRow.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [AccessGroupManagerRow] matching the given query parameters.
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
  Future<AccessGroupManagerRow?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<AccessGroupManagerRowTable>? where,
    int? offset,
    _is.OrderByBuilder<AccessGroupManagerRowTable>? orderBy,
    _is.OrderByListBuilder<AccessGroupManagerRowTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<AccessGroupManagerRow>(
      where: where?.call(AccessGroupManagerRow.t),
      orderBy: orderBy?.call(AccessGroupManagerRow.t),
      orderByList: orderByList?.call(AccessGroupManagerRow.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [AccessGroupManagerRow] by its [id] or null if no such row exists.
  Future<AccessGroupManagerRow?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<AccessGroupManagerRow>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [AccessGroupManagerRow]s in the list and returns the inserted rows.
  ///
  /// The returned [AccessGroupManagerRow]s will have their `id` fields set.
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
  Future<List<AccessGroupManagerRow>> insert(
    _is.DatabaseSession session,
    List<AccessGroupManagerRow> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<AccessGroupManagerRow>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [AccessGroupManagerRow] and returns the inserted row.
  ///
  /// The returned [AccessGroupManagerRow] will have its `id` field set.
  Future<AccessGroupManagerRow> insertRow(
    _is.DatabaseSession session,
    AccessGroupManagerRow row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<AccessGroupManagerRow>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [AccessGroupManagerRow]s in the list and returns the resulting rows.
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
  /// The returned [AccessGroupManagerRow]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<AccessGroupManagerRow>> upsert(
    _is.DatabaseSession session,
    List<AccessGroupManagerRow> rows, {
    required _is.ColumnSelections<AccessGroupManagerRowTable> conflictColumns,
    _is.ColumnSelections<AccessGroupManagerRowTable>? updateColumns,
    _is.WhereExpressionBuilder<AccessGroupManagerRowTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<AccessGroupManagerRow>(
      rows,
      conflictColumns: conflictColumns(AccessGroupManagerRow.t),
      updateColumns: updateColumns?.call(AccessGroupManagerRow.t),
      updateWhere: updateWhere?.call(AccessGroupManagerRow.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [AccessGroupManagerRow] and returns the resulting row.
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
  /// The returned [AccessGroupManagerRow] will have its `id` field set.
  Future<AccessGroupManagerRow?> upsertRow(
    _is.DatabaseSession session,
    AccessGroupManagerRow row, {
    required _is.ColumnSelections<AccessGroupManagerRowTable> conflictColumns,
    _is.ColumnSelections<AccessGroupManagerRowTable>? updateColumns,
    _is.WhereExpressionBuilder<AccessGroupManagerRowTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<AccessGroupManagerRow>(
      row,
      conflictColumns: conflictColumns(AccessGroupManagerRow.t),
      updateColumns: updateColumns?.call(AccessGroupManagerRow.t),
      updateWhere: updateWhere?.call(AccessGroupManagerRow.t),
      transaction: transaction,
    );
  }

  /// Updates all [AccessGroupManagerRow]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<AccessGroupManagerRow>> update(
    _is.DatabaseSession session,
    List<AccessGroupManagerRow> rows, {
    _is.ColumnSelections<AccessGroupManagerRowTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<AccessGroupManagerRow>(
      rows,
      columns: columns?.call(AccessGroupManagerRow.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [AccessGroupManagerRow]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<AccessGroupManagerRow> updateRow(
    _is.DatabaseSession session,
    AccessGroupManagerRow row, {
    _is.ColumnSelections<AccessGroupManagerRowTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<AccessGroupManagerRow>(
      row,
      columns: columns?.call(AccessGroupManagerRow.t),
      transaction: transaction,
    );
  }

  /// Updates a single [AccessGroupManagerRow] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<AccessGroupManagerRow?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<AccessGroupManagerRowUpdateTable>
    columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<AccessGroupManagerRow>(
      id,
      columnValues: columnValues(AccessGroupManagerRow.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [AccessGroupManagerRow]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<AccessGroupManagerRow>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<AccessGroupManagerRowUpdateTable>
    columnValues,
    required _is.WhereExpressionBuilder<AccessGroupManagerRowTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<AccessGroupManagerRowTable>? orderBy,
    _is.OrderByListBuilder<AccessGroupManagerRowTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<AccessGroupManagerRow>(
      columnValues: columnValues(AccessGroupManagerRow.t.updateTable),
      where: where(AccessGroupManagerRow.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(AccessGroupManagerRow.t),
      orderByList: orderByList?.call(AccessGroupManagerRow.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [AccessGroupManagerRow]s in the list and returns the deleted rows.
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
  Future<List<AccessGroupManagerRow>> delete(
    _is.DatabaseSession session,
    List<AccessGroupManagerRow> rows, {
    _is.OrderByBuilder<AccessGroupManagerRowTable>? orderBy,
    _is.OrderByListBuilder<AccessGroupManagerRowTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<AccessGroupManagerRow>(
      rows,
      orderBy: orderBy?.call(AccessGroupManagerRow.t),
      orderByList: orderByList?.call(AccessGroupManagerRow.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [AccessGroupManagerRow].
  Future<AccessGroupManagerRow> deleteRow(
    _is.DatabaseSession session,
    AccessGroupManagerRow row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<AccessGroupManagerRow>(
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
  Future<List<AccessGroupManagerRow>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<AccessGroupManagerRowTable> where,
    _is.OrderByBuilder<AccessGroupManagerRowTable>? orderBy,
    _is.OrderByListBuilder<AccessGroupManagerRowTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<AccessGroupManagerRow>(
      where: where(AccessGroupManagerRow.t),
      orderBy: orderBy?.call(AccessGroupManagerRow.t),
      orderByList: orderByList?.call(AccessGroupManagerRow.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<AccessGroupManagerRowTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<AccessGroupManagerRow>(
      where: where?.call(AccessGroupManagerRow.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [AccessGroupManagerRow] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<AccessGroupManagerRowTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<AccessGroupManagerRow>(
      where: where(AccessGroupManagerRow.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
