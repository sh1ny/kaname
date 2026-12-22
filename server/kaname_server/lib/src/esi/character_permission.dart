import 'package:kaname_esi_sso/kaname_esi_sso.dart';
import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../privacy/catalogue.dart';
import '../privacy/privacy_scope.dart';
import 'server_esi_vault.dart';
import 'sso_sessions.dart';

/// What the server actually holds, independent of today's scope policy.
enum SavedPermission {
  /// No current grant or consent.
  none,

  /// Consent alone does not establish that EVE ever approved a request.
  consent,

  /// The current credential matches the assignment.
  saved,

  /// EVE stopped accepting the matching credential.
  renew,
}

/// A single transaction's view. Never serialize the assignment or opt-in.
final class CharacterPermission {
  const CharacterPermission._(
    this.identity,
    this.assignment,
    this.consent,
    this.saved,
    this.vaultGeneration,
  );

  /// The selected character, not necessarily the signer.
  final SsoIdentityRow identity;

  /// Durable control history survives retirement.
  final SsoHolderRow? assignment;

  /// Only the current owner's consent counts.
  final SsoOptInRow? consent;

  /// Evidence for what can be removed.
  final SavedPermission saved;

  /// Also captures parked rows so approval can detect replacement.
  final int? vaultGeneration;

  /// A completed handover leaves no server permission to manage.
  bool get canRemove =>
      assignment?.phase != 'deviceReserved' && saved != SavedPermission.none;

  /// A pending handover cannot be superseded by a new grant.
  bool get serverControlled => switch (assignment?.phase) {
    null || 'serverHeld' || 'serverReserved' => true,
    _ => false,
  };

  /// The choice to offer approval is not proof of rejection (C5). Project
  /// only matching, actionable server grants as needing renewal. Never read
  /// credential bytes or forward owner fingerprints to the viewer.
  ///
  /// `v` is the scope's token-vault table, which shows only whether a
  /// credential is present.
  static const rosterFacts = '''
    CASE
      WHEN h."vaultGeneration" IS NULL AND v.status IS NULL OR
          (v.status='parked' AND NOT v."credentialPresent" AND v."leaseUntil" IS NULL)
        THEN CASE WHEN o.id IS NULL THEN 'none' ELSE 'consent' END
      WHEN h."vaultGeneration"=v.generation AND h.phase IN ('serverHeld','toDevice')
        AND v."holderKind"='server' AND v."holderId"='server'
        THEN CASE WHEN v.status='dead' THEN 'renew'
                  WHEN v.status='active' AND v."credentialPresent" THEN 'saved' END
    END AS permission,
    COALESCE(NOT i.blocked AND NOT i."awaitingSignIn" AND h.phase='serverHeld'
      AND h."grantFingerprint"=CASE WHEN @mode::text='required' THEN @fingerprint::text
        WHEN @mode::text='optional' AND o."policyFingerprint"=@fingerprint::text
        THEN @fingerprint::text || ':' || o.id::text END
      AND to_jsonb(h."requestedScopes") @> @scopes::jsonb
      AND @scopes::jsonb @> to_jsonb(h."requestedScopes"),false) AS current_grant
  ''';

