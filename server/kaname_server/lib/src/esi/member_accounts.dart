import 'package:kaname_esi_sso/kaname_esi_sso.dart';
import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../privacy/privacy_scope.dart';
import 'character_permission.dart';
import 'esi_call_log_store.dart';
import 'member_roster_store.dart';
import 'proof_admission.dart';
import 'sso_sessions.dart';

/// The numbers of the account and signing session that started a link
/// attempt, as the attempt keeps them (design D14: no viewer is stored).
typedef LinkSource = ({int account, int session, int character});

/// Exact live account and signing session acting in this request.
typedef MemberActor = ({
  int account,
  int session,
  int character,
  LiveViewer live,
});

/// Membership and control observed before confirming removal. A zero
/// generation with the unassigned phase represents no assignment row.
typedef UnlinkChoice = ({
  int revision,
  int generation,
  String phase,
  bool remove,
});

/// What an account change reached (design D8).
///
/// Either it was refused before any lock was taken, which says nothing about
/// another account, or its locked body ran and its outcome is sealed for
/// `Delivery.outcome`.
sealed class AccountChange<T> {
  const AccountChange();
}

/// Refused before any character lock: [denied] when the acting session was
/// not live, otherwise the target was not the viewer's (a foreign and a
/// missing character read alike) or the proof had already lapsed.
final class ChangeRefused<T> extends AccountChange<T> {
  /// Creates the refusal.
  const ChangeRefused({required this.denied});

  /// Whether the acting session was missing, expired or not the signer.
  final bool denied;
}

/// The locked body ran; its outcome is sealed.
final class ChangeSettled<T> extends AccountChange<T> {
  /// Creates the result.
  const ChangeSettled(this.outcome);

  /// The outcome of the viewer's own write.
  final Sealed<T> outcome;
}

/// How a link write ended.
sealed class MemberLinkResult {
  const MemberLinkResult();
}

/// The character is on the source account, newly or already.
final class Linked extends MemberLinkResult {
  /// Creates the result.
  const Linked({
    required this.character,
    required this.name,
    this.absorbed = false,
    this.undoIssued = false,
  });

  /// Verified EVE subject and display name.
  final int character;

  /// Name from fresh identity proof, not another account's roster.
  final String name;

  /// A restrictive delete retired the previous empty account.
  final bool absorbed;

  /// Whether this addition issued an Undo proof to the initiating request
  /// (design D11). The proof itself is never part of the outcome.
  final bool undoIssued;

  /// The reply of an addition that issued no Undo proof.
  Map<String, Object?> plainResult() => {
    'status': 'alreadyLinked',
    'characterId': '$character',
    'characterName': name,
  };
}

/// The character belongs to another account with other characters; nothing
/// was written.
final class OnAnotherAccount extends MemberLinkResult {
  /// Creates the result.
  const OnAnotherAccount();
}

/// The character's EVE owner changed: a transfer was recorded and nothing was
/// linked.
final class LinkOwnershipChanged extends MemberLinkResult {
  /// Creates the result.
  const LinkOwnershipChanged();
}

/// The link was refused or its proof or session was no longer good.
final class LinkRefused extends MemberLinkResult {
  /// Creates the result.
  const LinkRefused();
}

/// Admission result of the dedicated keep-only detach.
enum UndoResult { undone, expired, refused, denied }

/// The ranks and contributing guest presented at confirmation.
typedef RemovalEffect = ({
  MemberState rank,
  MemberState remaining,
  String? name,
});

/// The account writes and their short, ordered Postgres transactions.
final class MemberAccounts {
  /// Shares session validation and the durable privacy fence with SSO.
  ///
  /// [afterActorLock] lets tests pause after locking the exact acting session,
  /// before checking its live authority, without waiting on a SQL statement.
  const MemberAccounts(this._sessions, this._callLog, {this._afterActorLock});

  final SsoSessions _sessions;
  final EsiCallLogStore _callLog;
  final Future<void> Function(Session, Transaction)? _afterActorLock;

