/* AUTOMATICALLY GENERATED CODE DO NOT MODIFY */
/*   To generate run: "serverpod generate"    */

// ignore_for_file: implementation_imports
// ignore_for_file: library_private_types_in_public_api
// ignore_for_file: non_constant_identifier_names
// ignore_for_file: public_member_api_docs
// ignore_for_file: type_literal_in_constant_pattern
// ignore_for_file: use_super_parameters
// ignore_for_file: invalid_use_of_internal_member

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'dart:async' as _ida;

import 'package:http/http.dart' as _i85jenna;
import 'package:kaname_client/src/protocol/access_control/access_assignment_kind.dart'
    as _ix7kziht;
import 'package:kaname_client/src/protocol/access_control/access_assignment_page.dart'
    as _ih844u6g;
import 'package:kaname_client/src/protocol/access_control/access_group_page.dart'
    as _iriy5mwa;
import 'package:kaname_client/src/protocol/access_control/access_mutation.dart'
    as _iyz0vyup;
import 'package:kaname_client/src/protocol/access_control/access_summary.dart'
    as _i5kkr105;
import 'package:kaname_client/src/protocol/access_control/affiliation_sweep_report.dart'
    as _ift50voi;
import 'package:kaname_client/src/protocol/access_control/group_people.dart'
    as _ibhqeqf6;
import 'package:kaname_client/src/protocol/access_control/group_role.dart'
    as _i9vn33k1;
import 'package:kaname_client/src/protocol/access_control/group_search.dart'
    as _ir3e0dw4;
import 'package:kaname_client/src/protocol/access_control/install_policy_kind.dart'
    as _i0q4sfm2;
import 'package:kaname_client/src/protocol/access_control/installed_policy_page.dart'
    as _igdabx24;
import 'package:kaname_client/src/protocol/esi/esi_call_log_cursor.dart'
    as _isbxvgd1;
import 'package:kaname_client/src/protocol/esi/esi_call_log_page.dart'
    as _i0ohbe4c;
import 'package:kaname_client/src/protocol/esi/esi_route_count_page.dart'
    as _inqxx39c;
import 'package:kaname_client/src/protocol/esi/member_account_mutation.dart'
    as _i20i8hj3;
import 'package:kaname_client/src/protocol/esi/member_roster_page.dart'
    as _iboz0353;
import 'package:kaname_client/src/protocol/esi/ordered_roster_page.dart'
    as _ikrhpj1o;
import 'package:kaname_client/src/protocol/esi/organisation_label.dart'
    as _izxpklwy;
import 'package:kaname_client/src/protocol/health/health_report.dart'
    as _ipujyub9;
import 'package:kaname_client/src/protocol/static_data/admin_answer.dart'
    as _ix017a22;
import 'package:kaname_client/src/protocol/static_data/admin_operation_answer.dart'
    as _imdz7n5d;
import 'package:kaname_client/src/protocol/static_data/bundle_announcement.dart'
    as _ibnxtke0;
import 'package:kaname_client/src/protocol/static_data/setting_revision.dart'
    as _i4m0ll8r;
import 'package:kaname_client/src/protocol/static_data/static_data_status.dart'
    as _iewgw5zo;
import 'package:serverpod_client/serverpod_client.dart' as _isc;

import 'protocol.dart' as _il2as5qe;

