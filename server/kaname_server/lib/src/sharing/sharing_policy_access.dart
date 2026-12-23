import 'package:serverpod/serverpod.dart';

import '../access_control/access_group_store.dart';
import '../access_control/capability_gate.dart';
import '../esi/esi_call_log_store.dart' show esiCallLogRetention;
import '../esi/sso_sessions.dart';
import '../generated/protocol.dart';
import '../privacy/privacy_scope.dart';
import 'sharing_policy_capability.dart';
import 'sharing_policy_store.dart';
import 'sharing_rules.dart';

/// The replies about the sharing policy for a person who may manage it.
///
/// Each operation checks the right in the transaction it works in. Without
/// the right the reply is the same whether or not a policy exists.
final class SharingPolicyAccess {
  /// Uses the gate and the store bound to the session's server.
  const SharingPolicyAccess();

  static const _versionsPerPart = 20;

  /// Reads the version in use, after copying the server setting when no
  /// version exists.
  Future<SharingPolicyPage> policy(Session session) async {
    final store = SharingPolicyStore.forPod(session.serverpod);
    final gate = _gate(session);
    if (store == null || gate == null) {
      return _noPolicy(AccessStatus.unavailable);
    }
    try {
      final read = await session.db.transaction((tx) async {
        await CapabilityGate.bound(session, tx);
        return gate.authorize(
          session,
          session.authenticated,
          sharingPolicyCapability,
          transaction: tx,
          run: (permit) => _admittedSharingPolicy(session, tx, permit, store),
        );
      });
      switch (read) {
        case CapabilityAllowed(value: (:final page, :final imported)):
          if (imported) store.reportImported();
          return Delivery.public<SharingPolicyPage>(page);
        case CapabilityDenied():
          return _noPolicy(AccessStatus.denied);
        case CapabilityUnavailable():
          return _noPolicy(AccessStatus.unavailable);
      }
    } on Exception {
      return _noPolicy(AccessStatus.unavailable);
    }
  }

  /// Reads the versions before version [before], or the latest ones.
  Future<SharingPolicyVersions> versions(Session session, int? before) async {
    final gate = _gate(session);
    if (gate == null) return _noVersions(AccessStatus.unavailable);
    try {
      return switch (await session.db.transaction((tx) async {
        await CapabilityGate.bound(session, tx);
        return gate.authorize(
          session,
          session.authenticated,
          sharingPolicyCapability,
          transaction: tx,
          run: (permit) =>
              _admittedSharingVersions(session, tx, permit, before),
        );
      })) {
        CapabilityAllowed(:final value) =>
          Delivery.public<SharingPolicyVersions>(value),
        CapabilityDenied() => _noVersions(AccessStatus.denied),
        CapabilityUnavailable() => _noVersions(AccessStatus.unavailable),
      };
    } on Exception {
      return _noVersions(AccessStatus.unavailable);
    }
  }

  /// Reads the groups an audience may name, after the group [after].
  Future<SharingGroupPage> groups(Session session, String? after) async {
    final gate = _gate(session);
    if (gate == null) return _noGroups(AccessStatus.unavailable);
    try {
      return switch (await session.db.transaction((tx) async {
        await CapabilityGate.bound(session, tx);
        return gate.authorize(
          session,
          session.authenticated,
          sharingPolicyCapability,
          transaction: tx,
          run: (permit) => _admittedSharingGroups(session, tx, permit, after),
        );
      })) {
        CapabilityAllowed(:final value) => Delivery.public<SharingGroupPage>(
          value,
        ),
        CapabilityDenied() => _noGroups(AccessStatus.denied),
        CapabilityUnavailable() => _noGroups(AccessStatus.unavailable),
      };
    } on Exception {
      return _noGroups(AccessStatus.unavailable);
    }
  }

  /// Saves [rules] as the version after [base], 0 when there was no policy.
  Future<SharingPolicySave> save(
    Session session,
    int base,
    List<SharingRule> rules,
  ) async {
    final store = SharingPolicyStore.forPod(session.serverpod);
    final result = store == null
        ? const SharingUnavailable()
        : await store.save(session, base, rules);
    return Delivery.public<SharingPolicySave>(_saveReply(result));
  }

