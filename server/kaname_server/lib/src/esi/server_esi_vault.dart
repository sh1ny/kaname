import 'package:kaname_esi_vault/kaname_esi_vault.dart';
import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../privacy/privacy_scope.dart';
import 'proof_admission.dart';

/// Creates the opt-in server vault without starting a login or background job.
///
/// `esiVaultKey` is a dedicated install secret, not the Serverpod service
/// secret. There is no fallback key or key rotation. [readKey] allows an
/// isolated test to supply its own key without changing process configuration.
///
/// When `esi-sso` composes this factory at startup, pass
/// `SERVERPOD_PASSWORD_esiVaultKey` into the server through Compose and its
/// `.env.example`, and provision 32 random bytes in canonical Base64 in local
/// setup and stack CI. Back up the key separately; restore it with its matching
/// database as documented in `deploy/README.md` (ADR 0007).
/// The optional probes let tests advance a clock inside a real transaction.
ServerEsiVault createServerEsiVault(
  Serverpod pod, {
  required VaultRefreshExchange refresh,
  DateTime Function()? now,
  String? Function()? readKey,
  Future<void> Function()? afterLock,
  Future<void> Function()? afterWrite,
  Future<void> Function()? beforeGrantCommit,
}) {
  final store = _PostgresVaultStore(
    pod,
    afterLock: afterLock,
    afterWrite: afterWrite,
  );
  return ServerEsiVault._(
    store,
    EsiTokenVault(
      store: store,
      base64Key: readKey == null ? pod.getPassword('esiVaultKey') : readKey(),
      refresh: refresh,
      now: now,
    ),
    beforeGrantCommit,
  );
}

/// Owns the server vault and atomic writes of its scoped holder assignment.
final class ServerEsiVault {
  const ServerEsiVault._(this._store, this.vault, this._beforeGrantCommit);

  final _PostgresVaultStore _store;
  final Future<void> Function()? _beforeGrantCommit;

  /// Holder and dispatch operations that do not install a browser grant.
  final EsiTokenVault vault;

  /// Installs a scoped grant under the caller's character write transaction.
  ///
  /// The vault row is written only; the caller writes its holder row after
  /// this returns a [VaultActivation.activated]. Expiry at checkout, under
  /// the vault lock, or during the write is [VaultActivation.expired], and
  /// the caller rolls the transaction back. A conflicting holder or vault
  /// operation is [VaultActivation.refused].
  Future<VaultActivation> activateScoped(
    Opener open, {
    required int character,
    required VaultHolder holder,
    required String refreshToken,
    required VaultBearer bearer,
    required ProofAdmission admit,
  }) async {
    if (!admit()) return const VaultActivation.expired();
    final result = await _store._writing<VaultResult<VaultAuthorization>>(
      character,
      wait: false,
      admit: admit,
      update: (former) async {
        if (former != null &&
            former.authorization.holder != holder &&
            former.status != VaultStatus.parked) {
          return (
            value: const VaultFailure<VaultAuthorization>(
              VaultFailureReason.notHolder,
            ),
            next: null,
          );
        }
        final update = vault.prepareActivation(
          character: character,
          holder: holder,
          expectedGeneration: former?.authorization.generation ?? 0,
          refreshToken: refreshToken,
          bearer: bearer,
        );
        return update == null
            ? (
                value: const VaultFailure<VaultAuthorization>(
                  VaultFailureReason.unavailable,
                ),
                next: null,
              )
            : await update(former);
      },
    )(open);
    if (result.expired) return const VaultActivation.expired();
    if (result.value case VaultSuccess(:final value)) {
      return VaultActivation.activated(value);
    }
    return const VaultActivation.refused();
  }

  /// Runs the probe the tests hold between the vault and holder writes.
  Future<void> beforeGrantCommit() async {
    if (_beforeGrantCommit case final probe?) await probe();
  }

  /// Retires the server's vault row without consulting or changing the holder.
  ///
  /// The caller holds the character lock. A refresh must still match [grant]
  /// under the vault lock; a stale refresh does not write any row.
  static Future<bool> retireForTransfer(
    Opener open,
    int character, {
    VaultAuthorization? grant,
  }) async {
    final session = open.session;
    final tx = open.transaction;
    await _lockVault(session, tx, character);
    final row = await _PostgresVaultStore._find(open, character);
    if (grant != null &&
        (row == null ||
            row.status != VaultStatus.active.name ||
            row.generation != grant.generation ||
            row.holderKind != grant.holder.kind.name ||
            row.holderId != grant.holder.id)) {
      return false;
    }
    if (row == null || row.status == VaultStatus.parked.name) return true;
    _checkGeneration(row);
    await EsiTokenVaultRow.db.updateRow(
      session,
      row.copyWith(
        status: VaultStatus.parked.name,
        generation: row.generation + 1,
        sealedCredential: null,
        leaseUntil: null,
        fence: 0,
      ),
      columns: (t) => [
        t.status,
        t.generation,
        t.sealedCredential,
        t.leaseUntil,
        t.fence,
      ],
      transaction: tx,
    );
    return true;
  }

  static void _checkGeneration(EsiTokenVaultRow row) {
    if (row.generation == 0x7fffffffffffffff) {
      throw StateError('Server vault authorization generation exhausted.');
    }
  }
}

/// What [ServerEsiVault.activateScoped] did.
sealed class VaultActivation {
  const VaultActivation();

  /// The vault row was written, with this authorization.
  const factory VaultActivation.activated(VaultAuthorization authorization) =
      VaultActivated;

  /// The proof expired before or during the write.
  const factory VaultActivation.expired() = VaultActivationExpired;

  /// A conflicting holder or vault operation refused the write.
  const factory VaultActivation.refused() = VaultActivationRefused;
}