/// Same-origin HTTP access RPCs. [AccessGroupStore] checks every admission.
/// {@category Endpoint}
class EndpointAccessControl extends _isc.EndpointRef {
  EndpointAccessControl(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'accessControl';

  /// Reads the exact viewer's live access without extending their session.
  _ida.Future<_i5kkr105.AccessSummary> summary() =>
      caller.callServerEndpoint<_i5kkr105.AccessSummary>(
        'accessControl',
        'summary',
        {},
      );

  /// Reads one slice of installed policy for a current access administrator.
  _ida.Future<_igdabx24.InstalledPolicyPage> installedPolicy(
    _i0q4sfm2.InstallPolicyKind kind,
    String? after,
  ) => caller.callServerEndpoint<_igdabx24.InstalledPolicyPage>(
    'accessControl',
    'installedPolicy',
    {'kind': kind, 'after': after},
  );

  /// Reports only the latest full sweep for the current process.
  _ida.Future<_ift50voi.AffiliationSweepReport> affiliationSweep() =>
      caller.callServerEndpoint<_ift50voi.AffiliationSweepReport>(
        'accessControl',
        'affiliationSweep',
        {},
      );

  /// Returns a page of manageable groups or the selected group's detail.
  _ida.Future<_iriy5mwa.AccessGroupPage> groupIndex(
    String? groupId,
    String? after,
  ) => caller.callServerEndpoint<_iriy5mwa.AccessGroupPage>(
    'accessControl',
    'groupIndex',
    {'groupId': groupId, 'after': after},
  );

  /// Returns only the permitted identities in the selected assignment list.
  _ida.Future<_ibhqeqf6.GroupPeople> groupPeople(
    String groupId,
    _i9vn33k1.GroupRole role,
    String? after,
  ) => caller.callServerEndpoint<_ibhqeqf6.GroupPeople>(
    'accessControl',
    'groupPeople',
    {'groupId': groupId, 'role': role, 'after': after},
  );

  /// Finds a character only in the context of an authorized assignment.
  _ida.Future<_ir3e0dw4.GroupSearch> groupSearch(
    String groupId,
    _i9vn33k1.GroupRole role,
    bool admin,
    String query,
  ) => caller.callServerEndpoint<_ir3e0dw4.GroupSearch>(
    'accessControl',
    'groupSearch',
    {'groupId': groupId, 'role': role, 'admin': admin, 'query': query},
  );

  /// Creates an empty group with a request key for recovery.
  _ida.Future<_iyz0vyup.AccessMutation> groupCreate(
    String label,
    String request,
    String revision,
  ) => caller.callServerEndpoint<_iyz0vyup.AccessMutation>(
    'accessControl',
    'groupCreate',
    {'label': label, 'request': request, 'revision': revision},
  );

  /// Changes only the selected ordinary group's name.
  _ida.Future<_iyz0vyup.AccessMutation> groupRename(
    String groupId,
    String label,
    String revision,
  ) => caller.callServerEndpoint<_iyz0vyup.AccessMutation>(
    'accessControl',
    'groupRename',
    {'groupId': groupId, 'label': label, 'revision': revision},
  );

  /// Changes one ordinary grant without replacing its siblings.
  _ida.Future<_iyz0vyup.AccessMutation> groupRight(
    String groupId,
    String right,
    bool enabled,
    String revision,
  ) => caller.callServerEndpoint<_iyz0vyup.AccessMutation>(
    'accessControl',
    'groupRight',
    {
      'groupId': groupId,
      'right': right,
      'enabled': enabled,
      'revision': revision,
    },
  );

  /// Retires an ordinary group with its grants and assignments.
  _ida.Future<_iyz0vyup.AccessMutation> groupArchive(
    String groupId,
    String revision,
  ) => caller.callServerEndpoint<_iyz0vyup.AccessMutation>(
    'accessControl',
    'groupArchive',
    {'groupId': groupId, 'revision': revision},
  );

  /// Closes a submission and locates its active group, without replay.
  _ida.Future<_iyz0vyup.AccessMutation> groupCheck(
    String? groupId,
    String? request,
    String revision,
  ) => caller.callServerEndpoint<_iyz0vyup.AccessMutation>(
    'accessControl',
    'groupCheck',
    {'groupId': groupId, 'request': request, 'revision': revision},
  );

  /// Adds by selected character or removes one exact assignment.
  _ida.Future<_iyz0vyup.AccessMutation> groupAssignment(
    String groupId,
    _i9vn33k1.GroupRole role,
    bool admin,
    bool add,
    String reference,
    String revision,
  ) => caller.callServerEndpoint<_iyz0vyup.AccessMutation>(
    'accessControl',
    'groupAssignment',
    {
      'groupId': groupId,
      'role': role,
      'admin': admin,
      'add': add,
      'reference': reference,
      'revision': revision,
    },
  );

  /// Closes a submitted revision and reads that account's current row.
  _ida.Future<_iyz0vyup.AccessMutation> groupAssignmentCheck(
    String groupId,
    _i9vn33k1.GroupRole role,
    bool admin,
    bool add,
    String reference,
    String revision,
  ) => caller.callServerEndpoint<_iyz0vyup.AccessMutation>(
    'accessControl',
    'groupAssignmentCheck',
    {
      'groupId': groupId,
      'role': role,
      'admin': admin,
      'add': add,
      'reference': reference,
      'revision': revision,
    },
  );

  /// Reads one page of groups the current account may manage.
  _ida.Future<_iriy5mwa.AccessGroupPage> groups(String? after) =>
      caller.callServerEndpoint<_iriy5mwa.AccessGroupPage>(
        'accessControl',
        'groups',
        {'after': after},
      );

  /// Reads one page of exact account IDs assigned to [groupId] in [kind].
  _ida.Future<_ih844u6g.AccessAssignmentPage> assignments(
    String groupId,
    _ix7kziht.AccessAssignmentKind kind,
    String? after,
  ) => caller.callServerEndpoint<_ih844u6g.AccessAssignmentPage>(
    'accessControl',
    'assignments',
    {'groupId': groupId, 'kind': kind, 'after': after},
  );

  /// Creates an ordinary group with its initial grants in one commit.
  _ida.Future<_iyz0vyup.AccessMutation> create(
    String label,
    List<String> grants,
  ) => caller.callServerEndpoint<_iyz0vyup.AccessMutation>(
    'accessControl',
    'create',
    {'label': label, 'grants': grants},
  );

  /// Replaces the label and ordinary grants of an active manual group.
  _ida.Future<_iyz0vyup.AccessMutation> edit(
    String groupId,
    String label,
    List<String> grants,
  ) => caller.callServerEndpoint<_iyz0vyup.AccessMutation>(
    'accessControl',
    'edit',
    {'groupId': groupId, 'label': label, 'grants': grants},
  );

  /// Archives a manual group and removes all its grants and assignments.
  _ida.Future<_iyz0vyup.AccessMutation> archive(String groupId) =>
      caller.callServerEndpoint<_iyz0vyup.AccessMutation>(
        'accessControl',
        'archive',
        {'groupId': groupId},
      );

  /// Changes only the requested ordinary member assignment.
  _ida.Future<_iyz0vyup.AccessMutation> setMember(
    String groupId,
    String accountId,
    bool assigned,
  ) => caller.callServerEndpoint<_iyz0vyup.AccessMutation>(
    'accessControl',
    'setMember',
    {'groupId': groupId, 'accountId': accountId, 'assigned': assigned},
  );

  /// Changes the delegation for this ordinary group, not its member grants.
  _ida.Future<_iyz0vyup.AccessMutation> setManager(
    String groupId,
    String accountId,
    bool assigned,
  ) => caller.callServerEndpoint<_iyz0vyup.AccessMutation>(
    'accessControl',
    'setManager',
    {'groupId': groupId, 'accountId': accountId, 'assigned': assigned},
  );

  /// Changes a protected assignment without removing the last active admin.
  _ida.Future<_iyz0vyup.AccessMutation> setAdministrator(
    String accountId,
    bool assigned,
  ) => caller.callServerEndpoint<_iyz0vyup.AccessMutation>(
    'accessControl',
    'setAdministrator',
    {'accountId': accountId, 'assigned': assigned},
  );
}

/// Viewer-only receipts and fixed-window totals. Callers cannot choose a viewer.
/// {@category Endpoint}
class EndpointEsiCallLog extends _isc.EndpointRef {
  EndpointEsiCallLog(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'esiCallLog';

  /// Returns the current viewer's bounded page after an optional keyset cursor.
  _ida.Future<_i0ohbe4c.EsiCallLogPage> ownRows(
    _isbxvgd1.EsiCallLogCursor? after,
  ) => caller.callServerEndpoint<_i0ohbe4c.EsiCallLogPage>(
    'esiCallLog',
    'ownRows',
    {'after': after},
  );

  /// Returns released totals only with the live route-totals capability.
  _ida.Future<_inqxx39c.EsiRouteCountPage> routeCounts() =>
      caller.callServerEndpoint<_inqxx39c.EsiRouteCountPage>(
        'esiCallLog',
        'routeCounts',
        {},
      );
}

/// Account mutations over generated, origin-bound, authenticated RPC.
/// {@category Endpoint}
class EndpointMemberAccount extends _isc.EndpointRef {
  EndpointMemberAccount(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'memberAccount';

  /// Changes the main without changing either session or authority.
  _ida.Future<_i20i8hj3.MemberAccountMutation> makeMain(String characterId) =>
      caller.callServerEndpoint<_i20i8hj3.MemberAccountMutation>(
        'memberAccount',
        'makeMain',
        {'characterId': characterId},
      );

  /// Detaches only the membership and assignment the pilot confirmed. All
  /// fields are required so an old app cannot silently choose to keep access.
  _ida.Future<_i20i8hj3.MemberAccountMutation> unlinkCharacter(
    String characterId,
    String revision,
    String assignmentGeneration,
    String phase,
    bool removePermissions,
  ) => caller.callServerEndpoint<_i20i8hj3.MemberAccountMutation>(
    'memberAccount',
    'unlinkCharacter',
    {
      'characterId': characterId,
      'revision': revision,
      'assignmentGeneration': assignmentGeneration,
      'phase': phase,
      'removePermissions': removePermissions,
    },
  );

  /// Use the target and current main seen by this version of the account page.
  _ida.Future<_i20i8hj3.MemberAccountMutation> chooseMain(
    String characterId,
    String revision,
    String expectedMain,
  ) => caller.callServerEndpoint<_i20i8hj3.MemberAccountMutation>(
    'memberAccount',
    'chooseMain',
    {
      'characterId': characterId,
      'revision': revision,
      'expectedMain': expectedMain,
    },
  );

  /// Check the exact consequence shown when the removal dialog opened.
  _ida.Future<_i20i8hj3.MemberAccountMutation> removeCharacter(
    String characterId,
    String revision,
    String assignmentGeneration,
    String phase,
    bool removePermissions,
    String expectedMain,
    String rank,
    String remainingRank,
    String? remainingName,
  ) => caller.callServerEndpoint<_i20i8hj3.MemberAccountMutation>(
    'memberAccount',
    'removeCharacter',
    {
      'characterId': characterId,
      'revision': revision,
      'assignmentGeneration': assignmentGeneration,
      'phase': phase,
      'removePermissions': removePermissions,
      'expectedMain': expectedMain,
      'rank': rank,
      'remainingRank': remainingRank,
      'remainingName': remainingName,
    },
  );
}

/// Bounded roster RPC. A separate endpoint lets HTTP ingress match both the
/// generated client's body-method route and Serverpod's slash route.
/// {@category Endpoint}
class EndpointMemberRoster extends _isc.EndpointRef {
  EndpointMemberRoster(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'memberRoster';

  /// Reads one page and both roles from the same live-session snapshot.
  _ida.Future<_iboz0353.MemberRosterPage> page(String? after) =>
      caller.callServerEndpoint<_iboz0353.MemberRosterPage>(
        'memberRoster',
        'page',
        {'after': after},
      );

  /// Ordered account cards. The legacy endpoint competes for the same slot.
  _ida.Future<_ikrhpj1o.OrderedRosterPage> ordered(String? after) =>
      caller.callServerEndpoint<_ikrhpj1o.OrderedRosterPage>(
        'memberRoster',
        'ordered',
        {'after': after},
      );

  /// Collects already scheduled public facts. Accepts no EVE subject IDs.
  _ida.Future<List<_izxpklwy.OrganisationLabel>> labels(String reference) =>
      caller.callServerEndpoint<List<_izxpklwy.OrganisationLabel>>(
        'memberRoster',
        'labels',
        {'reference': reference},
      );
}

/// Reports the server version and the status of its dependencies, to anyone.
///
/// The answer is a typed [HealthReport]. It never carries a host, a port, a
/// credential or the text of a dependency error: a failing check is logged on
/// the server and shows up as [DependencyStatus.down] only.
/// {@category Endpoint}
class EndpointHealth extends _isc.EndpointRef {
  EndpointHealth(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'health';

  /// Checks Postgres (`SELECT 1`) and Redis (`PING`) concurrently, each under
  /// a two-second timeout, and returns their status with the server version.
  ///
  /// A timeout or an exception from a dependency maps to
  /// [DependencyStatus.down] and is logged on the server only.
  _ida.Future<_ipujyub9.HealthReport> check() =>
      caller.callServerEndpoint<_ipujyub9.HealthReport>('health', 'check', {});
}

/// Static-data mutations require live account authority (ADR 0022).
///
/// C11: check the operation id before taking the slot and before dispatch.
/// C21: settlement owns an admin job from before its admission insert until
/// its durable row ends; an RPC timeout does not release the slot.
/// C27: each admin database call takes one of two work tokens through its
/// session cleanup; admission checks its deadline before the slot and insert.
/// {@category Endpoint}
class EndpointStaticDataAdmin extends _isc.EndpointRef {
  EndpointStaticDataAdmin(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'staticDataAdmin';

  /// Starts an admitted CCP check (D4). The row owns its terminal outcome.
  _ida.Future<_ix017a22.AdminAnswer> updateNow(String operationId) =>
      caller.callServerEndpoint<_ix017a22.AdminAnswer>(
        'staticDataAdmin',
        'updateNow',
        {'operationId': operationId},
      );

  /// Restores only the build revision confirmed by the caller (D5, C14).
  _ida.Future<_ix017a22.AdminAnswer> rollBack(
    String operationId,
    int expectedRevision,
  ) => caller.callServerEndpoint<_ix017a22.AdminAnswer>(
    'staticDataAdmin',
    'rollBack',
    {'operationId': operationId, 'expectedRevision': expectedRevision},
  );

  /// C31: applies a setting only at the confirmed revision. A replay of the
  /// exact write id confirms the current value and revision, never overwrites.
  _ida.Future<_ix017a22.AdminAnswer> setAutoUpdate(
    bool value,
    _i4m0ll8r.SettingRevision expectedRevision,
    String writeId,
  ) => caller.callServerEndpoint<_ix017a22.AdminAnswer>(
    'staticDataAdmin',
    'setAutoUpdate',
    {'value': value, 'expectedRevision': expectedRevision, 'writeId': writeId},
  );
}

/// The static-data endpoint: the announcement stream of the client data
/// bundle.
/// {@category Endpoint}
class EndpointStaticData extends _isc.EndpointRef {
  EndpointStaticData(_isc.EndpointCaller caller) : super(caller);

