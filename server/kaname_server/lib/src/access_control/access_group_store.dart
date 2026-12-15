import 'package:serverpod/serverpod.dart';

import '../esi/member_account_endpoint.dart' show memberWireId;
import '../esi/sso_sessions.dart';
import '../generated/protocol.dart';
import 'access_capabilities.dart';
import 'capability_catalogue.dart';
import 'capability_gate.dart';
import 'group_references.dart';

/// Owns reads and writes of access assignments (ADR 0022).
final class AccessGroupStore {
  /// Uses the install's bound capability gate on every operation.
  const AccessGroupStore();
  static const _pageSize = 50;

  /// Only active memberships, not groups the viewer merely manages.
  /// The roster has checked the exact session in the same transaction.
  static Future<({List<String> names, int count})> ownMemberships(
    Session session,
    Transaction tx,
    int account,
  ) async {
    final rows = await session.db.unsafeQuery(
      '''
      SELECT g.label, count(*) OVER () FROM access_group g
        JOIN access_group_member m ON m."groupId"=g.id
       WHERE m."accountId"=@account::bigint AND g."archivedAt" IS NULL
       ORDER BY lower(g.label) COLLATE "C",g.id LIMIT 6
    ''',
      parameters: QueryParameters.named({'account': account}),
      transaction: tx,
    );
    return (
      names: [for (final row in rows) row.first as String],
      count: rows.isEmpty ? 0 : rows.first[1] as int,
    );
  }

  /// Returns presentation data for the exact connected session.
  Future<AccessSummary> summary(Session session) async {
    final gate = CapabilityGate.forPod(session.serverpod);
    if (gate == null || SsoSessions.authenticationUnavailable(session)) {
      return _summaryFailure(AccessStatus.unavailable);
    }
    return switch (await gate.summary(session, session.authenticated)) {
      CapabilityAllowed(value: (:final account, :final ids)) => AccessSummary(
        status: AccessStatus.ok,
        accountId: '$account',
        capabilityIds: ids
            .where((id) => id != groupMembershipCapability.id)
            .toList(),
        managesGroups: ids.contains(groupMembershipCapability.id),
        ordinaryCapabilities: ids.contains(accessAdminCapability.id)
            ? [
                for (final c in gate.catalogue.declarations)
                  if (c.kind == CapabilityKind.ordinary) c.id,
              ]
            : [],
      ),
      CapabilityDenied() => _summaryFailure(AccessStatus.denied),
      CapabilityUnavailable() => _summaryFailure(AccessStatus.unavailable),
    };
  }

  /// Reads a bounded page in the same snapshot as its scoped access check.
  Future<AccessGroupPage> groups(Session session, String? after) => _read(
    session,
    (status) => AccessGroupPage(status: status, groups: []),
    (gate, tx, refs) async {
      final admin = await gate.authorize(
        session,
        session.authenticated,
        accessAdminCapability,
        transaction: tx,
        run: (permit) =>
            _groupPage(session, tx, permit, accessAdminCapability, after, refs),
      );
      if (admin is! CapabilityDenied<AccessGroupPage>) return admin;
      return gate.authorize(
        session,
        session.authenticated,
        groupMembershipCapability,
        transaction: tx,
        run: (permit) => _groupPage(
          session,
          tx,
          permit,
          groupMembershipCapability,
          after,
          refs,
        ),
      );
    },
  );

  /// Pages only the group and assignment role this session may inspect.
  Future<AccessAssignmentPage> assignments(
    Session session,
    String groupId,
    AccessAssignmentKind kind,
    String? after,
  ) => _read(
    session,
    (status) => AccessAssignmentPage(status: status, accountIds: []),
    (gate, tx, _) {
      final group = memberWireId(groupId) ?? 0;
      final capability = _assignmentCapability(kind);
      return gate.authorize(
        session,
        session.authenticated,
        capability,
        groupId: group,
        transaction: tx,
        run: (permit) =>
            _assignmentPage(session, tx, permit, group, kind, after),
      );
    },
  );