/// The vault row was written.
final class VaultActivated extends VaultActivation {
  const VaultActivated(this.authorization);

  /// The authorization the write produced.
  final VaultAuthorization authorization;
}

/// The proof expired.
final class VaultActivationExpired extends VaultActivation {
  const VaultActivationExpired();
}

/// A conflicting holder or vault operation refused the write.
final class VaultActivationRefused extends VaultActivation {
  const VaultActivationRefused();
}

/// What one vault write found: the value its update returned, or that the
/// proof expired, or that the lock was busy (a `null` value).
typedef _Written<T> = ({T? value, bool expired});

final class _PostgresVaultStore implements VaultStore {
  const _PostgresVaultStore(this._pod, {this.afterLock, this.afterWrite});

  final Serverpod _pod;
  final Future<void> Function()? afterLock;
  final Future<void> Function()? afterWrite;

  @override
  Future<VaultRecord?> read(int character) => _pod.withSession(
    (session) async => _snapshot(
      await PrivacyScopes.refreshOf(
        character,
      ).refresh(session, 'esi-vault: read', (open) => _find(open, character)),
    ),
    enableLogging: false,
  );

  @override
  Future<T?> withCharacter<T extends Object>(
    int character, {
    required bool wait,
    required Future<VaultWrite<T>> Function(VaultRecord?) update,
  }) => _pod.withSession(
    (session) async => (await PrivacyScopes.refreshOf(character).refresh(
      session,
      'esi-vault: write',
      _writing<T>(character, wait: wait, update: update),
    )).value,
    enableLogging: false,
  );

  /// The write of one vault row as a step an entry point runs: it takes the
  /// vault lock, runs [update] on the current record and stores what it
  /// returns. With [admit], an expired proof ends the step with no further
  /// write, for the caller to roll back.
  ///
  /// The step is built from its inputs and runs only inside an entry point,
  /// which gives it its `Opener`.
  Future<_Written<T>> Function(Opener) _writing<T extends Object>(
    int character, {
    required bool wait,
    required Future<VaultWrite<T>> Function(VaultRecord?) update,
    ProofAdmission? admit,
  }) => (Opener open) async {
    final session = open.session;
    final transaction = open.transaction;
    bool fresh() => admit == null || admit();
    if (!fresh()) return (value: null, expired: true);
    if (wait) {
      await session.db.unsafeExecute(
        "SET LOCAL lock_timeout = '5s'",
        transaction: transaction,
      );
      await _lockVault(session, transaction, character);
    } else {
      final (high, low) = _vaultLockKey(character);
      final locked = await session.db.unsafeQuery(
        'SELECT pg_try_advisory_xact_lock(@high::int4, @low::int4)',
        parameters: QueryParameters.named({'high': high, 'low': low}),
        transaction: transaction,
      );
      if (locked.single.single != true) {
        return (value: null, expired: false);
      }
    }
    if (afterLock case final probe?) await probe();
    if (!fresh()) return (value: null, expired: true);
    final before = await _find(open, character);
    if (!fresh()) return (value: null, expired: true);
    final snapshot = _snapshot(before);
    final (:value, :next) = await update(snapshot);
    if (next == null) return (value: value, expired: false);
    if (!fresh()) return (value: null, expired: true);
    final (:holder, :generation, character: id) = next.authorization;
    final row = EsiTokenVaultRow(
      id: before?.id,
      characterId: id,
      holderKind: holder.kind.name,
      holderId: holder.id,
      generation: generation,
      status: next.status.name,
      sealedCredential: next.sealedCredential,
      fence: next.fence,
      leaseUntil: next.leaseUntil,
    );
    if (snapshot == null) {
      await EsiTokenVaultRow.db.insertRow(
        session,
        row,
        transaction: transaction,
      );
    } else {
      final leaseOnly =
          next.authorization == snapshot.authorization &&
          next.status == snapshot.status &&
          next.sealedCredential == snapshot.sealedCredential;
      await EsiTokenVaultRow.db.updateRow(
        session,
        row,
        columns: leaseOnly ? (t) => [t.fence, t.leaseUntil] : null,
        transaction: transaction,
      );
    }
    if (afterWrite case final probe?) await probe();
    if (!fresh()) return (value: null, expired: true);
    return (value: value, expired: false);
  };

  static Future<EsiTokenVaultRow?> _find(Opener open, int character) =>
      EsiTokenVaultRow.db.findFirstRow(
        open.session,
        where: (t) => t.characterId.equals(character),
        transaction: open.transaction,
      );

  static VaultRecord? _snapshot(EsiTokenVaultRow? row) => row == null
      ? null
      : VaultRecord(
          authorization: (
            character: row.characterId,
            holder: (
              kind: VaultHolderKind.values.byName(row.holderKind),
              id: row.holderId,
            ),
            generation: row.generation,
          ),
          status: VaultStatus.values.byName(row.status),
          sealedCredential: row.sealedCredential,
          fence: row.fence,
          leaseUntil: row.leaseUntil,
        );
}

Future<void> _lockVault(Session session, Transaction tx, int character) async {
  final (high, low) = _vaultLockKey(character);
  await session.db.unsafeQuery(
    'SELECT pg_advisory_xact_lock(@high::int4, @low::int4)',
    parameters: QueryParameters.named({'high': high, 'low': low}),
    transaction: tx,
  );
}

/// Reserves two-`int4` advisory keys with a negative first key for the vault.
///
/// Other modules must not use that range. Positive `int64` character IDs map
/// without collisions; the single-`bigint` static-data lock space is separate.
(int, int) _vaultLockKey(int character) =>
    ((character >>> 32) - 0x80000000, character.toSigned(32));