  /// [read] for [target] through the caller's own account [key] (design
  /// D14): `null` when [target] belongs to another account.
  static Future<CharacterPermission?> readOwn(
    OwnKey key,
    SsoIdentityRow target, {
    bool legacyApproval = false,
  }) async {
    if (target.accountId != key.account) return null;
    final row = await ownHolder(key, target.characterId);
    final consent = await key.query(
      'SELECT v."id", v."policyFingerprint" '
      'FROM ${key.table(PersonalTable.esiScopeOptIn)} AS v '
      'WHERE v."identityId" = @identity::bigint AND v."scopeClass" = @class',
      parameters: {
        'identity': target.id,
        'class': ScopeClass.characterSkills.name,
      },
    );
    final vault = await key.query(
      'SELECT v."status", v."generation", v."holderKind", v."holderId", '
      'v."credentialPresent", v."leaseUntil" IS NOT NULL '
      'FROM ${key.table(PersonalTable.esiTokenVault)} AS v '
      'WHERE v."characterId" = @character::bigint',
      parameters: {'character': target.characterId},
    );
    return _of(
      target,
      row,
      switch (consent.singleOrNull) {
        [final int id, final String fingerprint] => SsoOptInRow(
          id: id,
          identityId: target.id!,
          owner: target.owner,
          scopeClass: ScopeClass.characterSkills.name,
          policyFingerprint: fingerprint,
        ),
        _ => null,
      },
      vault.singleOrNull,
      legacyApproval,
    );
  }

  /// The holder assignment of [character] on [key]'s account, or `null`
  /// for a foreign or missing character alike (design D14).
  ///
  /// The stored proof digest stays in the database: the row carries [proof]
  /// as its digest only when the stored one matches it, and `null` otherwise.
  static Future<SsoHolderRow?> ownHolder(
    OwnKey key,
    int character, {
    String? proof,
  }) async {
    final rows = await key.query(
      'SELECT * FROM ${key.table(PersonalTable.esiHolderAssignment)} AS v '
      'WHERE v."characterId" = @character::bigint',
      parameters: {'character': character},
      proof: proof,
    );
    return switch (rows.singleOrNull) {
      final row? => SsoHolderRow.fromJson({
        for (final MapEntry(:key, :value) in row.toColumnMap().entries)
          if (key != 'proofMatches') key: value,
        'proofDigest': row.toColumnMap()['proofMatches'] == true ? proof : null,
      }),
      null => null,
    };
  }

  /// Reads only vault metadata. A missing or inconsistent credential for a
  /// current assignment is a storage error, not evidence that access is gone.
  static Future<CharacterPermission> read(
    Opener open,
    SsoIdentityRow target, {
    bool legacyApproval = false,
  }) async {
    final session = open.session;
    final tx = open.transaction;
    final row = await SsoHolderRow.db.findFirstRow(
      session,
      where: (t) => t.characterId.equals(target.characterId),
      transaction: tx,
    );
    final consent = await SsoOptInRow.db.findFirstRow(
      session,
      where: (t) =>
          t.identityId.equals(target.id!) &
          t.scopeClass.equals(ScopeClass.characterSkills.name) &
          t.owner.equals(target.owner),
      transaction: tx,
    );
    final vault = await session.db.unsafeQuery(
      '''
      SELECT status, generation, "holderKind", "holderId", "sealedCredential" IS NOT NULL, "leaseUntil" IS NOT NULL
      FROM esi_token_vault WHERE "characterId" = @character::bigint
      ''',
      parameters: QueryParameters.named({'character': target.characterId}),
      transaction: tx,
    );
    return _of(target, row, consent, vault.singleOrNull, legacyApproval);
  }

  static CharacterPermission _of(
    SsoIdentityRow target,
    SsoHolderRow? row,
    SsoOptInRow? consent,
    List<Object?>? entry,
    bool legacyApproval,
  ) {
    final generation = entry?[1] as int?;
    final permission = _saved(
      entry: entry,
      row: row,
      consent: consent,
      legacyApproval: legacyApproval,
    );
    return CharacterPermission._(target, row, consent, permission, generation);
  }

