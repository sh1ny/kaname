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
import 'dart:typed_data' as _idt;

import 'package:serverpod/serverpod.dart' as _is;

/// Per-session key and submission fence. Never exported to the client.
abstract class GroupSessionRow
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  GroupSessionRow._({
    this.id,
    required this.sessionId,
    required this.secret,
    int? revision,
  }) : revision = revision ?? 0;

  factory GroupSessionRow({
    int? id,
    required int sessionId,
    required _idt.ByteData secret,
    int? revision,
  }) = _GroupSessionRowImpl;

  factory GroupSessionRow.fromJson(Map<String, dynamic> jsonSerialization) {
    return GroupSessionRow(
      id: jsonSerialization['id'] as int?,
      sessionId: jsonSerialization['sessionId'] as int,
      secret: _is.ByteDataJsonExtension.fromJson(jsonSerialization['secret']),
      revision: jsonSerialization['revision'] as int?,
    );
  }

  static final t = GroupSessionRowTable();

  static const db = GroupSessionRowRepository._();

  @override
  int? id;

  int sessionId;

  _idt.ByteData secret;

  int revision;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [GroupSessionRow]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  GroupSessionRow copyWith({
    int? id,
    int? sessionId,
    _idt.ByteData? secret,
    int? revision,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'GroupSessionRow',
      if (id != null) 'id': id,
      'sessionId': sessionId,
      'secret': secret.toJson(),
      'revision': revision,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static GroupSessionRowInclude include() {
    return GroupSessionRowInclude._();
  }

  static GroupSessionRowIncludeList includeList({
    _is.WhereExpressionBuilder<GroupSessionRowTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<GroupSessionRowTable>? orderBy,
    _is.OrderByListBuilder<GroupSessionRowTable>? orderByList,
    GroupSessionRowInclude? include,
  }) {
    return GroupSessionRowIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(GroupSessionRow.t),
      orderByList: orderByList?.call(GroupSessionRow.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _GroupSessionRowImpl extends GroupSessionRow {
  _GroupSessionRowImpl({
    int? id,
    required int sessionId,
    required _idt.ByteData secret,
    int? revision,
  }) : super._(
         id: id,
         sessionId: sessionId,
         secret: secret,
         revision: revision,
       );

  /// Returns a shallow copy of this [GroupSessionRow]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  GroupSessionRow copyWith({
    Object? id = _Undefined,
    int? sessionId,
    _idt.ByteData? secret,
    int? revision,
  }) {
    return GroupSessionRow(
      id: id is int? ? id : this.id,
      sessionId: sessionId ?? this.sessionId,
      secret: secret ?? this.secret.clone(),
      revision: revision ?? this.revision,
    );
  }
}

class GroupSessionRowUpdateTable extends _is.UpdateTable<GroupSessionRowTable> {
  GroupSessionRowUpdateTable(super.table);

  _is.ColumnValue<int, int> sessionId(int value) =>
      _is.ColumnValue(table.sessionId, value);

  _is.ColumnValue<_idt.ByteData, _idt.ByteData> secret(_idt.ByteData value) =>
      _is.ColumnValue(table.secret, value);

  _is.ColumnValue<int, int> revision(int value) =>
      _is.ColumnValue(table.revision, value);
}

class GroupSessionRowTable extends _is.Table<int?> {
  GroupSessionRowTable({super.tableRelation})
    : super(tableName: 'access_group_session') {
    updateTable = GroupSessionRowUpdateTable(this);
    sessionId = _is.ColumnInt('sessionId', this);
    secret = _is.ColumnByteData('secret', this);
    revision = _is.ColumnInt('revision', this, hasDefault: true);
  }

  late final GroupSessionRowUpdateTable updateTable;

  late final _is.ColumnInt sessionId;

  late final _is.ColumnByteData secret;

  late final _is.ColumnInt revision;

  @override
  List<_is.Column> get columns => [id, sessionId, secret, revision];
}

class GroupSessionRowInclude extends _is.IncludeObject {
  GroupSessionRowInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => GroupSessionRow.t;
}

class GroupSessionRowIncludeList extends _is.IncludeList {
  GroupSessionRowIncludeList._({
    _is.WhereExpressionBuilder<GroupSessionRowTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(GroupSessionRow.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => GroupSessionRow.t;
}

class GroupSessionRowRepository {
  const GroupSessionRowRepository._();

  /// Returns a list of [GroupSessionRow]s matching the given query parameters.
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
  Future<List<GroupSessionRow>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<GroupSessionRowTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<GroupSessionRowTable>? orderBy,
    _is.OrderByListBuilder<GroupSessionRowTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<GroupSessionRow>(
      where: where?.call(GroupSessionRow.t),
      orderBy: orderBy?.call(GroupSessionRow.t),
      orderByList: orderByList?.call(GroupSessionRow.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [GroupSessionRow]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `GroupSessionRow.t`.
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
  _ida.Stream<List<GroupSessionRow>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<GroupSessionRowTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<GroupSessionRowTable>? orderBy,
    _is.OrderByListBuilder<GroupSessionRowTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<GroupSessionRow>(
      where: where?.call(GroupSessionRow.t),
      orderBy: orderBy?.call(GroupSessionRow.t),
      orderByList: orderByList?.call(GroupSessionRow.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [GroupSessionRow] matching the given query parameters.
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
  Future<GroupSessionRow?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<GroupSessionRowTable>? where,
    int? offset,
    _is.OrderByBuilder<GroupSessionRowTable>? orderBy,
    _is.OrderByListBuilder<GroupSessionRowTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<GroupSessionRow>(
      where: where?.call(GroupSessionRow.t),
      orderBy: orderBy?.call(GroupSessionRow.t),
      orderByList: orderByList?.call(GroupSessionRow.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [GroupSessionRow] by its [id] or null if no such row exists.
  Future<GroupSessionRow?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<GroupSessionRow>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [GroupSessionRow]s in the list and returns the inserted rows.
  ///
  /// The returned [GroupSessionRow]s will have their `id` fields set.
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
  Future<List<GroupSessionRow>> insert(
    _is.DatabaseSession session,
    List<GroupSessionRow> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<GroupSessionRow>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [GroupSessionRow] and returns the inserted row.
  ///
  /// The returned [GroupSessionRow] will have its `id` field set.
  Future<GroupSessionRow> insertRow(
    _is.DatabaseSession session,
    GroupSessionRow row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<GroupSessionRow>(row, transaction: transaction);
  }

  /// Upserts all [GroupSessionRow]s in the list and returns the resulting rows.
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
  /// The returned [GroupSessionRow]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<GroupSessionRow>> upsert(
    _is.DatabaseSession session,
    List<GroupSessionRow> rows, {
    required _is.ColumnSelections<GroupSessionRowTable> conflictColumns,
    _is.ColumnSelections<GroupSessionRowTable>? updateColumns,
    _is.WhereExpressionBuilder<GroupSessionRowTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<GroupSessionRow>(
      rows,
      conflictColumns: conflictColumns(GroupSessionRow.t),
      updateColumns: updateColumns?.call(GroupSessionRow.t),
      updateWhere: updateWhere?.call(GroupSessionRow.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [GroupSessionRow] and returns the resulting row.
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
  /// The returned [GroupSessionRow] will have its `id` field set.
  Future<GroupSessionRow?> upsertRow(
    _is.DatabaseSession session,
    GroupSessionRow row, {
    required _is.ColumnSelections<GroupSessionRowTable> conflictColumns,
    _is.ColumnSelections<GroupSessionRowTable>? updateColumns,
    _is.WhereExpressionBuilder<GroupSessionRowTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<GroupSessionRow>(
      row,
      conflictColumns: conflictColumns(GroupSessionRow.t),
      updateColumns: updateColumns?.call(GroupSessionRow.t),
      updateWhere: updateWhere?.call(GroupSessionRow.t),
      transaction: transaction,
    );
  }

  /// Updates all [GroupSessionRow]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<GroupSessionRow>> update(
    _is.DatabaseSession session,
    List<GroupSessionRow> rows, {
    _is.ColumnSelections<GroupSessionRowTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<GroupSessionRow>(
      rows,
      columns: columns?.call(GroupSessionRow.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [GroupSessionRow]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<GroupSessionRow> updateRow(
    _is.DatabaseSession session,
    GroupSessionRow row, {
    _is.ColumnSelections<GroupSessionRowTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<GroupSessionRow>(
      row,
      columns: columns?.call(GroupSessionRow.t),
      transaction: transaction,
    );
  }

  /// Updates a single [GroupSessionRow] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<GroupSessionRow?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<GroupSessionRowUpdateTable>
    columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<GroupSessionRow>(
      id,
      columnValues: columnValues(GroupSessionRow.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [GroupSessionRow]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<GroupSessionRow>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<GroupSessionRowUpdateTable>
    columnValues,
    required _is.WhereExpressionBuilder<GroupSessionRowTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<GroupSessionRowTable>? orderBy,
    _is.OrderByListBuilder<GroupSessionRowTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<GroupSessionRow>(
      columnValues: columnValues(GroupSessionRow.t.updateTable),
      where: where(GroupSessionRow.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(GroupSessionRow.t),
      orderByList: orderByList?.call(GroupSessionRow.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [GroupSessionRow]s in the list and returns the deleted rows.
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
  Future<List<GroupSessionRow>> delete(
    _is.DatabaseSession session,
    List<GroupSessionRow> rows, {
    _is.OrderByBuilder<GroupSessionRowTable>? orderBy,
    _is.OrderByListBuilder<GroupSessionRowTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<GroupSessionRow>(
      rows,
      orderBy: orderBy?.call(GroupSessionRow.t),
      orderByList: orderByList?.call(GroupSessionRow.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [GroupSessionRow].
  Future<GroupSessionRow> deleteRow(
    _is.DatabaseSession session,
    GroupSessionRow row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<GroupSessionRow>(row, transaction: transaction);
  }

  /// Deletes all rows matching the [where] expression.
  ///
  /// To specify the order of the returned rows use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// If [noReturn] is set to `true`, the deleted rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<GroupSessionRow>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<GroupSessionRowTable> where,
    _is.OrderByBuilder<GroupSessionRowTable>? orderBy,
    _is.OrderByListBuilder<GroupSessionRowTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<GroupSessionRow>(
      where: where(GroupSessionRow.t),
      orderBy: orderBy?.call(GroupSessionRow.t),
      orderByList: orderByList?.call(GroupSessionRow.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<GroupSessionRowTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<GroupSessionRow>(
      where: where?.call(GroupSessionRow.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [GroupSessionRow] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<GroupSessionRowTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<GroupSessionRow>(
      where: where(GroupSessionRow.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
