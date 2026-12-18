part of 'privacy_scope.dart';

/// The right to read one character's live EVE data (design D8).
///
/// Only [PrivacyScope.ownCharacter] makes one for a request, from a lookup
/// that found the character on the viewer's account, and
/// [PrivacyScopes.refreshOf] makes one for a vault refresh that an admitted
/// read started. Reading live character data or taking a vault token needs
/// one, so a foreign character is never read.
final class CharacterRead {
  const CharacterRead._(this.account, this.character);

  /// The viewer's account, or `null` for a vault refresh.
  final int? account;

  /// The character's EVE number.
  final int character;

  /// Runs one step of a token refresh as its own entry point, in its own
  /// transaction (design D8).
  ///
  /// The caller checks the pinned ownership and vault generations inside
  /// [step]. No EVE call runs inside it. A fault is logged under [reason] with
  /// its category and type name and thrown as [InternalRunFailed], which the
  /// vault treats as a failed refresh.
  Future<T> refresh<T>(
    Session session,
    String reason,
    Future<T> Function(Opener open) step,
  ) async {
    var wrote = false;
    try {
      return await session.db.transaction((transaction) async {
        final open = Opener._(session, transaction);
        try {
          return await step(open);
        } finally {
          wrote = open._wrote;
          open._close();
        }
      });
    } on Object catch (error) {
      session.log(
        '$reason: run failed (${_category(error).name}, ${error.runtimeType})',
        level: LogLevel.warning,
      );
      throw InternalRunFailed(afterWrite: wrote);
    }
  }

  /// Runs one write of a token refresh as its own entry point, in its own
  /// transaction (design D8).
  ///
  /// The step ends with [commit], which keeps its writes, or [abort], which
  /// rolls them back. Faults are handled as for [refresh].
  Future<T> write<T>(
    Session session,
    String reason,
    Future<RunEnd<T>> Function(Opener open) step,
  ) async {
    var wrote = false;
    try {
      return await session.db.transaction((transaction) async {
        final open = Opener._(session, transaction);
        try {
          return switch (await step(open)) {
            Committed(:final value) => value,
            Aborted(:final value) => throw _Rollback<T>(value),
          };
        } finally {
          wrote = open._wrote;
          open._close();
        }
      });
    } on _Rollback<T> catch (rollback) {
      return rollback.value;
    } on Object catch (error) {
      session.log(
        '$reason: run failed (${_category(error).name}, ${error.runtimeType})',
        level: LogLevel.warning,
      );
      throw InternalRunFailed(afterWrite: wrote);
    }
  }
}
