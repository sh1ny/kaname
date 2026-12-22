part of 'privacy_scope.dart';

/// How a run callback ends (design D8): [commit] keeps its writes, [abort]
/// rolls them back. Either way the privacy module releases the value
/// through the entry point's case.
sealed class RunEnd<T> {
  const RunEnd._(this.value);

  /// The outcome the callback reached.
  final T value;
}

/// A run that keeps its writes.
final class Committed<T> extends RunEnd<T> {
  const Committed._(super.value, this.reply) : super._();

  /// The assignment projection the run built inside its transaction, or
  /// `null` for a run with no reply of its own.
  final AssignmentProjection? reply;
}

/// A run whose writes are rolled back before its outcome is released.
final class Aborted<T> extends RunEnd<T> {
  const Aborted._(super.value) : super._();
}

/// Ends a run callback and keeps its writes; [value] is its outcome.
///
/// [reply] is the projection an assignment command built through
/// [AssignmentScope.project] in the same transaction (design D8). Only
/// [Delivery.assignment] releases it, and only for the scope that built it.
RunEnd<T> commit<T>(T value, {AssignmentProjection? reply}) =>
    Committed._(value, reply);

/// Ends a run callback, rolls its writes back and still releases [value].
///
/// A refusal that depends on data the callback read is an outcome, never a
/// throw (design D2 rule 7).
RunEnd<T> abort<T>(T value) => Aborted._(value);

/// A fault inside a run: anything other than a named rejection escaped the
/// callback, and the run was rolled back.
///
/// The fault itself stays in the server log as the run's reason, the fault
/// category and the exception's type name, never its message.
final class InternalRunFailed implements Exception {
  /// Creates the fault; [afterWrite] says whether the run had passed its
  /// [Opener.beginWrite] mark.
  const InternalRunFailed({required this.afterWrite});

  /// Whether the run had begun writing, so a path keeps its existing
  /// mapping: unavailable before the write, not confirmed after it.
  final bool afterWrite;

  @override
  String toString() => 'InternalRunFailed(afterWrite: $afterWrite)';
}

/// What a mutation writes to (design D2 rule 14, D8).
///
/// Only the privacy module makes one: [PrivacyScope.own] for the viewer's
/// own account or a character the scope's lookup found on it, and
/// [ProvenCharacter.fromProof] for a character with fresh EVE proof.
sealed class MutationTarget {
  const MutationTarget._();
}

/// The viewer's own account, such as its other sessions.
final class OwnAccount extends MutationTarget {
  const OwnAccount._(this.account) : super._();

  /// The viewer's account.
  final int account;
}

/// A character the scope's own lookup found on the viewer's account.
final class OwnCharacter extends MutationTarget {
  const OwnCharacter._(this.account, this.character) : super._();

  /// The viewer's account.
  final int account;

  /// The character's EVE number.
  final int character;
}

/// A character proven by fresh EVE proof.
///
/// It proves identity only: whether the character may move is still decided
/// inside the run by today's rules.
final class ProvenCharacter extends MutationTarget {
  const ProvenCharacter._(this.claims, this._source) : super._();

  /// The verified claims behind the proof.
  final CcpVerifiedIdentity claims;

  /// The account and session the proof's attempt started from, or `null`
  /// for a sign-in, which starts from none.
  final ({int account, int session})? _source;

  /// The proven character's EVE number.
  int get character => claims.characterId;

  /// The target [claims] prove for the attempt that started from
  /// [source], or `null` when the proof expired at [now].
  static ProvenCharacter? fromProof(
    CcpVerifiedIdentity claims, {
    required DateTime now,
    required ({int account, int session})? source,
  }) =>
      now.isBefore(claims.expiresAt) ? ProvenCharacter._(claims, source) : null;
}

/// Whether [error] is the foreign-key violation an entry point may name.
bool _rejection(Object error) =>
    error is DatabaseQueryException && error.code == _foreignKeyViolation;

/// The fault category a run's log line names.
enum _Fault { database, timeout, eve, other }

_Fault _category(Object error) => switch (error) {
  TimeoutException() => _Fault.timeout,
  DatabaseQueryException(code: '57014' || '55P03') => _Fault.timeout,
  DatabaseException() => _Fault.database,
  EsiDecodeException() || EsiInvalidArgument() => _Fault.eve,
  _ => _Fault.other,
};

/// Thrown inside a run to roll back an [Aborted] callback; never escapes.
final class _Rollback<T> implements Exception {
  const _Rollback(this.value);

  final T value;
}

/// SQLSTATE `foreign_key_violation`.
const _foreignKeyViolation = '23503';