  /// Links only verified claims to the original live actor before expiry.
  ///
  /// The fresh proof is the target (design D8): the link runs as a mutation
  /// on the [ProvenCharacter] made at verification (design D14), in a
  /// transaction of its own, so a caller naming a character without proof
  /// reaches none of it. A lapsed proof is refused before any work.
  Future<AccountChange<MemberLinkResult>> link(
    Session session,
    MemberActor actor,
    ProvenCharacter proven,
    DateTime expires,
    DateTime Function() now,
    int browserAttempt, {
    bool issueUndo = false,
  }) async {
    final claims = proven.claims;
    final ProofAdmission admit = ProofAdmission(
      expires.isBefore(claims.expiresAt) ? expires : claims.expiresAt,
      now,
    );
    if (!admit()) return const ChangeRefused(denied: false);
    final sealed = await PrivacyScopes.mutateProven<MemberLinkResult>(
      session,
      'esi-sso: link',
      proven,
      actor.live,
      (open, proven) async {
        try {
          return await _link(
            open,
            actor,
            proven,
            admit,
            browserAttempt,
            issueUndo: issueUndo,
          );
        } on SsoProofExpired {
          return abort(const LinkRefused());
        }
      },
      onForeignKeyViolation: const LinkRefused(),
    );
    return ChangeSettled(sealed);
  }

  Future<RunEnd<MemberLinkResult>> _link(
    Opener open,
    MemberActor actor,
    ProvenCharacter proven,
    ProofAdmission admit,
    int browserAttempt, {
    required bool issueUndo,
  }) async {
    final claims = proven.claims;
    final session = open.session;
    final tx = open.transaction;
    if (!admit()) return commit(const LinkRefused());
    await SsoSessions.lockCharacters(open, actor.character, claims.characterId);
    final target = await _character(open, claims.characterId);
    if (!admit() ||
        target != null &&
            !_sessions.browserProofIsCurrent(target, browserAttempt)) {
      return commit(const LinkRefused());
    }
    final previous = target?.accountId;
    final mains = await SsoSessions.lockAccountMains(
      open,
      actor.account,
      previous: previous,
    );
    if (!await _lockActor(open, actor) || !admit() || mains.actor == null) {
      return commit(const LinkRefused());
    }
    if (target != null) {
      if (target.owner != claims.owner) {
        open.beginWrite();
        final (:moved, :expired) = await SsoSessions.transferLocked(
          open,
          target,
          claims,
          mains.previous,
          admit: admit,
        );
        if (expired || moved == null) return abort(const LinkRefused());
        if (!await _sessions.recordTransferFence(
          open,
          moved.id!,
          admit: admit,
        )) {
          return abort(const LinkRefused());
        }
        return commit(const LinkOwnershipChanged());
      }
      if (target.blocked || target.awaitingSignIn) {
        return commit(const LinkRefused());
      }
      if (previous == actor.account) {
        return commit(Linked(character: claims.characterId, name: claims.name));
      }
    }
    if (previous != null) {
      final second = await SsoIdentityRow.db.findFirstRow(
        session,
        where: (t) =>
            t.accountId.equals(previous) & t.id.notEquals(target!.id!),
        transaction: tx,
      );
      if (second != null) return commit(const OnAnotherAccount());
    }
    if (target?.wasDetached == true) {
      // A first exclusion takes the release lock after the actor lock.
      // Recheck proof freshness there, before writing either change.
      open.beginWrite();
      if (!await _callLog.excludeAccount(open, actor.account, admit: admit)) {
        return abort(const LinkRefused());
      }
    } else if (!admit()) {
      return commit(const LinkRefused());
    }
    open.beginWrite();
    final SsoIdentityRow linked;
    int? insertedIdentity;
    if (target == null) {
      final inserted = await SsoIdentityRow.db.insertRow(
        session,
        SsoIdentityRow(
          characterId: claims.characterId,
          characterName: claims.name,
          owner: claims.owner,
          blocked: false,
          accountId: actor.account,
          authorityRevision: 1,
        ),
        transaction: tx,
      );
      insertedIdentity = inserted.id!;
      linked = inserted;
    } else {
      linked = await SsoIdentityRow.db.updateRow(
        session,
        target.copyWith(
          accountId: actor.account,
          linkDigest: null,
          linkExpiresAt: null,
          characterName: claims.name,
          authorityRevision: SsoSessions.nextRevision(target),
          membershipRevision: SsoSessions.nextMembership(target),
        ),
        columns: (t) => [
          t.accountId,
          t.characterName,
          t.authorityRevision,
          t.membershipRevision,
          t.linkDigest,
          t.linkExpiresAt,
        ],
        transaction: tx,
      );
    }
    if (previous != null) {
      final ended = await SsoSessionRow.db.deleteWhere(
        session,
        where: (t) => t.accountId.equals(previous),
        transaction: tx,
      );
      if (ended.isNotEmpty) open.sessionsEnded(previous);
      // The restrictive delete is also the future product-data check.
      await MemberAccountRow.db.deleteWhere(
        session,
        where: (t) => t.id.equals(previous),
        transaction: tx,
      );
    }
    if (!admit()) return abort(const LinkRefused());
    final proof = issueUndo ? newOAuthProof() : null;
    DateTime? deadline;
    if (proof != null) {
      final hash = await _verifier(open, actor, linked, proof);
      deadline = admit.now().toUtc().add(const Duration(minutes: 5));
      await SsoIdentityRow.db.updateRow(
        session,
        linked.copyWith(linkDigest: hash, linkExpiresAt: deadline),
        columns: (t) => [t.linkDigest, t.linkExpiresAt],
        transaction: tx,
      );
    }
    if (!admit() || await _sessions.viewerById(open, actor.live) == null) {
      return abort(const LinkRefused());
    }
    if (insertedIdentity != null) {
      final identity = insertedIdentity;
      open.afterCommit(() => _sessions.identityCommitted(identity));
    }
    if (proof != null) {
      open.issue(
        IssuedCredential({
          'status': previous != null ? 'absorbed' : 'added',
          'characterId': '${claims.characterId}',
          'characterName': claims.name,
          'undoProof': proof,
          'expiresAt': deadline!.toIso8601String(),
        }),
      );
    }
    return commit(
      Linked(
        character: claims.characterId,
        name: claims.name,
        absorbed: previous != null,
        undoIssued: proof != null,
      ),
    );
  }

