import 'package:kaname_esi_vault/kaname_esi_vault.dart';
import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import 'character_permission.dart';
import 'server_sso_grants.dart';
import 'sso_sessions.dart';

/// A handoff either returns a reservation or a fixed state.
sealed class SsoHandoffResult {
  const SsoHandoffResult();
}

/// The selected device may authorize after the server park commits.
final class SsoDeviceReservation extends SsoHandoffResult {
  /// Identifies one parked assignment, not an upstream grant.
  const SsoDeviceReservation(this.generation, this.ownerFingerprint);

  /// The assignment generation the original device must return.
  final int generation;

  /// Digest of the positive CCP character ID and signed owner claim.
  final String ownerFingerprint;
}

/// The bounded next action, without device or secret diagnostics.
enum SsoHandoffStatus implements SsoHandoffResult {
  /// Source work is still draining or its park is not yet confirmed.
  pending,

  /// This caller cannot move the current assignment.
  blocked,

  /// The server may activate only after fresh confidential authorization.
  released,

  /// This exact epoch-bound take never committed and cannot commit later.
  notAccepted,
}

/// Durably excludes the old holder before permitting the next (ADR 0017).
final class SsoHandoff {
  /// Shares the main-isolate gate with all authenticated server ESI work.
  ///
  /// `now` is the server runtime clock that times epoch closures.
  /// [beforeReservation] lets integration tests put a transfer between the
  /// source park and the final reservation write.
  SsoHandoff({
    required this._sessions,
    required this._vault,
    required this._now,
    this._grants,
    this._beforeReservation,
  });

  final SsoSessions _sessions;
  final ServerSsoGrants? _grants;
  SsoCharacterGate get _gate => _sessions.gate;
  final EsiTokenVault _vault;
  final DateTime Function() _now;
  final Future<void> Function()? _beforeReservation;
  final _changing = <int>{};
  static const _maxGeneration = 0x7fffffffffffffff;
  static const _closureCooldown = Duration(seconds: 60);
  static final _proof = RegExp(r'^[A-Za-z0-9_-]{43}$');

  /// Requests or resumes transfer to the exact device holding [proof].
  ///
  /// A fresh caller can discard its proof on `blocked`. Do not return it
  /// after writing an assignment for this proof. A park or commit that may
  /// have happened needs `pending` or a reservation; an exception maps to
  /// 503 at the HTTP route, not 403. A different proof cannot claim an
  /// existing assignment.
  Future<SsoHandoffResult> take(
    Session session,
    SsoViewer viewer,
    String proof,
  ) => _take(session, viewer, proof);

  /// Snapshots the epoch at which this viewer can start a fenced take.
  Future<int?> prepareTake(
    Session session,
    SsoViewer viewer, {
    SsoIdentityRow? selected,
  }) => session.db.transaction(
    (tx) async {
      final budget = CharacterBudget(_now);
      await budget.limit(session, tx);
      final identity = await _live(
        session,
        viewer,
        selected: selected,
        transaction: tx,
      );
      if (identity == null) return null;
      if (selected != null) {
        final permission = await CharacterPermission.read(
          session,
          tx,
          identity,
        );
        if (_grants?.capabilities(permission).read != true) return null;
      }
      final row = await ServerSsoGrants.assignment(
        session,
        identity.characterId,
        transaction: tx,
      );
      if (row == null || row.phase != 'serverHeld') return null;
      final epoch = _takeEpoch(row, identity.ownershipGeneration);
      return epoch != null && epoch < _maxGeneration ? epoch : null;
    },
    settings: const TransactionSettings(
      isolationLevel: IsolationLevel.repeatableRead,
    ),
  );