/// Attaches the credential a committed run issued to [outcome], for the
/// request of [session].
Sealed<T> _issuedWith<T>(
  Sealed<T> outcome,
  IssuedCredential? issued,
  Session session,
) {
  if (issued != null) {
    outcome._credential = Sealed._(issued).._recipient = session;
  }
  return outcome;
}

/// Runs [body] in a transaction of its own and publishes the wake-ups it
/// queued once the transaction has committed.
///
/// When [body] throws, nothing it queued is published. When [body] ended
/// normally and the commit then failed, the change may or may not be
/// durable, so the publisher gates the affected pairs instead, unless
/// [confirmedRollback] says the error is the database's own refusal. Every
/// error is rethrown. A publication that fails is not an error: the publisher
/// closes the streams it was for.
Future<T> _committed<T>(
  Session session,
  Future<T> Function(Transaction transaction, List<ScopedMessage> wakes) body, {
  TransactionSettings? settings,
  bool Function(Object error)? confirmedRollback,
}) async {
  final wakes = <ScopedMessage>[];
  final publisher = ScopedWakes.of(session);
  var ended = false;
  final T value;
  try {
    value = await session.db.transaction((transaction) async {
      final value = await body(transaction, wakes);
      ended = true;
      return value;
    }, settings: settings);
    await publisher?.afterCommit?.call();
  } on Object catch (error) {
    if (ended &&
        wakes.isNotEmpty &&
        !(confirmedRollback?.call(error) ?? false)) {
      publisher?.commitUnknown(wakes);
    }
    rethrow;
  }
  if (wakes.isNotEmpty) await publisher?._publishAfterCommit(wakes);
  return value;
}

/// Runs the private actions a run registered for after its commit; a failure
/// is logged under [reason] and changes nothing.
Future<void> _runAfterCommit(
  Session session,
  String reason,
  List<Future<void> Function()> actions,
) async {
  for (final action in actions) {
    try {
      await action();
    } on Object catch (error) {
      session.log(
        '$reason: work after commit failed (${error.runtimeType})',
        level: LogLevel.warning,
      );
    }
  }
}

/// The wake-ups queued so far in each transaction
/// [PrivacyScopes.transaction] holds open.
final _openWakes = Expando<List<ScopedMessage>>();

/// Runs one mutation callback and seals its outcome (design D8).
///
/// With [transaction] the run is a savepoint inside it, so an abort or a
/// fault rolls back only the run's writes; deferred constraints are checked
/// before the savepoint is released, and then its wake-ups join those of the
/// [PrivacyScopes.transaction] around it. Without one the run owns a
/// transaction. A foreign-key violation, at a statement or at settlement,
/// becomes [onForeignKeyViolation] when the entry point names it; anything
/// else that escapes is logged and thrown as [InternalRunFailed].
Future<Sealed<T>> _mutation<T>(
  Session session,
  Transaction? transaction,
  String reason,
  Future<RunEnd<T>> Function(Opener open) work, {
  T? onForeignKeyViolation,
}) async {
  var wrote = false;
  IssuedCredential? issued;
  final after = transaction == null ? <Future<void> Function()>[] : null;
  Future<T> body(Transaction tx, List<ScopedMessage>? wakes) async {
    final open = Opener._(session, tx)
      .._afterCommit = after
      .._wakes = wakes;
    try {
      final end = await work(open);
      issued = end is Committed<T> ? open._issued : null;
      return switch (end) {
        Committed(:final value) => value,
        Aborted(:final value) => throw _Rollback<T>(value),
      };
    } finally {
      wrote = open._wrote;
      open._close();
    }
  }

  try {
    if (transaction == null) {
      final value = await _committed(
        session,
        body,
        // A named rejection is the database's own answer.
        confirmedRollback: (error) =>
            onForeignKeyViolation != null && _rejection(error),
      );
      await _runAfterCommit(session, reason, after!);
      return _issuedWith(Sealed._(value), issued, session);
    }
    final outer = _openWakes[transaction];
    final wakes = outer == null ? null : <ScopedMessage>[];
    final savepoint = await transaction.createSavepoint();
    try {
      final value = await body(transaction, wakes);
      await session.db.unsafeExecute(
        'SET CONSTRAINTS ALL IMMEDIATE',
        transaction: transaction,
      );
      await savepoint.release();
      outer?.addAll(wakes!);
      return _issuedWith(Sealed._(value), issued, session);
    } on Object {
      await savepoint.rollback();
      rethrow;
    }
  } on _Rollback<T> catch (rollback) {
    return Sealed._(rollback.value);
  } on Object catch (error) {
    if (onForeignKeyViolation case final rejection? when _rejection(error)) {
      return Sealed._(rejection);
    }
    session.log(
      '$reason: run failed (${_category(error).name}, ${error.runtimeType})',
      level: LogLevel.warning,
    );
    throw InternalRunFailed(afterWrite: wrote);
  }
}
