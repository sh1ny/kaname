import 'dart:async';

import 'package:kaname_server/src/generated/protocol.dart';
import 'package:kaname_server/src/sharing/sharing_policy_store.dart';
import 'package:test/test.dart';

import '../support/character_fixture.dart';
import '../support/observe_postgres_lock.dart';

/// Every wait below is for an event; this only stops a hung test.
const _hang = Timeout(Duration(minutes: 10));

/// A value of the server setting, as an operator writes it.
String _setting(String level, {int revision = 37}) =>
    '{"revision":$revision,"enabledModules":["personalSkills"],'
    '"classes":{"characterSkills":"$level"}}';

void main() {
  late CharacterFixture f;
  late List<String> lines;

  setUp(() {
    f = CharacterFixture();
    lines = [];
  });

  /// A server's store that reads [setting] from its environment.
  SharingPolicyStore server(String? setting) =>
      SharingPolicyStore.fromEnvironment(
        {scopePolicySetting: ?setting},
        now: () => f.now,
        report: lines.add,
      );

  Future<List<SharingPolicyVersionRow>> versions() => f.use(
    (s) => SharingPolicyVersionRow.db.find(s, orderBy: (t) => t.version),
  );

  /// The Skills level of [version].
  SharingLevel level(SharingPolicyVersionRow version) => version.rules
      .singleWhere((rule) => rule.kind == SharingKind.skills)
      .level;

  test('a setting beside a saved version is ignored and logged once', () async {
    await f.start();
    await server(_setting('required')).importAtStart(f.pod.pod);
    expect(lines, [
      'sharing policy: $scopePolicySetting was copied to version 1 '
          'and can be removed',
    ]);
    for (final later in [
      _setting('required'),
      _setting('never', revision: 38),
    ]) {
      lines.clear();
      await server(later).importAtStart(f.pod.pod);
      expect(lines, [
        'sharing policy: version 1 is in use; '
            '$scopePolicySetting is ignored and can be removed',
      ]);
    }
    final only = (await versions()).single;
    expect(only.source, SharingPolicySource.imported);
    expect((only.esiRevision, level(only)), (37, SharingLevel.required));

    lines.clear();
    await server(null).importAtStart(f.pod.pod);
    expect(lines, isEmpty);
  });

  test(
    'a malformed setting saves nothing and its value is not logged',
    () async {
      await f.start();
      const secret = '{"revision":0,"note":"do-not-print"}';
      await server(secret).importAtStart(f.pod.pod);
      expect(await versions(), isEmpty);
      expect(lines.single, contains('$scopePolicySetting is invalid'));
      expect(lines.single, isNot(contains('do-not-print')));

      lines.clear();
      await server(null).importAtStart(f.pod.pod);
      expect(await versions(), isEmpty);
      expect(lines.single, contains('none exists'));
    },
  );

  test('a refused copy leaves the setting in charge and a later read copies '
      'it', () async {
    await f.start();
    await f.sql('''
      CREATE FUNCTION refuse_copy() RETURNS trigger LANGUAGE plpgsql AS
        \$\$ BEGIN RAISE EXCEPTION 'refused'; END \$\$;
    ''');
    await f.sql('''
      CREATE TRIGGER refuse_copy BEFORE INSERT ON sharing_policy_version
        FOR EACH ROW EXECUTE FUNCTION refuse_copy();
    ''');
    final store = server(_setting('required'));
    await store.importAtStart(f.pod.pod);
    expect(await versions(), isEmpty);
    expect(
      lines.single,
      allOf(contains('could not confirm'), contains('keep it set')),
    );

    await f.sql('DROP TRIGGER refuse_copy ON sharing_policy_version');
    lines.clear();
    final read = await f.use(
      (s) => s.db.transaction((tx) => store.ensureImported(s, tx)),
    );
    expect((read.imported, read.current?.version), (true, 1));
    expect((await versions()).single.esiRevision, 37);
  });

  test('two imports at once make one version 1', () async {
    await f.start();
    final first = server(_setting('required'));
    final second = server(_setting('required'));
    await withPostgresWaitBarrier(() async {
      late final Future<({SharingPolicyVersionRow? current, bool imported})>
      waiting;
      final won = await f.use(
        (s) => s.db.transaction((tx) async {
          final pid =
              (await s.db.unsafeQuery(
                    'SELECT pg_backend_pid()',
                    transaction: tx,
                  )).single.single!
                  as int;
          final done = await first.ensureImported(s, tx);
          waiting = f.use(
            (s) => s.db.transaction((tx) => second.ensureImported(s, tx)),
          );
          await f.use((s) => observePostgresLock(s, pid, waiting));
          return done;
        }),
      );
      final lost = await waiting;
      expect((won.imported, won.current?.version), (true, 1));
      expect((lost.imported, lost.current?.version), (false, 1));
    });
    expect(await versions(), hasLength(1));
  }, timeout: _hang);
}