  /// Confirms fresh activation from the exact current, completed Take.
  ///
  /// Session and holder checks share one snapshot. Earlier ownership cannot
  /// activate even if the owner hash matches again. Return does not use this
  /// check; a denial leaves the assignment and proof unchanged.
  Future<bool> confirmTake(
    Session session,
    String bearer,
    String proof,
    int generation,
    String ownerFingerprint,
  ) => session.db.transaction(
    (tx) async {
      await session.db.unsafeExecute(
        "SET LOCAL statement_timeout = '10s'",
        transaction: tx,
      );
      final viewer = await _sessions.viewerForRefresh(
        session,
        bearer,
        transaction: tx,
      );
      if (viewer == null ||
          !ssoDigestMatches(
            ownerFingerprint,
            _ownerFingerprint(viewer.identity),
          )) {
        return false;
      }
      final row = await ServerSsoGrants.assignment(
        session,
        viewer.identity.characterId,
        transaction: tx,
      );
      return row != null &&
          row.phase == 'deviceReserved' &&
          row.generation == generation &&
          row.takeOwnershipGeneration == viewer.identity.ownershipGeneration &&
          _matches(row, ssoDigest(proof));
    },
    settings: const TransactionSettings(
      isolationLevel: IsolationLevel.repeatableRead,
    ),
  );

  /// Confirms against the same target revision captured before local EVE approval.
  Future<bool> confirmSelected(
    Session session,
    SsoViewer viewer,
    SsoIdentityRow selected,
    String proof,
    int generation,
    String ownerFingerprint,
  ) => session.db.transaction(
    (tx) async {
      final budget = CharacterBudget(_now);
      await budget.limit(session, tx);
      final target = await _live(
        session,
        viewer,
        selected: selected,
        transaction: tx,
      );
      if (target == null ||
          !ssoDigestMatches(ownerFingerprint, _ownerFingerprint(target))) {
        return false;
      }
      final row = await ServerSsoGrants.assignment(
        session,
        target.characterId,
        transaction: tx,
      );
      budget.remaining();
      return row != null &&
          row.phase == 'deviceReserved' &&
          row.generation == generation &&
          row.takeOwnershipGeneration == target.ownershipGeneration &&
          _matches(row, ssoDigest(proof));
    },
    settings: const TransactionSettings(
      isolationLevel: IsolationLevel.repeatableRead,
    ),
  );

  /// Starts or reconciles a take within the epoch captured before first send.
  ///
  /// Acceptance advances the holder generation and records the digest.
  /// A closure changes only the closure offset and its timestamp, never the
  /// holder generation, phase or proof. Other holder writes, including park,
  /// release and activation, preserve both closure fields. More than one
  /// intervening advance cannot prove non-acceptance.
  ///
  /// Closures of one character are at least 60 seconds apart, measured on
  /// the server clock at the holder row lock. Within that cooldown a request
  /// that would close a new epoch gets `pending`, as does any other result
  /// that cannot prove non-acceptance. Prepare, an eligible start and a reply
  /// from a committed row do not consult the cooldown.
  Future<SsoHandoffResult> takeIntent(
    Session session,
    SsoViewer viewer,
    String proof,
    int sourceEpoch, {
    required bool reconcile,
    SsoIdentityRow? selected,
  }) {
    if (sourceEpoch <= 0 || sourceEpoch >= _maxGeneration) {
      return Future.value(SsoHandoffStatus.blocked);
    }
    return _take(
      session,
      viewer,
      proof,
      selected: selected,
      intent: (epoch: sourceEpoch, reconcile: reconcile),
    );
  }

