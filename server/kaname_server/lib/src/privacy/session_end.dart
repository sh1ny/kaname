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
  /// seconds; a database error propagates.
  static Future<void> byReference(Session session, String ref) =>
      session.db.transaction((transaction) async {
        await session.db.unsafeExecute(
          "SET LOCAL lock_timeout = '5s'",
          transaction: transaction,
        );
        await session.db.unsafeExecute(
          'DELETE FROM ${PersonalTable.esiSession.sqlName} '
          'WHERE ref = @ref::text',
          parameters: QueryParameters.named({'ref': ref}),
          transaction: transaction,
        );
      });

  /// Deletes the session whose bearer digest is [digest].
  ///
  /// A retry after the session is gone succeeds again; a database error
  /// propagates.
  static Future<void> byBearer(Session session, String digest) async {
    await session.db.unsafeExecute(
      'DELETE FROM ${PersonalTable.esiSession.sqlName} '
      'WHERE digest = @digest::text',
      parameters: QueryParameters.named({'digest': digest}),
    );
  }
}
