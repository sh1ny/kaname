import 'dart:async';

import 'access_control/access_capabilities.dart';
import 'access_control/capability_catalogue.dart';
import 'access_control/capability_gate.dart';
import 'access_control/state_capability_policy.dart';
import 'affiliation/affiliation_runtime.dart';
import 'affiliation/member_state_reader.dart';
import 'affiliation/org_tree_config.dart';
import 'esi/esi_call_log_capabilities.dart';
import 'generated/serverpod.dart';
import 'sharing/sharing_policy_capability.dart';
import 'sharing/sharing_policy_store.dart';
import 'static_data/static_data_capabilities.dart';

/// Adds install affiliation and access policy to Serverpod.
final class KanameServerpod extends Serverpod {
  /// Validates the install's tree, member and grant rules before listening.
  KanameServerpod(
    super.args, {
    required Map<String, String> environment,
    super.authenticationHandler,
    super.configOverride,
  }) : orgTree = readOrgTree(environment) {
    MemberStateReader.install(this, orgTree, environment);
    final catalogue = CapabilityCatalogue([
      accessAdminCapability,
      groupMembershipCapability,
      staticDataAdminCapability,
      esiRouteTotalsCapability,
      sharingPolicyCapability,
    ]);
    CapabilityGate(
      catalogue: catalogue,
      policy: StateCapabilityPolicy.fromEnvironment(catalogue, environment),
      states: MemberStateReader.forPod(this),
    ).bind(this);
    SharingPolicyStore.fromEnvironment(environment).bind(this);
  }

  /// The server-only tree declaration, including an explicit unconfigured state.
  final OrgTree orgTree;
  Future<void>? _shutdown;

  @override
  Future<void> start({bool runInGuardedZone = true}) async {
    await super.start(runInGuardedZone: runInGuardedZone);
    unawaited(AffiliationRuntime.of(this)?.start());
  }

  @override
  Future<void> shutdown({bool exitProcess = true, int? signalNumber}) {
    AffiliationRuntime.of(this)?.stop();
    return _shutdown ??= super.shutdown(
      exitProcess: exitProcess,
      signalNumber: signalNumber,
    );
  }
}
