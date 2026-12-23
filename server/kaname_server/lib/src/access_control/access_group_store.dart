import 'dart:convert';

import 'package:serverpod/serverpod.dart';

import '../esi/member_account_endpoint.dart' show memberWireId;
import '../esi/sso_sessions.dart';
import '../generated/protocol.dart';
import '../privacy/catalogue.dart';
import '../privacy/privacy_scope.dart';
import 'access_capabilities.dart';
import 'capability_catalogue.dart';
import 'capability_gate.dart';

/// A read's scope and the page built with it, delivered after the read.
typedef _Read<T> = ({AssignmentScope scope, T page});

/// The person an assignment command pins in its reply.
typedef _Pin = ({int account, GroupRole role});

/// What an operation of a group command came to: its outcome and the person
/// to pin in the reply, when it has one.
typedef _Step = ({AccessMutation outcome, _Pin? pin});

/// One name-search row of the group's candidates.
typedef _Candidate = ({
  int identity,
  int account,
  String name,
  int portrait,
  int generation,
  int revision,
  bool assigned,
  String? main,
  bool? isMain,
  int total,
  int ordinal,
});

typedef _Assignment = ({
  bool admin,
  GroupRole role,
  bool add,
  String reference,
});

/// A preliminary admission and the session's reference context.
typedef _Prepared = ({CapabilityAdmission permit, ReferenceContext context});

/// What a group command locked: its transaction, the live gate and the group
/// row, or `null` for a new group.
typedef _Locked = ({
  Transaction tx,
  CapabilityGate gate,
  AccessGroupRow? group,
});

/// Owns reads and writes of access assignments (ADR 0022).
final class AccessGroupStore {
  /// Uses the install's bound capability gate on every operation.
  const AccessGroupStore();
  static const _pageSize = 50;

  /// Only active memberships of [scope]'s own account, not groups the viewer
  /// merely manages.
  ///
  /// Reads through the scope in its transaction [tx].
  static Future<({List<String> names, int count})> ownMemberships(
    Session session,
    Transaction tx,
    PrivacyScope scope,
  ) async {
    final rows = await scope.query(session, '''
      SELECT g.label, count(*) OVER () FROM access_group g
        JOIN ${scope.table(PersonalTable.accessGroupMember)} m ON m."groupId"=g.id
       WHERE g."archivedAt" IS NULL
       ORDER BY lower(g.label) COLLATE "C",g.id LIMIT 6
    ''', transaction: tx);
    return (
      names: [for (final row in rows) row.first as String],
      count: rows.isEmpty ? 0 : rows.first[1] as int,
    );
  }

  /// The ordinary groups among [ids], in name order, for the sharing policy.
  ///
  /// Skips an ID that names no ordinary group. Groups of one name carry their
  /// place among the active ones. Holds nothing about members or managers.
  static Future<List<SharingGroup>> sharingGroups(
    Session session,
    Transaction tx,
    Iterable<String> ids,
  ) async {
    final wanted = [for (final id in ids) ?memberWireId(id)];
    if (wanted.isEmpty) return const [];
    final rows = await session.db.unsafeQuery(
      '''
      WITH active AS ($_activeGroups)
      SELECT g.id,g.label,g."archivedAt" IS NOT NULL,a.ordinal,a.total
        FROM access_group g LEFT JOIN active a ON a.id=g.id
       WHERE g."systemKey" IS NULL
         AND g.id IN (SELECT value::bigint FROM jsonb_array_elements_text(@ids::jsonb))
       ORDER BY lower(g.label) COLLATE "C",g.id
      ''',
      parameters: QueryParameters.named({'ids': jsonEncode(wanted)}),
      transaction: tx,
    );
    return [for (final row in rows) _sharingGroup(row)];
  }

  /// One part of the active ordinary groups, in name order after the group
  /// [after]; `null` when [after] is malformed.
  static Future<SharingGroupPage?> sharingGroupPage(
    Session session,
    Transaction tx,
    String? after,
  ) async {
    final cursor = after == null ? null : memberWireId(after);
    if (after != null && cursor == null) return null;
    final rows = await session.db.unsafeQuery(
      '''
      WITH active AS ($_activeGroups)
      SELECT id,label,false,ordinal,total FROM active
       WHERE @after::bigint IS NULL OR (lower(label) COLLATE "C",id) >
         (SELECT lower(label) COLLATE "C",id FROM access_group WHERE id=@after)
       ORDER BY lower(label) COLLATE "C",id LIMIT ${_pageSize + 1}
      ''',
      parameters: QueryParameters.named({'after': cursor}),
      transaction: tx,
    );
    final groups = [for (final row in rows.take(_pageSize)) _sharingGroup(row)];
    return SharingGroupPage(
      status: AccessStatus.ok,
      groups: groups,
      next: rows.length > _pageSize ? groups.last.id : null,
    );
  }

  /// Every active ordinary group with its place among those of its name.
  static const _activeGroups = '''
    SELECT id,label,
      row_number() OVER (PARTITION BY lower(label) COLLATE "C" ORDER BY id) AS ordinal,
      count(*) OVER (PARTITION BY lower(label) COLLATE "C") AS total
      FROM access_group WHERE "archivedAt" IS NULL AND "systemKey" IS NULL
  ''';

  static SharingGroup _sharingGroup(List<Object?> row) {
    final [id, label, archived, ordinal, total] = row;
    final several = total is int && total > 1;
    return SharingGroup(
      id: '$id',
      label: label! as String,
      archived: archived! as bool,
      ordinal: several ? ordinal! as int : null,
      total: several ? total : null,
    );
  }

