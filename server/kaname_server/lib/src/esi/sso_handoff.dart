import 'package:kaname_esi_vault/kaname_esi_vault.dart';
import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../privacy/privacy_scope.dart';
import '../sharing/sharing_policy_store.dart';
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
  ///
  /// The assignment generation and the owner fingerprint travel sealed and
  /// go out only to the request that proved the handoff (design D11).
  const SsoDeviceReservation(this._credential);

  final Sealed<IssuedCredential> _credential;

  /// The sealed `generation` (the assignment generation the original device
  /// must return) and `ownerFingerprint` (digest of the positive CCP character
  /// ID and signed owner claim), opened with [Delivery.issue] by the request
  /// the reservation was issued to.
  Sealed<IssuedCredential> get credential => _credential;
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
  ///
  /// The handoff's own repeatable-read live check is the scope the epoch is
  /// delivered under (design D6): `sourceEpoch` is an own-character result.
  /// `null` means the viewer cannot start one.
  Future<({PrivacyScope scope, int epoch})?> prepareTake(
    Session session,
    SsoViewer viewer, {
    SsoIdentityRow? selected,
  }) => session.db.transaction(
    (tx) async {
      await CharacterBudget(_now).limitIn(session, tx);
      return switch (await PrivacyScopes.resolveWithFacts<int?>(
        session,
        tx,
        null,
        (open) => _takeFacts(open, viewer, selected),
      )) {
        (:final scope, facts: final int epoch) => (scope: scope, epoch: epoch),
        _ => null,
      };
    },
    settings: const TransactionSettings(
      isolationLevel: IsolationLevel.repeatableRead,
    ),
  );

  /// The live viewer and, as its facts, the epoch [selected] (or the signing
  /// character) can start a take from, read in the lookup's snapshot.
  Future<({LiveViewer viewer, bool targetOwned, int? facts})?> _takeFacts(
    Opener open,
    SsoViewer viewer,
    SsoIdentityRow? selected,
  ) async {
    final found = await _liveTarget(open, viewer, selected: selected);
    if (found == null) return null;
    final (:live, :identity) = found;
    return (
      viewer: live,
      targetOwned: false,
      facts: identity == null ? null : await _epochOf(open, identity, selected),
    );
  }

  Future<int?> _epochOf(
    Opener open,
    SsoIdentityRow identity,
    SsoIdentityRow? selected,
  ) async {
    if (_grants != null || selected != null) {
      final permission = await CharacterPermission.read(open, identity);
      if (!await _readable(open, permission)) return null;
    }
    final row = await ServerSsoGrants.assignment(open, identity.characterId);
    if (row == null || row.phase != 'serverHeld') return null;
    final epoch = _takeEpoch(row, identity.ownershipGeneration);
    return epoch != null && epoch < _maxGeneration ? epoch : null;
  }

  /// Whether the policy in force in [open] lets [permission] be read.
  ///
  /// A take asks this before it starts, for the signing character as for a
  /// selected one. Without [_grants] there is no policy to ask, and only the
  /// signing character can be taken.
  Future<bool> _readable(Opener open, CharacterPermission permission) async =>
      _grants
          ?.capabilities(
            permission,
            await SharingPolicyStore.scopePolicy(
              open.session,
              open.transaction,
            ),
          )
          .read ??
      false;

  Future<Sealed<IssuedCredential>?> confirmTake(
    Session session,
    String bearer,
    String proof,
    int generation,
    String ownerFingerprint,
  ) => Issuance.run(
    session,
    'esi-sso: confirm take',
    (open) async {
      await open.session.db.unsafeExecute(
        "SET LOCAL statement_timeout = '10s'",
        transaction: open.transaction,
      );
      final viewer = await _sessions.viewerForRefresh(
        open.session,
        bearer,
        transaction: open.transaction,
      );
      if (viewer == null ||
          !ssoDigestMatches(
            ownerFingerprint,
            _ownerFingerprint(viewer.identity),
          )) {
        return commit(null);
      }
      final row = await ServerSsoGrants.assignment(
        open,
        viewer.identity.characterId,
      );
      return commit(
        row != null &&
                row.phase == 'deviceReserved' &&
                row.generation == generation &&
                row.takeOwnershipGeneration ==
                    viewer.identity.ownershipGeneration &&
                _matches(row, ssoDigest(proof))
            ? _confirmed
            : null,
      );
    },
    settings: const TransactionSettings(
      isolationLevel: IsolationLevel.repeatableRead,
    ),
  );

  /// Confirms against the same target revision captured before local EVE approval.
  Future<Sealed<IssuedCredential>?> confirmSelected(
    Session session,
    SsoViewer viewer,
    SsoIdentityRow selected,
    String proof,
    int generation,
    String ownerFingerprint,
  ) => Issuance.run(
    session,
    'esi-sso: confirm selected take',
    (open) async {
      final budget = CharacterBudget(_now);
      await budget.limit(open);
      final target = await _liveIn(open, viewer, selected: selected);
      if (target == null ||
          !ssoDigestMatches(ownerFingerprint, _ownerFingerprint(target))) {
        return commit(null);
      }
      final row = await ServerSsoGrants.assignment(open, target.characterId);
      budget.remaining();
      return commit(
        row != null &&
                row.phase == 'deviceReserved' &&
                row.generation == generation &&
                row.takeOwnershipGeneration == target.ownershipGeneration &&
                _matches(row, ssoDigest(proof))
            ? _confirmed
            : null,
      );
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
      final own = await _ownTarget(session, viewer, selected, ssoDigest(proof));
      if (own == null || own.identity.characterId != character) {
        return SsoHandoffStatus.blocked;
      }
      final (:identity, :assigned, :read) = own;
      final ownership = identity.ownershipGeneration;
      // Without an epoch, a post-transfer request cannot prove that it is
      // new or report a prior outcome. It must not change the assignment.
      if (intent == null && ownership != 0) return SsoHandoffStatus.pending;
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
          if (await confirmSelected(
                session,
                viewer,
                identity,
                proof,
                row.generation,
                _ownerFingerprint(identity),
              ) ==
              null) {
            return SsoHandoffStatus.pending;
          }
          return await _reservation(session, row, identity);
        case 'serverHeld':
          if (row.generation >= _maxGeneration || row.vaultGeneration == null) {
            return intent == null
                ? SsoHandoffStatus.blocked
                : await _closeTake(session, viewer, row, selected);
          }
          current = await _inspectHolder(read);
          if (current == null) return SsoHandoffStatus.pending;
          // Leave serverHeld intact so confidential reauthorization can
          // repair an interrupted vault/assignment write.
          if (current.authorization.holder != ServerSsoGrants.holder ||
              current.authorization.generation != row.vaultGeneration) {
            return intent == null
                ? SsoHandoffStatus.blocked
                : await _closeTake(session, viewer, row, selected);
          }
          final started = _step(
            await _mutate(session, viewer, selected, 'esi-sso: take start', (
              Opener open,
              SsoIdentityRow access,
            ) async {
              if (access.authorityRevision != identity.authorityRevision) {
                return commit(SsoHandoffStatus.pending);
              }
              final permission = await CharacterPermission.read(open, access);
              if (permission.saved != SavedPermission.saved ||
                  permission.assignment?.vaultGeneration !=
                      row.vaultGeneration ||
                  (_grants != null || selected != null) &&
                      !await _readable(open, permission)) {
                return commit(SsoHandoffStatus.pending);
              }
              return commit(
                await _cas(
                      open,
                      row,
                      phase: 'toDevice',
                      generation: row.generation + 1,
                      digest: digest,
                      takeOwnership: ownership,
                    )
                    ? SsoHandoffStatus.released
                    : SsoHandoffStatus.pending,
              );
            }),
          );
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
      current ??= await _inspectHolder(read);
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
        final authorization = current.authorization;
        final park = await read.vault(() => _vault.park(authorization));
        if (park is! VaultSuccess<VaultAuthorization> ||
            park.value.generation != current.authorization.generation + 1) {
          return SsoHandoffStatus.pending;
        }
      }
      if (_beforeReservation case final probe?) await probe();
      final completed = _step(
        await _mutate(session, viewer, selected, 'esi-sso: take reserve', (
          Opener open,
          SsoIdentityRow target,
        ) async {
          if (target.authorityRevision !=
              identity.authorityRevision +
                  (assigned.phase == 'serverHeld' ? 1 : 0)) {
            return commit(SsoHandoffStatus.pending);
          }
          final held = await ServerSsoGrants.assignment(open, character);
          if (held == null ||
              held.phase != 'toDevice' ||
              held.generation != row.generation ||
              held.takeOwnershipGeneration != ownership ||
              !_matches(held, digest)) {
            return commit(SsoHandoffStatus.pending);
          }
          final parked = await open.session.db.unsafeQuery(
            '''
              SELECT generation FROM esi_token_vault WHERE "characterId"=@character::bigint
                AND status='parked' AND "sealedCredential" IS NULL AND "leaseUntil" IS NULL
                AND "holderKind"='server' AND "holderId"='server' FOR UPDATE
              ''',
            parameters: QueryParameters.named({'character': character}),
            transaction: open.transaction,
          );
          if (parked.isEmpty ||
              held.vaultGeneration != null &&
                  parked.single.single != held.vaultGeneration! + 1) {
            return commit(SsoHandoffStatus.pending);
          }
          if (!await _cas(
            open,
            held,
            phase: 'deviceReserved',
            generation: held.generation,
            digest: digest,
          )) {
            return commit(SsoHandoffStatus.pending);
          }
          await SsoOptInRow.db.deleteWhere(
            open.session,
            where: (t) =>
                t.identityId.equals(target.id!) &
                t.scopeClass.equals('characterSkills'),
            transaction: open.transaction,
          );
          return commit(SsoHandoffStatus.released);
        }),
      );
      if (!completed) {
        return SsoHandoffStatus.pending;
      }
      return await _reservation(session, row, identity);
    } finally {
      _gate.resume(character);
      _changing.remove(character);
    }
  }

  Future<({VaultAuthorization authorization, VaultStatus status})?>
  _inspectHolder(CharacterRead read) async =>
      switch (await read.vault(() => _vault.inspect(read.character))) {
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
          () async => _open(
            await _mutate(session, viewer, selected, 'esi-sso: release', (
              Opener open,
              SsoIdentityRow access,
            ) async {
              final row = await ServerSsoGrants.assignment(open, character);
              final digest = ssoDigest(proof);
              if (row == null ||
                  row.generation != generation ||
                  !_matches(row, digest)) {
                return commit(SsoHandoffStatus.blocked);
              }
              if (_releaseRecorded(row)) {
                return commit(SsoHandoffStatus.released);
              }
              if (row.phase != 'deviceReserved') {
                return commit(SsoHandoffStatus.blocked);
              }
              return commit(
                await _cas(
                      open,
                      row,
                      phase: 'serverReserved',
                      generation: generation,
                      digest: digest,
                    )
                    ? SsoHandoffStatus.released
                    : SsoHandoffStatus.pending,
              );
            }),
            SsoHandoffStatus.blocked,
          ),
        ) ??
        SsoHandoffStatus.pending;
  }

  /// Checks eligibility before the desktop stops reading, and that Skills is
  /// still asked for at all. This never reserves the target:
  /// [joinStandalone] repeats the owner and assignment checks after the stop.
  Future<Sealed<IssuedCredential>?> canJoin(
    Session session,
    SsoViewer viewer,
    SsoIdentityRow selected,
    String ownerFingerprint,
  ) => Issuance.run(session, 'esi-sso: check join', (open) async {
    final target = (await _lockedIn(open, viewer, selected))?.target;
    if (target == null ||
        target.authorityRevision != selected.authorityRevision ||
        !ssoDigestMatches(ownerFingerprint, _ownerFingerprint(target))) {
      return commit(null);
    }
    final policy = await SharingPolicyStore.scopePolicy(
      open.session,
      open.transaction,
    );
    if (policy == null ||
        policy.scopesForApproval(target.characterId, target.owner).isEmpty) {
      return commit(null);
    }
    return commit(
      await ServerSsoGrants.assignment(open, target.characterId) == null
          ? _eligible
          : null,
    );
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
          () async => _open(
            await _mutate(session, viewer, selected, 'esi-sso: join', (
              Opener open,
              SsoIdentityRow access,
            ) async {
              if (!ssoDigestMatches(
                ownerFingerprint,
                _ownerFingerprint(access),
              )) {
                return commit(SsoHandoffStatus.blocked);
              }
              final digest = ssoDigest(proof);
              final row = await ServerSsoGrants.assignment(open, character);
              if (row != null) {
                return commit(
                  row.generation == 1 &&
                          _matches(row, digest) &&
                          _releaseRecorded(row)
                      ? SsoHandoffStatus.released
                      : SsoHandoffStatus.blocked,
                );
              }
              open.beginWrite();
              await SsoHolderRow.db.insertRow(
                open.session,
                SsoHolderRow(
                  characterId: character,
                  phase: 'serverReserved',
                  generation: 1,
                  proofDigest: digest,
                ),
                transaction: open.transaction,
              );
              await SsoSessions.advanceAuthority(open, character);
              return commit(SsoHandoffStatus.released);
            }),
            SsoHandoffStatus.blocked,
          ),
        ) ??
        SsoHandoffStatus.pending;
  }

  /// Runs one holder write on the viewer's own selected character.
  ///
  /// The viewer's session and the character locks are taken first, in the
  /// established order; [work] then runs as the character's mutation. A
  /// `null` result means the session or character no longer qualified.
  Future<Sealed<SsoHandoffStatus>?> _mutate(
    Session session,
    SsoViewer viewer,
    SsoIdentityRow? selected,
    String reason,
    Future<RunEnd<SsoHandoffStatus>> Function(
      Opener open,
      SsoIdentityRow access,
    )
    work,
  ) => session.db.transaction((tx) async {
    final character = (selected ?? viewer.identity).characterId;
    final found = await PrivacyScopes.resolveWithFacts<SsoIdentityRow>(
      session,
      tx,
      character,
      (open) async {
        final access = await _lockedIn(open, viewer, selected);
        return access == null
            ? null
            : (
                viewer: access.actor.live,
                targetOwned: true,
                facts: access.target,
              );
      },
    );
    final own = found?.scope.own(character);
    if (found == null || own == null) return null;
    return found.scope.mutate(reason, own, (open) => work(open, found.facts));
  });

  /// The status a settled holder write reached, or [refused] when the write
  /// never ran.
  static SsoHandoffStatus _open(
    Sealed<SsoHandoffStatus>? sealed,
    SsoHandoffStatus refused,
  ) => sealed == null ? refused : Delivery.outcome<SsoHandoffStatus>(sealed);

  /// Whether a settled holder write reached [SsoHandoffStatus.released].
  static bool _step(Sealed<SsoHandoffStatus>? sealed) =>
      _open(sealed, SsoHandoffStatus.blocked) == SsoHandoffStatus.released;

  Future<CharacterAccess?> _lockedIn(
    Opener open,
    SsoViewer viewer,
    SsoIdentityRow? selection,
  ) async {
    final selected = selection ?? viewer.identity;
    // Legacy actor-only requests use the established session write limits.
    final budget = selection == null ? null : CharacterBudget(_now);
    await budget?.limit(open);
    final access = await _sessions.lockAccess(
      open,
      viewer,
      selected.characterId,
      bounded: budget != null,
    );
    await budget?.limit(open);
    final target = access?.target;
    if (target == null ||
        target.blocked ||
        target.id != selected.id ||
        target.ownershipGeneration != selected.ownershipGeneration) {
      return null;
    }
    return access;
  }

  /// The take intent's reads (design D14, D6): a scope from the caller's
  /// live session, then the live selected identity and its holder
  /// assignment through the scope's own-account key, in one transaction.
  Future<
    ({SsoIdentityRow identity, SsoHolderRow? assigned, CharacterRead read})?
  >
  _ownTarget(
    Session session,
    SsoViewer before,
    SsoIdentityRow? selected,
    String digest,
  ) => session.db.transaction((tx) async {
    final found = await PrivacyScopes.resolveWithFacts<SsoViewer>(
      session,
      tx,
      0,
      (open) async => switch (await _sessions.viewerById(open, before.live)) {
        final current? => (
          viewer: current.live,
          targetOwned: false,
          facts: current,
        ),
        null => null,
      },
    );
    if (found == null || !_same(found.facts, before)) return null;
    final (:scope, facts: SsoViewer current) = found;
    return OwnRead.open(
      session,
      await OwnRead.run(session, scope.readKey(), (key) async {
        final identity = selected == null
            ? current.identity
            : await SsoSessions.ownIdentity(key, selected.characterId);
        if (identity == null ||
            (selected != null && !_usable(identity, selected))) {
          return null;
        }
        final read = await key.ownCharacter(identity.characterId);
        if (read == null) return null;
        return (
          identity: identity,
          assigned: await CharacterPermission.ownHolder(
            key,
            identity.characterId,
            proof: digest,
          ),
          read: read,
        );
      }),
    );
  });

  Future<SsoIdentityRow?> _liveIn(
    Opener open,
    SsoViewer before, {
    SsoIdentityRow? selected,
  }) async => (await _liveTarget(open, before, selected: selected))?.identity;

  /// The viewer's live session as [before] saw it, and [selected] (or the
  /// signing character) when it is still usable on the viewer's account.
  Future<({LiveViewer live, SsoIdentityRow? identity})?> _liveTarget(
    Opener open,
    SsoViewer before, {
    SsoIdentityRow? selected,
  }) async {
    final current = await _sessions.viewerById(open, before.live);
    if (current == null || !_same(current, before)) return null;
    if (selected == null) {
      return (live: current.live, identity: current.identity);
    }
    final target = await SsoIdentityRow.db.findById(
      open.session,
      selected.id!,
      transaction: open.transaction,
    );
    return (
      live: current.live,
      identity:
          target != null &&
              target.accountId == current.accountId &&
              _usable(target, selected)
          ? target
          : null,
    );
  }

  static bool _same(SsoViewer current, SsoViewer before) =>
      current.identity.id == before.identity.id &&
      current.identity.ownershipGeneration ==
          before.identity.ownershipGeneration;

  static bool _usable(SsoIdentityRow target, SsoIdentityRow selected) =>
      target.id == selected.id &&
      !target.blocked &&
      !target.awaitingSignIn &&
      target.authorityRevision == selected.authorityRevision &&
      target.ownershipGeneration == selected.ownershipGeneration;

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
    final closed = _step(
      await _mutate(session, viewer, selected, 'esi-sso: close take', (
        Opener open,
        SsoIdentityRow identity,
      ) async {
        if (selected != null &&
            selected.authorityRevision != identity.authorityRevision) {
          return commit(SsoHandoffStatus.pending);
        }
        final locked = await open.session.db.unsafeQuery(
          'SELECT id FROM esi_holder_assignment WHERE id = @id FOR UPDATE',
          parameters: QueryParameters.named({'id': row.id}),
          transaction: open.transaction,
        );
        if (locked.isEmpty) return commit(SsoHandoffStatus.pending);
        final now = _now().toUtc();
        open.beginWrite();
        final rows = await open.session.db.unsafeQuery(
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
          transaction: open.transaction,
        );
        return commit(
          rows.isNotEmpty
              ? SsoHandoffStatus.released
              : SsoHandoffStatus.pending,
        );
      }),
    );
    return closed ? SsoHandoffStatus.notAccepted : SsoHandoffStatus.pending;
  }

  static const _confirmed = IssuedCredential({'status': 'confirmed'});
  static const _eligible = IssuedCredential({'status': 'eligible'});

  static bool _matches(SsoHolderRow row, String digest) {
    final stored = row.proofDigest;
    return stored != null && ssoDigestMatches(digest, stored);
  }

  static String _ownerFingerprint(SsoIdentityRow row) =>
      ssoDigest('${row.characterId}:${row.owner}');

  static Future<SsoDeviceReservation> _reservation(
    Session session,
    SsoHolderRow row,
    SsoIdentityRow viewer,
  ) async {
    final issued = await Issuance.run(
      session,
      'esi-sso: device reservation',
      (open) async => commit(
        IssuedCredential({
          'generation': '${row.generation}',
          'ownerFingerprint': _ownerFingerprint(viewer),
        }),
      ),
    );
    return SsoDeviceReservation(issued!);
  }

  static Future<bool> _cas(
    Opener open,
    SsoHolderRow row, {
    required String phase,
    required int generation,
    required String digest,
    int? takeOwnership,
  }) async {
    final rows = await open.session.db.unsafeQuery(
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
      transaction: open.transaction,
    );
    if (rows.isEmpty) return false;
    open.beginWrite();
    await SsoSessions.advanceAuthority(open, row.characterId);
    return true;
  }
}