  static SharingPolicySave _saveReply(SharingSaveResult result) =>
      switch (result) {
        SharingSaved(:final current, :final groups) => _inUse(
          SharingSaveOutcome.saved,
          current,
          groups,
        ),
        SharingChanged(:final current, :final groups) => _inUse(
          SharingSaveOutcome.changed,
          current,
          groups,
        ),
        SharingRefused(:final faults) => SharingPolicySave(
          outcome: SharingSaveOutcome.refused,
          groups: [],
          faults: faults,
        ),
        SharingInvalid() => _nothingSaved(SharingSaveOutcome.invalid),
        SharingUnavailable() => _nothingSaved(SharingSaveOutcome.unavailable),
        SharingUnconfirmed() => _nothingSaved(SharingSaveOutcome.unconfirmed),
        SharingDenied() => _nothingSaved(SharingSaveOutcome.denied),
      };

  static SharingPolicySave _inUse(
    SharingSaveOutcome outcome,
    SharingPolicyVersionRow? current,
    List<SharingGroup> groups,
  ) => SharingPolicySave(
    outcome: outcome,
    current: current == null ? null : sharingPolicyVersion(current),
    groups: groups,
    faults: {},
  );

  static SharingPolicySave _nothingSaved(SharingSaveOutcome outcome) =>
      SharingPolicySave(outcome: outcome, groups: [], faults: {});

  static CapabilityGate? _gate(Session session) =>
      SsoSessions.authenticationUnavailable(session)
      ? null
      : CapabilityGate.forPod(session.serverpod);

  static SharingPolicyPage _noPolicy(AccessStatus status) =>
      Delivery.public(SharingPolicyPage(status: status, groups: []));

  static SharingPolicyVersions _noVersions(AccessStatus status) =>
      Delivery.public(
        SharingPolicyVersions(status: status, versions: [], groups: []),
      );

  static SharingGroupPage _noGroups(AccessStatus status) =>
      Delivery.public(SharingGroupPage(status: status, groups: []));

  static Future<({SharingPolicyPage page, bool imported})>
  _admittedSharingPolicy(
    Session session,
    Transaction tx,
    CapabilityAdmission permit,
    SharingPolicyStore store,
  ) async {
    permit.require(sharingPolicyCapability);
    final (:current, :imported) = await store.ensureImported(session, tx);
    return (
      page: SharingPolicyPage(
        status: AccessStatus.ok,
        current: current == null ? null : sharingPolicyVersion(current),
        groups: await SharingPolicyStore.groupsOf(session, tx, [?current]),
        historyDays: esiCallLogRetention.inDays,
      ),
      imported: imported,
    );
  }

  static Future<SharingPolicyVersions> _admittedSharingVersions(
    Session session,
    Transaction tx,
    CapabilityAdmission permit,
    int? before,
  ) async {
    permit.require(sharingPolicyCapability);
    if (before != null && before < 1) return _noVersions(AccessStatus.invalid);
    final rows = await SharingPolicyVersionRow.db.find(
      session,
      where: before == null ? null : (t) => t.version < before,
      orderBy: (t) => t.version.desc(),
      limit: _versionsPerPart + 1,
      transaction: tx,
    );
    return SharingPolicyVersions(
      status: AccessStatus.ok,
      versions: [
        for (final row in rows.take(_versionsPerPart))
          sharingPolicyVersion(row),
      ],
      previous: rows.length > _versionsPerPart
          ? sharingPolicyVersion(rows.last)
          : null,
      groups: await SharingPolicyStore.groupsOf(session, tx, rows),
    );
  }

  static Future<SharingGroupPage> _admittedSharingGroups(
    Session session,
    Transaction tx,
    CapabilityAdmission permit,
    String? after,
  ) async {
    permit.require(sharingPolicyCapability);
    return await AccessGroupStore.sharingGroupPage(session, tx, after) ??
        _noGroups(AccessStatus.invalid);
  }
}
