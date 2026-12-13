import 'package:kaname_esi_sso/kaname_esi_sso.dart';
import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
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

  /// Reads only vault metadata. A missing or inconsistent credential for a
  /// current assignment is a storage error, not evidence that access is gone.
  static Future<CharacterPermission> read(
    Session session,
    Transaction tx,
    SsoIdentityRow target, {
    bool legacyApproval = false,
  }) async {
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
    final entry = vault.singleOrNull;
    final generation = entry?[1] as int?;
    final status = entry?[0];
    final permission = switch (status) {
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
    return CharacterPermission._(target, row, consent, permission, generation);
  }

  /// Erases server access inside a locked write. The caller advances the
  /// identity revision in the same commit, including when also unlinking.
  Future<void> erase(Session session, Transaction tx) async {
    if (!canRemove) throw StateError('No server permission to erase.');
    await ServerEsiVault.retireForTransfer(session, tx, identity.characterId);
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
  Future<void> limit(Session session, Transaction tx) async {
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
