import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:kaname_esi_sso/kaname_esi_sso.dart';
import 'package:kaname_server/src/access_control/access_group_store.dart';
import 'package:kaname_server/src/generated/protocol.dart';
import 'package:kaname_server/src/sharing/sharing_policy_store.dart';
import 'package:kaname_server/src/sharing/sharing_rules.dart';
import 'package:serverpod/serverpod.dart';
import 'package:test/test.dart';

import '../access_control/access_test_install.dart';
import '../support/observe_postgres_lock.dart';
import '../support/observed_database_session.dart';
import '../support/scratch_database.dart';

/// Every wait below is for an event; this only stops a hung test.
const _hang = Timeout(Duration(minutes: 10));

void main() {
  late AccessTestInstall f;
  late SharingPolicyStore store;
  late List<String> lines;
  late AccessPilot admin;

  setUp(() async {
    final database = await ScratchDatabase.create();
    f = AccessTestInstall(database);
    addTearDown(() async {
      await f.stop();
      await database.drop();
    });
    await f.start();
    lines = [];
    store = SharingPolicyStore(null, now: () => f.now, report: lines.add);
    admin = await f.signIn(11);
  });

  SharingRule rule(
    SharingKind kind,
    SharingLevel level, {
    bool administrators = false,
    bool everyMember = false,
    List<int> groups = const [],
  }) => SharingRule(
    kind: kind,
    level: level,
    administrators: administrators,
    everyMember: everyMember,
    groupIds: [for (final id in groups) '$id'],
  );

  /// Every kind at Never, except those in [changed].
  List<SharingRule> rules([List<SharingRule> changed = const []]) =>
      completeSharingRules(changed);

  List<SharingRule> skills(
    SharingLevel level, {
    bool administrators = false,
    List<int> groups = const [],
  }) => rules([
    rule(
      SharingKind.skills,
      level,
      administrators: administrators,
      groups: groups,
    ),
  ]);

  Future<SharingSaveResult> save(
    int base,
    List<SharingRule> content, {
    Session Function(Session)? through,
    SharingPolicyStore? using,
    AccessPilot? by,
  }) => f.asPilot(by ?? admin, (s) async {
    final session = through?.call(s) ?? s;
    try {
      return await (using ?? store).save(session, base, content);
    } finally {
      if (!identical(session, s)) await session.close();
    }
  });

  Future<List<SharingPolicyVersionRow>> versions() => f.db(
    (s) => SharingPolicyVersionRow.db.find(s, orderBy: (t) => t.version),
  );

  Matcher savedAs(int version) =>
      isA<SharingSaved>().having((r) => r.current.version, 'version', version);
  Matcher changedTo(int? version) => isA<SharingChanged>().having(
    (r) => r.current?.version,
    'version in use',
    version,
  );

  /// Adds a group and returns its ID.
  Future<int> group(String label) => f.db((s) async {
    final row = await AccessGroupRow.db.insertRow(
      s,
      AccessGroupRow(label: label),
    );
    return row.id!;
  });

  Future<void> archive(int id) => f.db(
    (s) => s.db.unsafeExecute(
      'UPDATE access_group SET "archivedAt"=now() WHERE id=@id',
      parameters: QueryParameters.named({'id': id}),
    ),
  );

  test('a second save adds version 2 and leaves version 1 as it was', () async {
    final first = f.now;
    expect(await save(0, skills(SharingLevel.required)), savedAs(1));
    f.now = first.add(const Duration(hours: 5));
    expect(await save(1, skills(SharingLevel.never)), savedAs(2));

    final [one, two] = await versions();
    expect((one.version, one.createdAt), (1, first));
    expect(sameSharingRules(one.rules, skills(SharingLevel.required)), isTrue);
    expect((two.version, two.createdAt), (2, f.now));
    expect(sameSharingRules(two.rules, skills(SharingLevel.never)), isTrue);
    expect({one.source, two.source}, {SharingPolicySource.saved});
    expect({one.esiRevision, two.esiRevision}, {1});
    final current = await f.db(
      (s) => s.db.transaction((tx) => SharingPolicyStore.current(s, tx)),
    );
    expect(current?.version, 2);
  });

  test('a first policy with every kind at Never is version 1', () async {
    expect(await save(0, rules()), savedAs(1));
    expect(await versions(), hasLength(1));
  });

  test('equal content adds no version and names the current one', () async {
    final a = await group('Alpha');
    final b = await group('Beta');
    await save(0, skills(SharingLevel.optional, groups: [a, b]));
    final again = skills(SharingLevel.optional, groups: [b, a]);
    // Whatever version the editor started from.
    for (final base in [1, 0, 9]) {
      expect(await save(base, again.reversed.toList()), savedAs(1));
    }
    expect(await versions(), hasLength(1));
  });

  test('administrators and two groups are stored as chosen', () async {
    final a = await group('Alpha');
    final b = await group('Beta');
    await group('Gamma');
    expect(
      await save(
        0,
        skills(SharingLevel.optional, administrators: true, groups: [a, b]),
      ),
      savedAs(1),
    );
    final stored = (await versions()).single.rules;
    expect([for (final rule in stored) rule.kind], SharingKind.values);
    final saved = stored.last;
    expect(saved.level, SharingLevel.optional);
    expect(saved.administrators, isTrue);
    expect(saved.everyMember, isFalse);
    expect(saved.groupIds, ['$a', '$b']);
  });

  test('invalid content is refused as invalid by the store', () async {
    await save(0, rules());
    expect(await save(1, rules().sublist(1)), isA<SharingInvalid>());
    expect(await versions(), hasLength(1));
  });

  test('an archived, unknown or Administrators group is refused with its '
      'kinds and nothing is saved', () async {
    final active = await group('Alpha');
    final archived = await group('Beta');
    await archive(archived);
    final administrators = await f.db((s) async {
      final row = await AccessGroupRow.db.findFirstRow(
        s,
        where: (t) => t.systemKey.equals('administrators'),
      );
      return row!.id!;
    });
    await save(0, rules());
    for (final gone in [archived, 987654, administrators]) {
      final result = await save(
        1,
        rules([
          rule(
            SharingKind.charactersAndAlts,
            SharingLevel.required,
            groups: [active],
          ),
          rule(
            SharingKind.memberStateAndGroups,
            SharingLevel.optional,
            groups: [gone],
          ),
          rule(
            SharingKind.skills,
            SharingLevel.required,
            groups: [active, gone],
          ),
        ]),
      );
      expect(
        result,
        isA<SharingRefused>().having((r) => r.faults, 'faults', {
          SharingKind.memberStateAndGroups: ['$gone'],
          SharingKind.skills: ['$gone'],
        }),
      );
    }
    expect(await versions(), hasLength(1));
  });

  test(
    'an archived group keeps its last name and the version number',
    () async {
      final a = await group('Alpha');
      final b = await group('Beta');
      await save(0, skills(SharingLevel.optional, groups: [a, b]));
      await archive(b);
      final (:current, :groups) = await f.db(
        (s) => s.db.transaction((tx) async {
          final current = (await SharingPolicyStore.current(s, tx))!;
          return (
            current: current,
            groups: await AccessGroupStore.sharingGroups(
              s,
              tx,
              current.rules.last.groupIds,
            ),
          );
        }),
      );
      expect(current.version, 1);
      expect(
        [for (final g in groups) (g.id, g.label, g.archived)],
        [('$a', 'Alpha', false), ('$b', 'Beta', true)],
      );
    },
  );

  test('groups of one name carry their place among the active ones', () async {
    final ids = [
      for (final label in ['Data team', 'data team', 'Data team', 'Other'])
        await group(label),
    ];
    await archive(ids[2]);
    final groups = await f.db(
      (s) => s.db.transaction(
        (tx) => AccessGroupStore.sharingGroups(s, tx, [
          for (final id in ids) '$id',
        ]),
      ),
    );
    expect(
      {for (final g in groups) g.id: (g.ordinal, g.total)},
      {
        '${ids[0]}': (1, 2),
        '${ids[1]}': (2, 2),
        '${ids[2]}': (null, null),
        '${ids[3]}': (null, null),
      },
    );
  });

  /// Saves versions 1 to 3 and returns the content of version 3.
  Future<List<SharingRule>> threeVersions() async {
    await save(0, rules());
    await save(1, skills(SharingLevel.required));
    final third = skills(SharingLevel.optional);
    expect(await save(2, third), savedAs(3));
    return third;
  }

  test(
    'two saves on one base make one version and one changed reply',
    () async {
      await threeVersions();
      final holding = Completer<int>();
      final release = Completer<void>();
      addTearDown(() {
        if (!release.isCompleted) release.complete();
      });
      late int holder;
      final first = save(
        3,
        skills(SharingLevel.never),
        through: (s) => ObservedDatabaseSession(
          s,
          afterBegin: (tx) async => holder =
              (await s.db.unsafeQuery(
                    'SELECT pg_backend_pid()',
                    transaction: tx,
                  )).single.single!
                  as int,
          beforeCommit: () {
            holding.complete(holder);
            return release.future;
          },
        ),
      );
      final blocker = await holding.future;
      await withPostgresWaitBarrier(() async {
        final second = save(
          3,
          skills(SharingLevel.required),
          through: (s) => ObservedDatabaseSession(s, unboundedFirstLock: true),
        );
        await f.db((s) => observePostgresLock(s, blocker, second));
        release.complete();
        expect(await first, savedAs(4));
        expect(await second, changedTo(4));
      });
      final all = await versions();
      expect(all, hasLength(4));
      expect(
        sameSharingRules(all.last.rules, skills(SharingLevel.never)),
        isTrue,
      );
    },
    timeout: _hang,
  );

  test('the same save sent again reports the version it made', () async {
    await threeVersions();
    final id = await group('Alpha');
    final content = skills(SharingLevel.optional, groups: [id]);
    expect(
      await save(3, content, through: _LostCommit.new),
      isA<SharingUnconfirmed>(),
    );
    await archive(id);
    expect(await save(3, content), savedAs(4));
    expect(await versions(), hasLength(4));
  });

  test('a save that fails before its commit is unavailable', () async {
    await save(0, rules());
    expect(
      await save(
        1,
        skills(SharingLevel.required),
        through: (s) => ObservedDatabaseSession(
          s,
          afterBegin: (tx) =>
              s.db.unsafeExecute('SET TRANSACTION READ ONLY', transaction: tx),
        ),
      ),
      isA<SharingUnavailable>(),
    );
    expect(await versions(), hasLength(1));
  });

  test('a late first save makes the same content saved and other content '
      'changed', () async {
    for (final same in [true, false]) {
      await f.db((s) => s.db.unsafeExecute('TRUNCATE sharing_policy_version'));
      await threeVersions();
      final sent = Completer<void>();
      final arrive = Completer<void>();
      final late = save(
        3,
        skills(SharingLevel.never),
        through: (s) => ObservedDatabaseSession(
          s,
          beforeTransaction: () {
            sent.complete();
            return arrive.future;
          },
        ),
      );
      await sent.future;
      // Check finds the version from before the edit.
      expect((await versions()).last.version, 3);
      arrive.complete();
      expect(await late, savedAs(4));
      expect(
        await save(
          3,
          skills(same ? SharingLevel.never : SharingLevel.required),
        ),
        same ? savedAs(4) : changedTo(4),
      );
      expect(await versions(), hasLength(4));
    }
  });

  test('a first save after the copy is saved when equal and changed when '
      'not', () async {
    final setting = ScopePolicy.parse(
      '{"revision":37,"enabledModules":["personalSkills"],'
      '"classes":{"characterSkills":"required"}}',
    );
    for (final equal in [true, false]) {
      await f.db((s) => s.db.unsafeExecute('TRUNCATE sharing_policy_version'));
      lines.clear();
      final copying = SharingPolicyStore(
        setting,
        now: () => f.now,
        report: lines.add,
      );
      expect(
        await save(
          0,
          skills(equal ? SharingLevel.required : SharingLevel.never),
          using: copying,
        ),
        equal ? savedAs(1) : changedTo(1),
      );
      final only = (await versions()).single;
      expect(only.source, SharingPolicySource.imported);
      expect(only.esiRevision, 37);
      expect(lines, [contains('was copied to version 1')]);
      // A version saved after the copy keeps the copied revision.
      expect(
        await save(1, skills(SharingLevel.optional), using: copying),
        savedAs(2),
      );
      expect((await versions()).last.esiRevision, 37);
    }
  });

  /// Signs in [character] as a member of a new group that gives [right].
  Future<AccessPilot> holder(int character, String right) async {
    final pilot = await f.signIn(character);
    final id = await group('Holders of $right $character');
    await f.db((s) async {
      await AccessGroupGrantRow.db.insertRow(
        s,
        AccessGroupGrantRow(groupId: id, capabilityId: right),
      );
      await AccessGroupMemberRow.db.insertRow(
        s,
        AccessGroupMemberRow(groupId: id, accountId: int.parse(pilot.account)),
      );
    });
    return pilot;
  }

  Map<String, Object?> saving(int base, List<SharingRule> content) => {
    'base': base,
    'rules': [for (final rule in content) rule.toJson()],
  };

  /// The four operations with content that would be invalid.
  final operations = <String, Map<String, Object?>>{
    'sharingPolicy': {},
    'sharingPolicyVersions': {'before': null},
    'sharingPolicyGroups': {'after': null},
    'sharingPolicySave': saving(0, []),
  };

  test('invalid content saves nothing', () async {
    final active = await group('Alpha');
    final archived = await group('Beta');
    await archive(archived);
    expect(await save(0, rules()), savedAs(1));
    final all = rules();
    final many = [
      for (var i = 0; i <= maxSharingGroups; i++) await group('Group $i'),
    ];
    final invalid = {
      'a kind repeated': [...all.sublist(1), all.last],
      'a kind left out': all.sublist(1),
      'an audience at Never': skills(SharingLevel.never, administrators: true),
      '21 groups': skills(SharingLevel.optional, groups: many),
      'a group twice': skills(SharingLevel.optional, groups: [active, active]),
    };
    for (final MapEntry(key: reason, value: content) in invalid.entries) {
      final reply = await f.rpc(admin, 'sharingPolicySave', saving(1, content));
      expect(reply['outcome'], 'invalid', reason: reason);
      expect(reply['current'], isNull, reason: reason);
    }
    final refused = await f.rpc(
      admin,
      'sharingPolicySave',
      saving(1, skills(SharingLevel.optional, groups: [active, archived])),
    );
    expect(refused['outcome'], 'refused');
    expect(jsonEncode(refused['faults']), contains('"$archived"'));
    expect(jsonEncode(refused['faults']), isNot(contains('"$active"')));
    final failed = await f.asPilot(admin, (s) async {
      final session = ObservedDatabaseSession(
        s,
        afterBegin: (tx) =>
            s.db.unsafeExecute('SET TRANSACTION READ ONLY', transaction: tx),
      );
      try {
        return await f.endpoint.sharingPolicySave(
          session,
          1,
          skills(SharingLevel.required),
        );
      } finally {
        await session.close();
      }
    });
    expect(failed.outcome, SharingSaveOutcome.unavailable);
    expect(await versions(), hasLength(1));
  });

  test('all four operations refuse alike with and without a policy', () async {
    // The setting would become version 1 at the first admitted read or save.
    await f.start(environment: {scopePolicySetting: _setting});
    final member = await f.signIn(21);
    final manager = await f.signIn(22);
    final managed = await group('Managed');
    await f.db(
      (s) => AccessGroupManagerRow.db.insertRow(
        s,
        AccessGroupManagerRow(
          groupId: managed,
          accountId: int.parse(manager.account),
        ),
      ),
    );
    final publisher = await holder(23, 'static-data.admin');
    final callers = [member, manager, publisher];

    Future<List<Map<String, Object?>>> ask() async => [
      for (final caller in callers)
        for (final MapEntry(key: method, value: arguments)
            in operations.entries)
          await f.rpc(caller, method, arguments),
    ];
    final without = await ask();
    expect(await versions(), isEmpty);
    for (final (index, reply) in without.indexed) {
      expect(reply['status'] ?? reply['outcome'], 'denied', reason: '$index');
      expect([
        for (final value in reply.values)
          if (value is List && value.isNotEmpty) value,
      ], isEmpty);
    }
    final policy = await f.rpc(admin, 'sharingPolicy', {});
    expect(policy['status'], 'ok');
    expect(await versions(), hasLength(1));
    expect(await ask(), without);
    expect(await versions(), hasLength(1));
  });

  test('a removal that commits first refuses the save', () async {
    final editor = await holder(21, _right);
    expect(await save(0, rules(), by: editor), savedAs(1));
    final sent = Completer<void>();
    final arrive = Completer<void>();
    final late = save(
      1,
      skills(SharingLevel.required),
      by: editor,
      through: (s) => ObservedDatabaseSession(
        s,
        beforeTransaction: () {
          sent.complete();
          return arrive.future;
        },
      ),
    );
    await sent.future;
    await f.db(
      (s) => AccessGroupGrantRow.db.deleteWhere(
        s,
        where: (t) => t.capabilityId.equals(_right),
      ),
    );
    arrive.complete();
    expect(await late, isA<SharingDenied>());
    expect(await versions(), hasLength(1));
  }, timeout: _hang);

  test('group choices hold only IDs and names in parts of fifty', () async {
    final editor = await holder(21, _right);
    final ids = <String, String>{};
    for (var i = 0; i < 55; i++) {
      final label = 'Team ${'$i'.padLeft(2, '0')}';
      ids['${await group(label)}'] = label;
    }
    final twin = '${await group('team 54')}';
    ids[twin] = 'team 54';
    await archive(await group('Archived'));

    final first = await f.rpc(editor, 'sharingPolicyGroups', {'after': null});
    final second = await f.rpc(editor, 'sharingPolicyGroups', {
      'after': first['next'],
    });
    expect((first['status'], second['status']), ('ok', 'ok'));
    expect(second['next'], isNull);
    final parts = [
      for (final page in [first, second])
        [
          for (final row in page['groups']! as List<Object?>)
            row! as Map<String, Object?>,
        ],
    ];
    expect([for (final part in parts) part.length], [50, 7]);
    final rows = [for (final part in parts) ...part];
    expect(rows.first['label'], startsWith('Holders of'));
    expect({for (final row in rows.skip(1)) row['id']: row['label']}, ids);
    expect([
      for (final row in rows) row['label'],
    ], isNot(anyElement(anyOf('Archived', 'Administrators'))));
    expect(
      [for (final row in rows.skip(55)) (row['ordinal'], row['total'])],
      [(1, 2), (2, 2)],
    );
    expect(
      {for (final row in rows) ...row.keys},
      {'__className__', 'id', 'label', 'archived', 'ordinal', 'total'},
    );
    expect(
      (await f.rpc(editor, 'sharingPolicyGroups', {'after': 'x'}))['status'],
      'invalid',
    );
  });

  test(
    'an existing administrator holds the right and gives it to a group',
    () async {
      // The group and its member were made before this start.
      await f.start();
      final summary = await f.rpc(admin, 'summary', {});
      expect(summary['capabilityIds'], contains(_right));
      expect(summary['ordinaryCapabilities'], contains(_right));
      final editor = await f.signIn(21);
      expect((await f.rpc(editor, 'sharingPolicy', {}))['status'], 'denied');

      final team = '${await group('Policy team')}';
      final granted = await f.rpc(admin, 'groupRight', {
        'groupId': team,
        'right': _right,
        'enabled': true,
        'revision': await f.revision(admin),
      });
      expect(granted['status'], 'ok');
      final added = await f.assignment(
        admin,
        await f.selection(admin, 21, group: team),
        group: team,
      );
      expect(added['status'], 'ok');
      final own = await f.rpc(editor, 'summary', {});
      expect(own['capabilityIds'], [_right]);
      expect((await f.rpc(editor, 'sharingPolicy', {}))['status'], 'ok');
    },
  );

  test('a page of versions brings the one before it', () async {
    final id = await group('Alpha');
    for (var base = 0; base < 22; base++) {
      final level = base.isEven ? SharingLevel.required : SharingLevel.optional;
      expect(await save(base, skills(level, groups: [id])), savedAs(base + 1));
    }
    await archive(id);

    Future<SharingPolicyVersions> read(int? before) =>
        f.asPilot(admin, (s) => f.endpoint.sharingPolicyVersions(s, before));
    final first = await read(null);
    expect(first.status, AccessStatus.ok);
    expect(
      [for (final v in first.versions) v.version],
      [for (var version = 22; version > 2; version--) version],
    );
    expect(first.previous?.version, 2);
    expect(first.versions.last.rules, hasLength(SharingKind.values.length));
    expect(
      [for (final g in first.groups) (g.label, g.archived)],
      [('Alpha', true)],
    );
    final last = await read(3);
    expect([for (final v in last.versions) v.version], [2, 1]);
    expect(last.previous, isNull);
    expect((await read(0)).status, AccessStatus.invalid);
  });

  test('the policy in use comes with its groups and the days history is '
      'kept', () async {
    final none = await f.rpc(admin, 'sharingPolicy', {});
    expect((none['status'], none['current']), ('ok', null));
    expect(none['historyDays'], 7);
    final ids = [await group('Data team'), await group('Data team')];
    final saved = await f.rpc(
      admin,
      'sharingPolicySave',
      saving(0, skills(SharingLevel.optional, groups: ids)),
    );
    expect(saved['outcome'], 'saved');
    final read = await f.rpc(admin, 'sharingPolicy', {});
    expect(read['current'], saved['current']);
    expect(read['groups'], saved['groups']);
    expect(
      [
        for (final row in read['groups']! as List<Object?>)
          if (row case {'ordinal': final place, 'total': final count})
            (place, count),
      ],
      [(1, 2), (2, 2)],
    );
    final changed = await f.rpc(
      admin,
      'sharingPolicySave',
      saving(0, skills(SharingLevel.never)),
    );
    expect(changed['outcome'], 'changed');
    expect(changed['current'], saved['current']);
    expect(changed['groups'], saved['groups']);
  });

  test('the largest save fits the request limit', () async {
    const largest = 0x7fffffffffffffff;
    final content = [
      for (final kind in SharingKind.values)
        rule(
          kind,
          SharingLevel.required,
          administrators: true,
          everyMember: true,
          groups: [for (var i = 0; i < maxSharingGroups; i++) largest - i],
        ),
    ];
    final arguments = saving(largest, content);
    expect(utf8.encode(jsonEncode(arguments)).length, lessThan(8 * 1024));
    final reply = await f.rpc(admin, 'sharingPolicySave', arguments);
    expect(reply['outcome'], 'changed');
  });

  test('no log line holds a group name, a setting value or a person', () async {
    final printed = <String>[];
    final capture = _Lines(printed);
    await IOOverrides.runZoned(
      () => runZoned(
        () async {
          await f.start(
            logSessions: true,
            environment: {scopePolicySetting: _setting},
          );
          const name = 'Hushed group';
          final id = await group(name);
          final editor = await holder(21, _right);
          final outsider = await f.signIn(22);
          final content = skills(SharingLevel.optional, groups: [id]);
          for (final caller in [editor, outsider]) {
            for (final MapEntry(key: method, value: arguments)
                in operations.entries) {
              await f.rpc(caller, method, arguments);
            }
          }
          for (final base in [1, 1, 9]) {
            final reply = await f.rpc(
              editor,
              'sharingPolicySave',
              saving(base, content),
            );
            expect(reply['outcome'], 'saved');
          }
          await archive(id);
          final refused = await f.rpc(
            editor,
            'sharingPolicySave',
            saving(2, skills(SharingLevel.required, groups: [id])),
          );
          expect(refused['outcome'], 'refused');

          final stored = await f.db(
            (s) => s.db.unsafeQuery("""
              SELECT row_to_json(s)::text FROM serverpod_session_log AS s
              UNION ALL SELECT row_to_json(l)::text FROM serverpod_log AS l
              UNION ALL SELECT row_to_json(q)::text FROM serverpod_query_log AS q
            """),
          );
          final written = [
            ...printed,
            for (final row in stored) row.single! as String,
          ].join('\n');
          expect(written, contains('was copied to version 1'));
          for (final secret in [
            name,
            _setting,
            'characterSkills',
            'Pilot 21',
            'Pilot 22',
            editor.bearer,
          ]) {
            expect(written, isNot(contains(secret)));
          }
        },
        zoneSpecification: ZoneSpecification(
          print: (_, _, _, line) => printed.add(line),
        ),
      ),
      stdout: () => capture,
      stderr: () => capture,
    );
  });
}

