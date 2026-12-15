import 'dart:convert';

import 'package:serverpod/serverpod.dart';

import '../esi/member_account_endpoint.dart' show memberWireId;
import '../esi/sso_sessions.dart';
import '../generated/protocol.dart';
import 'access_capabilities.dart';
import 'capability_catalogue.dart';
import 'capability_gate.dart';
import 'group_references.dart';

typedef _Assignment = ({
  bool admin,
  GroupRole role,
  bool add,
  String reference,
});
typedef _Choice = ({int row, int account, int? character, String? proof});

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
      (gate, tx, refs) => _admit(
        session,
        gate,
        tx,
        group,
        null,
        run: (permit, admin) =>
            _groupPage(session, tx, permit, admin, group, after, refs),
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
      (gate, tx, refs) => _admit(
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
          refs,
          pinned: null,
        ),
      ),
      group: group,
    );
  }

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
      (gate, tx, refs) => _admit(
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
            refs,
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
    SELECT id,"accountId","characterName","characterId","ownershipGeneration","authorityRevision"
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
    GroupReferences refs,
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
          "ownershipGeneration" AS generation,"authorityRevision" AS revision,lower("characterName") AS folded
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
        GroupMatch(
          name: character,
          portrait: '${r[3]}',
          assigned: assigned,
          selection: assigned
              ? null
              : await refs.seal(
                  'add:$admin:$group:${role.name}',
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
    return GroupSearch(
      status: AccessStatus.ok,
      matches: hits,
      more: rows.length > 5,
    );
  }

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
    run: (tx, gate, permit, group, refs, _) async {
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
                creationDigest: refs.digest('create:$revision:$request'),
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
    run: (tx, gate, permit, group, refs, _) async {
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
        run: (tx, gate, permit, group, refs, _) async {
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
    run: (tx, gate, permit, group, refs, _) async {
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
      final digest = refs.digest('create:$revision:$request');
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
      run: (tx, gate, permit, group, refs, choice) async {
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
          refs,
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
    _Choice choice,
    bool admin,
  ) async {
    final identity = await SsoIdentityRow.db.findById(
      s,
      choice.row,
      transaction: tx,
    );
    if (identity == null ||
        identity.accountId != choice.account ||
        identity.characterId != choice.character ||
        '${identity.ownershipGeneration}:${identity.authorityRevision}:${ssoDigest(identity.characterName)}' !=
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

  static Future<_Choice?> _decode(
    GroupReferences refs,
    int group,
    _Assignment intent,
  ) async {
    final purpose = intent.add ? 'add' : 'remove';
    final text = await refs.open(
      '$purpose:${intent.admin}:$group:${intent.role.name}',
      intent.reference,
    );
    if (text == null) return null;
    return switch (text.split(':')) {
      [final row, final account] when !intent.add => (
        row: int.parse(row),
        account: int.parse(account),
        character: null,
        proof: null,
      ),
      [
        final identity,
        final account,
        final character,
        final owner,
        final revision,
        final hash,
      ]
          when intent.add =>
        (
          row: int.parse(identity),
          account: int.parse(account),
          character: int.parse(character),
          proof: '$owner:$revision:$hash',
        ),
      _ => null,
    };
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
    _Assignment? assignment,
    required Future<AccessMutation> Function(
      Transaction,
      CapabilityGate,
      CapabilityAdmission,
      AccessGroupRow?,
      GroupReferences,
      _Choice?,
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
      final preflight = await GroupReferences.prepare(
        s,
        gate,
        group: group,
        adminOnly: assignment?.admin ?? true,
      );
      if (preflight is! CapabilityAllowed<GroupReferences>) {
        return _mutation(
          preflight is CapabilityDenied<GroupReferences>
              ? AccessStatus.denied
              : AccessStatus.unavailable,
        );
      }
      final refs = preflight.value;
      final choice = assignment == null
          ? null
          : await _decode(refs, group!, assignment);
      if (assignment != null && choice == null) {
        return _mutation(AccessStatus.invalid);
      }
      final auth = s.authenticated!;
      final result = await s.db.transaction((tx) async {
        await CapabilityGate.bound(s, tx);
        if (choice?.character case final character?) {
          await SsoSessions.lockCharacter(s, tx, character);
        }
        await SsoSessions.lockAccountMains(
          s,
          tx,
          int.parse(auth.userIdentifier),
          previous: choice?.account,
        );
        final session = int.parse(auth.authId);
        if (!await SsoSessions.lockSession(s, tx, session)) {
          return _mutation(AccessStatus.denied);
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
        final admitted = await _admit(
          s,
          gate,
          tx,
          group,
          assignment?.role ?? GroupRole.manager,
          run: (permit, admin) async {
            if (admin != (assignment?.admin ?? true)) {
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
            final current = int.parse(await refs.revision(s, tx));
            if (expected > current || (!checking && expected != current)) {
              return _refusal(GroupIssue.stale);
            }
            started = true;
            final answer = await run(tx, gate, permit, row, refs, choice);
            if (answer.status != AccessStatus.ok) return answer;
            if (expected == current) {
              await s.db.unsafeExecute(
                'UPDATE access_group_session SET revision=revision+1 WHERE "sessionId"=@id',
                parameters: QueryParameters.named({'id': session}),
                transaction: tx,
              );
            }
            return answer.copyWith(
              revision: '${expected == current ? current + 1 : current}',
            );
          },
        );
        return _project<AccessMutation>(admitted, _mutation);
      });
      return result;
    } on Exception {
      return _mutation(
        started ? AccessStatus.notConfirmed : AccessStatus.unavailable,
      );
    }
  }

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
    query, {
    int? group,
    Future<AccessStatus> Function(CapabilityGate)? beforeSnapshot,
  }) async {
    final gate = CapabilityGate.forPod(session.serverpod);
    if (gate == null || SsoSessions.authenticationUnavailable(session)) {
      return failed(AccessStatus.unavailable);
    }
    try {
      final prepared = await GroupReferences.prepare(
        session,
        gate,
        group: group,
      );
      if (prepared is! CapabilityAllowed<GroupReferences>) {
        return failed(
          prepared is CapabilityDenied<GroupReferences>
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
    GroupReferences refs,
  ) async {
    permit.require(
      admin ? accessAdminCapability : groupMembershipCapability,
      groupId: group,
    );
    final scope = 'index:$admin';
    final cursor = after == null
        ? 0
        : memberWireId(await refs.open(scope, after) ?? '');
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
    if (group != null && rows.isEmpty) {
      return _noGroups(admin ? AccessStatus.notFound : AccessStatus.denied);
    }
    final groups = [
      for (final r in rows.take(_pageSize))
        AccessGroup(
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
      revision: await refs.revision(s, tx),
      next: rows.length > _pageSize
          ? await refs.seal(scope, groups.last.id)
          : null,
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
    GroupReferences refs, {
    required int? pinned,
  }) async {
    permit.require(
      admin ? accessAdminCapability : groupMembershipCapability,
      groupId: group,
    );
    final error = await _checkRole(s, tx, group, role);
    if (error != null) return _noPeople(error);
    final scope = '$admin:$group:${role.name}';
    final cursor = after == null
        ? 0
        : memberWireId(await refs.open('people:$scope', after) ?? '');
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
    final people = <GroupPerson>[];
    for (final r in rows.take(_pageSize)) {
      final duplicate = r[2] != null && (r[4] as int) > 1;
      people.add(
        GroupPerson(
          key: refs.digest('row:$scope:${r[0]}'),
          own: r[1] == permit.accountId,
          name: r[2] as String?,
          portrait: r[3]?.toString(),
          position: duplicate ? r[5] as int : null,
          equalNames: duplicate ? r[4] as int : null,
          account: admin
              ? GroupAccount(
                  state: MemberState.values[r[6] as int],
                  eligible: r[7] as bool,
                )
              : null,
          remove: await refs.seal('remove:$scope', '${r[0]}:${r[1]}'),
        ),
      );
    }
    return GroupPeople(
      status: AccessStatus.ok,
      admin: admin,
      people: people,
      revision: await refs.revision(s, tx),
      next: rows.length > _pageSize
          ? await refs.seal('people:$scope', '${rows[_pageSize - 1][0]}')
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
