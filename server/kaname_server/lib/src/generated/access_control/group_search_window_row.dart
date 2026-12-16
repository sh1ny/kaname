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

import 'package:kaname_server/src/generated/protocol.dart' as _iwxagaxh;
import 'package:serverpod/serverpod.dart' as _is;

/// Admission instants only, shared by every session on one account.
abstract class GroupSearchWindowRow
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  GroupSearchWindowRow._({
    this.id,
    required this.accountId,
    required this.admitted,
    required this.lastSearch,
  });

  factory GroupSearchWindowRow({
    int? id,
    required int accountId,
    required List<int> admitted,
    required DateTime lastSearch,
  }) = _GroupSearchWindowRowImpl;

  factory GroupSearchWindowRow.fromJson(
    Map<String, dynamic> jsonSerialization,
  ) {
    return GroupSearchWindowRow(
      id: jsonSerialization['id'] as int?,
      accountId: jsonSerialization['accountId'] as int,
      admitted: _iwxagaxh.Protocol().deserialize<List<int>>(
        jsonSerialization['admitted'],
      ),
      lastSearch: _is.DateTimeJsonExtension.fromJson(
        jsonSerialization['lastSearch'],
      ),
    );
  }

  static final t = GroupSearchWindowRowTable();

  static const db = GroupSearchWindowRowRepository._();

  @override
  int? id;

  int accountId;

  List<int> admitted;

  DateTime lastSearch;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [GroupSearchWindowRow]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  GroupSearchWindowRow copyWith({
    int? id,
    int? accountId,
    List<int>? admitted,
    DateTime? lastSearch,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'GroupSearchWindowRow',
      if (id != null) 'id': id,
      'accountId': accountId,
      'admitted': admitted.toJson(),
      'lastSearch': lastSearch.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static GroupSearchWindowRowInclude include() {
    return GroupSearchWindowRowInclude._();
  }

  static GroupSearchWindowRowIncludeList includeList({
    _is.WhereExpressionBuilder<GroupSearchWindowRowTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<GroupSearchWindowRowTable>? orderBy,
    _is.OrderByListBuilder<GroupSearchWindowRowTable>? orderByList,
    GroupSearchWindowRowInclude? include,
  }) {
    return GroupSearchWindowRowIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(GroupSearchWindowRow.t),
      orderByList: orderByList?.call(GroupSearchWindowRow.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _GroupSearchWindowRowImpl extends GroupSearchWindowRow {
  _GroupSearchWindowRowImpl({
    int? id,
    required int accountId,
    required List<int> admitted,
    required DateTime lastSearch,
  }) : super._(
         id: id,
         accountId: accountId,
         admitted: admitted,
         lastSearch: lastSearch,
       );

  /// Returns a shallow copy of this [GroupSearchWindowRow]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  GroupSearchWindowRow copyWith({
    Object? id = _Undefined,
    int? accountId,
    List<int>? admitted,
    DateTime? lastSearch,
  }) {
    return GroupSearchWindowRow(
      id: id is int? ? id : this.id,
      accountId: accountId ?? this.accountId,
      admitted: admitted ?? this.admitted.map((e0) => e0).toList(),
      lastSearch: lastSearch ?? this.lastSearch,
    );
  }
}

class GroupSearchWindowRowUpdateTable
    extends _is.UpdateTable<GroupSearchWindowRowTable> {
  GroupSearchWindowRowUpdateTable(super.table);

  _is.ColumnValue<int, int> accountId(int value) =>
      _is.ColumnValue(table.accountId, value);

  _is.ColumnValue<List<int>, List<int>> admitted(List<int> value) =>
      _is.ColumnValue(table.admitted, value);

  _is.ColumnValue<DateTime, DateTime> lastSearch(DateTime value) =>
      _is.ColumnValue(table.lastSearch, value);
}

class GroupSearchWindowRowTable extends _is.Table<int?> {
  GroupSearchWindowRowTable({super.tableRelation})
    : super(tableName: 'access_group_search_window') {
    updateTable = GroupSearchWindowRowUpdateTable(this);
    accountId = _is.ColumnInt('accountId', this);
    admitted = _is.ColumnSerializable<List<int>>('admitted', this);
    lastSearch = _is.ColumnDateTime('lastSearch', this);
  }

  late final GroupSearchWindowRowUpdateTable updateTable;

  late final _is.ColumnInt accountId;

  late final _is.ColumnSerializable<List<int>> admitted;

  late final _is.ColumnDateTime lastSearch;

  @override
  List<_is.Column> get columns => [id, accountId, admitted, lastSearch];
}

class GroupSearchWindowRowInclude extends _is.IncludeObject {
  GroupSearchWindowRowInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => GroupSearchWindowRow.t;
}

class GroupSearchWindowRowIncludeList extends _is.IncludeList {
  GroupSearchWindowRowIncludeList._({
    _is.WhereExpressionBuilder<GroupSearchWindowRowTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(GroupSearchWindowRow.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => GroupSearchWindowRow.t;
}

class GroupSearchWindowRowRepository {
  const GroupSearchWindowRowRepository._();

  /// Returns a list of [GroupSearchWindowRow]s matching the given query parameters.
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
  Future<List<GroupSearchWindowRow>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<GroupSearchWindowRowTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<GroupSearchWindowRowTable>? orderBy,
    _is.OrderByListBuilder<GroupSearchWindowRowTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<GroupSearchWindowRow>(
      where: where?.call(GroupSearchWindowRow.t),
      orderBy: orderBy?.call(GroupSearchWindowRow.t),
      orderByList: orderByList?.call(GroupSearchWindowRow.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [GroupSearchWindowRow]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `GroupSearchWindowRow.t`.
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
  _ida.Stream<List<GroupSearchWindowRow>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<GroupSearchWindowRowTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<GroupSearchWindowRowTable>? orderBy,
    _is.OrderByListBuilder<GroupSearchWindowRowTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<GroupSearchWindowRow>(
      where: where?.call(GroupSearchWindowRow.t),
      orderBy: orderBy?.call(GroupSearchWindowRow.t),
      orderByList: orderByList?.call(GroupSearchWindowRow.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [GroupSearchWindowRow] matching the given query parameters.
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
  Future<GroupSearchWindowRow?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<GroupSearchWindowRowTable>? where,
    int? offset,
    _is.OrderByBuilder<GroupSearchWindowRowTable>? orderBy,
    _is.OrderByListBuilder<GroupSearchWindowRowTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<GroupSearchWindowRow>(
      where: where?.call(GroupSearchWindowRow.t),
      orderBy: orderBy?.call(GroupSearchWindowRow.t),
      orderByList: orderByList?.call(GroupSearchWindowRow.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [GroupSearchWindowRow] by its [id] or null if no such row exists.
  Future<GroupSearchWindowRow?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<GroupSearchWindowRow>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [GroupSearchWindowRow]s in the list and returns the inserted rows.
  ///
  /// The returned [GroupSearchWindowRow]s will have their `id` fields set.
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
  Future<List<GroupSearchWindowRow>> insert(
    _is.DatabaseSession session,
    List<GroupSearchWindowRow> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<GroupSearchWindowRow>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [GroupSearchWindowRow] and returns the inserted row.
  ///
  /// The returned [GroupSearchWindowRow] will have its `id` field set.
  Future<GroupSearchWindowRow> insertRow(
    _is.DatabaseSession session,
    GroupSearchWindowRow row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<GroupSearchWindowRow>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [GroupSearchWindowRow]s in the list and returns the resulting rows.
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
  /// The returned [GroupSearchWindowRow]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<GroupSearchWindowRow>> upsert(
    _is.DatabaseSession session,
    List<GroupSearchWindowRow> rows, {
    required _is.ColumnSelections<GroupSearchWindowRowTable> conflictColumns,
    _is.ColumnSelections<GroupSearchWindowRowTable>? updateColumns,
    _is.WhereExpressionBuilder<GroupSearchWindowRowTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<GroupSearchWindowRow>(
      rows,
      conflictColumns: conflictColumns(GroupSearchWindowRow.t),
      updateColumns: updateColumns?.call(GroupSearchWindowRow.t),
      updateWhere: updateWhere?.call(GroupSearchWindowRow.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [GroupSearchWindowRow] and returns the resulting row.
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
  /// The returned [GroupSearchWindowRow] will have its `id` field set.
  Future<GroupSearchWindowRow?> upsertRow(
    _is.DatabaseSession session,
    GroupSearchWindowRow row, {
    required _is.ColumnSelections<GroupSearchWindowRowTable> conflictColumns,
    _is.ColumnSelections<GroupSearchWindowRowTable>? updateColumns,
    _is.WhereExpressionBuilder<GroupSearchWindowRowTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<GroupSearchWindowRow>(
      row,
      conflictColumns: conflictColumns(GroupSearchWindowRow.t),
      updateColumns: updateColumns?.call(GroupSearchWindowRow.t),
      updateWhere: updateWhere?.call(GroupSearchWindowRow.t),
      transaction: transaction,
    );
  }

  /// Updates all [GroupSearchWindowRow]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<GroupSearchWindowRow>> update(
    _is.DatabaseSession session,
    List<GroupSearchWindowRow> rows, {
    _is.ColumnSelections<GroupSearchWindowRowTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<GroupSearchWindowRow>(
      rows,
      columns: columns?.call(GroupSearchWindowRow.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [GroupSearchWindowRow]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<GroupSearchWindowRow> updateRow(
    _is.DatabaseSession session,
    GroupSearchWindowRow row, {
    _is.ColumnSelections<GroupSearchWindowRowTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<GroupSearchWindowRow>(
      row,
      columns: columns?.call(GroupSearchWindowRow.t),
      transaction: transaction,
    );
  }

  /// Updates a single [GroupSearchWindowRow] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<GroupSearchWindowRow?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<GroupSearchWindowRowUpdateTable>
    columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<GroupSearchWindowRow>(
      id,
      columnValues: columnValues(GroupSearchWindowRow.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [GroupSearchWindowRow]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<GroupSearchWindowRow>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<GroupSearchWindowRowUpdateTable>
    columnValues,
    required _is.WhereExpressionBuilder<GroupSearchWindowRowTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<GroupSearchWindowRowTable>? orderBy,
    _is.OrderByListBuilder<GroupSearchWindowRowTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<GroupSearchWindowRow>(
      columnValues: columnValues(GroupSearchWindowRow.t.updateTable),
      where: where(GroupSearchWindowRow.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(GroupSearchWindowRow.t),
      orderByList: orderByList?.call(GroupSearchWindowRow.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [GroupSearchWindowRow]s in the list and returns the deleted rows.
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
  Future<List<GroupSearchWindowRow>> delete(
    _is.DatabaseSession session,
    List<GroupSearchWindowRow> rows, {
    _is.OrderByBuilder<GroupSearchWindowRowTable>? orderBy,
    _is.OrderByListBuilder<GroupSearchWindowRowTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<GroupSearchWindowRow>(
      rows,
      orderBy: orderBy?.call(GroupSearchWindowRow.t),
      orderByList: orderByList?.call(GroupSearchWindowRow.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [GroupSearchWindowRow].
  Future<GroupSearchWindowRow> deleteRow(
    _is.DatabaseSession session,
    GroupSearchWindowRow row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<GroupSearchWindowRow>(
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
  Future<List<GroupSearchWindowRow>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<GroupSearchWindowRowTable> where,
    _is.OrderByBuilder<GroupSearchWindowRowTable>? orderBy,
    _is.OrderByListBuilder<GroupSearchWindowRowTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<GroupSearchWindowRow>(
      where: where(GroupSearchWindowRow.t),
      orderBy: orderBy?.call(GroupSearchWindowRow.t),
      orderByList: orderByList?.call(GroupSearchWindowRow.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<GroupSearchWindowRowTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<GroupSearchWindowRow>(
      where: where?.call(GroupSearchWindowRow.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [GroupSearchWindowRow] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<GroupSearchWindowRowTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<GroupSearchWindowRow>(
      where: where(GroupSearchWindowRow.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
