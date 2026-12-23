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

import '../sharing/sharing_policy_source.dart' as _ikztqotk;
import '../sharing/sharing_rule.dart' as _i37ne8bs;

/// One saved version of the sharing policy; never changed or deleted.
///
/// The highest version is the current policy. It holds no person: who saved
/// it is not stored.
abstract class SharingPolicyVersionRow
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  SharingPolicyVersionRow._({
    this.id,
    required this.version,
    required this.createdAt,
    required this.source,
    required this.esiRevision,
    required this.rules,
  });

  factory SharingPolicyVersionRow({
    int? id,
    required int version,
    required DateTime createdAt,
    required _ikztqotk.SharingPolicySource source,
    required int esiRevision,
    required List<_i37ne8bs.SharingRule> rules,
  }) = _SharingPolicyVersionRowImpl;

  factory SharingPolicyVersionRow.fromJson(
    Map<String, dynamic> jsonSerialization,
  ) {
    return SharingPolicyVersionRow(
      id: jsonSerialization['id'] as int?,
      version: jsonSerialization['version'] as int,
      createdAt: _is.DateTimeJsonExtension.fromJson(
        jsonSerialization['createdAt'],
      ),
      source: _ikztqotk.SharingPolicySource.fromJson(
        (jsonSerialization['source'] as String),
      ),
      esiRevision: jsonSerialization['esiRevision'] as int,
      rules: _iwxagaxh.Protocol().deserialize<List<_i37ne8bs.SharingRule>>(
        jsonSerialization['rules'],
      ),
    );
  }

  static final t = SharingPolicyVersionRowTable();

  static const db = SharingPolicyVersionRowRepository._();

  @override
  int? id;

  int version;

  DateTime createdAt;

  _ikztqotk.SharingPolicySource source;

  /// The revision that EVE permissions are bound to, copied from version to
  /// version.
  int esiRevision;

  List<_i37ne8bs.SharingRule> rules;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [SharingPolicyVersionRow]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  SharingPolicyVersionRow copyWith({
    int? id,
    int? version,
    DateTime? createdAt,
    _ikztqotk.SharingPolicySource? source,
    int? esiRevision,
    List<_i37ne8bs.SharingRule>? rules,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'SharingPolicyVersionRow',
      if (id != null) 'id': id,
      'version': version,
      'createdAt': createdAt.toJson(),
      'source': source.toJson(),
      'esiRevision': esiRevision,
      'rules': rules.toJson(valueToJson: (v) => v.toJson()),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static SharingPolicyVersionRowInclude include() {
    return SharingPolicyVersionRowInclude._();
  }

  static SharingPolicyVersionRowIncludeList includeList({
    _is.WhereExpressionBuilder<SharingPolicyVersionRowTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<SharingPolicyVersionRowTable>? orderBy,
    _is.OrderByListBuilder<SharingPolicyVersionRowTable>? orderByList,
    SharingPolicyVersionRowInclude? include,
  }) {
    return SharingPolicyVersionRowIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(SharingPolicyVersionRow.t),
      orderByList: orderByList?.call(SharingPolicyVersionRow.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _SharingPolicyVersionRowImpl extends SharingPolicyVersionRow {
  _SharingPolicyVersionRowImpl({
    int? id,
    required int version,
    required DateTime createdAt,
    required _ikztqotk.SharingPolicySource source,
    required int esiRevision,
    required List<_i37ne8bs.SharingRule> rules,
  }) : super._(
         id: id,
         version: version,
         createdAt: createdAt,
         source: source,
         esiRevision: esiRevision,
         rules: rules,
       );

  /// Returns a shallow copy of this [SharingPolicyVersionRow]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  SharingPolicyVersionRow copyWith({
    Object? id = _Undefined,
    int? version,
    DateTime? createdAt,
    _ikztqotk.SharingPolicySource? source,
    int? esiRevision,
    List<_i37ne8bs.SharingRule>? rules,
  }) {
    return SharingPolicyVersionRow(
      id: id is int? ? id : this.id,
      version: version ?? this.version,
      createdAt: createdAt ?? this.createdAt,
      source: source ?? this.source,
      esiRevision: esiRevision ?? this.esiRevision,
      rules: rules ?? this.rules.map((e0) => e0.copyWith()).toList(),
    );
  }
}

class SharingPolicyVersionRowUpdateTable
    extends _is.UpdateTable<SharingPolicyVersionRowTable> {
  SharingPolicyVersionRowUpdateTable(super.table);

  _is.ColumnValue<int, int> version(int value) =>
      _is.ColumnValue(table.version, value);

  _is.ColumnValue<DateTime, DateTime> createdAt(DateTime value) =>
      _is.ColumnValue(table.createdAt, value);

  _is.ColumnValue<_ikztqotk.SharingPolicySource, _ikztqotk.SharingPolicySource>
  source(_ikztqotk.SharingPolicySource value) =>
      _is.ColumnValue(table.source, value);

  _is.ColumnValue<int, int> esiRevision(int value) =>
      _is.ColumnValue(table.esiRevision, value);

  _is.ColumnValue<List<_i37ne8bs.SharingRule>, List<_i37ne8bs.SharingRule>>
  rules(List<_i37ne8bs.SharingRule> value) =>
      _is.ColumnValue(table.rules, value);
}

class SharingPolicyVersionRowTable extends _is.Table<int?> {
  SharingPolicyVersionRowTable({super.tableRelation})
    : super(tableName: 'sharing_policy_version') {
    updateTable = SharingPolicyVersionRowUpdateTable(this);
    version = _is.ColumnInt('version', this);
    createdAt = _is.ColumnDateTime('createdAt', this);
    source = _is.ColumnEnum('source', this, _is.EnumSerialization.byName);
    esiRevision = _is.ColumnInt('esiRevision', this);
    rules = _is.ColumnSerializable<List<_i37ne8bs.SharingRule>>('rules', this);
  }

  late final SharingPolicyVersionRowUpdateTable updateTable;

  late final _is.ColumnInt version;

  late final _is.ColumnDateTime createdAt;

  late final _is.ColumnEnum<_ikztqotk.SharingPolicySource> source;

  /// The revision that EVE permissions are bound to, copied from version to
  /// version.
  late final _is.ColumnInt esiRevision;

  late final _is.ColumnSerializable<List<_i37ne8bs.SharingRule>> rules;

  @override
  List<_is.Column> get columns => [
    id,
    version,
    createdAt,
    source,
    esiRevision,
    rules,
  ];
}

class SharingPolicyVersionRowInclude extends _is.IncludeObject {
  SharingPolicyVersionRowInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => SharingPolicyVersionRow.t;
}

class SharingPolicyVersionRowIncludeList extends _is.IncludeList {
  SharingPolicyVersionRowIncludeList._({
    _is.WhereExpressionBuilder<SharingPolicyVersionRowTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(SharingPolicyVersionRow.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => SharingPolicyVersionRow.t;
}

class SharingPolicyVersionRowRepository {
  const SharingPolicyVersionRowRepository._();

  /// Returns a list of [SharingPolicyVersionRow]s matching the given query parameters.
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
  Future<List<SharingPolicyVersionRow>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<SharingPolicyVersionRowTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<SharingPolicyVersionRowTable>? orderBy,
    _is.OrderByListBuilder<SharingPolicyVersionRowTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<SharingPolicyVersionRow>(
      where: where?.call(SharingPolicyVersionRow.t),
      orderBy: orderBy?.call(SharingPolicyVersionRow.t),
      orderByList: orderByList?.call(SharingPolicyVersionRow.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [SharingPolicyVersionRow]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `SharingPolicyVersionRow.t`.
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
  _ida.Stream<List<SharingPolicyVersionRow>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<SharingPolicyVersionRowTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<SharingPolicyVersionRowTable>? orderBy,
    _is.OrderByListBuilder<SharingPolicyVersionRowTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<SharingPolicyVersionRow>(
      where: where?.call(SharingPolicyVersionRow.t),
      orderBy: orderBy?.call(SharingPolicyVersionRow.t),
      orderByList: orderByList?.call(SharingPolicyVersionRow.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [SharingPolicyVersionRow] matching the given query parameters.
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
  Future<SharingPolicyVersionRow?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<SharingPolicyVersionRowTable>? where,
    int? offset,
    _is.OrderByBuilder<SharingPolicyVersionRowTable>? orderBy,
    _is.OrderByListBuilder<SharingPolicyVersionRowTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<SharingPolicyVersionRow>(
      where: where?.call(SharingPolicyVersionRow.t),
      orderBy: orderBy?.call(SharingPolicyVersionRow.t),
      orderByList: orderByList?.call(SharingPolicyVersionRow.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [SharingPolicyVersionRow] by its [id] or null if no such row exists.
  Future<SharingPolicyVersionRow?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<SharingPolicyVersionRow>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [SharingPolicyVersionRow]s in the list and returns the inserted rows.
  ///
  /// The returned [SharingPolicyVersionRow]s will have their `id` fields set.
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
  Future<List<SharingPolicyVersionRow>> insert(
    _is.DatabaseSession session,
    List<SharingPolicyVersionRow> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<SharingPolicyVersionRow>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [SharingPolicyVersionRow] and returns the inserted row.
  ///
  /// The returned [SharingPolicyVersionRow] will have its `id` field set.
  Future<SharingPolicyVersionRow> insertRow(
    _is.DatabaseSession session,
    SharingPolicyVersionRow row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<SharingPolicyVersionRow>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [SharingPolicyVersionRow]s in the list and returns the resulting rows.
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
  /// The returned [SharingPolicyVersionRow]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<SharingPolicyVersionRow>> upsert(
    _is.DatabaseSession session,
    List<SharingPolicyVersionRow> rows, {
    required _is.ColumnSelections<SharingPolicyVersionRowTable> conflictColumns,
    _is.ColumnSelections<SharingPolicyVersionRowTable>? updateColumns,
    _is.WhereExpressionBuilder<SharingPolicyVersionRowTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<SharingPolicyVersionRow>(
      rows,
      conflictColumns: conflictColumns(SharingPolicyVersionRow.t),
      updateColumns: updateColumns?.call(SharingPolicyVersionRow.t),
      updateWhere: updateWhere?.call(SharingPolicyVersionRow.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [SharingPolicyVersionRow] and returns the resulting row.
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
  /// The returned [SharingPolicyVersionRow] will have its `id` field set.
  Future<SharingPolicyVersionRow?> upsertRow(
    _is.DatabaseSession session,
    SharingPolicyVersionRow row, {
    required _is.ColumnSelections<SharingPolicyVersionRowTable> conflictColumns,
    _is.ColumnSelections<SharingPolicyVersionRowTable>? updateColumns,
    _is.WhereExpressionBuilder<SharingPolicyVersionRowTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<SharingPolicyVersionRow>(
      row,
      conflictColumns: conflictColumns(SharingPolicyVersionRow.t),
      updateColumns: updateColumns?.call(SharingPolicyVersionRow.t),
      updateWhere: updateWhere?.call(SharingPolicyVersionRow.t),
      transaction: transaction,
    );
  }

  /// Updates all [SharingPolicyVersionRow]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<SharingPolicyVersionRow>> update(
    _is.DatabaseSession session,
    List<SharingPolicyVersionRow> rows, {
    _is.ColumnSelections<SharingPolicyVersionRowTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<SharingPolicyVersionRow>(
      rows,
      columns: columns?.call(SharingPolicyVersionRow.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [SharingPolicyVersionRow]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<SharingPolicyVersionRow> updateRow(
    _is.DatabaseSession session,
    SharingPolicyVersionRow row, {
    _is.ColumnSelections<SharingPolicyVersionRowTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<SharingPolicyVersionRow>(
      row,
      columns: columns?.call(SharingPolicyVersionRow.t),
      transaction: transaction,
    );
  }

  /// Updates a single [SharingPolicyVersionRow] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<SharingPolicyVersionRow?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<SharingPolicyVersionRowUpdateTable>
    columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<SharingPolicyVersionRow>(
      id,
      columnValues: columnValues(SharingPolicyVersionRow.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [SharingPolicyVersionRow]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<SharingPolicyVersionRow>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<SharingPolicyVersionRowUpdateTable>
    columnValues,
    required _is.WhereExpressionBuilder<SharingPolicyVersionRowTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<SharingPolicyVersionRowTable>? orderBy,
    _is.OrderByListBuilder<SharingPolicyVersionRowTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<SharingPolicyVersionRow>(
      columnValues: columnValues(SharingPolicyVersionRow.t.updateTable),
      where: where(SharingPolicyVersionRow.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(SharingPolicyVersionRow.t),
      orderByList: orderByList?.call(SharingPolicyVersionRow.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [SharingPolicyVersionRow]s in the list and returns the deleted rows.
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
  Future<List<SharingPolicyVersionRow>> delete(
    _is.DatabaseSession session,
    List<SharingPolicyVersionRow> rows, {
    _is.OrderByBuilder<SharingPolicyVersionRowTable>? orderBy,
    _is.OrderByListBuilder<SharingPolicyVersionRowTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<SharingPolicyVersionRow>(
      rows,
      orderBy: orderBy?.call(SharingPolicyVersionRow.t),
      orderByList: orderByList?.call(SharingPolicyVersionRow.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [SharingPolicyVersionRow].
  Future<SharingPolicyVersionRow> deleteRow(
    _is.DatabaseSession session,
    SharingPolicyVersionRow row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<SharingPolicyVersionRow>(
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
  Future<List<SharingPolicyVersionRow>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<SharingPolicyVersionRowTable> where,
    _is.OrderByBuilder<SharingPolicyVersionRowTable>? orderBy,
    _is.OrderByListBuilder<SharingPolicyVersionRowTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<SharingPolicyVersionRow>(
      where: where(SharingPolicyVersionRow.t),
      orderBy: orderBy?.call(SharingPolicyVersionRow.t),
      orderByList: orderByList?.call(SharingPolicyVersionRow.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<SharingPolicyVersionRowTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<SharingPolicyVersionRow>(
      where: where?.call(SharingPolicyVersionRow.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [SharingPolicyVersionRow] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<SharingPolicyVersionRowTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<SharingPolicyVersionRow>(
      where: where(SharingPolicyVersionRow.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