  /// Makes a linked, unblocked character main without changing any session.
  ///
  /// [viewer] names the acting session; the live lookup runs in the
  /// operation's own transaction (see [_change]).
  Future<AccountChange<MemberAccountStatus>> makeMain(
    Session session,
    SessionRef viewer,
    int character, {
    int? revision,
    int? expectedMain,
  }) => _change(
    session,
    viewer,
    character,
    null,
    revision: revision,
    expectedMain: expectedMain,
  );

  /// Detaches a non-main character and deletes its sessions atomically.
  Future<AccountChange<MemberAccountStatus>> unlink(
    Session session,
    SessionRef viewer,
    int character,
    UnlinkChoice choice, {
    int? expectedMain,
    RemovalEffect? effect,
  }) => _change(
    session,
    viewer,
    character,
    choice,
    expectedMain: expectedMain,
    effect: effect,
  );

  /// Resolves the acting session and whether [character] is on its account
  /// in one statement, ahead of any lock (design D8).
  ///
  /// The actor is resolved first, as every live lookup does: a missing
  /// session refuses, and an expired one has its exact row deleted and
  /// committed before expiry is reported. A foreign and a missing target give
  /// the same refusal before any character lock is taken.
  Future<({PrivacyScope scope, int signer, LiveViewer live})?> _resolve(
    Session session,
    Transaction tx,
    SessionRef viewer,
    int character,
  ) async {
    final found = await PrivacyScopes.resolveWithFacts<SsoViewer>(
      session,
      tx,
      character,
      (open) async {
        final lookup = await _sessions.actorTargeting(open, viewer, character);
        return lookup == null
            ? null
            : (
                viewer: lookup.viewer.live,
                targetOwned: lookup.targetOwned,
                facts: lookup.viewer,
              );
      },
    );
    return found == null
        ? null
        : (
            scope: found.scope,
            signer: found.facts.identity.characterId,
            live: found.facts.live,
          );
  }

