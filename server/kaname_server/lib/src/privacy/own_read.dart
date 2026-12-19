part of 'privacy_scope.dart';

/// The key of an [OwnRead]: the caller's own account, as found by the
/// live-session lookup that made its scope (design D14).
///
/// Only [PrivacyScope.readKey] makes one. It carries that scope's session
/// and transaction, and reads only while its [OwnRead.run] is open.
final class OwnKey {
  OwnKey._(this._scope);

  final PrivacyScope _scope;
  int _runs = 0;

  /// The caller's account.
  int get account => _scope.account;

  /// The owner-filtered subquery that reads [table] for this key's account.
  ///
  /// SQL that holds it runs only through [query], which binds
  /// `@own_account`.
  String table(PersonalTable table) => ownFragment(table);

  /// The right to read [character]'s live data and open vault operations
  /// for it (design D8), when the character is on this key's account.
  Future<CharacterRead?> ownCharacter(int character) async {
    final rows = await query(
      'SELECT 1 FROM ${table(PersonalTable.esiIdentity)} AS v '
      'WHERE v."characterId" = @character::bigint',
      parameters: {'character': character},
    );
    return rows.isEmpty ? null : CharacterRead._(account, character);
  }

  /// Runs [sql] with [parameters] in the key's transaction, binding
  /// `own_account` to the key's account and `own_proof` to [proof], the
  /// digest the holder fragment's `proofMatches` compares.
  ///
  /// Throws an [ArgumentError] on a parameter named `scope_...` or
  /// `own_...`, and a [StateError] outside the key's [OwnRead.run].
  Future<DatabaseResult> query(
    String sql, {
    Map<String, Object?> parameters = const {},
    String? proof,
  }) async {
    for (final name in parameters.keys) {
      if (name.startsWith(_reserved) || name.startsWith(_ownReserved)) {
        throw ArgumentError.value(name, 'parameters', 'reserved for the key');
      }
    }
    if (_runs == 0) {
      throw StateError('An own-read key reads only inside its OwnRead.run.');
    }
    return _scope._session!.db.unsafeQuery(
      sql,
      parameters: QueryParameters.named({
        ...parameters,
        '${_ownReserved}account': account,
        if (sql.contains('@${_ownReserved}proof'))
          '${_ownReserved}proof': proof,
      }),
      transaction: _scope._transaction,
    );
  }

  @override
  String toString() => 'OwnKey';
}

/// Reads of the caller's own account (design D14, the seventh named case).
abstract final class OwnRead {
  /// Runs [read] with [key] in the key's transaction and seals its value
  /// for [open] by the same request.
  ///
  /// Throws an [ArgumentError] when [session] is not the session the key's
  /// scope was made for. An error from [read] propagates, so the caller
  /// keeps its existing mapping of it.
  static Future<Sealed<T>> run<T>(
    Session session,
    OwnKey key,
    Future<T> Function(OwnKey key) read,
  ) async {
    if (!identical(key._scope._session, session)) {
      throw ArgumentError.value(key, 'key', 'not this request');
    }
    key._runs++;
    try {
      return Sealed._(await read(key))
        .._recipient = session
        .._ownRead = true;
    } finally {
      key._runs--;
    }
  }

  /// The value [sealed] holds, for the request whose [session] ran it.
  ///
  /// Throws an [ArgumentError] for a value another request read or one no
  /// [run] made.
  static T open<T>(Session session, Sealed<T> sealed) {
    if (!sealed._ownRead || !identical(sealed._recipient, session)) {
      throw ArgumentError.value(sealed, 'sealed', 'not this request');
    }
    return sealed._value;
  }
}
