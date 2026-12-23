import 'package:serverpod/serverpod.dart';

/// Observes database access and can pause a selected real transaction.
final class ObservedDatabaseSession extends Session {
  /// Copies source authentication and probes transaction [transactionNumber].
  ObservedDatabaseSession(
    Session source, {
    this.beforeTransaction,
    this.afterBegin,
    this.beforeCommit,
    this.transactionNumber = 1,
    this.beforeFirstFind,
    this.afterFirstRead,
    this.afterAccountLock,
    this.unboundedFirstLock = false,
  }) : super(server: source.server, enableLogging: false, endpoint: 'Test') {
    updateAuthenticated(source.authenticated);
  }

  /// Pauses before the database begins the selected transaction.
  final Future<void> Function()? beforeTransaction;

  /// Pauses inside the selected transaction before the caller runs queries.
  final Future<void> Function(Transaction)? afterBegin;

  /// Pauses after the selected transaction body returns but before it commits.
  final Future<void> Function()? beforeCommit;

  /// Selects one transaction for the begin and commit hooks, starting at one.
  final int transactionNumber;
  var _transactionsStarted = 0;

  /// Pauses the first model lookup immediately before it reaches Postgres.
  final Future<void> Function()? beforeFirstFind;
  var _firstFindStarted = false;

  /// Pauses after the first SQL read in the admitted transaction.
  final Future<void> Function()? afterFirstRead;
  var _firstReadObserved = false;

  /// Runs after the account row is locked and before the caller can write.
  final Future<void> Function(Transaction)? afterAccountLock;
  var _accountLockObserved = false;

  /// Removes SQL deadlines before the first query of [transactionNumber].
  ///
  /// In this test session only, the preceding transaction-local settings
  /// disable both SQL deadlines. The test must supply its own hang guard.
  final bool unboundedFirstLock;
  var _firstQuerySent = false;

  /// Counts database access attempts, even before SQL is sent.
  var databaseAccesses = 0;

  @override
  Database get db {
    final real = super.db;
    databaseAccesses++;
    final probe =
        _transactionsStarted < transactionNumber &&
        (beforeTransaction != null ||
            afterBegin != null ||
            beforeCommit != null ||
            unboundedFirstLock);
    final unbounded =
        unboundedFirstLock &&
        _transactionsStarted == transactionNumber &&
        !_firstQuerySent;
    final find = _firstFindStarted ? null : beforeFirstFind;
    final accountLock = _accountLockObserved ? null : afterAccountLock;
    final read = _firstReadObserved ? null : afterFirstRead;
    return probe ||
            unbounded ||
            find != null ||
            accountLock != null ||
            read != null
        ? _ObservedTransaction(
            real,
            probe ? () => ++_transactionsStarted == transactionNumber : null,
            beforeTransaction,
            afterBegin,
            beforeCommit,
            unbounded ? () => _firstQuerySent = true : null,
            find == null
                ? null
                : () {
                    _firstFindStarted = true;
                    return find();
                  },
            read == null
                ? null
                : () {
                    _firstReadObserved = true;
                    return read();
                  },
            accountLock == null
                ? null
                : (tx) {
                    _accountLockObserved = true;
                    return accountLock(tx);
                  },
          )
        : real;
  }
}

final class _ObservedTransaction implements Database {
  _ObservedTransaction(
    this._real,
    this._selectTransaction,
    this._before,
    this._after,
    this._beforeCommit,
    this._onQuery,
    this._beforeFind,
    this._afterRead,
    this._afterAccountLock,
  );

  final bool Function()? _selectTransaction;
  final Database _real;
  final Future<void> Function()? _before;
  final Future<void> Function(Transaction)? _after;
  final Future<void> Function()? _beforeCommit;
  final void Function()? _onQuery;
  final Future<void> Function()? _beforeFind;
  final Future<void> Function()? _afterRead;
  final Future<void> Function(Transaction)? _afterAccountLock;

  @override
  Future<R> transaction<R>(
    Future<R> Function(Transaction) action, {
    TransactionSettings? settings,
  }) async {
    if (!(_selectTransaction?.call() ?? false)) {
      return _real.transaction(action, settings: settings);
    }
    await _before?.call();
    final after = _after;
    return _real.transaction(
      after == null && _beforeCommit == null
          ? action
          : (tx) async {
              if (after != null) await after(tx);
              final result = await action(tx);
              await _beforeCommit?.call();
              return result;
            },
      settings: settings,
    );
  }

  @override
  Future<T?> findById<T extends TableRow<dynamic>>(
    Object id, {
    Transaction? transaction,
    Include? include,
    LockMode? lockMode,
    LockBehavior? lockBehavior,
  }) => _real.findById<T>(
    id,
    transaction: transaction,
    include: include,
    lockMode: lockMode,
    lockBehavior: lockBehavior,
  );

  @override
  Future<T?> findFirstRow<T extends TableRow<dynamic>>({
    Expression<dynamic>? where,
    int? offset,
    Column<dynamic>? orderBy,
    List<Column<dynamic>>? orderByList,
    Transaction? transaction,
    Include? include,
    LockMode? lockMode,
    LockBehavior? lockBehavior,
  }) async {
    if (_beforeFind case final before?) await before();
    return _real.findFirstRow<T>(
      where: where,
      offset: offset,
      orderBy: orderBy,
      orderByList: orderByList,
      transaction: transaction,
      include: include,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  @override
  Future<List<T>> insert<T extends TableRow<dynamic>>(
    List<T> rows, {
    Transaction? transaction,
    bool noReturn = false,
    bool ignoreConflicts = false,
  }) => _real.insert<T>(
    rows,
    transaction: transaction,
    noReturn: noReturn,
    ignoreConflicts: ignoreConflicts,
  );

  @override
  Future<int> unsafeExecute(
    String query, {
    int? timeoutInSeconds,
    Transaction? transaction,
    QueryParameters? parameters,
  }) => _real.unsafeExecute(
    switch (query) {
      _ when _onQuery != null && query.startsWith('SET LOCAL lock_timeout =') =>
        'SET LOCAL lock_timeout = 0',
      _
          when _onQuery != null &&
              query.startsWith('SET LOCAL statement_timeout =') =>
        'SET LOCAL statement_timeout = 0',
      _ => query,
    },
    timeoutInSeconds: timeoutInSeconds,
    transaction: transaction,
    parameters: parameters,
  );

  @override
  Future<DatabaseResult> unsafeQuery(
    String query, {
    int? timeoutInSeconds,
    Transaction? transaction,
    QueryParameters? parameters,
  }) async {
    final startedLock = transaction == null ? null : _onQuery;
    startedLock?.call();
    final rows = await _real.unsafeQuery(
      query,
      // The driver's mandatory timer must outlast the outer test hang guard.
      timeoutInSeconds: startedLock == null ? timeoutInSeconds : 600,
      transaction: transaction,
      parameters: parameters,
    );
    if (transaction != null) await _afterRead?.call();
    final afterLock = _afterAccountLock;
    if (afterLock != null &&
        transaction != null &&
        query.contains('FROM member_account') &&
        query.contains('FOR UPDATE')) {
      await afterLock(transaction);
    }
    return rows;
  }

  @override
  Object? noSuchMethod(Invocation invocation) => throw StateError(
    'Unexpected database access during a transaction probe: ${invocation.memberName}.',
  );
}