  Future<AccountChange<MemberAccountStatus>> _change(
    Session session,
    SessionRef viewer,
    int character,
    UnlinkChoice? choice, {
    int? expectedMain,
    int? revision,
    RemovalEffect? effect,
  }) => PrivacyScopes.transaction(session, (tx) async {
    final found = await _resolve(session, tx, viewer, character);
    if (found == null) return const ChangeRefused(denied: true);
    final (:scope, :signer, :live) = found;
    final own = scope.own(character);
    if (own == null) return const ChangeRefused(denied: false);
    final actor = (
      account: scope.account,
      session: scope.sessionId,
      character: signer,
      live: live,
    );
    return ChangeSettled(
      await scope.mutate('esi-sso: account change', own, (open) async {
        final session = open.session;
        final tx = open.transaction;
        await SsoSessions.lockCharacters(open, actor.character, character);
        final main = (await SsoSessions.lockAccountMains(
          open,
          actor.account,
        )).actor;
        if (main == null || !await _lockActor(open, actor)) {
          return commit(MemberAccountStatus.denied);
        }
        final target = await _character(open, character);
        if (target == null ||
            target.accountId != actor.account ||
            (choice == null && target.blocked)) {
          return commit(MemberAccountStatus.refused);
        }
        final id = target.id!;
        if (expectedMain != null) {
          final current = await SsoIdentityRow.db.findById(
            session,
            main,
            transaction: tx,
          );
          if (current?.characterId != expectedMain || target.awaitingSignIn) {
            return commit(MemberAccountStatus.refused);
          }
        }
        if (choice == null) {
          if (revision != null && target.authorityRevision != revision) {
            return commit(MemberAccountStatus.refused);
          }
          if (id != main) {
            open.beginWrite();
            await SsoSessions.replaceMain(open, actor.account, id);
          }
          return commit(MemberAccountStatus.mainChanged);
        }
        if (id == main) return commit(MemberAccountStatus.mainRequired);
        if (target.authorityRevision != choice.revision) {
          return commit(MemberAccountStatus.refused);
        }
        final permission = await CharacterPermission.read(open, target);
        final assignment = permission.assignment;
        if ((assignment?.phase ?? 'unassigned') != choice.phase ||
            (assignment?.generation ?? 0) != choice.generation ||
            choice.remove && !permission.canRemove) {
          return commit(MemberAccountStatus.refused);
        }
        if (effect != null) {
          final actual = await MemberRosterStore.consequence(
            open,
            actor.account,
            id,
          );
          final warn =
              actual.rank == MemberState.member &&
              actual.remaining == MemberState.guest;
          if (effect.rank != actual.rank ||
              effect.remaining != actual.remaining ||
              effect.name != (warn ? actual.name : null)) {
            return commit(MemberAccountStatus.refused);
          }
        }
        // Recheck after the vault lock wait, before either half of the write.
        if (await _sessions.viewerById(open, actor.live) == null) {
          return commit(MemberAccountStatus.denied);
        }
        open.beginWrite();
        if (choice.remove) await permission.erase(open);
        await _detach(open, target);
        return commit(
          actor.character == character
              ? MemberAccountStatus.selfUnlinked
              : MemberAccountStatus.unlinked,
        );
      }),
    );
  });

  static Future<void> _detach(Opener open, SsoIdentityRow target) async {
    final session = open.session;
    final tx = open.transaction;
    await SsoIdentityRow.db.updateRow(
      session,
      target.copyWith(
        accountId: null,
        linkDigest: null,
        linkExpiresAt: null,
        wasDetached: true,
        authorityRevision: SsoSessions.nextRevision(target),
        membershipRevision: SsoSessions.nextMembership(target),
      ),
      columns: (t) => [
        t.accountId,
        t.wasDetached,
        t.authorityRevision,
        t.membershipRevision,
        t.linkDigest,
        t.linkExpiresAt,
      ],
      transaction: tx,
    );
    final ended = await SsoSessionRow.db.deleteWhere(
      session,
      where: (t) => t.identityId.equals(target.id!),
      transaction: tx,
    );
    for (final account in {for (final row in ended) row.accountId}) {
      open.sessionsEnded(account);
    }
  }

  static Future<String> _verifier(
    Opener open,
    MemberActor actor,
    SsoIdentityRow target,
    String proof,
  ) async {
    final account = (await MemberAccountRow.db.findById(
      open.session,
      actor.account,
      transaction: open.transaction,
    ))!;
    return ssoDigest(
      'link-undo-v1:${actor.session}:${actor.account}:${target.id}:${target.ownershipGeneration}:${account.mainGeneration}:$proof',
    );
  }

