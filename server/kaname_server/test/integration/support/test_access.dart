import 'package:kaname_server/src/access_control/access_capabilities.dart';
import 'package:kaname_server/src/access_control/capability_catalogue.dart';
import 'package:kaname_server/src/access_control/capability_gate.dart';
import 'package:kaname_server/src/access_control/state_capability_policy.dart';
import 'package:kaname_server/src/affiliation/member_state_reader.dart';
import 'package:kaname_server/src/esi/esi_call_log_capabilities.dart';
import 'package:kaname_server/src/esi/esi_call_log_store.dart';
import 'package:kaname_server/src/esi/sso_sessions.dart';
import 'package:kaname_server/src/generated/protocol.dart';
import 'package:kaname_server/src/privacy/privacy_scope.dart';
import 'package:kaname_server/src/privacy/privacy_threshold.dart';
import 'package:kaname_server/src/sharing/sharing_policy_capability.dart';
import 'package:kaname_server/src/static_data/static_data_capabilities.dart';
import 'package:serverpod/serverpod.dart';
import 'package:test/test.dart';

/// Test pods constructed directly through Serverpod have no install policy.
CapabilityGate bindTestAccess(Serverpod pod) {
  if (CapabilityGate.forPod(pod) case final installed?) return installed;
  final declarations = CapabilityCatalogue([
    accessAdminCapability,
    groupMembershipCapability,
    esiRouteTotalsCapability,
    staticDataAdminCapability,
    sharingPolicyCapability,
  ]);
  return CapabilityGate(
    catalogue: declarations,
    policy: StateCapabilityPolicy.fromEnvironment(declarations, const {}),
    states: MemberStateReader.forPod(pod),
  )..bind(pod);
}

/// The credential authentication selects for a request signed as [auth].
///
/// Reads it as Serverpod's authentication handler leaves it on a request
/// session, then restores [session]'s own authentication (design D14).
RequestCredential testRequestCredential(
  Session session,
  AuthenticationInfo auth,
) {
  final previous = session.authenticated;
  session.updateAuthenticated(auth);
  try {
    return SessionCredential.ofRequest(session)!;
  } finally {
    session.updateAuthenticated(previous);
  }
}

/// Builds a real identity and session with an explicit optional group edge.
Future<AuthenticationInfo> addTestSigner(
  Session session, {
  required int character,
  required String digest,
  DateTime? now,
  bool admin = true,
  Transaction? transaction,
}) async {
  bindTestAccess(session.serverpod);
  if (SsoSessions.forPod(session.serverpod) == null) {
    SsoSessions(now: now == null ? null : () => now).bind(session.serverpod);
  }
  Future<AuthenticationInfo> insert(Transaction tx) async {
    final identity = await SsoIdentityRow.db.insertRow(
      session,
      SsoIdentityRow(
        characterId: character,
        owner: 'access-fixture',
        characterName: 'Fixture',
        blocked: false,
      ),
      transaction: tx,
    );
    final account = (await MemberAccountRow.db.insertRow(
      session,
      MemberAccountRow(mainIdentityId: identity.id),
      transaction: tx,
    )).id!;
    await SsoIdentityRow.db.updateRow(
      session,
      identity.copyWith(accountId: account),
      transaction: tx,
    );
    final signer = await SsoSessionRow.db.insertRow(
      session,
      SsoSessionRow(
        digest: digest,
        identityId: identity.id!,
        accountId: account,
        expiresAt: DateTime.utc(2100),
      ),
      transaction: tx,
    );
    if (admin) await assignTestAdministrator(session, tx, account);
    return AuthenticationInfo('$account', {}, authId: '${signer.id}');
  }

  return transaction == null
      ? session.db.transaction(insert)
      : insert(transaction);
}

/// Seeds a group assignment where a storage test does not exercise bootstrap.
Future<void> assignTestAdministrator(
  Session session,
  Transaction tx,
  int account,
) async {
  final created = await session.db.unsafeQuery('''
    INSERT INTO access_group (label, "systemKey") VALUES ('Administrators', 'administrators')
    ON CONFLICT ("systemKey") DO NOTHING RETURNING id
    ''', transaction: tx);
  final group = created.isNotEmpty
      ? created.single.single as int
      : (await AccessGroupRow.db.findFirstRow(
          session,
          where: (t) => t.systemKey.equals('administrators'),
          transaction: tx,
        ))!.id!;
  await AccessGroupMemberRow.db.insertRow(
    session,
    AccessGroupMemberRow(groupId: group, accountId: account),
    transaction: tx,
  );
}

/// Isolates seal and storage tests from the public endpoint's live admission.
Future<CapabilityAdmission> totalsFixture(
  Session session, {
  Transaction? transaction,
}) async {
  final auth = await addTestSigner(
    session,
    character: 700001,
    digest: 'totals-fixture',
    transaction: transaction,
  );
  return testTotalsPermit(session, auth, transaction: transaction);
}

/// Obtains a fixture permit using an already seeded exact account and session.
Future<CapabilityAdmission> testTotalsPermit(
  Session session,
  AuthenticationInfo auth, {
  Transaction? transaction,
}) async {
  final result = await bindTestAccess(session.serverpod).authorizeRequest(
    session,
    testRequestCredential(session, auth),
    esiRouteTotalsCapability,
    run: (permit) => permit,
    transaction: transaction,
  );
  return switch (result) {
    CapabilityAllowed(:final value) => value,
    _ => fail('The real test administrator was not admitted'),
  };
}

/// Drives the store's window and query behind a permit from a live test account.
///
/// The sealed totals are released as the endpoint releases them: with
/// [threshold], or the pod's threshold when it is omitted.
extension TestEsiTotals on EsiCallLogStore {
  Future<List<EsiCallLogRouteCount>> routeCounts(
    Session session,
    CapabilityAdmission permit, {
    PrivacyThreshold? threshold,
  }) async =>
      (await routeCountsWithWindow(session, permit, threshold: threshold)).rows;

  Future<({DateTime window, List<EsiCallLogRouteCount> rows})>
  routeCountsWithWindow(
    Session session,
    CapabilityAdmission permit, {
    PrivacyThreshold? threshold,
  }) async {
    final window = await sealWindow(session);
    final totals = await countsForSeal(session, permit, window);
    expect(await currentSeal(session), window);
    return (
      window: window,
      rows: Delivery.release(
        totals,
        threshold ?? PrivacyThreshold.forPod(session.serverpod),
      ),
    );
  }
}