  Future<SsoHandoffResult> _take(
    Session session,
    SsoViewer viewer,
    String proof, {
    ({int epoch, bool reconcile})? intent,
    SsoIdentityRow? selected,
  }) async {
    final character = (selected ?? viewer.identity).characterId;
    if (!_proof.hasMatch(proof)) {
      return SsoHandoffStatus.blocked;
    }
    if (!_changing.add(character)) return SsoHandoffStatus.pending;
    _gate.pause(character);
    try {
      if (_gate.isMutating(character)) return SsoHandoffStatus.pending;
      final identity = await _live(session, viewer, selected: selected);
      if (identity == null) return SsoHandoffStatus.blocked;
      final ownership = identity.ownershipGeneration;
      // Without an epoch, a post-transfer request cannot prove that it is
      // new or report a prior outcome. It must not change the assignment.
      if (intent == null && ownership != 0) return SsoHandoffStatus.pending;
      final assigned = await ServerSsoGrants.assignment(session, character);
      if (assigned == null) {
        return intent == null
            ? SsoHandoffStatus.blocked
            : SsoHandoffStatus.pending;
      }
      var row = assigned;
      final digest = ssoDigest(proof);
      if (intent != null) {
        final epoch = _takeEpoch(row, ownership);
        if (epoch == intent.epoch + 1) {
          if (row.takeOwnershipGeneration != ownership) {
            return SsoHandoffStatus.pending;
          }
          if (!_matches(row, digest)) return SsoHandoffStatus.notAccepted;
          if (row.phase != 'toDevice' && row.phase != 'deviceReserved') {
            return SsoHandoffStatus.pending;
          }
        } else if (epoch != intent.epoch || row.phase != 'serverHeld') {
          return SsoHandoffStatus.pending;
        } else if (intent.reconcile) {
          return await _closeTake(session, viewer, row, selected);
        }
      }
      ({VaultAuthorization authorization, VaultStatus status})? current;
      switch (row.phase) {
        case 'deviceReserved':
          if (!_matches(row, digest)) return SsoHandoffStatus.blocked;
          if (!await confirmSelected(
            session,
            viewer,
            identity,
            proof,
            row.generation,
            _ownerFingerprint(identity),
          )) {
            return SsoHandoffStatus.pending;
          }
          return _reservation(row, identity);
        case 'serverHeld':
          if (row.generation >= _maxGeneration || row.vaultGeneration == null) {
            return intent == null
                ? SsoHandoffStatus.blocked
                : await _closeTake(session, viewer, row, selected);
          }
          current = await _inspectHolder(character);
          if (current == null) return SsoHandoffStatus.pending;
          // Leave serverHeld intact so confidential reauthorization can
          // repair an interrupted vault/assignment write.
          if (current.authorization.holder != ServerSsoGrants.holder ||
              current.authorization.generation != row.vaultGeneration) {
            return intent == null
                ? SsoHandoffStatus.blocked
                : await _closeTake(session, viewer, row, selected);
          }
          final started = await session.db.transaction((tx) async {
            final access = await _locked(session, tx, viewer, selected);
            if (access == null ||
                access.authorityRevision != identity.authorityRevision) {
              return false;
            }
            final permission = await CharacterPermission.read(
              session,
              tx,
              access,
            );
            if (permission.saved != SavedPermission.saved ||
                permission.assignment?.vaultGeneration != row.vaultGeneration ||
                selected != null &&
                    _grants?.capabilities(permission).read != true) {
              return false;
            }
            return _cas(
              session,
              row,
              transaction: tx,
              phase: 'toDevice',
              generation: row.generation + 1,
              digest: digest,
              takeOwnership: ownership,
            );
          });
          if (!started) {
            return SsoHandoffStatus.pending;
          }
          row = row.copyWith(
            phase: 'toDevice',
            generation: row.generation + 1,
            proofDigest: digest,
            takeOwnershipGeneration: ownership,
          );
        case 'toDevice':
          if (!_matches(row, digest)) return SsoHandoffStatus.blocked;
        default:
          return SsoHandoffStatus.blocked;
      }
      if (_gate.isBusy(character)) return SsoHandoffStatus.pending;
      current ??= await _inspectHolder(character);
      if (current == null) return SsoHandoffStatus.pending;
      final observedGeneration = row.vaultGeneration;
      if (current.authorization.holder != ServerSsoGrants.holder ||
          (observedGeneration == null
              ? current.status != VaultStatus.parked
              : current.authorization.generation !=
                    observedGeneration +
                        (current.status == VaultStatus.parked ? 1 : 0))) {
        return SsoHandoffStatus.pending;
      }
      if (current.status != VaultStatus.parked) {
        final park = await _vault.park(current.authorization);
        if (park is! VaultSuccess<VaultAuthorization> ||
            park.value.generation != current.authorization.generation + 1) {
          return SsoHandoffStatus.pending;
        }
      }
      if (_beforeReservation case final probe?) await probe();
      final completed = await session.db.transaction((tx) async {
        final target = await _locked(session, tx, viewer, selected);
        if (target == null ||
            target.authorityRevision !=
                identity.authorityRevision +
                    (assigned.phase == 'serverHeld' ? 1 : 0)) {
          return false;
        }
        final held = await ServerSsoGrants.assignment(
          session,
          character,
          transaction: tx,
        );
        if (held == null ||
            held.phase != 'toDevice' ||
            held.generation != row.generation ||
            held.takeOwnershipGeneration != ownership ||
            !_matches(held, digest)) {
          return false;
        }
        final parked = await session.db.unsafeQuery(
          '''
          SELECT generation FROM esi_token_vault WHERE "characterId"=@character::bigint
            AND status='parked' AND "sealedCredential" IS NULL AND "leaseUntil" IS NULL
            AND "holderKind"='server' AND "holderId"='server' FOR UPDATE
          ''',
          parameters: QueryParameters.named({'character': character}),
          transaction: tx,
        );
        if (parked.isEmpty ||
            held.vaultGeneration != null &&
                parked.single.single != held.vaultGeneration! + 1) {
          return false;
        }
        if (!await _cas(
          session,
          held,
          transaction: tx,
          phase: 'deviceReserved',
          generation: held.generation,
          digest: digest,
        )) {
          return false;
        }
        await SsoOptInRow.db.deleteWhere(
          session,
          where: (t) =>
              t.identityId.equals(target.id!) &
              t.scopeClass.equals('characterSkills'),
          transaction: tx,
        );
        return true;
      });
      if (!completed) {
        return SsoHandoffStatus.pending;
      }
      return _reservation(row, identity);
    } finally {
      _gate.resume(character);
      _changing.remove(character);
    }
  }

