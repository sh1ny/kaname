import 'package:kaname_esi_sso/kaname_esi_sso.dart';
import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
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
  Future<MemberLinkResult> link(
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

    int? insertedIdentity;
    try {
      final result = await session.db.transaction<MemberLinkResult>((tx) async {
        if (!fresh()) return const LinkRefused();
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
          return const LinkRefused();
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
          return const LinkRefused();
        }
        if (target != null) {
          if (target.owner != claims.owner) {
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
            return const LinkOwnershipChanged();
          }
          if (target.blocked || target.awaitingSignIn) {
            return const LinkRefused();
          }
          if (previous == actor.account) {
            return Linked(character: claims.characterId, name: claims.name);
          }
        }
        if (previous != null) {
          final second = await SsoIdentityRow.db.findFirstRow(
            session,
            where: (t) =>
                t.accountId.equals(previous) & t.id.notEquals(target!.id!),
            transaction: tx,
          );
          if (second != null) return const OnAnotherAccount();
        }
        if (target?.wasDetached == true) {
          // A first exclusion takes the release lock after the actor lock.
          // Recheck proof freshness there, before writing either change.
          if (!await _callLog.excludeAccount(
            session,
            tx,
            actor.account,
            admit: fresh,
          )) {
            return const LinkRefused();
          }
        } else if (!fresh()) {
          return const LinkRefused();
        }
        final SsoIdentityRow linked;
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
            ),
            columns: (t) => [
              t.accountId,
              t.characterName,
              t.authorityRevision,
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
        return Linked(
          character: claims.characterId,
          name: claims.name,
          absorbed: previous != null,
          proof: proof,
          expires: deadline,
        );
      });
      final newIdentity = insertedIdentity;
      if (result is Linked && newIdentity != null) {
        await _sessions.identityCommitted(newIdentity);
      }
      return result;
    } on DatabaseForeignKeyViolationException {
      return const LinkRefused();
    } on SsoProofExpired {
      return const LinkRefused();
    }
  }

  /// Makes a linked, unblocked character main without changing any session.
  Future<MemberAccountStatus> makeMain(
    Session session,
    MemberActor actor,
    int character, {
    int? revision,
    int? expectedMain,
  }) => _change(
    session,
    actor,
    character,
    null,
    revision: revision,
    expectedMain: expectedMain,
  );

  /// Detaches a non-main character and deletes its sessions atomically.
  Future<MemberAccountStatus> unlink(
    Session session,
    MemberActor actor,
    int character,
    UnlinkChoice choice, {
    int? expectedMain,
    RemovalEffect? effect,
  }) => _change(
    session,
    actor,
    character,
    choice,
    expectedMain: expectedMain,
    effect: effect,
  );

  Future<MemberAccountStatus> _change(
    Session session,
    MemberActor actor,
    int character,
    UnlinkChoice? choice, {
    int? expectedMain,
    int? revision,
    RemovalEffect? effect,
  }) => session.db.transaction((tx) async {
    await SsoSessions.lockCharacters(session, tx, actor.character, character);
    final main = (await SsoSessions.lockAccountMains(
      session,
      tx,
      actor.account,
    )).actor;
    if (main == null || !await _lockActor(session, tx, actor)) {
      return MemberAccountStatus.denied;
    }
    final target = await _character(session, tx, character);
    if (target == null ||
        target.accountId != actor.account ||
        (choice == null && target.blocked)) {
      return MemberAccountStatus.refused;
    }
    final id = target.id!;
    if (expectedMain != null) {
      final current = await SsoIdentityRow.db.findById(
        session,
        main,
        transaction: tx,
      );
      if (current?.characterId != expectedMain || target.awaitingSignIn) {
        return MemberAccountStatus.refused;
      }
    }
    if (choice == null) {
      if (revision != null && target.authorityRevision != revision) {
        return MemberAccountStatus.refused;
      }
      if (id != main) {
        await SsoSessions.replaceMain(session, tx, actor.account, id);
      }
      return MemberAccountStatus.mainChanged;
    }
    if (id == main) return MemberAccountStatus.mainRequired;
    if (target.authorityRevision != choice.revision) {
      return MemberAccountStatus.refused;
    }
    final permission = await CharacterPermission.read(session, tx, target);
    final assignment = permission.assignment;
    if ((assignment?.phase ?? 'unassigned') != choice.phase ||
        (assignment?.generation ?? 0) != choice.generation ||
        choice.remove && !permission.canRemove) {
      return MemberAccountStatus.refused;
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
        return MemberAccountStatus.refused;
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
      return MemberAccountStatus.denied;
    }
    if (choice.remove) await permission.erase(session, tx);
    await _detach(session, tx, target);
    return actor.character == character
        ? MemberAccountStatus.selfUnlinked
        : MemberAccountStatus.unlinked;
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
      ),
      columns: (t) => [
        t.accountId,
        t.wasDetached,
        t.authorityRevision,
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
  Future<UndoResult> undo(
    Session s,
    MemberActor actor,
    int character,
    String proof,
  ) => s.db.transaction((tx) async {
    await s.db.unsafeExecute(
      SsoSessions.rosterStatementBudget,
      transaction: tx,
    );
    await SsoSessions.lockCharacters(s, tx, actor.character, character);
    final main = (await SsoSessions.lockAccountMains(
      s,
      tx,
      actor.account,
    )).actor;
    if (main == null || !await _lockActor(s, tx, actor)) {
      return UndoResult.denied;
    }
    final target = await _character(s, tx, character);
    if (target == null ||
        target.accountId != actor.account ||
        target.id == main ||
        !await _matches(s, tx, actor, target, proof)) {
      return UndoResult.refused;
    }
    if (await _sessions.viewerById(
          s,
          actor.session,
          actor.account,
          transaction: tx,
        ) ==
        null) {
      return UndoResult.denied;
    }
    if (!_sessions.proofIsFresh(target.linkExpiresAt!)) {
      return UndoResult.expired;
    }
    await _detach(s, tx, target);
    return UndoResult.undone;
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
