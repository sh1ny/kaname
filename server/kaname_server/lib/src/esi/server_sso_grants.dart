import 'package:kaname_esi_sso/kaname_esi_sso.dart';
import 'package:kaname_esi_vault/kaname_esi_vault.dart';
import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../privacy/privacy_scope.dart';
import 'character_permission.dart';
import 'server_esi_vault.dart';
import 'sso_route.dart';
import 'sso_sessions.dart';

/// Owns the confidential grant policy and generation checks at the vault edge.
final class ServerSsoGrants {
  /// Uses the same character gate as identity, holder transitions and ESI.
  ServerSsoGrants({
    required this._sessions,
    required this._gate,
    required this._policy,
    required this._vault,
    required this._oauth,
    required this._verifier,
    required this._registration,
  });

  final SsoSessions _sessions;
  final SsoCharacterGate _gate;
  final ScopePolicy? _policy;

  /// The same immutable policy used to project ordered account cards.
  ScopePolicy? get policy => _policy;
  final ServerEsiVault _vault;
  final CcpOAuth _oauth;
  final CcpJwtVerifier _verifier;
  final CcpConfidential _registration;

  /// The main isolate uses this stable holder ID inside its Postgres vault.
  static const holder = (kind: VaultHolderKind.server, id: 'server');

  /// No assignment is assumed active without a matching committed vault row.
  static Future<SsoHolderRow?> assignment(
    Session session,
    int character, {
    Transaction? transaction,
  }) => SsoHolderRow.db.findFirstRow(
    session,
    where: (t) => t.characterId.equals(character),
    transaction: transaction,
  );

  /// Check the live rules before a standalone computer stops reading.
  bool permitsJoin(SsoIdentityRow target) =>
      _policy?.scopesForApproval(target.characterId, target.owner).isNotEmpty ??
      false;

  /// Evaluates only the selected character's current policy and consent.
  ({String policy, bool allow, bool read, bool needsRenewal}) capabilities(
    CharacterPermission permission,
  ) {
    final target = permission.identity;
    final row = permission.assignment;
    final policy = _policy;
    final required = policy?.scopesFor(target.characterId, target.owner);
    final optional = policy?.scopesForApproval(
      target.characterId,
      target.owner,
    );
    final enabled = optional != null && optional.isNotEmpty;
    final mode = policy == null
        ? 'unavailable'
        : !enabled
        ? 'disabled'
        : required!.isNotEmpty
        ? 'required'
        : 'optional';
    final consent = permission.consent;
    final fingerprint = switch (mode) {
      'required' => policy!.fingerprint,
      'optional'
          when consent != null &&
              consent.policyFingerprint == policy!.fingerprint =>
        '${policy.fingerprint}:${consent.id}',
      _ => null,
    };
    final allow = !target.blocked && enabled && permission.serverControlled;
    final current =
        allow &&
        (permission.saved == SavedPermission.saved ||
            permission.saved == SavedPermission.renew) &&
        row?.phase == 'serverHeld' &&
        fingerprint != null &&
        row!.grantFingerprint == fingerprint &&
        matchesGrantedScopes(
          optional,
          row.requestedScopes?.toSet() ?? const {},
        );
    return (
      policy: mode,
      allow: allow,
      read: current && permission.saved == SavedPermission.saved,
      needsRenewal: current && permission.saved == SavedPermission.renew,
    );
  }

  /// Projects only the current character's non-secret permission state.
  Map<String, Object?> details(CharacterPermission permission) {
    final target = permission.identity;
    final row = permission.assignment;
    final (policy: mode, :allow, :read, :needsRenewal) = capabilities(
      permission,
    );
    return {
      'characterId': '${target.characterId}',
      'characterName': target.characterName,
      'revision': '${target.authorityRevision}',
      'blocked': target.blocked,
      'policy': mode,
      'permission': permission.saved.name,
      'phase': row?.phase ?? 'unassigned',
      'generation': '${row?.generation ?? 0}',
      'canRead': read,
      'needsRenewal': needsRenewal,
      'canMove': read,
      'canAllow': allow,
      'canRemove': permission.canRemove,
    };
  }