  Future<({VaultAuthorization authorization, VaultStatus status})?>
  _inspectHolder(int character) async =>
      switch (await _vault.inspect(character)) {
        VaultSuccess(:final value) => value,
        VaultFailure() => null,
      };

  /// Returns only the exact generation and proof previously reserved.
  Future<SsoHandoffStatus> release(
    Session session,
    SsoViewer viewer,
    String proof,
    int generation, {
    SsoIdentityRow? selected,
  }) async {
    if (!_proof.hasMatch(proof)) {
      return SsoHandoffStatus.blocked;
    }
    final character = (selected ?? viewer.identity).characterId;
    return await _gate.run(
          character,
          () => session.db.transaction((tx) async {
            final access = await _locked(session, tx, viewer, selected);
            if (access == null) {
              return SsoHandoffStatus.blocked;
            }
            final row = await ServerSsoGrants.assignment(
              session,
              character,
              transaction: tx,
            );
            final digest = ssoDigest(proof);
            if (row == null ||
                row.generation != generation ||
                !_matches(row, digest)) {
              return SsoHandoffStatus.blocked;
            }
            if (_releaseRecorded(row)) return SsoHandoffStatus.released;
            if (row.phase != 'deviceReserved') return SsoHandoffStatus.blocked;
            return await _cas(
                  session,
                  row,
                  phase: 'serverReserved',
                  generation: generation,
                  digest: digest,
                  transaction: tx,
                )
                ? SsoHandoffStatus.released
                : SsoHandoffStatus.pending;
          }),
        ) ??
        SsoHandoffStatus.pending;
  }

