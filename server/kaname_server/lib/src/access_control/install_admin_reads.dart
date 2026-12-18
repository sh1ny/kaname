import 'package:serverpod/serverpod.dart';

import '../affiliation/affiliation_runtime.dart';
import '../affiliation/member_state_reader.dart';
import '../affiliation/org_tree_config.dart';
import '../esi/organisation_labels.dart';
import '../esi/sso_sessions.dart';
import '../generated/protocol.dart';
import '../privacy/privacy_scope.dart';
import 'access_capabilities.dart';
import 'capability_gate.dart';

typedef _Selector = ({
  InstalledPolicySelector selector,
  String? subject,
  MemberState? state,
});

/// The two read-only views of install state reserved for access administrators.
final class InstallAdminReads {
  /// Uses the live capability gate, not grants taken from a request body.
  const InstallAdminReads();

  static const _pageSize = 50;

  /// Reads one bounded slice and queues only its configured subjects.
  Future<InstalledPolicyPage> policy(
    Session session,
    InstallPolicyKind kind,
    String? after,
  ) async {
    final gate = _gate(session);
    if (gate == null) return _noPolicy(AccessStatus.unavailable);
    return switch (await gate.authorize(
      session,
      session.authenticated,
      accessAdminCapability,
      run: (permit) => _admittedPolicy(session.serverpod, permit, kind, after),
    )) {
      CapabilityAllowed(:final value) => Delivery.public(value),
      CapabilityDenied() => _noPolicy(AccessStatus.denied),
      CapabilityUnavailable() => _noPolicy(AccessStatus.unavailable),
    };
  }

  /// Reads the current boot's last full sweep, or reports that it is disabled.
  Future<AffiliationSweepReport> sweep(Session session) async {
    final gate = _gate(session);
    if (gate == null) {
      return Delivery.public(
        AffiliationSweepReport(status: AccessStatus.unavailable),
      );
    }
    return switch (await gate.authorize(
      session,
      session.authenticated,
      accessAdminCapability,
      run: (permit) => _admittedSweep(session.serverpod, permit),
    )) {
      CapabilityAllowed(:final value) => Delivery.public(value),
      CapabilityDenied() => Delivery.public(
        AffiliationSweepReport(status: AccessStatus.denied),
      ),
      CapabilityUnavailable() => Delivery.public(
        AffiliationSweepReport(status: AccessStatus.unavailable),
      ),
    };
  }

  static CapabilityGate? _gate(Session session) =>
      SsoSessions.authenticationUnavailable(session)
      ? null
      : CapabilityGate.forPod(session.serverpod);

  static InstalledPolicyPage _noPolicy(AccessStatus status) =>
      Delivery.public(InstalledPolicyPage(status: status, rows: []));

  static AffiliationSweepReport _admittedSweep(
    Serverpod pod,
    CapabilityAdmission permit,
  ) {
    permit.require(accessAdminCapability);
    final sweep = AffiliationRuntime.of(pod)?.latestSweep;
    return AffiliationSweepReport(
      status: AccessStatus.ok,
      phase: sweep?.phase ?? AffiliationSweepPhase.disabled,
      startedAt: sweep?.startedAt,
      finishedAt: sweep?.finishedAt,
    );
  }

  static InstalledPolicyPage _admittedPolicy(
    Serverpod pod,
    CapabilityAdmission permit,
    InstallPolicyKind kind,
    String? after,
  ) {
    permit.require(accessAdminCapability);
    final policy = InstalledMemberPolicy.forPod(pod);
    if (policy == null) return _noPolicy(AccessStatus.unavailable);
    final stamp = policy.boot;
    final coalitionSize = switch (policy.tree) {
      CoalitionOrgTree(:final allianceIds) => allianceIds.length,
      _ => null,
    };
    final total = kind == InstallPolicyKind.rules
        ? policy.rules.length
        : coalitionSize ?? (policy.treeId == null ? 0 : 1);
    var start = 0;
    if (after != null) {
      if (after.length > 96) return _noPolicy(AccessStatus.invalid);
      if (after.split('.') case [final boot, final view, final offset]
          when view == kind.name && boot.length == stamp.length) {
        if (boot != stamp) return _noPolicy(AccessStatus.notFound);
        final parsed = int.tryParse(offset, radix: 10);
        if (parsed == null ||
            parsed <= 0 ||
            parsed % _pageSize != 0 ||
            parsed >= total ||
            parsed.toString() != offset) {
          return _noPolicy(AccessStatus.invalid);
        }
        start = parsed;
      } else {
        return _noPolicy(AccessStatus.invalid);
      }
    }
    final subjects = switch (kind) {
      InstallPolicyKind.tree => _treeSlice(policy.tree, start),
      InstallPolicyKind.rules => policy.rules.skip(start).take(_pageSize),
    };
    final resolver = OrganisationLabels.forPod(pod);
    final rows = [
      for (final subject in subjects) _row(subject, policy, resolver),
    ];
    final end = start + rows.length;
    return InstalledPolicyPage(
      status: AccessStatus.ok,
      boot: stamp,
      tree: policy.installedTreeKind,
      coalitionSize: coalitionSize,
      rows: rows,
      next: end < total ? '$stamp.${kind.name}.$end' : null,
    );
  }

  static Iterable<_Selector> _treeSlice(OrgTree tree, int start) =>
      switch (tree) {
        UnconfiguredOrgTree() => const [],
        CorporationOrgTree(:final corporationId) => [
          (
            selector: InstalledPolicySelector.corporation,
            subject: '$corporationId',
            state: null,
          ),
        ],
        AllianceOrgTree(:final allianceId) => [
          (
            selector: InstalledPolicySelector.alliance,
            subject: '$allianceId',
            state: null,
          ),
        ],
        CoalitionOrgTree(:final allianceIds) =>
          allianceIds
              .skip(start)
              .take(_pageSize)
              .map(
                (id) => (
                  selector: InstalledPolicySelector.alliance,
                  subject: '$id',
                  state: null,
                ),
              ),
      };

  static InstalledPolicyRow _row(
    _Selector item,
    InstalledMemberPolicy policy,
    OrganisationLabels? resolver,
  ) {
    final inTree = item.selector == InstalledPolicySelector.inTree;
    final subject = inTree ? policy.treeId?.toString() : item.subject;
    final observed = subject == null
        ? null
        : resolver?.observe((
            alliance:
                item.selector == InstalledPolicySelector.alliance ||
                inTree && policy.tree is AllianceOrgTree,
            id: int.parse(subject, radix: 10),
          ));
    return InstalledPolicyRow(
      selector: item.selector,
      subject: subject,
      state: item.state,
      nameState: subject == null
          ? null
          : observed?.state ?? InstallNameState.unavailable,
      name: observed?.label?.name,
      ticker: observed?.label?.ticker,
    );
  }
}