  /// Snapshots one target. A legacy grant request has no fresh consent and
  /// therefore still requires the signer's existing opt-in for optional rules.
  Future<SsoRequestedGrant?> request(
    Session session,
    Transaction tx,
    SsoViewer viewer,
    SsoIdentityRow target, {
    required bool explicit,
  }) async {
    final policy = _policy;
    if (policy == null ||
        target.blocked ||
        target.awaitingSignIn ||
        target.accountId != viewer.accountId) {
      return null;
    }
    final permission = await CharacterPermission.read(
      session,
      tx,
      target,
      legacyApproval: !explicit,
    );
    if (!permission.serverControlled) return null;
    final scopes = explicit
        ? policy.scopesForApproval(target.characterId, target.owner)
        : (await _permitted(session, target, policy, transaction: tx))?.scopes;
    if (scopes == null || scopes.isEmpty) return null;
    return (
      sessionId: viewer.sessionId,
      accountId: viewer.accountId,
      signer: viewer.identity.characterId,
      assignmentGeneration: permission.assignment?.generation,
      linkedGeneration: permission.assignment?.vaultGeneration,
      assignmentPhase: permission.assignment?.phase,
      vaultGeneration: permission.vaultGeneration,
      characterId: target.characterId,
      identityId: target.id!,
      owner: target.owner,
      ownershipGeneration: target.ownershipGeneration,
      revision: target.authorityRevision,
      fingerprint: policy.fingerprint,
      scopes: scopes,
      explicit: explicit,
    );
  }

  Future<({String fingerprint, Set<String> scopes})?> _permitted(
    Session session,
    SsoIdentityRow identity,
    ScopePolicy policy, {
    Transaction? transaction,
  }) async {
    final required = policy.scopesFor(identity.characterId, identity.owner);
    if (required.isNotEmpty) {
      return (fingerprint: policy.fingerprint, scopes: required);
    }
    final row = await SsoOptInRow.db.findFirstRow(
      session,
      where: (t) =>
          t.identityId.equals(identity.id!) &
          t.scopeClass.equals(ScopeClass.characterSkills.name),
      transaction: transaction,
    );
    if (row == null) return null;
    final scopes = policy.scopesFor(
      identity.characterId,
      identity.owner,
      optIn: ScopeOptIn(
        characterId: identity.characterId,
        owner: row.owner,
        policyFingerprint: row.policyFingerprint,
        scopeClass: ScopeClass.characterSkills,
      ),
    );
    return scopes.isEmpty
        ? null
        : (fingerprint: '${policy.fingerprint}:${row.id}', scopes: scopes);
  }

  /// Disabling through a legacy client must also retire the saved credential.
  Future<bool> optIn(Session session, SsoViewer viewer, bool enabled) async =>
      await _gate.run(viewer.identity.characterId, () {
        final policy = _policy;
        if (enabled && policy == null) return Future.value(false);
        return session.db.transaction((tx) async {
          await _sessions.lockIdentityWrite(
            session,
            tx,
            viewer.identity.characterId,
          );
          final live = await _sessions.viewerById(
            session,
            viewer.sessionId,
            viewer.accountId,
            transaction: tx,
          );
          if (live == null) return false;
          final identity = live.identity;
          if (!enabled) {
            final access = await CharacterPermission.read(
              session,
              tx,
              identity,
            );
            if (!access.canRemove) {
              return access.assignment?.phase != 'deviceReserved';
            }
            await access.erase(session, tx);
            await SsoSessions.advanceAuthority(
              session,
              tx,
              identity.characterId,
            );
            return true;
          }
          if (policy == null) return false;
          final assigned = await assignment(
            session,
            identity.characterId,
            transaction: tx,
          );
          if (assigned?.phase == 'deviceReserved' ||
              assigned?.phase == 'toDevice') {
            return false;
          }
          if (!await _saveConsent(session, tx, identity, policy)) return true;
          await SsoSessions.advanceAuthority(session, tx, identity.characterId);
          return true;
        });
      }) ??
      false;

  static Future<bool> _saveConsent(
    Session session,
    Transaction tx,
    SsoIdentityRow target,
    ScopePolicy policy,
  ) async {
    final scope = ScopeClass.characterSkills.name;
    final existing = await SsoOptInRow.db.findFirstRow(
      session,
      where: (t) =>
          t.identityId.equals(target.id!) & t.scopeClass.equals(scope),
      transaction: tx,
    );
    if (existing?.owner == target.owner &&
        existing?.policyFingerprint == policy.fingerprint) {
      return false;
    }
    if (existing == null) {
      await SsoOptInRow.db.insertRow(
        session,
        SsoOptInRow(
          identityId: target.id!,
          owner: target.owner,
          scopeClass: scope,
          policyFingerprint: policy.fingerprint,
        ),
        transaction: tx,
      );
    } else {
      await SsoOptInRow.db.updateRow(
        session,
        existing.copyWith(
          owner: target.owner,
          policyFingerprint: policy.fingerprint,
        ),
        transaction: tx,
      );
    }
    return true;
  }

