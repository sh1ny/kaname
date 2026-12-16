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

/// An install-local manual access group or the permanent Administrators row.
abstract class AccessGroupRow
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  AccessGroupRow._({
    this.id,
    required this.label,
    this.systemKey,
    this.archivedAt,
    this.creationDigest,
  });

  factory AccessGroupRow({
    int? id,
    required String label,
    String? systemKey,
    DateTime? archivedAt,
    String? creationDigest,
  }) = _AccessGroupRowImpl;

  factory AccessGroupRow.fromJson(Map<String, dynamic> jsonSerialization) {
    return AccessGroupRow(
      id: jsonSerialization['id'] as int?,
      label: jsonSerialization['label'] as String,
      systemKey: jsonSerialization['systemKey'] as String?,
      archivedAt: jsonSerialization['archivedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['archivedAt']),
      creationDigest: jsonSerialization['creationDigest'] as String?,
    );
  }

  static final t = AccessGroupRowTable();

  static const db = AccessGroupRowRepository._();

  @override
  int? id;

  String label;

  String? systemKey;

  DateTime? archivedAt;

  /// Locates one creation after a lost reply, even after a rename.
  String? creationDigest;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [AccessGroupRow]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  AccessGroupRow copyWith({
    int? id,
    String? label,
    String? systemKey,
    DateTime? archivedAt = const _is.$UndefinedDateTime(),
    String? creationDigest,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'AccessGroupRow',
      if (id != null) 'id': id,
      'label': label,
      if (systemKey != null) 'systemKey': systemKey,
      if (archivedAt != null) 'archivedAt': archivedAt?.toJson(),
      if (creationDigest != null) 'creationDigest': creationDigest,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static AccessGroupRowInclude include() {
    return AccessGroupRowInclude._();
  }

  static AccessGroupRowIncludeList includeList({
    _is.WhereExpressionBuilder<AccessGroupRowTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<AccessGroupRowTable>? orderBy,
    _is.OrderByListBuilder<AccessGroupRowTable>? orderByList,
    AccessGroupRowInclude? include,
  }) {
    return AccessGroupRowIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(AccessGroupRow.t),
      orderByList: orderByList?.call(AccessGroupRow.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _AccessGroupRowImpl extends AccessGroupRow {
  _AccessGroupRowImpl({
    int? id,
    required String label,
    String? systemKey,
    DateTime? archivedAt,
    String? creationDigest,
  }) : super._(
         id: id,
         label: label,
         systemKey: systemKey,
         archivedAt: archivedAt,
         creationDigest: creationDigest,
       );

  /// Returns a shallow copy of this [AccessGroupRow]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  AccessGroupRow copyWith({
    Object? id = _Undefined,
    String? label,
    Object? systemKey = _Undefined,
    DateTime? archivedAt = const _is.$UndefinedDateTime(),
    Object? creationDigest = _Undefined,
  }) {
    return AccessGroupRow(
      id: id is int? ? id : this.id,
      label: label ?? this.label,
      systemKey: systemKey is String? ? systemKey : this.systemKey,
      archivedAt: archivedAt is _is.UndefinedSentinel
          ? this.archivedAt
          : archivedAt,
      creationDigest: creationDigest is String?
          ? creationDigest
          : this.creationDigest,
    );
  }
}

class AccessGroupRowUpdateTable extends _is.UpdateTable<AccessGroupRowTable> {
  AccessGroupRowUpdateTable(super.table);

  _is.ColumnValue<String, String> label(String value) =>
      _is.ColumnValue(table.label, value);

  _is.ColumnValue<String, String> systemKey(String? value) =>
      _is.ColumnValue(table.systemKey, value);

  _is.ColumnValue<DateTime, DateTime> archivedAt(DateTime? value) =>
      _is.ColumnValue(table.archivedAt, value);

  _is.ColumnValue<String, String> creationDigest(String? value) =>
      _is.ColumnValue(table.creationDigest, value);
}

class AccessGroupRowTable extends _is.Table<int?> {
  AccessGroupRowTable({super.tableRelation})
    : super(tableName: 'access_group') {
    updateTable = AccessGroupRowUpdateTable(this);
    label = _is.ColumnString('label', this);
    systemKey = _is.ColumnString('systemKey', this);
    archivedAt = _is.ColumnDateTime('archivedAt', this);
    creationDigest = _is.ColumnString('creationDigest', this);
  }

  late final AccessGroupRowUpdateTable updateTable;

  late final _is.ColumnString label;

  late final _is.ColumnString systemKey;

  late final _is.ColumnDateTime archivedAt;

  /// Locates one creation after a lost reply, even after a rename.
  late final _is.ColumnString creationDigest;

  @override
  List<_is.Column> get columns => [
    id,
    label,
    systemKey,
    archivedAt,
    creationDigest,
  ];
}

class AccessGroupRowInclude extends _is.IncludeObject {
  AccessGroupRowInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => AccessGroupRow.t;
}

class AccessGroupRowIncludeList extends _is.IncludeList {
  AccessGroupRowIncludeList._({
    _is.WhereExpressionBuilder<AccessGroupRowTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(AccessGroupRow.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => AccessGroupRow.t;
}

class AccessGroupRowRepository {
  const AccessGroupRowRepository._();

  /// Returns a list of [AccessGroupRow]s matching the given query parameters.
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
  Future<List<AccessGroupRow>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<AccessGroupRowTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<AccessGroupRowTable>? orderBy,
    _is.OrderByListBuilder<AccessGroupRowTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<AccessGroupRow>(
      where: where?.call(AccessGroupRow.t),
      orderBy: orderBy?.call(AccessGroupRow.t),
      orderByList: orderByList?.call(AccessGroupRow.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [AccessGroupRow]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `AccessGroupRow.t`.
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
  _ida.Stream<List<AccessGroupRow>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<AccessGroupRowTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<AccessGroupRowTable>? orderBy,
    _is.OrderByListBuilder<AccessGroupRowTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<AccessGroupRow>(
      where: where?.call(AccessGroupRow.t),
      orderBy: orderBy?.call(AccessGroupRow.t),
      orderByList: orderByList?.call(AccessGroupRow.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [AccessGroupRow] matching the given query parameters.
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
  Future<AccessGroupRow?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<AccessGroupRowTable>? where,
    int? offset,
    _is.OrderByBuilder<AccessGroupRowTable>? orderBy,
    _is.OrderByListBuilder<AccessGroupRowTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<AccessGroupRow>(
      where: where?.call(AccessGroupRow.t),
      orderBy: orderBy?.call(AccessGroupRow.t),
      orderByList: orderByList?.call(AccessGroupRow.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [AccessGroupRow] by its [id] or null if no such row exists.
  Future<AccessGroupRow?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<AccessGroupRow>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [AccessGroupRow]s in the list and returns the inserted rows.
  ///
  /// The returned [AccessGroupRow]s will have their `id` fields set.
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
  Future<List<AccessGroupRow>> insert(
    _is.DatabaseSession session,
    List<AccessGroupRow> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<AccessGroupRow>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [AccessGroupRow] and returns the inserted row.
  ///
  /// The returned [AccessGroupRow] will have its `id` field set.
  Future<AccessGroupRow> insertRow(
    _is.DatabaseSession session,
    AccessGroupRow row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<AccessGroupRow>(row, transaction: transaction);
  }

  /// Upserts all [AccessGroupRow]s in the list and returns the resulting rows.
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
  /// The returned [AccessGroupRow]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<AccessGroupRow>> upsert(
    _is.DatabaseSession session,
    List<AccessGroupRow> rows, {
    required _is.ColumnSelections<AccessGroupRowTable> conflictColumns,
    _is.ColumnSelections<AccessGroupRowTable>? updateColumns,
    _is.WhereExpressionBuilder<AccessGroupRowTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<AccessGroupRow>(
      rows,
      conflictColumns: conflictColumns(AccessGroupRow.t),
      updateColumns: updateColumns?.call(AccessGroupRow.t),
      updateWhere: updateWhere?.call(AccessGroupRow.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [AccessGroupRow] and returns the resulting row.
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
  /// The returned [AccessGroupRow] will have its `id` field set.
  Future<AccessGroupRow?> upsertRow(
    _is.DatabaseSession session,
    AccessGroupRow row, {
    required _is.ColumnSelections<AccessGroupRowTable> conflictColumns,
    _is.ColumnSelections<AccessGroupRowTable>? updateColumns,
    _is.WhereExpressionBuilder<AccessGroupRowTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<AccessGroupRow>(
      row,
      conflictColumns: conflictColumns(AccessGroupRow.t),
      updateColumns: updateColumns?.call(AccessGroupRow.t),
      updateWhere: updateWhere?.call(AccessGroupRow.t),
      transaction: transaction,
    );
  }

  /// Updates all [AccessGroupRow]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<AccessGroupRow>> update(
    _is.DatabaseSession session,
    List<AccessGroupRow> rows, {
    _is.ColumnSelections<AccessGroupRowTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<AccessGroupRow>(
      rows,
      columns: columns?.call(AccessGroupRow.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [AccessGroupRow]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<AccessGroupRow> updateRow(
    _is.DatabaseSession session,
    AccessGroupRow row, {
    _is.ColumnSelections<AccessGroupRowTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<AccessGroupRow>(
      row,
      columns: columns?.call(AccessGroupRow.t),
      transaction: transaction,
    );
  }

  /// Updates a single [AccessGroupRow] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<AccessGroupRow?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<AccessGroupRowUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<AccessGroupRow>(
      id,
      columnValues: columnValues(AccessGroupRow.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [AccessGroupRow]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<AccessGroupRow>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<AccessGroupRowUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<AccessGroupRowTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<AccessGroupRowTable>? orderBy,
    _is.OrderByListBuilder<AccessGroupRowTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<AccessGroupRow>(
      columnValues: columnValues(AccessGroupRow.t.updateTable),
      where: where(AccessGroupRow.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(AccessGroupRow.t),
      orderByList: orderByList?.call(AccessGroupRow.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [AccessGroupRow]s in the list and returns the deleted rows.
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
  Future<List<AccessGroupRow>> delete(
    _is.DatabaseSession session,
    List<AccessGroupRow> rows, {
    _is.OrderByBuilder<AccessGroupRowTable>? orderBy,
    _is.OrderByListBuilder<AccessGroupRowTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<AccessGroupRow>(
      rows,
      orderBy: orderBy?.call(AccessGroupRow.t),
      orderByList: orderByList?.call(AccessGroupRow.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [AccessGroupRow].
  Future<AccessGroupRow> deleteRow(
    _is.DatabaseSession session,
    AccessGroupRow row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<AccessGroupRow>(row, transaction: transaction);
  }

  /// Deletes all rows matching the [where] expression.
  ///
  /// To specify the order of the returned rows use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// If [noReturn] is set to `true`, the deleted rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<AccessGroupRow>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<AccessGroupRowTable> where,
    _is.OrderByBuilder<AccessGroupRowTable>? orderBy,
    _is.OrderByListBuilder<AccessGroupRowTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<AccessGroupRow>(
      where: where(AccessGroupRow.t),
      orderBy: orderBy?.call(AccessGroupRow.t),
      orderByList: orderByList?.call(AccessGroupRow.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<AccessGroupRowTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<AccessGroupRow>(
      where: where?.call(AccessGroupRow.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [AccessGroupRow] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<AccessGroupRowTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<AccessGroupRow>(
      where: where(AccessGroupRow.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