  /// Checks eligibility before the desktop stops reading. This never reserves
  /// the target: [joinStandalone] repeats both checks after the stop.
  Future<bool> canJoin(
    Session session,
    SsoViewer viewer,
    SsoIdentityRow selected,
    String ownerFingerprint,
  ) => session.db.transaction((tx) async {
    final target = await _locked(session, tx, viewer, selected);
    if (target == null ||
        target.authorityRevision != selected.authorityRevision ||
        !ssoDigestMatches(ownerFingerprint, _ownerFingerprint(target))) {
      return false;
    }
    return await ServerSsoGrants.assignment(
          session,
          target.characterId,
          transaction: tx,
        ) ==
        null;
  });

  /// Records a parked standalone source only when the server never assigned it.
  Future<SsoHandoffStatus> joinStandalone(
    Session session,
    SsoViewer viewer,
    String proof,
    String ownerFingerprint, {
    SsoIdentityRow? selected,
  }) async {
    if (!_proof.hasMatch(proof) ||
        !ssoDigestMatches(
          ownerFingerprint,
          _ownerFingerprint(selected ?? viewer.identity),
        )) {
      return SsoHandoffStatus.blocked;
    }
    final character = (selected ?? viewer.identity).characterId;
    return await _gate.run(
          character,
          () => session.db.transaction((tx) async {
            final access = await _locked(session, tx, viewer, selected);
            if (access == null ||
                !ssoDigestMatches(
                  ownerFingerprint,
                  _ownerFingerprint(access),
                )) {
              return SsoHandoffStatus.blocked;
            }
            final digest = ssoDigest(proof);
            final row = await ServerSsoGrants.assignment(
              session,
              character,
              transaction: tx,
            );
            if (row != null) {
              return row.generation == 1 &&
                      _matches(row, digest) &&
                      _releaseRecorded(row)
                  ? SsoHandoffStatus.released
                  : SsoHandoffStatus.blocked;
            }
            await SsoHolderRow.db.insertRow(
              session,
              SsoHolderRow(
                characterId: character,
                phase: 'serverReserved',
                generation: 1,
                proofDigest: digest,
              ),
              transaction: tx,
            );
            await SsoSessions.advanceAuthority(session, tx, character);
            return SsoHandoffStatus.released;
          }),
        ) ??
        SsoHandoffStatus.pending;
  }

  Future<SsoIdentityRow?> _locked(
    Session session,
    Transaction tx,
    SsoViewer viewer,
    SsoIdentityRow? selection,
  ) async {
    final selected = selection ?? viewer.identity;
    // Legacy actor-only requests use the established session write limits.
    final budget = selection == null ? null : CharacterBudget(_now);
    await budget?.limit(session, tx);
    final access = await _sessions.lockAccess(
      session,
      tx,
      viewer,
      selected.characterId,
      bounded: budget != null,
    );
    await budget?.limit(session, tx);
    final target = access?.target;
    if (target == null ||
        target.blocked ||
        target.id != selected.id ||
        target.ownershipGeneration != selected.ownershipGeneration) {
      return null;
    }
    return target;
  }

  Future<SsoIdentityRow?> _live(
    Session session,
    SsoViewer before, {
    Transaction? transaction,
    SsoIdentityRow? selected,
  }) async {
    final current = await _sessions.viewerById(
      session,
      before.sessionId,
      before.accountId,
      transaction: transaction,
    );
    if (current == null ||
        current.identity.id != before.identity.id ||
        current.identity.ownershipGeneration !=
            before.identity.ownershipGeneration) {
      return null;
    }
    if (selected == null) return current.identity;
    final target = await SsoIdentityRow.db.findById(
      session,
      selected.id!,
      transaction: transaction,
    );
    if (target == null ||
        target.accountId != current.accountId ||
        target.blocked ||
        target.awaitingSignIn ||
        target.authorityRevision != selected.authorityRevision ||
        target.ownershipGeneration != selected.ownershipGeneration) {
      return null;
    }
    return target;
  }

  // The matching device can retry after a lost response. Activating the
  // reservation does not undo the source park or authorize a new transfer.
  static bool _releaseRecorded(SsoHolderRow row) =>
      row.phase == 'serverReserved' || row.phase == 'serverHeld';

