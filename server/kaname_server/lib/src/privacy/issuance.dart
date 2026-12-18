part of 'privacy_scope.dart';

/// A credential a sign-in issued to the request that started it (design D11).
///
/// [reply] holds the new session's bearer and its expiry. It holds no
/// server-held EVE token, no stored session digest and no proof verifier; the
/// session reference is derived from the bearer by the caller that needs it.
final class IssuedCredential {
  /// Wraps the [reply] a sign-in issued.
  const IssuedCredential(this.reply);

  /// The issued reply, as the sign-in flow shapes it.
  final Map<String, Object?> reply;
}

/// The issuance entry point.
abstract final class Issuance {
  /// The credential a mutation issued with [outcome], still sealed, for a
  /// flow that holds it until the request that proves it collects it by
  /// opening it inside [run] and issuing it again.
  static Sealed<IssuedCredential>? held(Sealed<Object?> outcome) =>
      outcome._credential;

  /// Runs [work] in a transaction of its own and seals the credential it
  /// issued to [session]'s request.
  ///
  /// [work] ends with [commit] or [abort]. A `null` result means nothing was
  /// issued; [abort] also rolls the run's writes back and issues nothing, such as
  /// a proof that expired while the run wrote. Actions registered with
  /// [Opener.afterCommit] run only after the transaction commits, and their
  /// failure is logged without changing the result. Errors from [work]
  /// propagate after the transaction rolls back. [settings] sets the
  /// transaction's isolation.
  static Future<Sealed<IssuedCredential>?> run(
    Session session,
    String reason,
    Future<RunEnd<IssuedCredential?>> Function(Opener open) work, {
    TransactionSettings? settings,
  }) async {
    final after = <Future<void> Function()>[];
    final IssuedCredential? issued;
    try {
      issued = await session.db.transaction((tx) async {
        final open = Opener._(session, tx).._afterCommit = after;
        try {
          return switch (await work(open)) {
            Committed(:final value) => value,
            Aborted() => throw const _Rollback<IssuedCredential?>(null),
          };
        } finally {
          open._close();
        }
      }, settings: settings);
    } on _Rollback<IssuedCredential?> {
      return null;
    }
    for (final action in after) {
      try {
        await action();
      } on Object catch (error) {
        session.log(
          '$reason: work after commit failed (${error.runtimeType})',
          level: LogLevel.warning,
        );
      }
    }
    if (issued == null) return null;
    return Sealed._(issued).._recipient = session;
  }
}