const _right = 'sharing-policy.manage';
const _setting =
    '{"revision":37,"enabledModules":["personalSkills"],'
    '"classes":{"characterSkills":"required"}}';

/// Collects what the server writes to its console.
final class _Lines implements Stdout {
  _Lines(this._lines);

  final List<String> _lines;

  @override
  void write(Object? object) => _lines.add('$object');

  @override
  void writeln([Object? object = '']) => _lines.add('$object');

  @override
  bool get hasTerminal => false;

  @override
  bool get supportsAnsiEscapes => false;

  @override
  Future<void> flush() async {}

  @override
  Object? noSuchMethod(Invocation invocation) => null;
}

/// Loses the answer to the first transaction's commit after it has committed.
final class _LostCommit extends Session {
  _LostCommit(Session source)
    : super(server: source.server, enableLogging: false, endpoint: 'Test') {
    updateAuthenticated(source.authenticated);
  }

  var _lost = false;

  @override
  Database get db {
    final real = super.db;
    if (_lost) return real;
    _lost = true;
    return _LosingDatabase(real);
  }
}

final class _LosingDatabase implements Database {
  _LosingDatabase(this._real);

  final Database _real;

  @override
  Future<R> transaction<R>(
    Future<R> Function(Transaction) action, {
    TransactionSettings? settings,
  }) async {
    await _real.transaction(action, settings: settings);
    throw TimeoutException('The answer to the commit was lost.');
  }

  @override
  Object? noSuchMethod(Invocation invocation) =>
      throw StateError('Only the transaction is wrapped.');
}