  static int? _takeEpoch(SsoHolderRow row, int ownership) {
    final closures = row.takeClosures ?? 0;
    final generation = row.generation;
    if (generation <= 0 ||
        closures < 0 ||
        closures > _maxGeneration - generation ||
        ownership < 0 ||
        ownership > _maxGeneration - generation - closures) {
      return null;
    }
    return generation + closures + ownership;
  }

  /// Closes the observed unused epoch at most once per [_closureCooldown].
  ///
  /// The cooldown runs from the time sampled after the holder row lock is
  /// granted, so time spent waiting for the lock does not count. The same
  /// update checks the cooldown and the observed row, so a stale observation
  /// or a closure inside the cooldown writes nothing and stays pending. Only
  /// a committed closure proves non-acceptance.
  Future<SsoHandoffStatus> _closeTake(
    Session session,
    SsoViewer viewer,
    SsoHolderRow row,
    SsoIdentityRow? selected,
  ) async {
    final closed = await session.db.transaction((transaction) async {
      final identity = await _locked(session, transaction, viewer, selected);
      if (identity == null ||
          selected != null &&
              selected.authorityRevision != identity.authorityRevision) {
        return false;
      }
      final locked = await session.db.unsafeQuery(
        'SELECT id FROM esi_holder_assignment WHERE id = @id FOR UPDATE',
        parameters: QueryParameters.named({'id': row.id}),
        transaction: transaction,
      );
      if (locked.isEmpty) return false;
      final now = _now().toUtc();
      final rows = await session.db.unsafeQuery(
        '''
UPDATE esi_holder_assignment
SET "takeClosures" = COALESCE("takeClosures", 0) + 1,
  "lastTakeClosureAt" = @now::timestamp,
  "takeOwnershipGeneration" = @ownership::bigint
WHERE id = @id AND generation = @generation AND phase = 'serverHeld'
  AND COALESCE("takeClosures", 0) = @closures
  AND ("lastTakeClosureAt" IS NULL
    OR "lastTakeClosureAt" <= @earliest::timestamp)
RETURNING id
''',
        parameters: QueryParameters.named({
          'now': now,
          'earliest': now.subtract(_closureCooldown),
          'id': row.id,
          'generation': row.generation,
          'closures': row.takeClosures ?? 0,
          'ownership': identity.ownershipGeneration,
        }),
        transaction: transaction,
      );
      return rows.isNotEmpty;
    });
    return closed ? SsoHandoffStatus.notAccepted : SsoHandoffStatus.pending;
  }

  static bool _matches(SsoHolderRow row, String digest) {
    final stored = row.proofDigest;
    return stored != null && ssoDigestMatches(digest, stored);
  }

  static String _ownerFingerprint(SsoIdentityRow row) =>
      ssoDigest('${row.characterId}:${row.owner}');

  static SsoDeviceReservation _reservation(
    SsoHolderRow row,
    SsoIdentityRow viewer,
  ) => SsoDeviceReservation(row.generation, _ownerFingerprint(viewer));

  static Future<bool> _cas(
    Session session,
    SsoHolderRow row, {
    required String phase,
    required int generation,
    required String digest,
    required Transaction transaction,
    int? takeOwnership,
  }) async {
    final rows = await session.db.unsafeQuery(
      '''
UPDATE esi_holder_assignment
SET phase = \$1, generation = \$2, "proofDigest" = \$3
${takeOwnership == null ? '' : ', "takeOwnershipGeneration" = \$8'}
WHERE id = \$4 AND generation = \$5 AND phase = \$6
  AND COALESCE("takeClosures", 0) = \$7
RETURNING id
''',
      parameters: QueryParameters.positional([
        phase,
        generation,
        digest,
        row.id,
        row.generation,
        row.phase,
        row.takeClosures ?? 0,
        ?takeOwnership,
      ]),
      transaction: transaction,
    );
    if (rows.isEmpty) return false;
    await SsoSessions.advanceAuthority(session, transaction, row.characterId);
    return true;
  }
}
