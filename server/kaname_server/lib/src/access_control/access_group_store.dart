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
        run: (permit, admin) => _groupPage(
          session,
          tx,
          permit,
          admin,
          group,
          after,
          _scope(permit, admin, context),
        ),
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
        run: (permit, admin) => _peoplePage(
          s,
          tx,
          gate,
          permit,
          admin,
          group,
          role,
          after,
          _scope(permit, admin, context),
          pinned: null,
        ),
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
        final error = await _checkRole(s, tx, group, role);
        if (error != null) return error;
        final account = permit.accountId;
        final locked = await s.db.unsafeQuery(
          'SELECT id FROM member_account WHERE id=@account FOR UPDATE',
          parameters: QueryParameters.named({'account': account}),
          transaction: tx,
        );
        if (locked.isEmpty) return AccessStatus.denied;
        final now = await SsoSessions.forPod(s.serverpod)!.admissionTime(s, tx);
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
      },
    );
    return _project(charged, (status) => status);
  });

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
      return _noSearch(AccessStatus.invalid);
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
          if (privileged != admin) return _noSearch(AccessStatus.denied);
          final error = await _checkRole(s, tx, group, role);
          if (error != null) return _noSearch(error);
          return _assignmentMatches(
            s,
            tx,
            gate,
            permit,
            admin,
            group,
            role,
            name,
            _scope(permit, admin, context),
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
    final rank = admin ? gate.assignmentRank(permit, group) : null;
    final membership =
        'EXISTS(SELECT 1 FROM ${_roleTable(role)} WHERE "groupId"=@group AND "accountId"=';
    final rows = await s.db.unsafeQuery(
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
        (${rank?.sql ?? 'SELECT 0'}),total,ordinal
      FROM displayed JOIN member_account a ON a.id=displayed.account
      LEFT JOIN esi_identity main ON main.id=a."mainIdentityId" AND main."accountId"=displayed.account
      ORDER BY folded=lower(@name) DESC,folded COLLATE "C",portrait
    '''
          : _exactQuery,
      parameters: QueryParameters.named({
        'name': name,
        if (admin) 'group': group,
        ...?rank?.parameters,
      }),
      transaction: tx,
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
          ? r[6] as bool
          : (await s.db.unsafeQuery(
                  'SELECT $membership @account)',
                  parameters: QueryParameters.named({
                    'group': group,
                    'account': r[1],
                  }),
                  transaction: tx,
                )).single.single
                as bool;
      final duplicate = admin && (r[10] as int) > 1;
      final character = r[2] as String;
      hits.add(
        scope.match(
          name: character,
          portrait: '${r[3]}',
          assigned: assigned,
          selection: assigned
              ? null
              : await scope.sealAdd(
                  admin: admin,
                  group: group,
                  role: role,
                  fields:
                      '${r[0]}:${r[1]}:${r[3]}:${r[4]}:${r[5]}:${ssoDigest(character)}',
                ),
          main: admin ? r[7] as String? : null,
          isMain: admin ? r[8] as bool? : null,
          state: admin ? MemberState.values[r[9] as int] : null,
          position: duplicate ? r[11] as int : null,
          equalNames: duplicate ? r[10] as int : null,
        ),
      );
    }
    return Delivery.assignment(
      scope,
      GroupSearch(
        status: AccessStatus.ok,
        matches: hits,
        more: rows.length > 5,
      ),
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
    run: (permit, scope, _, locked) async {
      final (:tx, :gate, :group) = locked;
      final id = group?.id;
      permit.require(accessAdminCapability, groupId: id);
      final name = label.trim();
      if (name.isEmpty ||
          name.runes.take(81).length > 80 ||
          name.contains('\u0000') ||
          (request != null && !_requestKey.hasMatch(request))) {
        return _mutation(AccessStatus.invalid);
      }
      final taken = await s.db.unsafeQuery(
        '''
        SELECT lower(@name)='administrators' OR EXISTS (
          SELECT 1 FROM access_group WHERE "archivedAt" IS NULL
            AND id IS DISTINCT FROM @id::bigint AND lower(label)=lower(@name)
        )
      ''',
        parameters: QueryParameters.named({'name': name, 'id': id}),
        transaction: tx,
      );
      if (taken.single.single == true) return _refusal(GroupIssue.taken);
      final saved = group == null
          ? await AccessGroupRow.db.insertRow(
              s,
              AccessGroupRow(
                label: name,
                creationDigest: scope.digest('create:$revision:$request'),
              ),
              transaction: tx,
            )
          : await AccessGroupRow.db.updateRow(
              s,
              group.copyWith(label: name),
              columns: (t) => [t.label],
              transaction: tx,
            );
      return _mutation(AccessStatus.ok, saved.id);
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
    run: (permit, scope, _, locked) async {
      final (:tx, :gate, :group) = locked;
      final id = group!.id!;
      permit.require(accessAdminCapability, groupId: id);
      if (gate.catalogue.lookup(right)?.kind != CapabilityKind.ordinary) {
        return _mutation(AccessStatus.invalid);
      }
      await s.db.unsafeExecute(
        enabled
            ? 'INSERT INTO access_group_grant ("groupId","capabilityId") VALUES (@group,@right) ON CONFLICT DO NOTHING'
            : 'DELETE FROM access_group_grant WHERE "groupId"=@group AND "capabilityId"=@right',
        parameters: QueryParameters.named({'group': id, 'right': right}),
        transaction: tx,
      );
      return _mutation(AccessStatus.ok, id);
    },
  );

  /// Releases the name only when retirement and all deletions commit.
  Future<AccessMutation> retire(Session s, String groupId, String revision) =>
      _command(
        s,
        groupId,
        revision,
        retiring: true,
        run: (permit, scope, _, locked) async {
          final (:tx, :gate, :group) = locked;
          final id = group!.id!;
          permit.require(accessAdminCapability, groupId: id);
          for (final table in [
            'access_group_grant',
            'access_group_member',
            'access_group_manager',
          ]) {
            await s.db.unsafeExecute(
              'DELETE FROM $table WHERE "groupId"=@id',
              parameters: QueryParameters.named({'id': id}),
              transaction: tx,
            );
          }
          final at = await SsoSessions.forPod(s.serverpod)!
              .admissionTime(s, tx);
          await AccessGroupRow.db.updateRow(
            s,
            group.copyWith(archivedAt: at),
            columns: (t) => [t.archivedAt],
            transaction: tx,
          );
          return _mutation(AccessStatus.ok, id);
        },
      );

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
    run: (permit, scope, _, locked) async {
      final (:tx, :gate, :group) = locked;
      permit.require(
        accessAdminCapability,
        groupId: groupId == null ? null : memberWireId(groupId),
      );
      if ((request == null) == (groupId == null)) {
        return _mutation(AccessStatus.invalid);
      }
      if (request == null) {
        return _mutation(
          AccessStatus.ok,
          group?.archivedAt == null ? group?.id : null,
        );
      }
      if (!_requestKey.hasMatch(request)) {
        return _mutation(AccessStatus.invalid);
      }
      final digest = scope.digest('create:$revision:$request');
      final found = await AccessGroupRow.db.findFirstRow(
        s,
        transaction: tx,
        where: (t) => t.creationDigest.equals(digest),
      );
      return _mutation(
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
  }) {
    if (!admin && role != GroupRole.member) {
      return Future.value(_mutation(AccessStatus.denied));
    }
    return _command(
      s,
      groupId,
      revision,
      checking: checking,
      assignment: (admin: admin, role: role, add: add, reference: reference),
      run: (permit, scope, choice, locked) async {
        final (:tx, :gate, :group) = locked;
        final id = group!.id!;
        permit.require(
          admin ? accessAdminCapability : groupMembershipCapability,
          groupId: id,
        );
        final target = choice!.account;
        final table = _roleTable(role);
        final parameters = QueryParameters.named({'id': id, 'target': target});
        bool? inserted;
        if (!checking && add) {
          final issue = await _selectionIssue(s, tx, choice, admin);
          if (issue != null) return _refusal(issue);
          if (role == GroupRole.administrator) {
            final eligible = await s.db.unsafeQuery(
              'SELECT EXISTS(SELECT 1 FROM esi_identity WHERE "accountId"=@target AND NOT blocked)',
              parameters: QueryParameters.named({'target': target}),
              transaction: tx,
            );
            if (eligible.single.single != true) {
              return _refusal(GroupIssue.ineligible);
            }
          }
          final changed = await s.db.unsafeExecute(
            '''
            INSERT INTO $table ("groupId","accountId","addedIdentityId") VALUES (@id,@target,@identity)
            ON CONFLICT ("groupId","accountId") DO NOTHING
          ''',
            parameters: QueryParameters.named({
              'id': id,
              'target': target,
              'identity': choice.row,
            }),
            transaction: tx,
          );
          inserted = changed == 1;
        } else if (!checking) {
          final existing = await s.db.unsafeQuery(
            'SELECT id FROM $table WHERE "groupId"=@id AND "accountId"=@target',
            parameters: parameters,
            transaction: tx,
          );
          if (existing.isEmpty) return _mutation(AccessStatus.ok, id);
          if (existing.single.single != choice.row) {
            return _refusal(GroupIssue.replaced);
          }
          if (role == GroupRole.administrator) {
            final remaining = await s.db.unsafeQuery(
              '''
              SELECT EXISTS (SELECT 1 FROM access_group_member m JOIN esi_identity i ON i."accountId"=m."accountId"
                WHERE m."groupId"=@id AND m."accountId"<>@target AND NOT i.blocked)
            ''',
              parameters: parameters,
              transaction: tx,
            );
            if (remaining.single.single != true) {
              return _mutation(AccessStatus.lastAdministrator);
            }
          }
          await s.db.unsafeExecute(
            'DELETE FROM $table WHERE id=@row',
            parameters: QueryParameters.named({'row': choice.row}),
            transaction: tx,
          );
          return _mutation(AccessStatus.ok, id);
        }
        final page = await _peoplePage(
          s,
          tx,
          gate,
          permit,
          admin,
          id,
          role,
          null,
          scope,
          pinned: target,
        );
        return AccessMutation(
          status: page.status,
          groupId: groupId,
          person: page.people.singleOrNull,
          inserted: inserted,
          // A Check must close this revision even if the match moved. An
          // absent row alone is not permission to offer the old choice again.
          issue: checking && add && page.people.isEmpty
              ? await _selectionIssue(s, tx, choice, admin)
              : null,
        );
      },
    );
  }

  static Future<GroupIssue?> _selectionIssue(
    Session s,
    Transaction tx,
    AssignmentTarget choice,
    bool admin,
  ) async {
    final identity = await SsoIdentityRow.db.findById(
      s,
      choice.row,
      transaction: tx,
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
      final exact = await s.db.unsafeQuery(
        _exactQuery,
        parameters: QueryParameters.named({'name': identity.characterName}),
        transaction: tx,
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
    required Future<AccessMutation> Function(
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
      final result = await s.db.transaction((tx) async {
        await CapabilityGate.bound(s, tx);
        final ran =
            await AssignmentCommand.run<
              CapabilityResult<AccessMutation>,
              _Locked,
              AccessMutation,
              CapabilityAdmission
            >(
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
              lock: (target) async {
                if (target?.character case final character?) {
                  await SsoSessions.lockCharacter(s, tx, character);
                }
                await SsoSessions.lockAccountMains(
                  s,
                  tx,
                  int.parse(auth.userIdentifier),
                  previous: target?.account,
                );
                if (!await SsoSessions.lockSession(s, tx, session)) return null;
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
              run: (fresh, scope, target, locked) async {
                final row = locked.group;
                final privileged =
                    scope.authority == AssignmentAuthority.administrator;
                if (privileged != (assignment?.admin ?? true)) {
                  return _mutation(AccessStatus.denied);
                }
                if (group != null &&
                    (!checking || assignment != null) &&
                    (row == null || row.archivedAt != null)) {
                  return _mutation(AccessStatus.notFound);
                }
                if ((row?.systemKey == administratorsGroupKey) !=
                    (assignment?.role == GroupRole.administrator)) {
                  return _mutation(AccessStatus.invalid);
                }
                final current = int.parse(await scope.revision(s, tx));
                if (expected > current || (!checking && expected != current)) {
                  return _refusal(GroupIssue.stale);
                }
                started = true;
                final answer = await run(fresh, scope, target, locked);
                if (answer.status != AccessStatus.ok) return answer;
                if (expected == current) {
                  await s.db.unsafeExecute(
                    'UPDATE access_group_session SET revision=revision+1 WHERE "sessionId"=@id',
                    parameters: QueryParameters.named({'id': session}),
                    transaction: tx,
                  );
                }
                final revision =
                    '${expected == current ? current + 1 : current}';
                // Keep the committed counts and grants if the subsequent read
                // fails. A self-removal must recheck standing before any display.
                final leaving =
                    assignment?.add == false &&
                    target?.account == fresh.accountId;
                final receipt = group == null || checking || retiring || leaving
                    ? null
                    : (await _groupPage(
                        s,
                        tx,
                        fresh,
                        scope.authority == AssignmentAuthority.administrator,
                        group,
                        null,
                        scope,
                        revision: revision,
                      )).groups.single;
                return Delivery.assignment(
                  scope,
                  answer.copyWith(revision: revision, group: receipt),
                );
              },
            );
        return switch (ran) {
          AssignmentRefused(refusal: AssignmentRefusal.undecodable) =>
            _mutation(AccessStatus.invalid),
          AssignmentRefused(refusal: AssignmentRefusal.lockedOut) => _mutation(
            AccessStatus.denied,
          ),
          AssignmentRan(:final admitted) => _project<AccessMutation>(
            admitted,
            _mutation,
          ),
        };
      });
      return result;
    } on Exception {
      return _mutation(
        started ? AccessStatus.notConfirmed : AccessStatus.unavailable,
      );
    }
  }

  Future<T> _read<T>(
    Session session,
    T Function(AccessStatus) failed,
    Future<CapabilityResult<T>> Function(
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
      return failed(AccessStatus.unavailable);
    }
    try {
      final prepared = await _prepare(session, gate, group: group);
      if (prepared is! CapabilityAllowed<_Prepared>) {
        return failed(
          prepared is CapabilityDenied<_Prepared>
              ? AccessStatus.denied
              : AccessStatus.unavailable,
        );
      }
      if (beforeSnapshot != null) {
        final status = await beforeSnapshot(gate);
        if (status != AccessStatus.ok) return failed(status);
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
      return _project<T>(result, failed);
    } on Exception {
      return failed(AccessStatus.unavailable);
    }
  }

  static AccessGroupPage _noGroups(AccessStatus status) =>
      AccessGroupPage(status: status, groups: []);
  static GroupPeople _noPeople(AccessStatus status) =>
      GroupPeople(status: status, people: []);

  Future<AccessGroupPage> _groupPage(
    Session s,
    Transaction tx,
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
    final rows = await s.db.unsafeQuery(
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
      transaction: tx,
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
    return Delivery.assignment(
      scope,
      AccessGroupPage(
        status: AccessStatus.ok,
        admin: admin,
        groups: groups,
        revision: revision ?? await scope.revision(s, tx),
        next: rows.length > _pageSize
            ? await scope.seal(purpose, groups.last.id)
            : null,
      ),
    );
  }

  static String _roleTable(GroupRole role) => role == GroupRole.manager
      ? 'access_group_manager'
      : 'access_group_member';

  static Future<AccessStatus?> _checkRole(
    Session s,
    Transaction tx,
    int group,
    GroupRole role,
  ) async {
    final row = await AccessGroupRow.db.findById(s, group, transaction: tx);
    if (row == null || row.archivedAt != null) return AccessStatus.notFound;
    if ((row.systemKey == administratorsGroupKey) !=
        (role == GroupRole.administrator)) {
      return AccessStatus.invalid;
    }
    return null;
  }

  Future<GroupPeople> _peoplePage(
    Session s,
    Transaction tx,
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
    final error = await _checkRole(s, tx, group, role);
    if (error != null) return _noPeople(error);
    final purpose = '$admin:$group:${role.name}';
    final cursor = after == null
        ? 0
        : memberWireId(await scope.open('people:$purpose', after) ?? '');
    if (cursor == null) return _noPeople(AccessStatus.invalid);
    final rank = admin ? gate.assignmentRank(permit, group) : null;
    final rows = await s.db.unsafeQuery(
      '''
      WITH permitted AS (
        SELECT m.id,m."accountId" AS account,i."characterName" AS name,i."characterId" AS portrait
        FROM ${_roleTable(role)} m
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
        ${admin ? ''',(${rank?.sql ?? 'SELECT 0'}),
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
        ...?rank?.parameters,
      }),
      transaction: tx,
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
          state: admin ? MemberState.values[r[6] as int] : null,
          eligible: admin ? r[7] as bool : null,
          remove: await scope.seal('remove:$purpose', '${r[0]}:${r[1]}'),
        ),
      );
    }
    return Delivery.assignment(
      scope,
      GroupPeople(
        status: AccessStatus.ok,
        admin: admin,
        people: people,
        revision: await scope.revision(s, tx),
        next: rows.length > _pageSize
            ? await scope.seal('people:$purpose', '${rows[_pageSize - 1][0]}')
            : null,
      ),
    );
  }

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