  /// Withhold a stale action even if the original browser still has its proof.
  ///
  /// The held reply, or the plain one when no proof was issued, is issued to
  /// this request when the proof, the actor and the character still hold, and
  /// `null` otherwise (design D11).
  Future<Sealed<IssuedCredential>?> collect(
    Session s,
    MemberActor actor,
    Linked result,
    Sealed<IssuedCredential>? credential,
  ) => Issuance.run(
    s,
    'esi-sso: collect link',
    (open) async {
      final target = await _character(open, result.character);
      if (target == null || target.accountId != actor.account) {
        return commit(null);
      }
      final held = credential == null ? null : open(credential);
      if (held?.reply case {
        'undoProof': final String proof,
        'expiresAt': final String expires,
      }) {
        if (!await _matches(open, actor, target, proof) ||
            !_sessions.proofIsFresh(DateTime.parse(expires))) {
          return commit(null);
        }
      }
      return commit(
        await _sessions.viewerById(open, actor.live) == null
            ? null
            : held ?? IssuedCredential(result.plainResult()),
      );
    },
    settings: const TransactionSettings(
      isolationLevel: IsolationLevel.repeatableRead,
    ),
  );

  static Future<bool> _matches(
    Opener open,
    MemberActor actor,
    SsoIdentityRow target,
    String proof,
  ) async {
    final digest = target.linkDigest;
    return digest != null &&
        target.linkExpiresAt != null &&
        ssoDigestMatches(await _verifier(open, actor, target, proof), digest);
  }

  /// Redeems a single exact addition under the unlink locks. This operation
  /// cannot delete permissions or revive a retired account (C2).
  ///
  /// The acting session and whether [character] is on its account come from
  /// one lookup ahead of any lock, as for [makeMain]; a foreign and a missing
  /// character are `refused` alike.
  Future<AccountChange<UndoResult>> undo(
    Session s,
    SessionRef viewer,
    int character,
    String proof,
  ) => PrivacyScopes.transaction(s, (tx) async {
    await s.db.unsafeExecute(
      SsoSessions.rosterStatementBudget,
      transaction: tx,
    );
    final found = await _resolve(s, tx, viewer, character);
    if (found == null) return const ChangeRefused(denied: true);
    final (:scope, :signer, :live) = found;
    final own = scope.own(character);
    if (own == null) return const ChangeRefused(denied: false);
    final actor = (
      account: scope.account,
      session: scope.sessionId,
      character: signer,
      live: live,
    );
    return ChangeSettled(
      await scope.mutate('esi-sso: undo link', own, (open) async {
        await SsoSessions.lockCharacters(open, actor.character, character);
        final main = (await SsoSessions.lockAccountMains(
          open,
          actor.account,
        )).actor;
        if (main == null || !await _lockActor(open, actor)) {
          return commit(UndoResult.denied);
        }
        final target = await _character(open, character);
        if (target == null ||
            target.accountId != actor.account ||
            target.id == main ||
            !await _matches(open, actor, target, proof)) {
          return commit(UndoResult.refused);
        }
        if (await _sessions.viewerById(open, actor.live) == null) {
          return commit(UndoResult.denied);
        }
        if (!_sessions.proofIsFresh(target.linkExpiresAt!)) {
          return commit(UndoResult.expired);
        }
        open.beginWrite();
        await _detach(open, target);
        return commit(UndoResult.undone);
      }),
    );
  });

  Future<bool> _lockActor(Opener open, MemberActor actor) async {
    if (!await SsoSessions.lockSession(open, actor.session)) {
      return false;
    }
    final barrier = _afterActorLock;
    if (barrier != null) await barrier(open.session, open.transaction);
    final live = await _sessions.viewerById(open, actor.live);
    return live?.identity.characterId == actor.character;
  }

  static Future<SsoIdentityRow?> _character(Opener open, int character) =>
      SsoIdentityRow.db.findFirstRow(
        open.session,
        where: (t) => t.characterId.equals(character),
        transaction: open.transaction,
      );
}