  /// Activates only the exact target observed when this session began Allow.
  Future<SsoGrantResult> activate(
    Session session,
    SessionKey source,
    SsoRequestedGrant expected,
    CcpVerifiedIdentity identity,
    CcpGrant grant,
    DateTime proofDeadline,
    int browserAttempt,
  ) async {
    final policy = _policy;
    if (identity.characterId != expected.characterId ||
        policy == null ||
        expected.fingerprint != policy.fingerprint ||
        !matchesGrantedScopes(expected.scopes, identity.scopes)) {
      return const GrantRefused();
    }
    bool admit() => _sessions.proofIsFresh(proofDeadline);
    try {
      return await _gate.run<SsoGrantResult>(expected.characterId, () async {
            final actor = await _sessions.viewerForKey(session, source);
            if (actor == null ||
                actor.sessionId != expected.sessionId ||
                actor.accountId != expected.accountId ||
                actor.identity.characterId != expected.signer) {
              return const GrantRefused();
            }
            return session.db.transaction<SsoGrantResult>((tx) async {
              if (!admit()) return const GrantRefused();
              final access = await _sessions.lockAccess(
                session,
                tx,
                actor,
                expected.characterId,
              );
              if (access == null || !admit()) return const GrantRefused();
              final target = access.target;
              if (target.blocked ||
                  target.id != expected.identityId ||
                  target.owner != expected.owner ||
                  target.authorityRevision != expected.revision ||
                  target.ownershipGeneration != expected.ownershipGeneration ||
                  !_sessions.browserProofIsCurrent(target, browserAttempt)) {
                return const GrantRefused();
              }
              final permission = await CharacterPermission.read(
                session,
                tx,
                target,
                legacyApproval: !expected.explicit,
              );
              final observed = permission.assignment;
              if (!permission.serverControlled ||
                  expected.assignmentGeneration != observed?.generation ||
                  expected.assignmentPhase != observed?.phase ||
                  expected.linkedGeneration != observed?.vaultGeneration ||
                  expected.vaultGeneration != permission.vaultGeneration ||
                  !admit()) {
                return const GrantRefused();
              }
              if (identity.owner != target.owner) {
                final moved = (await SsoSessions.transferLocked(
                  session,
                  tx,
                  target,
                  identity,
                  access.main,
                  admit: admit,
                ))!;
                await _sessions.recordTransferFence(
                  session,
                  tx,
                  moved.id!,
                  admit: admit,
                );
                return const GrantOwnershipChanged();
              }
              if (expected.explicit &&
                  policy.scopesFor(target.characterId, target.owner).isEmpty) {
                await _saveConsent(session, tx, target, policy);
              }
              final permitted = await _permitted(
                session,
                target,
                policy,
                transaction: tx,
              );
              if (permitted == null ||
                  !matchesGrantedScopes(permitted.scopes, identity.scopes)) {
                throw const SsoProofExpired();
              }
              final activated = await _vault.activateScoped(
                session,
                tx,
                character: identity.characterId,
                holder: holder,
                refreshToken: grant.refreshToken,
                bearer: VaultBearer(grant.accessToken, identity.expiresAt),
                admit: admit,
                writeHolder: (authorization) => _writeHolder(
                  session,
                  tx,
                  identity,
                  authorization,
                  permitted.fingerprint,
                  observed,
                ),
              );
              if (!activated || !admit()) throw const SsoProofExpired();
              if (await _sessions.viewerForKey(
                    session,
                    source,
                    transaction: tx,
                  ) ==
                  null) {
                throw const CharacterSessionEnded();
              }
              if (!admit()) throw const SsoProofExpired();
              return const Granted();
            });
          }) ??
          const GrantRefused();
    } on SsoProofExpired {
      return const GrantRefused();
    } on CharacterSessionEnded {
      await _sessions.viewerForKey(session, source);
      return const GrantRefused();
    }
  }

