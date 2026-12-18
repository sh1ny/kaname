import 'package:kaname_esi_sso/kaname_esi_sso.dart';
import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../privacy/privacy_scope.dart';
import 'character_permission.dart';
import 'esi_call_log_store.dart';
import 'member_roster_store.dart';
import 'sso_sessions.dart';

/// Exact live account and signing session that started a link attempt.
typedef MemberActor = ({int account, int session, int character});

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
    this.proof,
    this.expires,
  });

  /// Verified EVE subject and display name.
  final int character;

  /// Name from fresh identity proof, not another account's roster.
  final String name;

  /// A restrictive delete retired the previous empty account.
  final bool absorbed;

  /// Clear only in the private result of a new, negotiated addition.
  final String? proof;

  /// Original absolute deadline. Recollection never extends it.
  final DateTime? expires;

  /// Payload for the exact initiating credential only.
  Map<String, Object?> privateResult() => {
    'status': proof == null
        ? 'alreadyLinked'
        : absorbed
        ? 'absorbed'
        : 'added',
    'characterId': '$character',
    'characterName': name,
    'undoProof': ?proof,
    'expiresAt': ?expires?.toIso8601String(),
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
  /// on a [ProvenCharacter] in a transaction of its own, so a caller naming a
  /// character without proof reaches none of it. A lapsed proof is refused
  /// before any work.
  Future<AccountChange<MemberLinkResult>> link(
    Session session,
    MemberActor actor,
    CcpVerifiedIdentity claims,
    DateTime expires,
    DateTime Function() now,
    int browserAttempt, {
    bool issueUndo = false,
  }) async {
    bool fresh() {
      final at = now();
      return at.isBefore(expires) && at.isBefore(claims.expiresAt);
    }

    final proven = ProvenCharacter.fromProof(claims, now: now());
    if (proven == null || !fresh()) return const ChangeRefused(denied: false);
    final sealed = await PrivacyScopes.mutateProven<MemberLinkResult>(
      session,
      'esi-sso: link',
      proven,
      (open) async {
        final session = open.session;
        final tx = open.transaction;
        try {
          return await _link(
            open,
            session,
            tx,
            actor,
            claims,
            fresh,
            browserAttempt,
            issueUndo: issueUndo,
            now: now,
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
    Session session,
    Transaction tx,
    MemberActor actor,
    CcpVerifiedIdentity claims,
    bool Function() fresh,
    int browserAttempt, {
    required bool issueUndo,
    required DateTime Function() now,
  }) async {
    if (!fresh()) return commit(const LinkRefused());
    await SsoSessions.lockCharacters(
      session,
      tx,
      actor.character,
      claims.characterId,
    );
    final target = await _character(session, tx, claims.characterId);
    if (!fresh() ||
        target != null &&
            !_sessions.browserProofIsCurrent(target, browserAttempt)) {
      return commit(const LinkRefused());
    }
    final previous = target?.accountId;
    final mains = await SsoSessions.lockAccountMains(
      session,
      tx,
      actor.account,
      previous: previous,
    );
    if (!await _lockActor(session, tx, actor) ||
        !fresh() ||
        mains.actor == null) {
      return commit(const LinkRefused());
    }
    if (target != null) {
      if (target.owner != claims.owner) {
        open.beginWrite();
        final moved = (await SsoSessions.transferLocked(
          session,
          tx,
          target,
          claims,
          mains.previous,
          admit: fresh,
        ))!;
        await _sessions.recordTransferFence(
          session,
          tx,
          moved.id!,
          admit: fresh,
        );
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
      if (!await _callLog.excludeAccount(
        session,
        tx,
        actor.account,
        admit: fresh,
      )) {
        return abort(const LinkRefused());
      }
    } else if (!fresh()) {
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
      await SsoSessionRow.db.deleteWhere(
        session,
        where: (t) => t.accountId.equals(previous),
        transaction: tx,
      );
      // The restrictive delete is also the future product-data check.
      await MemberAccountRow.db.deleteWhere(
        session,
        where: (t) => t.id.equals(previous),
        transaction: tx,
      );
    }
    if (!fresh()) throw const SsoProofExpired();
    final proof = issueUndo ? newOAuthProof() : null;
    DateTime? deadline;
    if (proof != null) {
      final hash = await _verifier(session, tx, actor, linked, proof);
      deadline = now().toUtc().add(const Duration(minutes: 5));
      await SsoIdentityRow.db.updateRow(
        session,
        linked.copyWith(linkDigest: hash, linkExpiresAt: deadline),
        columns: (t) => [t.linkDigest, t.linkExpiresAt],
        transaction: tx,
      );
    }
    if (!fresh() ||
        await _sessions.viewerById(
              session,
              actor.session,
              actor.account,
              transaction: tx,
            ) ==
            null) {
      throw const SsoProofExpired();
    }
    if (insertedIdentity != null) {
      final identity = insertedIdentity;
      open.afterCommit(() => _sessions.identityCommitted(identity));
    }
    return commit(
      Linked(
        character: claims.characterId,
        name: claims.name,
        absorbed: previous != null,
        proof: proof,
        expires: deadline,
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
  Future<({PrivacyScope scope, int signer})?> _resolve(
    Session session,
    Transaction tx,
    SessionRef viewer,
    int character,
  ) async {
    final found = await PrivacyScopes.resolveWithFacts<int>(
      session,
      tx,
      character,
      (open) async {
        final lookup = await _sessions.actorTargeting(
          open.session,
          open.transaction,
          viewer,
          character,
        );
        return lookup == null
            ? null
            : (
                viewer: (
                  account: lookup.viewer.accountId,
                  session: lookup.viewer.sessionId,
                ),
                targetOwned: lookup.targetOwned,
                facts: lookup.viewer.identity.characterId,
              );
      },
    );
    return found == null ? null : (scope: found.scope, signer: found.facts);
  }

  Future<AccountChange<MemberAccountStatus>> _change(
    Session session,
    SessionRef viewer,
    int character,
    UnlinkChoice? choice, {
    int? expectedMain,
    int? revision,
    RemovalEffect? effect,
  }) => session.db.transaction((tx) async {
    final found = await _resolve(session, tx, viewer, character);
    if (found == null) return const ChangeRefused(denied: true);
    final (:scope, :signer) = found;
    final own = scope.own(character);
    if (own == null) return const ChangeRefused(denied: false);
    final actor = (
      account: scope.account,
      session: scope.sessionId,
      character: signer,
    );
    return ChangeSettled(
      await scope.mutate('esi-sso: account change', own, (open) async {
        final session = open.session;
        final tx = open.transaction;
        await SsoSessions.lockCharacters(
          session,
          tx,
          actor.character,
          character,
        );
        final main = (await SsoSessions.lockAccountMains(
          session,
          tx,
          actor.account,
        )).actor;
        if (main == null || !await _lockActor(session, tx, actor)) {
          return commit(MemberAccountStatus.denied);
        }
        final target = await _character(session, tx, character);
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
            await SsoSessions.replaceMain(session, tx, actor.account, id);
          }
          return commit(MemberAccountStatus.mainChanged);
        }
        if (id == main) return commit(MemberAccountStatus.mainRequired);
        if (target.authorityRevision != choice.revision) {
          return commit(MemberAccountStatus.refused);
        }
        final permission = await CharacterPermission.read(session, tx, target);
        final assignment = permission.assignment;
        if ((assignment?.phase ?? 'unassigned') != choice.phase ||
            (assignment?.generation ?? 0) != choice.generation ||
            choice.remove && !permission.canRemove) {
          return commit(MemberAccountStatus.refused);
        }
        if (effect != null) {
          final actual = await MemberRosterStore.consequence(
            session,
            tx,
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
        if (await _sessions.viewerById(
              session,
              actor.session,
              actor.account,
              transaction: tx,
            ) ==
            null) {
          return commit(MemberAccountStatus.denied);
        }
        open.beginWrite();
        if (choice.remove) await permission.erase(session, tx);
        await _detach(session, tx, target);
        return commit(
          actor.character == character
              ? MemberAccountStatus.selfUnlinked
              : MemberAccountStatus.unlinked,
        );
      }),
    );
  });

  static Future<void> _detach(
    Session session,
    Transaction tx,
    SsoIdentityRow target,
  ) async {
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
    await SsoSessionRow.db.deleteWhere(
      session,
      where: (t) => t.identityId.equals(target.id!),
      transaction: tx,
    );
  }

  static Future<String> _verifier(
    Session s,
    Transaction tx,
    MemberActor actor,
    SsoIdentityRow target,
    String proof,
  ) async {
    final account = (await MemberAccountRow.db.findById(
      s,
      actor.account,
      transaction: tx,
    ))!;
    return ssoDigest(
      'link-undo-v1:${actor.session}:${actor.account}:${target.id}:${target.ownershipGeneration}:${account.mainGeneration}:$proof',
    );
  }

  /// Withhold a stale action even if the original browser still has its proof.
  Future<bool> collectible(Session s, MemberActor actor, Linked result) =>
      s.db.transaction(
        (tx) async {
          final target = await _character(s, tx, result.character);
          if (target == null || target.accountId != actor.account) return false;
          if (result.proof case final proof?) {
            if (!await _matches(s, tx, actor, target, proof) ||
                !_sessions.proofIsFresh(result.expires!)) {
              return false;
            }
          }
          return await _sessions.viewerById(
                s,
                actor.session,
                actor.account,
                transaction: tx,
              ) !=
              null;
        },
        settings: const TransactionSettings(
          isolationLevel: IsolationLevel.repeatableRead,
        ),
      );

  static Future<bool> _matches(
    Session s,
    Transaction tx,
    MemberActor actor,
    SsoIdentityRow target,
    String proof,
  ) async {
    final digest = target.linkDigest;
    return digest != null &&
        target.linkExpiresAt != null &&
        ssoDigestMatches(await _verifier(s, tx, actor, target, proof), digest);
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
  ) => s.db.transaction((tx) async {
    await s.db.unsafeExecute(
      SsoSessions.rosterStatementBudget,
      transaction: tx,
    );
    final found = await _resolve(s, tx, viewer, character);
    if (found == null) return const ChangeRefused(denied: true);
    final (:scope, :signer) = found;
    final own = scope.own(character);
    if (own == null) return const ChangeRefused(denied: false);
    final actor = (
      account: scope.account,
      session: scope.sessionId,
      character: signer,
    );
    return ChangeSettled(
      await scope.mutate('esi-sso: undo link', own, (open) async {
        final s = open.session;
        final tx = open.transaction;
        await SsoSessions.lockCharacters(s, tx, actor.character, character);
        final main = (await SsoSessions.lockAccountMains(
          s,
          tx,
          actor.account,
        )).actor;
        if (main == null || !await _lockActor(s, tx, actor)) {
          return commit(UndoResult.denied);
        }
        final target = await _character(s, tx, character);
        if (target == null ||
            target.accountId != actor.account ||
            target.id == main ||
            !await _matches(s, tx, actor, target, proof)) {
          return commit(UndoResult.refused);
        }
        if (await _sessions.viewerById(
              s,
              actor.session,
              actor.account,
              transaction: tx,
            ) ==
            null) {
          return commit(UndoResult.denied);
        }
        if (!_sessions.proofIsFresh(target.linkExpiresAt!)) {
          return commit(UndoResult.expired);
        }
        open.beginWrite();
        await _detach(s, tx, target);
        return commit(UndoResult.undone);
      }),
    );
  });

  Future<bool> _lockActor(
    Session session,
    Transaction tx,
    MemberActor actor,
  ) async {
    if (!await SsoSessions.lockSession(session, tx, actor.session)) {
      return false;
    }
    final barrier = _afterActorLock;
    if (barrier != null) await barrier(session, tx);
    final live = await _sessions.viewerById(
      session,
      actor.session,
      actor.account,
      transaction: tx,
    );
    return live?.identity.characterId == actor.character;
  }

  static Future<SsoIdentityRow?> _character(
    Session session,
    Transaction tx,
    int character,
  ) => SsoIdentityRow.db.findFirstRow(
    session,
    where: (t) => t.characterId.equals(character),
    transaction: tx,
  );
}
