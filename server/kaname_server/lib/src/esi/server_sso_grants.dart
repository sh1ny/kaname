import 'package:kaname_esi_sso/kaname_esi_sso.dart';
import 'package:kaname_esi_vault/kaname_esi_vault.dart';
import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../privacy/privacy_scope.dart';
import 'character_permission.dart';
import 'proof_admission.dart';
import 'server_esi_vault.dart';
import 'sso_route.dart';
import 'sso_sessions.dart';

/// How an opt-in change ended.
enum OptInResult {
  /// The change was made or needed no change.
  accepted,

  /// The session, assignment or policy did not allow it.
  refused,
}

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
  static Future<SsoHolderRow?> assignment(Opener open, int character) =>
      SsoHolderRow.db.findFirstRow(
        open.session,
        where: (t) => t.characterId.equals(character),
        transaction: open.transaction,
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
  ///
  /// It reads through the caller's own account [key] (design D14).
  Future<SsoRequestedGrant?> request(
    OwnKey key,
    SsoViewer viewer,
    SsoIdentityRow target, {
    required bool explicit,
  }) async {
    final policy = _policy;
    if (policy == null ||
        target.blocked ||
        target.awaitingSignIn ||
        viewer.accountId != key.account ||
        target.accountId != key.account) {
      return null;
    }
    final permission = await CharacterPermission.readOwn(
      key,
      target,
      legacyApproval: !explicit,
    );
    if (permission == null || !permission.serverControlled) return null;
    final scopes = explicit
        ? policy.scopesForApproval(target.characterId, target.owner)
        : _permittedBy(target, policy, permission.consent)?.scopes;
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
    Opener open,
    SsoIdentityRow identity,
    ScopePolicy policy,
  ) async {
    if (policy.scopesFor(identity.characterId, identity.owner).isNotEmpty) {
      return _permittedBy(identity, policy, null);
    }
    final row = await SsoOptInRow.db.findFirstRow(
      open.session,
      where: (t) =>
          t.identityId.equals(identity.id!) &
          t.scopeClass.equals(ScopeClass.characterSkills.name),
      transaction: open.transaction,
    );
    return _permittedBy(identity, policy, row);
  }

  static ({String fingerprint, Set<String> scopes})? _permittedBy(
    SsoIdentityRow identity,
    ScopePolicy policy,
    SsoOptInRow? row,
  ) {
    final required = policy.scopesFor(identity.characterId, identity.owner);
    if (required.isNotEmpty) {
      return (fingerprint: policy.fingerprint, scopes: required);
    }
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
  Future<bool> optIn(Session session, SsoViewer viewer, bool enabled) async {
    final policy = _policy;
    final character = viewer.identity.characterId;
    final result = await _gate.run<bool>(character, () async {
      if (enabled && policy == null) return false;
      return session.db.transaction((tx) async {
        // The one live lookup runs under the identity lock; the mutation
        // works on the identity it found.
        final found = await PrivacyScopes.resolveWithFacts(
          session,
          tx,
          character,
          (open) async {
            await _sessions.lockIdentityWrite(open, character);
            final live = await _sessions.viewerById(open, viewer.live);
            return live == null
                ? null
                : (
                    viewer: live.live,
                    targetOwned: live.identity.characterId == character,
                    facts: live.identity,
                  );
          },
        );
        final own = found?.scope.own(character);
        if (found == null || own == null) return false;
        final sealed = await found.scope.mutate<OptInResult>(
          'esi-sso: opt in',
          own,
          (open) => _optIn(open, found.facts, enabled, policy),
        );
        return Delivery.outcome<OptInResult>(sealed) == OptInResult.accepted;
      });
    });
    return result ?? false;
  }

  Future<RunEnd<OptInResult>> _optIn(
    Opener open,
    SsoIdentityRow identity,
    bool enabled,
    ScopePolicy? policy,
  ) async {
    if (!enabled) {
      final access = await CharacterPermission.read(open, identity);
      if (!access.canRemove) {
        return commit(
          access.assignment?.phase != 'deviceReserved'
              ? OptInResult.accepted
              : OptInResult.refused,
        );
      }
      open.beginWrite();
      await access.erase(open);
      await SsoSessions.advanceAuthority(open, identity.characterId);
      return commit(OptInResult.accepted);
    }
    if (policy == null) return commit(OptInResult.refused);
    final assigned = await assignment(open, identity.characterId);
    if (assigned?.phase == 'deviceReserved' || assigned?.phase == 'toDevice') {
      return commit(OptInResult.refused);
    }
    open.beginWrite();
    if (!await _saveConsent(open, identity, policy)) {
      return commit(OptInResult.accepted);
    }
    await SsoSessions.advanceAuthority(open, identity.characterId);
    return commit(OptInResult.accepted);
  }

  static Future<bool> _saveConsent(
    Opener open,
    SsoIdentityRow target,
    ScopePolicy policy,
  ) async {
    final session = open.session;
    final tx = open.transaction;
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
    ProvenCharacter proven,
    CcpGrant grant,
    DateTime proofDeadline,
    int browserAttempt,
  ) async {
    final identity = proven.claims;
    final ScopePolicy? policy = _policy;
    if (identity.characterId != expected.characterId ||
        policy == null ||
        expected.fingerprint != policy.fingerprint ||
        !matchesGrantedScopes(expected.scopes, identity.scopes)) {
      return const GrantRefused();
    }
    final ProofAdmission admit = _sessions.admissionBy(proofDeadline);
    // The stored key is refused once its proof has lapsed (design D14).
    if (!admit.now().isBefore(identity.expiresAt)) return const GrantRefused();
    final result = await _gate.run<SsoGrantResult>(
      expected.characterId,
      () async {
        final SsoViewer? actor = await _sessions.viewerForKey(session, source);
        if (actor == null ||
            actor.sessionId != expected.sessionId ||
            actor.accountId != expected.accountId ||
            actor.identity.characterId != expected.signer) {
          return const GrantRefused();
        }
        final sealed = await PrivacyScopes.mutateProven<SsoGrantResult>(
          session,
          'esi-sso: activate',
          proven,
          actor.live,
          (open, proven) => _activate(
            open,
            source,
            actor,
            policy,
            expected,
            proven,
            grant,
            admit,
            browserAttempt,
          ),
          onForeignKeyViolation: const GrantRefused(),
        );
        return Delivery.outcome<SsoGrantResult>(sealed);
      },
    );
    if (result case GrantRefused(sessionEnded: true)) {
      await _sessions.viewerForKey(session, source);
      return const GrantRefused();
    }
    return result ?? const GrantRefused();
  }

  Future<RunEnd<SsoGrantResult>> _activate(
    Opener open,
    SessionKey source,
    SsoViewer actor,
    ScopePolicy policy,
    SsoRequestedGrant expected,
    ProvenCharacter proven,
    CcpGrant grant,
    ProofAdmission admit,
    int browserAttempt,
  ) async {
    final identity = proven.claims;
    if (!admit()) return commit(const GrantRefused());
    final access = await _sessions.lockAccess(
      open,
      actor,
      expected.characterId,
    );
    if (access == null || !admit()) return commit(const GrantRefused());
    final target = access.target;
    if (target.blocked ||
        target.id != expected.identityId ||
        target.owner != expected.owner ||
        target.authorityRevision != expected.revision ||
        target.ownershipGeneration != expected.ownershipGeneration ||
        !_sessions.browserProofIsCurrent(target, browserAttempt)) {
      return commit(const GrantRefused());
    }
    final permission = await CharacterPermission.read(
      open,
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
      return commit(const GrantRefused());
    }
    if (identity.owner != target.owner) {
      open.beginWrite();
      final (:moved, :expired) = await SsoSessions.transferLocked(
        open,
        target,
        identity,
        access.main,
        admit: admit,
      );
      if (expired || moved == null) return abort(const GrantRefused());
      if (!await _sessions.recordTransferFence(open, moved.id!, admit: admit)) {
        return abort(const GrantRefused());
      }
      return commit(const GrantOwnershipChanged());
    }
    open.beginWrite();
    if (expected.explicit &&
        policy.scopesFor(target.characterId, target.owner).isEmpty) {
      await _saveConsent(open, target, policy);
    }
    final permitted = await _permitted(open, target, policy);
    if (permitted == null ||
        !matchesGrantedScopes(permitted.scopes, identity.scopes)) {
      return abort(const GrantRefused());
    }
    final activated = await _vault.activateScoped(
      open,
      character: identity.characterId,
      holder: holder,
      refreshToken: grant.refreshToken,
      bearer: VaultBearer(grant.accessToken, identity.expiresAt),
      admit: admit,
    );
    if (activated is! VaultActivated) return abort(const GrantRefused());
    await _writeHolder(
      open,
      proven,
      activated.authorization,
      permitted.fingerprint,
      observed,
    );
    await _vault.beforeGrantCommit();
    if (!admit()) return abort(const GrantRefused());
    if (await _sessions.viewerByKeyIn(open, source) == null) {
      return abort(const GrantRefused(sessionEnded: true));
    }
    if (!admit()) return abort(const GrantRefused());
    return commit(const Granted());
  }

  static Future<void> _writeHolder(
    Opener open,
    ProvenCharacter proven,
    VaultAuthorization authorization,
    String fingerprint,
    SsoHolderRow? observed,
  ) async {
    final identity = proven.claims;
    final session = open.session;
    final tx = open.transaction;
    final scopeList = identity.scopes.toList()..sort();
    await SsoSessions.advanceAuthority(open, identity.characterId);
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
    Opener open,
    SsoIdentityRow identity,
  ) async {
    final policy = _policy;
    if (identity.blocked || policy == null) return null;
    final row = await assignment(open, identity.characterId);
    if (row == null ||
        row.phase != 'serverHeld' ||
        row.vaultGeneration == null) {
      return null;
    }
    final permitted = await _permitted(open, identity, policy);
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
      if (row == null || await liveAuthorization(open, row) != authorization) {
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
                await read.write<void>(
                  session,
                  'esi-sso: refresh transfer',
                  (open) => _sessions.transferRefresh(
                    open,
                    pinned,
                    authorization,
                    result,
                  ),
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
                    final scopes = await _permitted(open, pinned, policy);
                    return await liveAuthorization(open, pinned) ==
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
