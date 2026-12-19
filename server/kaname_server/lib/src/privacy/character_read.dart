part of 'privacy_scope.dart';

/// The zone value that admits vault operations: the character an admitted
/// read opened them for (design D8).
final _admittedVault = Object();

/// The right to read one character's live EVE data (design D8).
///
/// Only [PrivacyScope.ownCharacter] makes one for a request, from a lookup
/// that found the character on the viewer's account, and
/// [PrivacyScopes.refreshOf] makes one for a vault refresh inside a vault
/// operation such a read admitted ([vault]). Reading live character data or
/// taking a vault token needs one, so a foreign character is never read.
final class CharacterRead {
  const CharacterRead._(this.account, this.character);

  /// A request's read of [character] on [account], for tests that drive the
  /// vault directly.
  @visibleForTesting
  const CharacterRead.forTest(int this.account, this.character);

  /// The viewer's account, or `null` for a vault refresh.
  final int? account;

  /// The character's EVE number.
  final int character;

  /// Runs [operation], one call into the token vault, as a vault operation
  /// admitted for [character] (design D8).
  ///
  /// Only a request's read opens one; inside it, and nowhere else,
  /// [PrivacyScopes.refreshOf] grants the vault its right for [character].
  /// Only the vault's own result leaves it.
  Future<R> vault<R extends VaultResult<Object?>>(
    Future<R> Function() operation,
  ) {
    if (account == null) {
      throw StateError('Only an admitted read opens a vault operation.');
    }
    return runZoned(operation, zoneValues: {_admittedVault: character});
  }

  /// Throws unless a vault operation admitted for [character] is running.
  static void _checkAdmitted(int character) {
    if (Zone.current[_admittedVault] != character) {
      throw StateError('A vault refresh runs only in an admitted operation.');
    }
  }

  /// Runs one step of a token refresh as its own entry point, in its own
  /// transaction (design D8).
  ///
  /// Only a read [PrivacyScopes.refreshOf] made runs one, inside the vault
  /// operation it was made in; anything else throws a [StateError].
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
    if (account != null) {
      throw StateError('A request read does not refresh; the vault does.');
    }
    _checkAdmitted(character);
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
    if (account != null) {
      throw StateError('A request read does not refresh; the vault does.');
    }
    _checkAdmitted(character);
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