  /// What the vault metadata [entry] and the holder [row] say the server
  /// holds. Throws a [StateError] when they disagree, which is a storage
  /// error rather than evidence that access is gone.
  static SavedPermission _saved({
    required List<Object?>? entry,
    required SsoHolderRow? row,
    required SsoOptInRow? consent,
    required bool legacyApproval,
  }) {
    final generation = entry?[1] as int?;
    final status = entry?[0];
    return switch (status) {
      null when row?.vaultGeneration == null =>
        consent == null ? SavedPermission.none : SavedPermission.consent,
      'parked' when entry![4] == false && entry[5] == false =>
        consent == null ? SavedPermission.none : SavedPermission.consent,
      'active' || 'dead'
          when row?.vaultGeneration == generation &&
              (row?.phase == 'serverHeld' || row?.phase == 'toDevice') &&
              entry![2] == 'server' &&
              entry[3] == 'server' &&
              (status == 'dead' || entry[4] == true) =>
        status == 'active' ? SavedPermission.saved : SavedPermission.renew,
      // An interrupted legacy write can leave a server credential with no
      // generation on its assignment. Only fresh signer reauthorization may
      // replace it. The snapshot grants no read or removal rights.
      'active' || 'dead'
          when legacyApproval &&
              row?.phase == 'serverHeld' &&
              row?.vaultGeneration == null &&
              entry![2] == 'server' &&
              entry[3] == 'server' =>
        SavedPermission.renew,
      _ => throw StateError('Inconsistent character permission.'),
    };
  }

  void _checkRemovable() {
    if (!canRemove) throw StateError('No server permission to erase.');
  }

  /// Erases server access inside a locked write. The caller advances the
  /// identity revision in the same commit, including when also unlinking.
  Future<void> erase(Opener open) async {
    final session = open.session;
    final tx = open.transaction;
    _checkRemovable();
    await ServerEsiVault.retireForTransfer(open, identity.characterId);
    if (consent case final optIn?) {
      await SsoOptInRow.db.deleteRow(session, optIn, transaction: tx);
    }
    if (assignment case final row?) {
      await SsoHolderRow.db.updateRow(
        session,
        row.copyWith(
          vaultGeneration: null,
          grantFingerprint: null,
          requestedScopes: null,
        ),
        columns: (t) => [
          t.vaultGeneration,
          t.grantFingerprint,
          t.requestedScopes,
        ],
        transaction: tx,
      );
    }
  }
}

/// A failed final actor check rolls back the write before expiring its session.
final class CharacterSessionEnded implements Exception {
  /// No permission change committed.
  const CharacterSessionEnded();
}

/// The outcome of removing a character's skill permission.
enum PermissionRemoval {
  /// The permission and its pending approvals are gone.
  removed,

  /// The session or the character is not usable on the account; nothing
  /// changed.
  unavailable,

  /// The permission cannot be removed; nothing changed.
  refused,

  /// The character's authority changed since the caller read it; nothing
  /// changed.
  stale,
}

/// An eight-second transaction budget, distinct from the HTTP request limit.
/// Postgres 16 has only per-statement limits, so recompute after lock waits
/// and check again at the commit boundary. Expiry never detaches a writer.
final class CharacterBudget {
  /// Uses the same clock as the session and proof checks.
  CharacterBudget(this._now) : _end = _now().add(const Duration(seconds: 8));
  final DateTime Function() _now;
  final DateTime _end;

  /// Rejects a transaction that has spent its entire budget.
  int remaining() {
    final ms = _end.difference(_now()).inMilliseconds;
    if (ms <= 0) throw const SsoProofExpired();
    return ms;
  }

  /// Bounds the next lock and statement by the remaining budget.
  Future<void> limit(Opener open) => limitIn(open.session, open.transaction);

  /// Bounds the next lock and statement of [tx] by the remaining budget.
  ///
  /// It reads no table: it only sets the transaction's two timeouts.
  Future<void> limitIn(Session session, Transaction tx) async {
    final ms = remaining();
    await session.db.unsafeQuery(
      '''
      SELECT set_config('statement_timeout', @ms, true), set_config('lock_timeout', @lock, true)
      ''',
      parameters: QueryParameters.named({
        'ms': '${ms}ms',
        'lock': '${ms > 1000 ? 1000 : ms}ms',
      }),
      transaction: tx,
    );
  }
}