  @override
  String get name => 'staticData';

  /// Reads a bounded public status snapshot without requiring sign-in (D2).
  _ida.Future<_iewgw5zo.StaticDataStatus> status() =>
      caller.callServerEndpoint<_iewgw5zo.StaticDataStatus>(
        'staticData',
        'status',
        {},
      );

  /// Reads only the requested operation's durable progress (D9, D21).
  _ida.Future<_imdz7n5d.AdminOperationAnswer> operation(String operationId) =>
      caller.callServerEndpoint<_imdz7n5d.AdminOperationAnswer>(
        'staticData',
        'operation',
        {'operationId': operationId},
      );

  /// Streams the announcement of the bundle the app may download.
  ///
  /// The first event is the announcement the announcer has installed, sent
  /// once the announcer has installed its first one (a failed first refresh,
  /// or none that succeeded 19 seconds after its start, installs "none"); an
  /// event follows each change of the installed announcement. Needs no
  /// sign-in.
  ///
  /// The subscription is admitted, or refused, when this method is called:
  /// at most `BundleAnnouncementRuntime.maxStreamsPerClient` (16) streams
  /// per client and `maxStreams` (2,000) in all. A refused subscription ends
  /// at once, without an event or an error. An admitted stream holds its
  /// places and its 30-minute life runs from then; until Serverpod listens
  /// to it, it has no bus listener and receives nothing, and once listened
  /// to it first sends the announcement installed at that moment.
  ///
  /// ## Carried constraints
  ///
  /// - **C2:** Both bounds are taken in the same synchronous step as their
  ///   check (`BundleAnnouncementRuntime.admit`), and freed only by the
  ///   stream's single `end()`. A stream that has ended never subscribes to
  ///   the bus or sends, even if it is listened to later. Moving either
  ///   count to `onListen` reopens the concurrent overshoot.
  /// - **C20:** The stream is bounded by count, rate and lifetime. The server
  ///   refuses streams over its bounds by ending them at once without an
  ///   event. Each ends after 30 minutes on the server's clock, also while
  ///   its client reads nothing, because Serverpod's endpoint streams have no
  ///   backpressure (A14): what the stream sends is bounded by rate, at most
  ///   one event per change of the installed announcement, never by the
  ///   client's reading. Whatever ends the stream (expiry, the client's
  ///   disconnect, an error) removes its bus listener and frees its places.
  ///   Every send carries the announcement installed at that moment, and
  ///   only when its revision is higher than the last one this stream sent
  ///   (C16): bus messages are wake-ups, never the payload, so a late or
  ///   buffered message cannot send a retired announcement. The handoff is
  ///   synchronous; Serverpod writes the value to the WebSocket one
  ///   microtask later, and an announcement installed in that microtask
  ///   follows at once.
  _ida.Stream<_ibnxtke0.BundleAnnouncement> bundleAnnouncements() =>
      caller.callStreamingServerEndpoint<
        _ida.Stream<_ibnxtke0.BundleAnnouncement>,
        _ibnxtke0.BundleAnnouncement
      >('staticData', 'bundleAnnouncements', {}, {});
}

class Client extends _isc.ServerpodClientShared {
  Client(
    String host, {
    dynamic securityContext,
    Duration? streamingConnectionTimeout,
    Duration? connectionTimeout,
    Function(_isc.MethodCallContext, Object, StackTrace)? onFailedCall,
    Function(_isc.MethodCallContext)? onSucceededCall,
    bool? disconnectStreamsOnLostInternetConnection,
    _i85jenna.Client? httpClientOverride,
  }) : super(
         host,
         _il2as5qe.Protocol(),
         securityContext: securityContext,
         streamingConnectionTimeout: streamingConnectionTimeout,
         connectionTimeout: connectionTimeout,
         onFailedCall: onFailedCall,
         onSucceededCall: onSucceededCall,
         disconnectStreamsOnLostInternetConnection:
             disconnectStreamsOnLostInternetConnection,
         httpClientOverride: httpClientOverride,
       ) {
    accessControl = EndpointAccessControl(this);
    esiCallLog = EndpointEsiCallLog(this);
    memberAccount = EndpointMemberAccount(this);
    memberRoster = EndpointMemberRoster(this);
    health = EndpointHealth(this);
    staticDataAdmin = EndpointStaticDataAdmin(this);
    staticData = EndpointStaticData(this);
  }

  late final EndpointAccessControl accessControl;

  late final EndpointEsiCallLog esiCallLog;

  late final EndpointMemberAccount memberAccount;

  late final EndpointMemberRoster memberRoster;

  late final EndpointHealth health;

  late final EndpointStaticDataAdmin staticDataAdmin;

  late final EndpointStaticData staticData;

  @override
  Map<String, _isc.EndpointRef> get endpointRefLookup => {
    'accessControl': accessControl,
    'esiCallLog': esiCallLog,
    'memberAccount': memberAccount,
    'memberRoster': memberRoster,
    'health': health,
    'staticDataAdmin': staticDataAdmin,
    'staticData': staticData,
  };

  @override
  Map<String, _isc.ModuleEndpointCaller> get moduleLookup => {};
}
