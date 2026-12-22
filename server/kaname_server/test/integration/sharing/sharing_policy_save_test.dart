import 'dart:async';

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
  }) => f.db((s) async {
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
      final row = await AccessGroupRow.db.insertRow(
        s,
        AccessGroupRow(label: 'Administrators', systemKey: 'administrators'),
      );
      return row.id!;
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
