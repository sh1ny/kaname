import 'package:kaname_esi/kaname_esi.dart';
import 'package:kaname_esi_scheduler/kaname_esi_scheduler.dart';
import 'package:kaname_esi_vault/kaname_esi_vault.dart';
import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart' show SsoIdentityRow;
import '../privacy/privacy_scope.dart';
import 'character_action.dart';
import 'character_permission.dart';
import 'server_sso_grants.dart';
import 'sso_sessions.dart';

sealed class _Admission {
  const _Admission();
}

final class _Refused extends _Admission {
  const _Refused(this.status, this.reason);
  final int status;
  final String reason;
}

final class _Admitted extends _Admission {
  const _Admitted(
    this.scope,
    this.authorization,
    this.member,
    this.ownershipGeneration,
    this.excluded,
  );
  final PrivacyScope scope;
  final VaultAuthorization authorization;
  final int member;
  final int ownershipGeneration;
  final bool excluded;
}

/// Server admission and projection for a viewer's scheduled skills read.
final class ServerSsoSkills {
  /// Borrows the main-isolate scheduler and the exact registration ID.
  ///
  /// [afterViewerLookup] lets tests act after the live-session lookup that
  /// precedes the gate, without waiting on a SQL statement.
  ServerSsoSkills({
    required this._sessions,
    required this._grants,
    required this._vault,
    required this._clientId,
    required this._client,
    this._afterViewerLookup,
  });

  final SsoSessions _sessions;
  final ServerSsoGrants _grants;
  final EsiTokenVault _vault;
  final String _clientId;
  final EsiClient Function(EsiPrincipal)? _client;
  final Future<void> Function()? _afterViewerLookup;

  Future<_Admission> _admit(
    Session session,
    String bearer,
    int character,
    ReadSkills? selection,
  ) => session.db.transaction(
    (tx) async {
      // The scope comes from the dispatch lookup; the target fact is a
      // column of the same statement.
      final found = await PrivacyScopes.resolveWithFacts<SsoViewer>(
        session,
        tx,
        character,
        (open) async {
          final lookup = await _sessions.dispatchTargeting(
            open.session,
            bearer,
            open.transaction,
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
                  facts: lookup.viewer,
                );
        },
      );
      if (found == null) return const _Refused(401, 'signInRequired');
      final (:scope, facts: current) = found;
      final target = switch (selection) {
        null => current.identity,
        _ when scope.ownCharacter(character) == null => null,
        _ => await SsoIdentityRow.db.findFirstRow(
          session,
          where: (t) =>
              t.characterId.equals(character) &
              t.accountId.equals(current.accountId),
          transaction: tx,
        ),
      };
      if (target == null || target.blocked || target.awaitingSignIn) {
        return const _Refused(403, 'notAuthorized');
      }
      if (selection != null && target.authorityRevision != selection.revision) {
        return const _Refused(403, 'staleTarget');
      }
      final permission = await CharacterPermission.read(session, tx, target);
      if (!_grants.capabilities(permission).read) {
        return _Refused(
          403,
          permission.saved == SavedPermission.renew
              ? 'esiReauthorize'
              : 'holderOrScopeRequired',
        );
      }
      return _Admitted(
        scope,
        (
          character: character,
          generation: permission.vaultGeneration!,
          holder: ServerSsoGrants.holder,
        ),
        current.accountId,
        target.ownershipGeneration,
        current.accountExcluded!,
      );
    },
    settings: const TransactionSettings(
      isolationLevel: IsolationLevel.repeatableRead,
    ),
  );

  // Never compete for another account's gate or reveal whether it is busy:
  // [read] refuses a foreign character before the gate. The check inside
  // the gate still decides admission after a membership race.

