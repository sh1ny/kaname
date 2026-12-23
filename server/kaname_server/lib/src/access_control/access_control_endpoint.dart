import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../sharing/sharing_policy_access.dart';
import 'access_group_store.dart';
import 'install_admin_reads.dart';

/// Same-origin HTTP access RPCs. [AccessGroupStore] checks every admission.
final class AccessControlEndpoint extends Endpoint {
  static const _store = AccessGroupStore();
  static const _install = InstallAdminReads();
  static const _sharing = SharingPolicyAccess();

  /// Keep command bodies, account IDs and bearer details out of session logs.
  @override
  bool get logSessions => false;

  /// Reads the exact viewer's live access without extending their session.
  Future<AccessSummary> summary(Session session) => _store.summary(session);

  /// Reads one slice of installed policy for a current access administrator.
  Future<InstalledPolicyPage> installedPolicy(
    Session session,
    InstallPolicyKind kind,
    String? after,
  ) => _install.policy(session, kind, after);

  /// Reports only the latest full sweep for the current process.
  Future<AffiliationSweepReport> affiliationSweep(Session session) =>
      _install.sweep(session);

  /// Returns a page of manageable groups or the selected group's detail.
  Future<AccessGroupPage> groupIndex(
    Session session,
    String? groupId,
    String? after,
  ) => _store.groups(session, after, groupId: groupId);

  /// Returns only the permitted identities in the selected assignment list.
  Future<GroupPeople> groupPeople(
    Session session,
    String groupId,
    GroupRole role,
    String? after,
  ) => _store.people(session, groupId, role, after);

  /// Finds a character only in the context of an authorized assignment.
  Future<GroupSearch> groupSearch(
    Session session,
    String groupId,
    GroupRole role,
    bool admin,
    String query,
  ) => _store.search(session, groupId, role, admin, query);

  /// Creates an empty group with a request key for recovery.
  Future<AccessMutation> groupCreate(
    Session s,
    String label,
    String request,
    String revision,
  ) => _store.nameGroup(s, null, label, request, revision);

  /// Changes only the selected ordinary group's name.
  Future<AccessMutation> groupRename(
    Session s,
    String groupId,
    String label,
    String revision,
  ) => _store.nameGroup(s, groupId, label, null, revision);

  /// Changes one ordinary grant without replacing its siblings.
  Future<AccessMutation> groupRight(
    Session s,
    String groupId,
    String right,
    bool enabled,
    String revision,
  ) => _store.right(s, groupId, right, enabled, revision);

  /// Retires an ordinary group with its grants and assignments.
  Future<AccessMutation> groupArchive(
    Session s,
    String groupId,
    String revision,
  ) => _store.retire(s, groupId, revision);

  /// Closes a submission and locates its active group, without replay.
  Future<AccessMutation> groupCheck(
    Session s,
    String? groupId,
    String? request,
    String revision,
  ) => _store.check(s, groupId, request, revision);

  /// Adds by selected character or removes one exact assignment.
  Future<AccessMutation> groupAssignment(
    Session s,
    String groupId,
    GroupRole role,
    bool admin,
    bool add,
    String reference,
    String revision,
  ) => _store.assignment(
    s,
    groupId,
    role,
    admin,
    add,
    reference,
    revision,
    checking: false,
  );

  /// Closes a submitted revision and reads that account's current row.
  Future<AccessMutation> groupAssignmentCheck(
    Session s,
    String groupId,
    GroupRole role,
    bool admin,
    bool add,
    String reference,
    String revision,
  ) => _store.assignment(
    s,
    groupId,
    role,
    admin,
    add,
    reference,
    revision,
    checking: true,
  );

  /// Reads the sharing policy in use for a person who may manage it.
  Future<SharingPolicyPage> sharingPolicy(Session session) =>
      _sharing.policy(session);

  /// Reads twenty versions of the policy, newest first, before [before].
  Future<SharingPolicyVersions> sharingPolicyVersions(
    Session session,
    int? before,
  ) => _sharing.versions(session, before);

  /// Reads fifty of the groups an audience may name, after [after].
  Future<SharingGroupPage> sharingPolicyGroups(
    Session session,
    String? after,
  ) => _sharing.groups(session, after);

  /// Saves [rules] as the version after [base], 0 when there was no policy.
  Future<SharingPolicySave> sharingPolicySave(
    Session session,
    int base,
    List<SharingRule> rules,
  ) => _sharing.save(session, base, rules);
}
