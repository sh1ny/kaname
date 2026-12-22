part of 'privacy_scope.dart';

/// The zone value that admits vault operations: the admission an admitted
/// read opened them under (design D8).
final _admittedVault = Object();

/// One admitted vault operation for one character. It closes when the
/// operation settles, so neither a later continuation in its zone nor a
/// refresh read kept from it is admitted again.
final class _VaultAdmission {
  _VaultAdmission(this.character);

  final int character;
  bool open = true;
}

/// The right to read one character's live EVE data (design D8).
///
/// Only [PrivacyScope.ownCharacter] makes one for a request, from a lookup
/// that found the character on the viewer's account, and
/// [PrivacyScopes.refreshOf] makes one for a vault refresh inside a vault
/// operation such a read admitted ([vault]). Reading live character data or
/// taking a vault token needs one, so a foreign character is never read.
final class CharacterRead {
  const CharacterRead._(this.account, this.character) : _admission = null;

  /// A vault refresh read for [character], bound to [_admission].
  CharacterRead._refresh(this.character, _VaultAdmission this._admission)
    : account = null;

  /// A request's read of [character] on [account], for tests that drive the
  /// vault directly.
  @visibleForTesting
  const CharacterRead.forTest(int this.account, this.character)
    : _admission = null;

  /// The viewer's account, or `null` for a vault refresh.
  final int? account;

  /// The character's EVE number.
  final int character;

  /// The vault operation a refresh read was made in, or `null` for a
  /// request's read.
  final _VaultAdmission? _admission;

  /// Runs [operation], one call into the token vault, as a vault operation
  /// admitted for [character] (design D8).
  ///
  /// Only a request's read opens one; inside it, and nowhere else,
  /// [PrivacyScopes.refreshOf] grants the vault its right for [character].
  /// Only the vault's own result leaves it, and the admission ends when the
  /// operation settles.
  Future<R> vault<R extends VaultResult<Object?>>(
    Future<R> Function() operation,
  ) async {
    if (account == null) {
      throw StateError('Only an admitted read opens a vault operation.');
    }
    final admission = _VaultAdmission(character);
    try {
      return await runZoned(operation, zoneValues: {_admittedVault: admission});
    } finally {
      admission.open = false;
    }
  }

  /// The running vault operation admitted for [character]; throws when there
  /// is none.
  static _VaultAdmission _admitted(int character) =>
      switch (Zone.current[_admittedVault]) {
        final _VaultAdmission admission
            when admission.open && admission.character == character =>
          admission,
        _ => throw StateError(
          'A vault refresh runs only in an admitted operation.',
        ),
      };

  /// Throws unless this is a refresh read and the operation it was made in
  /// is the one running now.
  void _checkRefresh() {
    if (account != null) {
      throw StateError('A request read does not refresh; the vault does.');
    }
    if (!identical(_admitted(character), _admission)) {
      throw StateError('A refresh read serves only its own vault operation.');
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
    _checkRefresh();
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
  /// rolls them back. Wake-ups the step queued are published after the
  /// commit. Faults are handled as for [refresh].
  Future<T> write<T>(
    Session session,
    String reason,
    Future<RunEnd<T>> Function(Opener open) step,
  ) async {
    _checkRefresh();
    var wrote = false;
    try {
      return await _committed(session, (transaction, wakes) async {
        final open = Opener._(session, transaction).._wakes = wakes;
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