  /// Creates or replaces one ordinary group definition and its grants.
  Future<AccessMutation> definition(
    Session session,
    String? groupId,
    String label,
    List<String> grants,
  ) => _write(
    session,
    accessAdminCapability,
    groupId: groupId,
    run: (tx, gate, permit, group, _) async {
      permit.require(accessAdminCapability, groupId: group?.id);
      if (group?.systemKey != null) return _mutation(AccessStatus.invalid);
      final name = label.trim();
      if (name.isEmpty ||
          name.runes.take(81).length > 80 ||
          name.contains('\u0000')) {
        return _mutation(AccessStatus.invalid);
      }
      if (grants.length > gate.catalogue.declarations.length) {
        return _mutation(AccessStatus.invalid);
      }
      final unique = <String>{};
      for (final id in grants) {
        if (gate.catalogue.lookup(id)?.kind != CapabilityKind.ordinary ||
            !unique.add(id)) {
          return _mutation(AccessStatus.invalid);
        }
      }
      final saved = group == null
          ? await AccessGroupRow.db.insertRow(
              session,
              AccessGroupRow(label: name),
              transaction: tx,
            )
          : await AccessGroupRow.db.updateRow(
              session,
              group.copyWith(label: name),
              columns: (t) => [t.label],
              transaction: tx,
            );
      if (group != null) {
        await AccessGroupGrantRow.db.deleteWhere(
          session,
          where: (t) => t.groupId.equals(group.id!),
          transaction: tx,
        );
      }
      if (grants.isNotEmpty) {
        await AccessGroupGrantRow.db.insert(session, [
          for (final id in grants)
            AccessGroupGrantRow(groupId: saved.id!, capabilityId: id),
        ], transaction: tx);
      }
      return _mutation(AccessStatus.ok, saved.id);
    },
  );

  /// Archives the group and removes all its restrictive assignment edges.
  Future<AccessMutation> archive(Session session, String groupId) => _write(
    session,
    accessAdminCapability,
    groupId: groupId,
    run: (tx, _, permit, group, _) async {
      final id = group!.id!;
      permit.require(accessAdminCapability, groupId: id);
      if (group.systemKey != null) return _mutation(AccessStatus.invalid);
      await session.db.unsafeExecute(
        'DELETE FROM access_group_grant WHERE "groupId" = @group::bigint',
        parameters: QueryParameters.named({'group': id}),
        transaction: tx,
      );
      await session.db.unsafeExecute(
        'DELETE FROM access_group_member WHERE "groupId" = @group::bigint',
        parameters: QueryParameters.named({'group': id}),
        transaction: tx,
      );
      await session.db.unsafeExecute(
        'DELETE FROM access_group_manager WHERE "groupId" = @group::bigint',
        parameters: QueryParameters.named({'group': id}),
        transaction: tx,
      );
      await session.db.unsafeExecute(
        '''
        UPDATE access_group SET "archivedAt" = clock_timestamp() AT TIME ZONE 'UTC'
        WHERE id = @group::bigint
        ''',
        parameters: QueryParameters.named({'group': id}),
        transaction: tx,
      );
      return _mutation(AccessStatus.ok, id);
    },
  );

  /// Sets the requested membership or delegation state of an exact account.
  Future<AccessMutation> setAssignment(
    Session session,
    String groupId,
    String accountId,
    AccessAssignmentKind kind,
    bool assigned,
  ) => _write(
    session,
    _assignmentCapability(kind),
    groupId: groupId,
    accountId: accountId,
    run: (tx, _, permit, group, account) async {
      final row = group!;
      if (row.systemKey != null) return _mutation(AccessStatus.invalid);
      await _setEdge(session, tx, permit, row, account!, kind, assigned);
      final id = row.id!;
      return _mutation(AccessStatus.ok, id);
    },
  );

  /// Changes a protected assignment under the protected group row lock.
  Future<AccessMutation> setAdministrator(
    Session session,
    String accountId,
    bool assigned,
  ) => _write(
    session,
    accessAdminCapability,
    accountId: accountId,
    protected: true,
    run: (tx, _, permit, group, target) async {
      final row = group!;
      final id = row.id!;
      final account = target!;
      final parameters = QueryParameters.named({
        if (!assigned) 'group': id,
        'account': account,
      });
      // Account registration does not imply it can host an active admin. Test
      // the assignment and remaining signers inside the protected row lock.
      final allowed = await session.db.unsafeQuery(
        assigned
            ? '''
          SELECT EXISTS (SELECT 1 FROM esi_identity
                         WHERE "accountId" = @account::bigint AND NOT blocked)
          '''
            : '''
          SELECT NOT EXISTS (
            SELECT 1 FROM access_group_member WHERE "groupId" = @group::bigint AND "accountId" = @account::bigint
          ) OR EXISTS (
            SELECT 1 FROM access_group_member m
            JOIN esi_identity i ON i."accountId" = m."accountId" AND NOT i.blocked
            WHERE m."groupId" = @group::bigint AND m."accountId" <> @account::bigint
          )
          ''',
        parameters: parameters,
        transaction: tx,
      );
      if (allowed.single.single != true) {
        return _mutation(
          assigned ? AccessStatus.invalid : AccessStatus.lastAdministrator,
        );
      }
      await _setEdge(
        session,
        tx,
        permit,
        row,
        account,
        AccessAssignmentKind.member,
        assigned,
      );
      return _mutation(AccessStatus.ok, id);
    },
  );

