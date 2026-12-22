part of 'privacy_scope.dart';

/// Ends exactly one session, named by its holder (design D8, exact-session
/// end).
///
/// A session end has no scope: it must work when the original session is
/// gone. The supplied reference or bearer digest is the only target, each
/// call deletes at most that one session, and it returns nothing, so the
/// caller gives the same confirmation whether a row was found or not.
abstract final class SessionEnd {
  /// Deletes the session whose reference is [ref].
  ///
  /// The delete waits on a row lock, such as an unlink's, for at most five
  /// seconds; a database error becomes [InternalRunFailed].
  static Future<void> byReference(Session session, String ref) =>
      _end(session, 'ref', ref, lockTimeout: '5s');

  /// Deletes the session whose bearer digest is [digest].
  ///
  /// A retry after the session is gone succeeds again; a database error
  /// becomes [InternalRunFailed].
  static Future<void> byBearer(Session session, String digest) =>
      _end(session, 'digest', digest);

  /// Deletes the session whose [column] is [value], and wakes its account's
  /// streams after the commit when there was one.
  static Future<void> _end(
    Session session,
    String column,
    String value, {
    String? lockTimeout,
  }) => _mutation<void>(session, null, 'esi-sso: sign-out', (open) async {
    if (lockTimeout != null) {
      await open.session.db.unsafeExecute(
        "SET LOCAL lock_timeout = '$lockTimeout'",
        transaction: open.transaction,
      );
    }
    open.beginWrite();
    final removed = await open.session.db.unsafeQuery(
      'DELETE FROM ${PersonalTable.esiSession.sqlName} '
      'WHERE $column = @value::text RETURNING "accountId"',
      parameters: QueryParameters.named({'value': value}),
      transaction: open.transaction,
    );
    if (removed.isNotEmpty) {
      open.sessionsEnded(removed.single.single! as int);
    }
    return commit(null);
  });
}