  static Future<void> _writeHolder(
    Session session,
    Transaction tx,
    CcpVerifiedIdentity identity,
    VaultAuthorization authorization,
    String fingerprint,
    SsoHolderRow? observed,
  ) async {
    final scopeList = identity.scopes.toList()..sort();
    await SsoSessions.advanceAuthority(session, tx, identity.characterId);
    if (observed == null) {
      await SsoHolderRow.db.insertRow(
        session,
        SsoHolderRow(
          characterId: identity.characterId,
          phase: 'serverHeld',
          generation: 1,
          vaultGeneration: authorization.generation,
          grantFingerprint: fingerprint,
          requestedScopes: scopeList,
        ),
        transaction: tx,
      );
    } else {
      await SsoHolderRow.db.updateRow(
        session,
        observed.copyWith(
          phase: 'serverHeld',
          vaultGeneration: authorization.generation,
          grantFingerprint: fingerprint,
          requestedScopes: scopeList,
        ),
        transaction: tx,
      );
    }
  }

  /// Ensures a credential can still be used under its recorded policy.
  Future<VaultAuthorization?> liveAuthorization(
    Session session,
    SsoIdentityRow identity, {
    Transaction? transaction,
  }) async {
    final policy = _policy;
    if (identity.blocked || policy == null) return null;
    final row = await assignment(
      session,
      identity.characterId,
      transaction: transaction,
    );
    if (row == null ||
        row.phase != 'serverHeld' ||
        row.vaultGeneration == null) {
      return null;
    }
    final permitted = await _permitted(
      session,
      identity,
      policy,
      transaction: transaction,
    );
    if (permitted == null ||
        row.grantFingerprint != permitted.fingerprint ||
        !matchesGrantedScopes(
          permitted.scopes,
          row.requestedScopes?.toSet() ?? const {},
        )) {
      return null;
    }
    return (
      character: identity.characterId,
      generation: row.vaultGeneration!,
      holder: holder,
    );
  }

  /// Verifies refresh scope and retires only a still-current mismatched grant.
  Future<VaultRefreshReply> refresh(
    Session session,
    VaultAuthorization authorization,
    String token,
  ) async {
    // Each database step is its own entry point and transaction; the EVE
    // exchange runs in none (design D8, token refresh).
    final read = PrivacyScopes.refreshOf(authorization.character);
    final pinned = await read.refresh(session, 'esi-sso: refresh pin', (
      open,
    ) async {
      final row = await SsoIdentityRow.db.findFirstRow(
        open.session,
        where: (t) => t.characterId.equals(authorization.character),
        transaction: open.transaction,
      );
      if (row == null ||
          await liveAuthorization(
                open.session,
                row,
                transaction: open.transaction,
              ) !=
              authorization) {
        return null;
      }
      return row;
    });
    if (pinned == null) return const VaultRefreshUnverifiedGrant();
    final exchange = await _oauth.refresh(_registration, token);
    switch (exchange) {
      case CcpExchangeFailure.rejected:
        return const VaultRefreshInvalidGrant();
      case CcpExchangeFailure.unavailable:
        return const VaultRefreshTemporaryFailure();
      case CcpGrant():
        final result = await _verifier.verify(
          exchange.accessToken,
          clientId: _registration.clientId,
        );
        switch (result) {
          case CcpJwtFailure.invalid:
            return const VaultRefreshUnverifiedGrant();
          case CcpJwtFailure.unavailable:
            return const VaultRefreshTemporaryFailure();
          case CcpVerifiedIdentity():
            if (result.characterId == pinned.characterId &&
                result.owner != pinned.owner) {
              try {
                await _sessions.transferRefresh(
                  session,
                  pinned,
                  authorization,
                  result,
                );
              } on Object {
                // A transfer that cannot commit does not make this grant
                // retryable. The vault still rejects the returned credential.
              }
              return const VaultRefreshUnverifiedGrant();
            }
            final policy = _policy;
            final permitted =
                policy == null || result.characterId != pinned.characterId
                ? null
                : await read.refresh(session, 'esi-sso: refresh recheck', (
                    open,
                  ) async {
                    final scopes = await _permitted(
                      open.session,
                      pinned,
                      policy,
                      transaction: open.transaction,
                    );
                    return await liveAuthorization(
                              open.session,
                              pinned,
                              transaction: open.transaction,
                            ) ==
                            authorization
                        ? scopes
                        : null;
                  });
            if (permitted == null ||
                !matchesGrantedScopes(permitted.scopes, result.scopes)) {
              return const VaultRefreshUnverifiedGrant();
            }
            return VaultRefreshSuccess(
              VaultBearer(exchange.accessToken, result.expiresAt),
              replacementRefreshToken: exchange.refreshToken,
            );
        }
    }
  }
}