  Future<T> _read<T>(
    Session session,
    T Function(AccessStatus) failed,
    Future<CapabilityResult<T>> Function(
      CapabilityGate,
      Transaction,
      GroupReferences,
    )
    query,
  ) async {
    final gate = CapabilityGate.forPod(session.serverpod);
    if (gate == null || SsoSessions.authenticationUnavailable(session)) {
      return failed(AccessStatus.unavailable);
    }
    try {
      final prepared = await GroupReferences.prepare(session, gate);
      if (prepared is! CapabilityAllowed<GroupReferences>) {
        return failed(
          prepared is CapabilityDenied<GroupReferences>
              ? AccessStatus.denied
              : AccessStatus.unavailable,
        );
      }
      final result = await session.db.transaction(
        (tx) async {
          await CapabilityGate.bound(session, tx);
          return query(gate, tx, prepared.value);
        },
        settings: const TransactionSettings(
          isolationLevel: IsolationLevel.repeatableRead,
        ),
      );
      return _project<T>(result, failed);
    } on Exception {
      return failed(AccessStatus.unavailable);
    }
  }

  Future<AccessGroupPage> _groupPage(
    Session session,
    Transaction tx,
    CapabilityAdmission permit,
    Capability capability,
    String? after,
    GroupReferences refs,
  ) async {
    permit.require(capability);
    final cursor = after == null
        ? 0
        : memberWireId(await refs.open('index:${capability.id}', after) ?? '');
    if (cursor == null) {
      return AccessGroupPage(status: AccessStatus.invalid, groups: []);
    }
    final admin = capability == accessAdminCapability;
    final rows = await session.db.unsafeQuery(
      '''
      SELECT g.id, g.label, g."systemKey" IS NOT NULL
      ${admin ? ', ARRAY(SELECT "capabilityId" FROM access_group_grant WHERE "groupId" = g.id ORDER BY "capabilityId")' : ''}
      FROM access_group g
      ${admin ? '' : 'JOIN access_group_manager m ON m."groupId" = g.id AND m."accountId" = @account::bigint'}
      WHERE g.id > @cursor::bigint AND g."archivedAt" IS NULL
        ${admin ? '' : 'AND g."systemKey" IS NULL'}
      ORDER BY g.id LIMIT ${_pageSize + 1}
      ''',
      parameters: QueryParameters.named({
        'cursor': cursor,
        if (!admin) 'account': permit.accountId,
      }),
      transaction: tx,
    );
    final groups = [
      for (final row in rows.take(_pageSize))
        AccessGroup(
          id: '${row[0]}',
          label: row[1] as String,
          isProtected: row[2] as bool,
          grants: admin ? (row[3] as List<Object?>).cast<String>() : null,
        ),
    ];
    return AccessGroupPage(
      status: AccessStatus.ok,
      groups: groups,
      next: rows.length > _pageSize
          ? await refs.seal('index:${capability.id}', groups.last.id)
          : null,
    );
  }

  Future<AccessAssignmentPage> _assignmentPage(
    Session session,
    Transaction tx,
    CapabilityAdmission permit,
    int group,
    AccessAssignmentKind kind,
    String? after,
  ) async {
    permit.require(_assignmentCapability(kind), groupId: group);
    final cursor = after == null ? 0 : memberWireId(after);
    if (group == 0 || cursor == null) {
      return AccessAssignmentPage(status: AccessStatus.invalid, accountIds: []);
    }
    final row = await AccessGroupRow.db.findById(
      session,
      group,
      transaction: tx,
    );
    if (row == null || row.archivedAt != null) {
      return AccessAssignmentPage(
        status: AccessStatus.notFound,
        accountIds: [],
      );
    }
    if (row.systemKey != null && kind == AccessAssignmentKind.manager) {
      return AccessAssignmentPage(status: AccessStatus.invalid, accountIds: []);
    }
    final rows = await session.db.unsafeQuery(
      '''
      SELECT "accountId" FROM ${_table(kind)}
      WHERE "groupId" = @group::bigint AND "accountId" > @cursor::bigint
      ORDER BY "accountId" LIMIT ${_pageSize + 1}
      ''',
      parameters: QueryParameters.named({'group': group, 'cursor': cursor}),
      transaction: tx,
    );
    final accounts = [for (final row in rows.take(_pageSize)) '${row.single}'];
    return AccessAssignmentPage(
      status: AccessStatus.ok,
      accountIds: accounts,
      next: rows.length > _pageSize ? accounts.last : null,
    );
  }