  /// Returns presentation data for the exact connected session.
  Future<AccessSummary> summary(Session session) async {
    final gate = CapabilityGate.forPod(session.serverpod);
    if (gate == null || SsoSessions.authenticationUnavailable(session)) {
      return _summaryFailure(AccessStatus.unavailable);
    }
    return switch (await gate.ownGrants(session, session.authenticated)) {
      CapabilityAllowed(value: (:final scope, :final ids)) => Delivery.scoped(
        scope,
        AccessSummary(
          status: AccessStatus.ok,
          accountId: '${scope.account}',
          groupProtocol: 1,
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
      ),
      CapabilityDenied() => _summaryFailure(AccessStatus.denied),
      CapabilityUnavailable() => _summaryFailure(AccessStatus.unavailable),
    };
  }

  /// Reads a bounded page in the same snapshot as its scoped access check.
  Future<AccessGroupPage> groups(
    Session session,
    String? after, {
    String? groupId,
  }) {
    final group = groupId == null ? null : memberWireId(groupId) ?? 0;
    return _read(
      session,
      _noGroups,
      (gate, tx, context) => _admit(
        session,
        gate,
        tx,
        group,
        null,
        run: (permit, admin) async {
          final scope = _scope(permit, admin, context);
          return (
            scope: scope,
            page: await gate.reading(
              session,
              tx,
              permit,
              (open) => _groupPage(open, permit, admin, group, after, scope),
            ),
          );
        },
      ),
      group: group,
    );
  }

  /// A page of members, managers or protected administrators (ADR 0025).
  Future<GroupPeople> people(
    Session s,
    String groupId,
    GroupRole role,
    String? after,
  ) {
    final group = memberWireId(groupId) ?? 0;
    return _read(
      s,
      _noPeople,
      (gate, tx, context) => _admit(
        s,
        gate,
        tx,
        group,
        role,
        run: (permit, admin) async {
          final scope = _scope(permit, admin, context);
          return (
            scope: scope,
            page: await gate.reading(
              s,
              tx,
              permit,
              (open) => _peoplePage(
                open,
                gate,
                permit,
                admin,
                group,
                role,
                after,
                scope,
                pinned: null,
              ),
            ),
          );
        },
      ),
      group: group,
    );
  }

  static AssignmentScope _scope(
    CapabilityAdmission permit,
    bool admin,
    ReferenceContext context,
  ) => AssignmentScopes.forAssignment(
    permit,
    admin ? AssignmentAuthority.administrator : AssignmentAuthority.manager,
    context,
  );

  /// Admits the session for the operation and finds its reference context.
  ///
  /// The admission is preliminary: the operation admits again in its own
  /// snapshot or under its locks.
  static Future<CapabilityResult<_Prepared>> _prepare(
    Session s,
    CapabilityGate gate, {
    int? group,
    bool adminOnly = false,
  }) => s.db.transaction((tx) async {
    await CapabilityGate.bound(s, tx);
    final capability = adminOnly
        ? accessAdminCapability
        : groupMembershipCapability;
    return gate.authorize(
      s,
      s.authenticated,
      capability,
      groupId: group,
      transaction: tx,
      run: (permit) async {
        permit.require(capability, groupId: group);
        return (
          permit: permit,
          context: await AssignmentAdmission.reference(s, tx, permit),
        );
      },
    );
  });

  Future<CapabilityResult<T>> _admit<T>(
    Session s,
    CapabilityGate gate,
    Transaction tx,
    int? group,
    GroupRole? role, {
    required Future<T> Function(CapabilityAdmission, bool) run,
  }) async {
    final result = await gate.authorize(
      s,
      s.authenticated,
      accessAdminCapability,
      groupId: group,
      transaction: tx,
      run: (permit) => run(permit, true),
    );
    if (result is! CapabilityDenied<T> ||
        (role != null && role != GroupRole.member)) {
      return result;
    }
    return gate.authorize(
      s,
      s.authenticated,
      groupMembershipCapability,
      groupId: group,
      transaction: tx,
      run: (permit) => run(permit, false),
    );
  }

  // Commit a slot before looking up any name. The account row also covers
  // first use, concurrent expiry cleanup and account retirement.
  Future<AccessStatus> _chargeSearch(
    Session s,
    CapabilityGate gate,
    int group,
    GroupRole role,
    bool admin,
  ) => s.db.transaction((tx) async {
    await CapabilityGate.bound(s, tx);
    final charged = await _admit(
      s,
      gate,
      tx,
      group,
      role,
      run: (permit, privileged) async {
        if (admin != privileged) return AccessStatus.denied;
        permit.require(
          admin ? accessAdminCapability : groupMembershipCapability,
          groupId: group,
        );
        final error = await gate.reading(
          s,
          tx,
          permit,
          (open) => _checkRole(open, group, role),
        );
        if (error != null) return error;
        return gate.reading(
          s,
          tx,
          permit,
          (open) => _charge(open, permit.accountId),
        );
      },
    );
    return switch (charged) {
      CapabilityAllowed(:final value) => value,
      CapabilityDenied() => AccessStatus.denied,
      CapabilityUnavailable() => AccessStatus.unavailable,
    };
  });

  /// Takes one slot of the account's search window, or finds it full.
  static Future<AccessStatus> _charge(Opener open, int account) async {
    final s = open.session;
    final tx = open.transaction;
    final locked = await s.db.unsafeQuery(
      'SELECT id FROM member_account WHERE id=@account FOR UPDATE',
      parameters: QueryParameters.named({'account': account}),
      transaction: tx,
    );
    if (locked.isEmpty) return AccessStatus.denied;
    final now = await SsoSessions.forPod(s.serverpod)!.admissionTime(open);
    final existing = await GroupSearchWindowRow.db.findFirstRow(
      s,
      where: (t) => t.accountId.equals(account),
      transaction: tx,
    );
    final since = now
        .subtract(const Duration(minutes: 1))
        .microsecondsSinceEpoch;
    final charges = existing?.admitted ?? <int>[];
    charges.removeWhere((instant) => instant <= since);
    if (charges.length >= 30) return AccessStatus.busy;
    charges.add(now.microsecondsSinceEpoch);
    await s.db.unsafeExecute(
      '''
        INSERT INTO access_group_search_window ("accountId",admitted,"lastSearch")
          VALUES (@account,@charges::json,@now)
        ON CONFLICT ("accountId") DO UPDATE SET
          admitted=EXCLUDED.admitted,"lastSearch"=EXCLUDED."lastSearch"
      ''',
      parameters: QueryParameters.named({
        'account': account,
        'charges': jsonEncode(charges),
        'now': now,
      }),
      transaction: tx,
    );
    return AccessStatus.ok;
  }

  /// Looks up linked characters after charging the viewer's shared window.
  Future<GroupSearch> search(
    Session s,
    String groupId,
    GroupRole role,
    bool admin,
    String query,
  ) async {
    final group = memberWireId(groupId) ?? 0;
    final name = query.trim();
    if (name.length > 128 || name.runes.length < 3 || name.contains('\x00')) {
      return _refused(_noSearch(AccessStatus.invalid));
    }
    return _read(
      s,
      _noSearch,
      (gate, tx, context) => _admit(
        s,
        gate,
        tx,
        group,
        role,
        run: (permit, privileged) async {
          final scope = _scope(permit, privileged, context);
          if (privileged != admin) {
            return (scope: scope, page: _noSearch(AccessStatus.denied));
          }
          final error = await gate.reading(
            s,
            tx,
            permit,
            (open) => _checkRole(open, group, role),
          );
          if (error != null) return (scope: scope, page: _noSearch(error));
          return (
            scope: scope,
            page: await _assignmentMatches(
              s,
              tx,
              gate,
              permit,
              admin,
              group,
              role,
              name,
              scope,
            ),
          );
        },
      ),
      group: group,
      beforeSnapshot: (gate) => _chargeSearch(s, gate, group, role, admin),
    );
  }

  static GroupSearch _noSearch(AccessStatus status) => GroupSearch(
    status: status,
    matches: [],
    limited: status == AccessStatus.busy,
  );

  // The delegate query stops at the second identity. It may check membership
  // only after it has established that the exact name is unambiguous.
  static const _exactQuery = '''
    SELECT id,"accountId","characterName","characterId","ownershipGeneration","membershipRevision"
    FROM esi_identity
    WHERE "accountId" IS NOT NULL AND lower("characterName")=lower(@name)
    LIMIT 2
  ''';

  /// The candidates of one name search, the administrator's with their main
  /// and group flags and the delegate's exact matches.
  static Future<List<_Candidate>> _candidates(
    Opener open,
    bool admin,
    int group,
    GroupRole role,
    String name,
  ) async {
    final membership = role == GroupRole.manager
        ? 'EXISTS(SELECT 1 FROM access_group_manager WHERE "groupId"=@group AND "accountId"='
        : 'EXISTS(SELECT 1 FROM access_group_member WHERE "groupId"=@group AND "accountId"=';
    final rows = await open.session.db.unsafeQuery(
      admin
          ? '''
      WITH names AS (
        SELECT id,"accountId" AS account,"characterName" AS name,"characterId" AS portrait,
          "ownershipGeneration" AS generation,"membershipRevision" AS revision,lower("characterName") AS folded
        FROM esi_identity WHERE "accountId" IS NOT NULL
      ), displayed AS (
        SELECT *, count(*) OVER (PARTITION BY folded) AS total,
          row_number() OVER (PARTITION BY folded ORDER BY portrait) AS ordinal
        FROM names
        WHERE starts_with(folded,lower(@name)) OR EXISTS (
          SELECT 1 FROM generate_series(1,length(folded)-1) AS n
          WHERE substr(folded,n,1) ~ '[[:space:]]' AND starts_with(substr(folded,n+1),lower(@name))
        )
        ORDER BY folded=lower(@name) DESC,folded COLLATE "C",portrait LIMIT 6
      )
      SELECT displayed.id,account,name,portrait,generation,revision,
        $membership displayed.account),main."characterName",main.id=displayed.id,
        total,ordinal
      FROM displayed JOIN member_account a ON a.id=displayed.account
      LEFT JOIN esi_identity main ON main.id=a."mainIdentityId" AND main."accountId"=displayed.account
      ORDER BY folded=lower(@name) DESC,folded COLLATE "C",portrait
    '''
          : _exactQuery,
      parameters: QueryParameters.named({
        'name': name,
        if (admin) 'group': group,
      }),
      transaction: open.transaction,
    );
    return [
      for (final r in rows)
        (
          identity: r[0] as int,
          account: r[1] as int,
          name: r[2] as String,
          portrait: r[3] as int,
          generation: r[4] as int,
          revision: r[5] as int,
          assigned: admin && r[6] as bool,
          main: admin ? r[7] as String? : null,
          isMain: admin ? r[8] as bool? : null,
          total: admin ? r[9] as int : 1,
          ordinal: admin ? r[10] as int : 1,
        ),
    ];
  }

  /// Whether [account] already holds [role] in [group].
  static Future<bool> _assigned(
    Opener open,
    int group,
    GroupRole role,
    int account,
  ) async {
    final rows = await open.session.db.unsafeQuery(
      role == GroupRole.manager
          ? 'SELECT EXISTS(SELECT 1 FROM access_group_manager WHERE "groupId"=@group AND "accountId"=@account)'
          : 'SELECT EXISTS(SELECT 1 FROM access_group_member WHERE "groupId"=@group AND "accountId"=@account)',
      parameters: QueryParameters.named({'group': group, 'account': account}),
      transaction: open.transaction,
    );
    return rows.single.single! as bool;
  }

  Future<GroupSearch> _assignmentMatches(
    Session s,
    Transaction tx,
    CapabilityGate gate,
    CapabilityAdmission permit,
    bool admin,
    int group,
    GroupRole role,
    String name,
    AssignmentScope scope,
  ) async {
    permit.require(
      admin ? accessAdminCapability : groupMembershipCapability,
      groupId: group,
    );
    final rows = await gate.reading(
      s,
      tx,
      permit,
      (open) => _candidates(open, admin, group, role, name),
    );
    if (!admin && rows.length > 1) {
      return GroupSearch(
        status: AccessStatus.invalid,
        matches: [],
        ambiguous: true,
      );
    }
    final hits = <GroupMatch>[];
    for (final r in rows.take(5)) {
      final assigned = admin
          ? r.assigned
          : await gate.reading(
              s,
              tx,
              permit,
              (open) => _assigned(open, group, role, r.account),
            );
      final duplicate = admin && r.total > 1;
      hits.add(
        scope.match(
          name: r.name,
          portrait: '${r.portrait}',
          assigned: assigned,
          selection: assigned
              ? null
              : await scope.sealAdd(
                  admin: admin,
                  group: group,
                  role: role,
                  fields:
                      '${r.identity}:${r.account}:${r.portrait}:${r.generation}:${r.revision}:${ssoDigest(r.name)}',
                ),
          main: admin ? r.main : null,
          isMain: admin ? r.isMain : null,
          state: admin
              ? await gate.reading(
                  s,
                  tx,
                  permit,
                  (open) =>
                      gate.assignmentState(open, permit, group, r.account),
                )
              : null,
          position: duplicate ? r.ordinal : null,
          equalNames: duplicate ? r.total : null,
        ),
      );
    }
    return GroupSearch(
      status: AccessStatus.ok,
      matches: hits,
      more: rows.length > 5,
    );
  }

  static final _requestKey = RegExp(r'^[a-f0-9]{32}$');

  /// Creates or renames under the install's name-claim lock, never rewriting grants.
  Future<AccessMutation> nameGroup(
    Session s,
    String? groupId,
    String label,
    String? request,
    String revision,
  ) => _command(
    s,
    groupId,
    revision,
    naming: true,
    run:
        (
          Opener open,
          CapabilityAdmission permit,
          AssignmentScope scope,
          AssignmentTarget? _,
          _Locked locked,
        ) async {
          final id = locked.group?.id;
          permit.require(accessAdminCapability, groupId: id);
          final name = label.trim();
          if (name.isEmpty ||
              name.runes.take(81).length > 80 ||
              name.contains('\u0000') ||
              (request != null && !_requestKey.hasMatch(request))) {
            return _stop(AccessStatus.invalid);
          }
          final taken = await open.session.db.unsafeQuery(
            '''
        SELECT lower(@name)='administrators' OR EXISTS (
          SELECT 1 FROM access_group WHERE "archivedAt" IS NULL
            AND id IS DISTINCT FROM @id::bigint AND lower(label)=lower(@name)
        )
      ''',
            parameters: QueryParameters.named({'name': name, 'id': id}),
            transaction: open.transaction,
          );
          if (taken.single.single == true) {
            return _done(_refusal(GroupIssue.taken));
          }
          final group = locked.group;
          final saved = group == null
              ? await AccessGroupRow.db.insertRow(
                  open.session,
                  AccessGroupRow(
                    label: name,
                    creationDigest: scope.digest('create:$revision:$request'),
                  ),
                  transaction: open.transaction,
                )
              : await AccessGroupRow.db.updateRow(
                  open.session,
                  group.copyWith(label: name),
                  columns: (t) => [t.label],
                  transaction: open.transaction,
                );
          return _stop(AccessStatus.ok, saved.id);
        },
  );

  /// Sets just one ordinary right on an active ordinary group.
  Future<AccessMutation> right(
    Session s,
    String groupId,
    String right,
    bool enabled,
    String revision,
  ) => _command(
    s,
    groupId,
    revision,
    run:
        (
          Opener open,
          CapabilityAdmission permit,
          AssignmentScope scope,
          AssignmentTarget? _,
          _Locked locked,
        ) async {
          final id = locked.group!.id!;
          permit.require(accessAdminCapability, groupId: id);
          if (locked.gate.catalogue.lookup(right)?.kind !=
              CapabilityKind.ordinary) {
            return _stop(AccessStatus.invalid);
          }
          await open.session.db.unsafeExecute(
            enabled
                ? 'INSERT INTO access_group_grant ("groupId","capabilityId") VALUES (@group,@right) ON CONFLICT DO NOTHING'
                : 'DELETE FROM access_group_grant WHERE "groupId"=@group AND "capabilityId"=@right',
            parameters: QueryParameters.named({'group': id, 'right': right}),
            transaction: open.transaction,
          );
          return _stop(AccessStatus.ok, id);
        },
  );

  /// Releases the name only when retirement and all deletions commit.
  Future<AccessMutation> retire(Session s, String groupId, String revision) =>
      _command(
        s,
        groupId,
        revision,
        retiring: true,
        run:
            (
              Opener open,
              CapabilityAdmission permit,
              AssignmentScope scope,
              AssignmentTarget? _,
              _Locked locked,
            ) async {
              final group = locked.group!;
              final id = group.id!;
              permit.require(accessAdminCapability, groupId: id);
              await _clearGroup(open, permit, id);
              final at = await SsoSessions.forPod(open.session.serverpod)!
                  .admissionTime(open);
              await AccessGroupRow.db.updateRow(
                open.session,
                group.copyWith(archivedAt: at),
                columns: (t) => [t.archivedAt],
                transaction: open.transaction,
              );
              return _stop(AccessStatus.ok, id);
            },
      );

  /// Deletes a group's grants, members and managers for the [permit] holder.
  static Future<void> _clearGroup(
    Opener open,
    CapabilityAdmission permit,
    int id,
  ) async {
    final parameters = QueryParameters.named({'id': id});
    await open.session.db.unsafeExecute(
      'DELETE FROM access_group_grant WHERE "groupId"=@id',
      parameters: parameters,
      transaction: open.transaction,
    );
    await open.session.db.unsafeExecute(
      'DELETE FROM access_group_member WHERE "groupId"=@id',
      parameters: parameters,
      transaction: open.transaction,
    );
    await open.session.db.unsafeExecute(
      'DELETE FROM access_group_manager WHERE "groupId"=@id',
      parameters: parameters,
      transaction: open.transaction,
    );
  }

  /// Returns the active group to reload. Null means absent, not a failed read.
  Future<AccessMutation> check(
    Session s,
    String? groupId,
    String? request,
    String revision,
  ) => _command(
    s,
    groupId,
    revision,
    checking: true,
    run:
        (
          Opener open,
          CapabilityAdmission permit,
          AssignmentScope scope,
          AssignmentTarget? _,
          _Locked locked,
        ) async {
          final group = locked.group;
          permit.require(
            accessAdminCapability,
            groupId: groupId == null ? null : memberWireId(groupId),
          );
          if ((request == null) == (groupId == null)) {
            return _stop(AccessStatus.invalid);
          }
          if (request == null) {
            return _stop(
              AccessStatus.ok,
              group?.archivedAt == null ? group?.id : null,
            );
          }
          if (!_requestKey.hasMatch(request)) {
            return _stop(AccessStatus.invalid);
          }
          final digest = scope.digest('create:$revision:$request');
          final found = await AccessGroupRow.db.findFirstRow(
            open.session,
            transaction: open.transaction,
            where: (t) => t.creationDigest.equals(digest),
          );
          return _stop(
            AccessStatus.ok,
            found?.archivedAt == null ? found?.id : null,
          );
        },
  );

  /// Changes or reconciles one precise assignment. A Check never grants Undo.
  Future<AccessMutation> assignment(
    Session s,
    String groupId,
    GroupRole role,
    bool admin,
    bool add,
    String reference,
    String revision, {
    required bool checking,
  }) async {
    if (!admin && role != GroupRole.member) {
      return _mutation(AccessStatus.denied);
    }
    return _command(
      s,
      groupId,
      revision,
      checking: checking,
      assignment: (admin: admin, role: role, add: add, reference: reference),
      run:
          (
            Opener open,
            CapabilityAdmission permit,
            AssignmentScope scope,
            AssignmentTarget? choice,
            _Locked locked,
          ) async {
            final id = locked.group!.id!;
            permit.require(
              admin ? accessAdminCapability : groupMembershipCapability,
              groupId: id,
            );
            final target = choice!.account;
            bool? inserted;
            if (!checking && add) {
              final issue = await _selectionIssue(open, choice, admin);
              if (issue != null) return _done(_refusal(issue));
              if (role == GroupRole.administrator &&
                  !await _hasEligibleIdentity(open, target)) {
                return _done(_refusal(GroupIssue.ineligible));
              }
              inserted = await _insertAssignment(
                open,
                permit,
                role,
                id,
                target,
                choice.row,
              );
            } else if (!checking) {
              final existing = await _assignmentRow(open, role, id, target);
              if (existing == null) return _stop(AccessStatus.ok, id);
              if (existing != choice.row) {
                return _done(_refusal(GroupIssue.replaced));
              }
              if (role == GroupRole.administrator &&
                  !await _otherEligibleAdministrator(open, id, target)) {
                return _stop(AccessStatus.lastAdministrator);
              }
              await _deleteAssignment(open, permit, role, choice.row);
              return _stop(AccessStatus.ok, id);
            }
            return (
              outcome: AccessMutation(
                status: AccessStatus.ok,
                groupId: groupId,
                inserted: inserted,
              ),
              pin: (account: target, role: role),
            );
          },
    );
  }

  /// The id of [account]'s row of [role] in [group], or `null`.
  static Future<int?> _assignmentRow(
    Opener open,
    GroupRole role,
    int group,
    int account,
  ) async {
    final rows = await open.session.db.unsafeQuery(
      role == GroupRole.manager
          ? 'SELECT id FROM access_group_manager WHERE "groupId"=@id AND "accountId"=@target'
          : 'SELECT id FROM access_group_member WHERE "groupId"=@id AND "accountId"=@target',
      parameters: QueryParameters.named({'id': group, 'target': account}),
      transaction: open.transaction,
    );
    return rows.isEmpty ? null : rows.single.single! as int;
  }

  /// Adds [account] to [group] as [role], and says whether the row is new.
  static Future<bool> _insertAssignment(
    Opener open,
    CapabilityAdmission permit,
    GroupRole role,
    int group,
    int account,
    int identity,
  ) async {
    final changed = await open.session.db.unsafeExecute(
      role == GroupRole.manager
          ? '''
            INSERT INTO access_group_manager ("groupId","accountId","addedIdentityId") VALUES (@id,@target,@identity)
            ON CONFLICT ("groupId","accountId") DO NOTHING
          '''
          : '''
            INSERT INTO access_group_member ("groupId","accountId","addedIdentityId") VALUES (@id,@target,@identity)
            ON CONFLICT ("groupId","accountId") DO NOTHING
          ''',
      parameters: QueryParameters.named({
        'id': group,
        'target': account,
        'identity': identity,
      }),
      transaction: open.transaction,
    );
    return changed == 1;
  }

  /// Deletes the row [row] of [role].
  static Future<void> _deleteAssignment(
    Opener open,
    CapabilityAdmission permit,
    GroupRole role,
    int row,
  ) async {
    await open.session.db.unsafeExecute(
      role == GroupRole.manager
          ? 'DELETE FROM access_group_manager WHERE id=@row'
          : 'DELETE FROM access_group_member WHERE id=@row',
      parameters: QueryParameters.named({'row': row}),
      transaction: open.transaction,
    );
  }

  /// Whether [account] has a character that is not blocked.
  static Future<bool> _hasEligibleIdentity(Opener open, int account) async {
    final rows = await open.session.db.unsafeQuery(
      'SELECT EXISTS(SELECT 1 FROM esi_identity WHERE "accountId"=@target AND NOT blocked)',
      parameters: QueryParameters.named({'target': account}),
      transaction: open.transaction,
    );
    return rows.single.single == true;
  }

  /// Whether the protected group keeps an eligible administrator without
  /// [account].
  static Future<bool> _otherEligibleAdministrator(
    Opener open,
    int group,
    int account,
  ) async {
    final rows = await open.session.db.unsafeQuery(
      '''
              SELECT EXISTS (SELECT 1 FROM access_group_member m JOIN esi_identity i ON i."accountId"=m."accountId"
                WHERE m."groupId"=@id AND m."accountId"<>@target AND NOT i.blocked)
            ''',
      parameters: QueryParameters.named({'id': group, 'target': account}),
      transaction: open.transaction,
    );
    return rows.single.single == true;
  }

  static Future<GroupIssue?> _selectionIssue(
    Opener open,
    AssignmentTarget choice,
    bool admin,
  ) async {
    final identity = await SsoIdentityRow.db.findById(
      open.session,
      choice.row,
      transaction: open.transaction,
    );
    // A selection sealed before the membership revision cannot authorize Add.
    if (choice.legacy ||
        identity == null ||
        identity.accountId != choice.account ||
        identity.characterId != choice.character ||
        '${identity.ownershipGeneration}:${identity.membershipRevision}:${ssoDigest(identity.characterName)}' !=
            choice.proof) {
      return GroupIssue.moved;
    }
    if (!admin) {
      final exact = await open.session.db.unsafeQuery(
        _exactQuery,
        parameters: QueryParameters.named({'name': identity.characterName}),
        transaction: open.transaction,
      );
      if (exact.length != 1) return GroupIssue.ambiguous;
    }
    return null;
  }

  static AccessMutation _refusal(GroupIssue issue) =>
      AccessMutation(status: AccessStatus.invalid, issue: issue);

  // Session serialization covers all tabs. A Check closes an open revision
  // even when a delayed write has not reached the server yet.
  Future<AccessMutation> _command(
    Session s,
    String? groupId,
    String revision, {
    bool checking = false,
    bool naming = false,
    bool retiring = false,
    _Assignment? assignment,
    required Future<_Step> Function(
      Opener,
      CapabilityAdmission,
      AssignmentScope,
      AssignmentTarget?,
      _Locked,
    )
    run,
  }) async {
    final gate = CapabilityGate.forPod(s.serverpod);
    if (gate == null || SsoSessions.authenticationUnavailable(s)) {
      return _mutation(AccessStatus.unavailable);
    }
    final group = groupId == null ? null : memberWireId(groupId) ?? 0;
    final expected = int.tryParse(revision, radix: 10);
    if (group == 0 ||
        expected == null ||
        expected < 0 ||
        '$expected' != revision) {
      return _mutation(AccessStatus.invalid);
    }
    var started = false;
    try {
      final preflight = await _prepare(
        s,
        gate,
        group: group,
        adminOnly: assignment?.admin ?? true,
      );
      if (preflight is! CapabilityAllowed<_Prepared>) {
        return _mutation(
          preflight is CapabilityDenied<_Prepared>
              ? AccessStatus.denied
              : AccessStatus.unavailable,
        );
      }
      final (:permit, :context) = preflight.value;
      final auth = s.authenticated!;
      final session = int.parse(auth.authId);
      final ran = await s.db.transaction((tx) async {
        await CapabilityGate.bound(s, tx);
        try {
          final ran =
              await AssignmentCommand.run<
                CapabilityResult<AssignmentEnded<AccessMutation>>,
                _Locked,
                AccessMutation,
                CapabilityAdmission
              >(
                session: s,
                transaction: tx,
                permit: permit,
                context: context,
                selection: assignment == null
                    ? null
                    : (
                        admin: assignment.admin,
                        group: group!,
                        role: assignment.role,
                        add: assignment.add,
                        reference: assignment.reference,
                      ),
                lock: (open, target) async {
                  if (target?.character case final character?) {
                    await SsoSessions.lockCharacter(open, character);
                  }
                  await SsoSessions.lockAccountMains(
                    open,
                    int.parse(auth.userIdentifier),
                    previous: target?.account,
                  );
                  if (!await SsoSessions.lockSession(open, session)) {
                    return null;
                  }
                  if (naming) {
                    // Separate from the two-int character lock space.
                    await s.db.unsafeQuery(
                      'SELECT pg_advisory_xact_lock(5422701468707014482::bigint)',
                      transaction: tx,
                    );
                  }
                  final row = group == null
                      ? null
                      : await AccessGroupRow.db.findById(
                          s,
                          group,
                          transaction: tx,
                          lockMode: LockMode.forUpdate,
                        );
                  return (tx: tx, gate: gate, group: row);
                },
                admit: (body) => _admit(
                  s,
                  gate,
                  tx,
                  group,
                  assignment?.role ?? GroupRole.manager,
                  run: body,
                ),
                run: (open, fresh, scope, target, locked) async {
                  final row = locked.group;
                  final privileged =
                      scope.authority == AssignmentAuthority.administrator;
                  if (privileged != (assignment?.admin ?? true)) {
                    return abort(_outcome(AccessStatus.denied));
                  }
                  if (group != null &&
                      (!checking || assignment != null) &&
                      (row == null || row.archivedAt != null)) {
                    return abort(_outcome(AccessStatus.notFound));
                  }
                  if ((row?.systemKey == administratorsGroupKey) !=
                      (assignment?.role == GroupRole.administrator)) {
                    return abort(_outcome(AccessStatus.invalid));
                  }
                  final current = int.parse(
                    await scope.revision(open.session, open.transaction),
                  );
                  if (expected > current ||
                      (!checking && expected != current)) {
                    return abort(_refusal(GroupIssue.stale));
                  }
                  open.beginWrite();
                  final step = await run(open, fresh, scope, target, locked);
                  final pin = step.pin;
                  if (pin == null && step.outcome.status != AccessStatus.ok) {
                    return abort(step.outcome);
                  }
                  final next = '${expected == current ? current + 1 : current}';
                  // A self-removal must recheck standing before any display.
                  final leaving =
                      assignment?.add == false &&
                      target?.account == fresh.accountId;
                  final receipt =
                      group != null && !checking && !retiring && !leaving;
                  final bound = await scope.project(open, (inner) async {
                    final page = pin == null
                        ? null
                        : await _peoplePage(
                            inner,
                            locked.gate,
                            fresh,
                            privileged,
                            group!,
                            pin.role,
                            null,
                            scope,
                            pinned: pin.account,
                          );
                    final status = page?.status ?? AccessStatus.ok;
                    return (
                      status: status,
                      person: page?.people.singleOrNull,
                      group: receipt && status == AccessStatus.ok
                          ? (await _groupPage(
                              inner,
                              fresh,
                              privileged,
                              group,
                              null,
                              scope,
                              revision: next,
                            )).groups.single
                          : null,
                    );
                  });
                  // A Check must close this revision even if the match moved.
                  // An absent row alone is not permission to offer the old
                  // choice again.
                  final issue =
                      pin != null &&
                          checking &&
                          assignment?.add == true &&
                          !bound.foundPerson
                      ? await _selectionIssue(open, target!, privileged)
                      : null;
                  if (bound.status != AccessStatus.ok) {
                    return abort(
                      step.outcome.copyWith(status: bound.status, issue: issue),
                    );
                  }
                  if (expected == current) {
                    await open.session.db.unsafeExecute(
                      'UPDATE access_group_session SET revision=revision+1 WHERE "sessionId"=@id',
                      parameters: QueryParameters.named({'id': session}),
                      transaction: open.transaction,
                    );
                  }
                  return commit(
                    step.outcome.copyWith(revision: next, issue: issue),
                    reply: bound,
                  );
                },
              );
          if (ran case AssignmentRan(:final wrote)) started = wrote;
          return ran;
        } on InternalRunFailed catch (fault) {
          started = fault.afterWrite;
          rethrow;
        }
      });
      return _finish(ran);
    } on Exception {
      return _mutation(
        started ? AccessStatus.notConfirmed : AccessStatus.unavailable,
      );
    }
  }

  /// Delivers what a group command came to, once its transaction ended.
  static AccessMutation _finish(
    AssignmentRun<CapabilityResult<AssignmentEnded<AccessMutation>>> ran,
  ) => switch (ran) {
    AssignmentRefused(refusal: AssignmentRefusal.undecodable) => _mutation(
      AccessStatus.invalid,
    ),
    AssignmentRefused(refusal: AssignmentRefusal.lockedOut) => _mutation(
      AccessStatus.denied,
    ),
    AssignmentRan(:final admitted) => switch (admitted) {
      CapabilityAllowed(:final value) => _sentMutation(
        value.scope,
        value.outcome,
        value.reply,
      ),
      CapabilityDenied() => _mutation(AccessStatus.denied),
      CapabilityUnavailable() => _mutation(AccessStatus.unavailable),
    },
  };

  static AccessMutation _sentMutation(
    AssignmentScope scope,
    AccessMutation outcome,
    AssignmentProjection? reply,
  ) => Delivery.assignment(scope, outcome, reply: reply);

  Future<T> _read<T>(
    Session session,
    T Function(AccessStatus) failed,
    Future<CapabilityResult<_Read<T>>> Function(
      CapabilityGate,
      Transaction,
      ReferenceContext,
    )
    query, {
    int? group,
    Future<AccessStatus> Function(CapabilityGate)? beforeSnapshot,
  }) async {
    final gate = CapabilityGate.forPod(session.serverpod);
    if (gate == null || SsoSessions.authenticationUnavailable(session)) {
      return _refused(failed(AccessStatus.unavailable));
    }
    try {
      final prepared = await _prepare(session, gate, group: group);
      if (prepared is! CapabilityAllowed<_Prepared>) {
        return await _refused(
          failed(
            prepared is CapabilityDenied<_Prepared>
                ? AccessStatus.denied
                : AccessStatus.unavailable,
          ),
        );
      }
      if (beforeSnapshot != null) {
        final status = await beforeSnapshot(gate);
        if (status != AccessStatus.ok) return await _refused(failed(status));
      }
      final result = await session.db.transaction(
        (tx) async {
          await CapabilityGate.bound(session, tx);
          return query(gate, tx, prepared.value.context);
        },
        settings: const TransactionSettings(
          isolationLevel: IsolationLevel.repeatableRead,
        ),
      );
      return _sentRead<T>(result, failed);
    } on Exception {
      return _refused(failed(AccessStatus.unavailable));
    }
  }

  static T _sentRead<T>(
    CapabilityResult<_Read<T>> result,
    T Function(AccessStatus) failed,
  ) => switch (result) {
    CapabilityAllowed(:final value) => _sent(value.scope, value.page),
    CapabilityDenied() => _refused(failed(AccessStatus.denied)),
    CapabilityUnavailable() => _refused(failed(AccessStatus.unavailable)),
  };

  static T _sent<T>(AssignmentScope scope, T page) =>
      Delivery.assignment(scope, page);

  /// A reply that only says why nothing was shown.
  static T _refused<T>(T reply) => Delivery.status(reply);

  static AccessGroupPage _noGroups(AccessStatus status) =>
      AccessGroupPage(status: status, groups: []);
  static GroupPeople _noPeople(AccessStatus status) =>
      GroupPeople(status: status, people: []);

  /// Builds a page of the groups the viewer's role shows, with [scope].
  static Future<AccessGroupPage> _groupPage(
    Opener open,
    CapabilityAdmission permit,
    bool admin,
    int? group,
    String? after,
    AssignmentScope scope, {
    String? revision,
  }) async {
    permit.require(
      admin ? accessAdminCapability : groupMembershipCapability,
      groupId: group,
    );
    final purpose = 'index:$admin';
    final cursor = after == null
        ? 0
        : memberWireId(await scope.open(purpose, after) ?? '');
    if (cursor == null || (group != null && after != null)) {
      return _noGroups(AccessStatus.invalid);
    }
    final rows = await open.session.db.unsafeQuery(
      '''
      WITH visible AS (
        SELECT g.id,g.label,g."systemKey" IS NOT NULL AS protected,
          row_number() OVER (ORDER BY g."systemKey" IS NULL,lower(g.label) COLLATE "C",g.id) AS pos
        FROM access_group g
        ${admin ? '' : 'JOIN access_group_manager d ON d."groupId"=g.id AND d."accountId"=@viewer'}
        WHERE g."archivedAt" IS NULL AND (@group::bigint IS NULL OR g.id=@group)
          ${admin ? '' : 'AND g."systemKey" IS NULL'}
      )
      SELECT v.id,v.label,v.protected,
        (SELECT count(*) FROM access_group_member m WHERE m."groupId"=v.id)
        ${admin ? ''',
        ARRAY(SELECT "capabilityId" FROM access_group_grant WHERE "groupId"=v.id ORDER BY "capabilityId"),
        CASE WHEN NOT v.protected THEN (SELECT count(*) FROM access_group_manager WHERE "groupId"=v.id) END,
        CASE WHEN v.protected THEN (SELECT count(*) FROM access_group_member m WHERE m."groupId"=v.id
          AND EXISTS (SELECT 1 FROM esi_identity i WHERE i."accountId"=m."accountId" AND NOT i.blocked)) END''' : ''}
      FROM visible v WHERE @cursor::bigint=0 OR v.pos>(SELECT pos FROM visible WHERE id=@cursor)
      ORDER BY v.pos LIMIT ${_pageSize + 1}
    ''',
      parameters: QueryParameters.named({
        'cursor': cursor,
        'group': group,
        if (!admin) 'viewer': permit.accountId,
      }),
      transaction: open.transaction,
    );
    // We issue a cursor only after seeing another row. If the boundary
    // or the rest of the page disappeared, restart from a fresh first page.
    if (cursor != 0 && rows.isEmpty) return _noGroups(AccessStatus.invalid);
    if (group != null && rows.isEmpty) {
      return _noGroups(admin ? AccessStatus.notFound : AccessStatus.denied);
    }
    final groups = [
      for (final r in rows.take(_pageSize))
        scope.group(
          id: '${r[0]}',
          label: r[1] as String,
          isProtected: r[2] as bool,
          memberCount: r[3] as int,
          grants: admin ? (r[4] as List<Object?>).cast<String>() : null,
          managerCount: admin ? r[5] as int? : null,
          activeAdmins: admin ? r[6] as int? : null,
        ),
    ];
    return AccessGroupPage(
      status: AccessStatus.ok,
      admin: admin,
      groups: groups,
      revision:
          revision ?? await scope.revision(open.session, open.transaction),
      next: rows.length > _pageSize
          ? await scope.seal(purpose, groups.last.id)
          : null,
    );
  }

  static Future<AccessStatus?> _checkRole(
    Opener open,
    int group,
    GroupRole role,
  ) async {
    final row = await AccessGroupRow.db.findById(
      open.session,
      group,
      transaction: open.transaction,
    );
    if (row == null || row.archivedAt != null) return AccessStatus.notFound;
    if ((row.systemKey == administratorsGroupKey) !=
        (role == GroupRole.administrator)) {
      return AccessStatus.invalid;
    }
    return null;
  }

  /// Builds a page of [group]'s people in [role], with [scope].
  static Future<GroupPeople> _peoplePage(
    Opener open,
    CapabilityGate gate,
    CapabilityAdmission permit,
    bool admin,
    int group,
    GroupRole role,
    String? after,
    AssignmentScope scope, {
    required int? pinned,
  }) async {
    permit.require(
      admin ? accessAdminCapability : groupMembershipCapability,
      groupId: group,
    );
    final error = await _checkRole(open, group, role);
    if (error != null) return _noPeople(error);
    final purpose = '$admin:$group:${role.name}';
    final cursor = after == null
        ? 0
        : memberWireId(await scope.open('people:$purpose', after) ?? '');
    if (cursor == null) return _noPeople(AccessStatus.invalid);
    final table = role == GroupRole.manager
        ? 'access_group_manager'
        : 'access_group_member';
    final rows = await open.session.db.unsafeQuery(
      '''
      WITH permitted AS (
        SELECT m.id,m."accountId" AS account,i."characterName" AS name,i."characterId" AS portrait
        FROM $table m
        ${admin ? 'JOIN member_account a ON a.id=m."accountId"' : ''}
        LEFT JOIN esi_identity i ON i.id=${admin ? 'a."mainIdentityId"' : 'm."addedIdentityId"'}
          AND i."accountId"=m."accountId"
        WHERE m."groupId"=@group
      ), numbered AS (
        SELECT *,row_number() OVER (ORDER BY lower(name) COLLATE "C" NULLS LAST,id) AS pos,
          count(*) OVER (PARTITION BY lower(name)) AS total,
          row_number() OVER (PARTITION BY lower(name) ORDER BY id) AS ordinal
        FROM permitted
      )
      SELECT id,account,name,portrait,total,ordinal
        ${admin ? ''',
          EXISTS(SELECT 1 FROM esi_identity e WHERE e."accountId"=displayed.account AND NOT e.blocked)''' : ''}
      FROM numbered displayed
      WHERE (@cursor::bigint=0 OR pos>(SELECT pos FROM numbered WHERE id=@cursor))
        AND (@pinned::bigint IS NULL OR account=@pinned)
      ORDER BY pos LIMIT ${_pageSize + 1}
    ''',
      parameters: QueryParameters.named({
        'cursor': cursor,
        'group': group,
        'pinned': pinned,
      }),
      transaction: open.transaction,
    );
    if (cursor != 0 && rows.isEmpty) return _noPeople(AccessStatus.invalid);
    final people = <GroupPerson>[];
    for (final r in rows.take(_pageSize)) {
      final duplicate = r[2] != null && (r[4] as int) > 1;
      people.add(
        scope.person(
          key: scope.digest('row:$purpose:${r[0]}'),
          own: r[1] == permit.accountId,
          name: r[2] as String?,
          portrait: r[3]?.toString(),
          position: duplicate ? r[5] as int : null,
          equalNames: duplicate ? r[4] as int : null,
          state: admin
              ? await gate.assignmentState(open, permit, group, r[1] as int)
              : null,
          eligible: admin ? r[6] as bool : null,
          remove: await scope.seal('remove:$purpose', '${r[0]}:${r[1]}'),
        ),
      );
    }
    return GroupPeople(
      status: AccessStatus.ok,
      admin: admin,
      people: people,
      revision: await scope.revision(open.session, open.transaction),
      next: rows.length > _pageSize
          ? await scope.seal('people:$purpose', '${rows[_pageSize - 1][0]}')
          : null,
    );
  }

  static AccessSummary _summaryFailure(AccessStatus status) => Delivery.status(
    AccessSummary(
      status: status,
      capabilityIds: [],
      managesGroups: false,
      ordinaryCapabilities: [],
    ),
  );

  /// An outcome that says only how a command ended.
  static AccessMutation _outcome(AccessStatus status, [int? group]) =>
      AccessMutation(status: status, groupId: group?.toString());

  /// A reply that says only how a command ended.
  static AccessMutation _mutation(AccessStatus status, [int? group]) =>
      Delivery.status(_outcome(status, group));

  static _Step _done(AccessMutation outcome) => (outcome: outcome, pin: null);

  static _Step _stop(AccessStatus status, [int? group]) =>
      _done(_outcome(status, group));
}
