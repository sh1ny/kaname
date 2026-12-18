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
  /// Runs [work] in a transaction of its own and seals the credential it
  /// issued to [session]'s request.
  ///
  /// A `null` result means nothing was issued. Actions registered with
  /// [Opener.afterCommit] run only after the transaction commits, and their
  /// failure is logged without changing the result. Errors from [work]
  /// propagate after the transaction rolls back.
  static Future<Sealed<IssuedCredential>?> run(
    Session session,
    String reason,
    Future<IssuedCredential?> Function(Opener open) work,
  ) async {
    final after = <Future<void> Function()>[];
    final issued = await session.db.transaction((tx) async {
      final open = Opener._(session, tx).._afterCommit = after;
      try {
        return await work(open);
      } finally {
        open._close();
      }
    });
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
