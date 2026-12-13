import 'package:kaname_esi/kaname_esi.dart';
import 'package:kaname_esi_scheduler/kaname_esi_scheduler.dart';
import 'package:kaname_esi_vault/kaname_esi_vault.dart';
import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart' show SsoIdentityRow;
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
    this.authorization,
    this.member,
    this.ownershipGeneration,
    this.excluded,
  );
  final VaultAuthorization authorization;
  final int member;
  final int ownershipGeneration;
  final bool excluded;
}

/// Server admission and projection for a viewer's scheduled skills read.
final class ServerSsoSkills {
  /// Borrows the main-isolate scheduler and the exact registration ID.
  ServerSsoSkills({
    required this._sessions,
    required this._grants,
    required this._vault,
    required this._clientId,
    required this._client,
  });

  final SsoSessions _sessions;
  final ServerSsoGrants _grants;
  final EsiTokenVault _vault;
  final String _clientId;
  final EsiClient Function(EsiPrincipal)? _client;

  Future<_Admission> _admit(
    Session session,
    String bearer,
    int character,
    ReadSkills? selection,
  ) => session.db.transaction(
    (tx) async {
      final current = await _sessions.viewerForDispatch(session, bearer, tx);
      if (current == null) return const _Refused(401, 'signInRequired');
      final target = selection == null
          ? current.identity
          : await SsoIdentityRow.db.findFirstRow(
              session,
              where: (t) =>
                  t.characterId.equals(character) &
                  t.accountId.equals(current.accountId),
              transaction: tx,
            );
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

  // Never compete for another account's gate or reveal whether it is busy.
  // The check inside the gate still decides admission after a membership race.
  Future<bool> _linkedToViewer(
    Session session,
    SsoViewer viewer,
    int character,
  ) async =>
      character == viewer.identity.characterId ||
      await SsoIdentityRow.db.count(
            session,
            where: (t) =>
                t.characterId.equals(character) &
                t.accountId.equals(viewer.accountId),
          ) !=
          0;

  /// Resolves actor, target, exclusion and authority in one snapshot under
  /// the target gate. Never hold the database transaction during EVE I/O.
  Future<({int status, Map<String, Object?> body})> read(
    Session session,
    String bearer, {
    ReadSkills? selection,
  }) async {
    final client = _client;
    if (client == null) return (status: 503, body: {'status': 'unavailable'});
    final viewer = await _sessions.viewerForRefresh(session, bearer);
    if (viewer == null) {
      return (status: 401, body: {'status': 'signInRequired'});
    }
    final character = selection?.character ?? viewer.identity.characterId;
    if (selection != null &&
        !await _linkedToViewer(session, viewer, character)) {
      return (status: 403, body: {'status': 'notAuthorized'});
    }
    return await _sessions.gate.runDispatch(character, () async {
          final admission = await _admit(session, bearer, character, selection);
          switch (admission) {
            case _Refused(:final status, :final reason):
              return (
                status: status,
                body: <String, Object?>{'status': reason},
              );
            case _Admitted(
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
                  body: <String, Object?>{'status': 'esiReauthorize'},
                );
              }
              if (vaultFailure == VaultFailureReason.notHolder) {
                return (
                  status: 403,
                  body: <String, Object?>{'status': 'holderOrScopeRequired'},
                );
              }
              return switch (result) {
                EsiNotSent(:final refusal) => (
                  status: 503,
                  body: <String, Object?>{
                    'status': 'refused',
                    'reason': refusal.reason.name,
                    if (refusal.retryAt case final retry?)
                      'retryAt': retry.millisecondsSinceEpoch,
                  },
                ),
                EsiSuccess(:final body) => (
                  status: 200,
                  body: <String, Object?>{
                    if (selection != null) 'characterId': '$character',
                    'skillCount': body.skills.length,
                    'totalSp': body.totalSp,
                  },
                ),
                _ => (
                  status: 503,
                  body: <String, Object?>{'status': 'unavailable'},
                ),
              };
          }
        }) ??
        (status: 429, body: {'status': 'busy'});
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