  /// Resolves actor, target, exclusion and authority in one snapshot under
  /// the target gate. Never hold the database transaction during EVE I/O.
  Future<({int status, Map<String, Object?> body})> read(
    Session session,
    String bearer, {
    ReadSkills? selection,
  }) async {
    final client = _client;
    if (client == null) {
      return (
        status: 503,
        body: Delivery.status(<String, Object?>{'status': 'unavailable'}),
      );
    }
    final requested = selection?.character;
    // One statement: the live viewer and whether the requested character is
    // on its account, so the refusal reads the viewer's own snapshot.
    final found = await _sessions.viewerTargeting(session, bearer, requested);
    if (found == null) {
      return (
        status: 401,
        body: Delivery.status(<String, Object?>{'status': 'signInRequired'}),
      );
    }
    await _afterViewerLookup?.call();
    final (:viewer, :targetOwned) = found;
    final character = requested ?? viewer.identity.characterId;
    if (!targetOwned) {
      return (
        status: 403,
        body: Delivery.status(<String, Object?>{'status': 'notAuthorized'}),
      );
    }
    return await _sessions.gate.runDispatch(character, () async {
          final admission = await _admit(session, bearer, character, selection);
          switch (admission) {
            case _Refused(:final status, :final reason):
              return (
                status: status,
                body: Delivery.status(<String, Object?>{'status': reason}),
              );
            case _Admitted(
              :final scope,
              :final authorization,
              :final member,
              :final ownershipGeneration,
              :final excluded,
            ):
              final (result, vaultFailure) = await readScheduledSkills(
                vault: _vault,
                authorization: authorization,
                application: _clientId,
                member: member,
                ownershipGeneration: ownershipGeneration,
                accountExcluded: excluded,
                client: client,
              );
              if (vaultFailure == VaultFailureReason.reLoginRequired) {
                return (
                  status: 403,
                  body: Delivery.status(<String, Object?>{
                    'status': 'esiReauthorize',
                  }),
                );
              }
              if (vaultFailure == VaultFailureReason.notHolder) {
                return (
                  status: 403,
                  body: Delivery.status(<String, Object?>{
                    'status': 'holderOrScopeRequired',
                  }),
                );
              }
              return switch (result) {
                EsiNotSent(:final refusal) => (
                  status: 503,
                  body: Delivery.status(<String, Object?>{
                    'status': 'refused',
                    'reason': refusal.reason.name,
                    if (refusal.retryAt case final retry?)
                      'retryAt': retry.millisecondsSinceEpoch,
                  }),
                ),
                EsiSuccess(:final body) => (
                  status: 200,
                  body: Delivery.scoped(scope, <String, Object?>{
                    if (selection != null) 'characterId': '$character',
                    'skillCount': body.skills.length,
                    'totalSp': body.totalSp,
                  }),
                ),
                _ => (
                  status: 503,
                  body: Delivery.status(<String, Object?>{
                    'status': 'unavailable',
                  }),
                ),
              };
          }
        }) ??
        (
          status: 429,
          body: Delivery.status(<String, Object?>{'status': 'busy'}),
        );
  }
}

/// Reads the generated operation after confirming a refresh-capable bearer.
Future<(EsiResult<CharactersSkills>?, VaultFailureReason?)>
readScheduledSkills({
  required EsiTokenVault vault,
  required VaultAuthorization authorization,
  required String application,
  required int member,
  required int ownershipGeneration,
  bool? accountExcluded,
  required EsiClient Function(EsiPrincipal) client,
}) async {
  if (await vault.bearer(authorization) case VaultFailure(:final reason)) {
    return (null, reason);
  }
  final principal = EsiPrincipal(
    application: application,
    character: authorization.character,
    generation: authorization.generation.toString(),
    member: member,
    ownershipGeneration: ownershipGeneration,
    accountExcluded: accountExcluded,
    bearer: () async => switch (await vault.readBearer(authorization)) {
      VaultSuccess(:final value) => value.token,
      VaultFailure() => null,
    },
  );
  final reply = await client(principal)
      .getCharactersCharacterIdSkills(characterId: authorization.character);
  return (reply, null);
}
