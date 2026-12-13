import 'package:kaname_esi_sso/kaname_esi_sso.dart';
import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import 'character_permission.dart';
import 'esi_call_log_store.dart';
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
  const Linked();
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
    int browserAttempt,
  ) async {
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
          if (previous == actor.account) return const Linked();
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
        } else {
          await SsoIdentityRow.db.updateRow(
            session,
            target.copyWith(
              accountId: actor.account,
              characterName: claims.name,
              authorityRevision: SsoSessions.nextRevision(target),
            ),
            columns: (t) => [t.accountId, t.characterName, t.authorityRevision],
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
        return const Linked();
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
    int character,
  ) => _change(session, actor, character, null);

  /// Detaches a non-main character and deletes its sessions atomically.
  Future<MemberAccountStatus> unlink(
    Session session,
    MemberActor actor,
    int character,
    UnlinkChoice choice,
  ) => _change(session, actor, character, choice);

  Future<MemberAccountStatus> _change(
    Session session,
    MemberActor actor,
    int character,
    UnlinkChoice? choice,
  ) => session.db.transaction((tx) async {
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
    if (choice == null) {
      if (id != main) {
        await MemberAccountRow.db.updateRow(
          session,
          MemberAccountRow(id: actor.account, mainIdentityId: id),
          columns: (t) => [t.mainIdentityId],
          transaction: tx,
        );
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
    await SsoIdentityRow.db.updateRow(
      session,
      target.copyWith(
        accountId: null,
        wasDetached: true,
        authorityRevision: SsoSessions.nextRevision(target),
      ),
      columns: (t) => [t.accountId, t.wasDetached, t.authorityRevision],
      transaction: tx,
    );
    await SsoSessionRow.db.deleteWhere(
      session,
      where: (t) => t.identityId.equals(id),
      transaction: tx,
    );
    return actor.character == character
        ? MemberAccountStatus.selfUnlinked
        : MemberAccountStatus.unlinked;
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