  Future<AccessMutation> _write(
    Session session,
    Capability capability, {
    String? groupId,
    String? accountId,
    bool protected = false,
    required Future<AccessMutation> Function(
      Transaction,
      CapabilityGate,
      CapabilityAdmission,
      AccessGroupRow?,
      int?,
    )
    run,
  }) async {
    final gate = CapabilityGate.forPod(session.serverpod);
    final auth = session.authenticated;
    if (gate == null || SsoSessions.authenticationUnavailable(session)) {
      return _mutation(AccessStatus.unavailable);
    }
    final group = groupId == null ? null : memberWireId(groupId) ?? 0;
    // Do not look up or lock the submitted account or group before preflight.
    final preflight = await gate.authorize(
      session,
      auth,
      capability,
      groupId: group,
      run: (permit) => permit.accountId,
    );
    if (preflight is! CapabilityAllowed<int>) {
      return _mutation(
        preflight is CapabilityDenied<int>
            ? AccessStatus.denied
            : AccessStatus.unavailable,
      );
    }
    final target = accountId == null ? null : memberWireId(accountId);
    if (group == 0 || (accountId != null && target == null)) {
      return _mutation(AccessStatus.invalid);
    }
    var started = false;
    try {
      final result = await session.db.transaction((tx) async {
        await CapabilityGate.bound(session, tx);
        await SsoSessions.lockAccountMains(
          session,
          tx,
          preflight.value,
          previous: target,
        );
        await SsoSessions.lockSession(session, tx, int.parse(auth!.authId));
        final row = protected || group != null
            ? await AccessGroupRow.db.findFirstRow(
                session,
                where: (t) => protected
                    ? t.systemKey.equals(administratorsGroupKey)
                    : t.id.equals(group!),
                lockMode: LockMode.forUpdate,
                transaction: tx,
              )
            : null;
        return gate.authorize(
          session,
          auth,
          capability,
          transaction: tx,
          groupId: protected ? row?.id : group,
          run: (permit) async {
            if ((protected || group != null) &&
                (row == null || row.archivedAt != null)) {
              return _mutation(AccessStatus.notFound);
            }
            if (target != null &&
                await MemberAccountRow.db.findById(
                      session,
                      target,
                      transaction: tx,
                    ) ==
                    null) {
              return _mutation(AccessStatus.notFound);
            }
            started = true;
            return run(tx, gate, permit, row, target);
          },
        );
      });
      return _project<AccessMutation>(result, _mutation);
    } on Exception {
      return _mutation(
        started ? AccessStatus.notConfirmed : AccessStatus.unavailable,
      );
    }
  }

  static Future<void> _setEdge(
    Session s,
    Transaction tx,
    CapabilityAdmission permit,
    AccessGroupRow group,
    int account,
    AccessAssignmentKind kind,
    bool assigned,
  ) async {
    final id = group.id!;
    permit.require(
      group.systemKey == null
          ? _assignmentCapability(kind)
          : accessAdminCapability,
      groupId: id,
    );
    final table = _table(kind);
    await s.db.unsafeExecute(
      assigned
          ? '''
      INSERT INTO $table ("groupId", "accountId") VALUES (@group::bigint, @account::bigint)
      ON CONFLICT ("groupId", "accountId") DO NOTHING
      '''
          : '''
      DELETE FROM $table WHERE "groupId" = @group::bigint AND "accountId" = @account::bigint
      ''',
      parameters: QueryParameters.named({'group': id, 'account': account}),
      transaction: tx,
    );
  }

  static Capability _assignmentCapability(AccessAssignmentKind kind) =>
      switch (kind) {
        AccessAssignmentKind.member => groupMembershipCapability,
        AccessAssignmentKind.manager => accessAdminCapability,
      };

  static String _table(AccessAssignmentKind kind) => switch (kind) {
    AccessAssignmentKind.member => 'access_group_member',
    AccessAssignmentKind.manager => 'access_group_manager',
  };

  static T _project<T>(
    CapabilityResult<T> result,
    T Function(AccessStatus) failed,
  ) => switch (result) {
    CapabilityAllowed(:final value) => value,
    CapabilityDenied() => failed(AccessStatus.denied),
    CapabilityUnavailable() => failed(AccessStatus.unavailable),
  };

  static AccessSummary _summaryFailure(AccessStatus status) => AccessSummary(
    status: status,
    capabilityIds: [],
    managesGroups: false,
    ordinaryCapabilities: [],
  );

  static AccessMutation _mutation(AccessStatus status, [int? group]) =>
      AccessMutation(status: status, groupId: group?.toString());
}
