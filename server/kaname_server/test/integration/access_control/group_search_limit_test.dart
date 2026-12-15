import 'dart:async';

import 'package:kaname_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../support/observe_postgres_lock.dart';
import '../support/observed_database_session.dart';
import '../support/scratch_database.dart';
import 'access_test_install.dart';

void main() {
  late AccessTestInstall install;
  late AccessPilot admin, manager;
  setUpAll(() async {
    install = AccessTestInstall(await ScratchDatabase.create());
    await install.start();
  });
  tearDownAll(() async {
    await install.stop();
    await install.database.drop();
  });
  setUp(() async {
    await install.reset();
    admin = await install.signIn(11);
    manager = await install.signIn(12);
    await install.db(
      (s) => s.db.unsafeExecute('''
      INSERT INTO access_group (id,label) VALUES (10,'Ten'),(20,'Twenty');
      INSERT INTO access_group_manager ("groupId","accountId") VALUES (10,${manager.account});
    '''),
    );
  });
  Future<List<int>> charges(AccessPilot who) => install.db(
    (s) async =>
        (await GroupSearchWindowRow.db.findFirstRow(
          s,
          where: (t) => t.accountId.equals(int.parse(who.account)),
        ))?.admitted ??
        [],
  );

  test('a search allowance neither survives nor prevents absorption', () async {
    expect(
      (await install.search(manager, 'Pilot 11', admin: false))['status'],
      'ok',
    );
    expect(await charges(manager), hasLength(1));
    await install.db(
      (s) => s.db.unsafeExecute('DELETE FROM access_group_manager'),
    );
    expect(await install.link(admin, 12), isTrue);
    expect(await charges(manager), isEmpty);
    expect(await charges(admin), isEmpty);
  });

  test('a barrier at the thirtieth slot admits one device until the rolling boundary', () async {
    final other = await install.signIn(11);
    final start = install.now;
    final search = install.search;
    expect((await search(admin, 'missing'))['status'], 'ok');
    install.now = start.add(const Duration(seconds: 1));
    for (var i = 1; i < 29; i++) {
      expect((await search(other, 'absent'))['status'], 'ok');
    }
    final charged = Completer<int>();
    final release = Completer<void>();
    Future<GroupSearch> race(AccessPilot who, String group) =>
        install.asPilot(who, (s) async {
          late int pid;
          final first = group == '10';
          final observed = ObservedDatabaseSession(
            s,
            transactionNumber: 2, // After preparing the session references.
            afterBegin: first
                ? (tx) async {
                    final rows = await s.db.unsafeQuery(
                      'SELECT pg_backend_pid()',
                      transaction: tx,
                    );
                    pid = rows.single.single as int;
                  }
                : null,
            beforeCommit: first
                ? () {
                    charged.complete(pid);
                    return release.future;
                  }
                : null,
            unboundedFirstLock: !first,
          );
          try {
            return await install.endpoint.groupSearch(
              observed,
              group,
              GroupRole.member,
              true,
              'Pilot',
            );
          } finally {
            await observed.close();
          }
        });

    final first = race(admin, '10');
    late Future<GroupSearch> second;
    try {
      final holder = await Future.any([
        charged.future,
        first.then((_) => fail('First lookup settled before charging')),
      ]);
      second = withPostgresWaitBarrier(() => race(other, '20'));
      await install.db((s) => observePostgresLock(s, holder, second));
    } finally {
      release.complete();
      expect((await first).matches, isNotEmpty);
    }
    expect((await second).limited, true);
    expect((await second).matches, isEmpty);
    expect((await search(manager, 'Pilot 11', admin: false))['status'], 'ok');
    expect(await charges(admin), [
      start.microsecondsSinceEpoch,
      ...List.filled(29, install.now.microsecondsSinceEpoch),
    ]);
    install.now = start.add(const Duration(seconds: 59, microseconds: 999999));
    final blocked = await install.asPilot(other, (s) async {
      final observed = ObservedDatabaseSession(
        s,
        transactionNumber: 3,
        beforeTransaction: () async =>
            fail('A limited request started a search'),
      );
      try {
        return await install.endpoint.groupSearch(
          observed,
          '10',
          GroupRole.member,
          true,
          'Pilot',
        );
      } finally {
        await observed.close();
      }
    });
    expect(blocked.limited, true);
    install.now = start.add(const Duration(minutes: 1));
    expect((await search(other, 'Pilot'))['status'], 'ok');
    expect((await search(admin, 'Pilot'))['limited'], true);
    await install.db(install.sso.prune);
    expect(await charges(admin), hasLength(30));
    install.now = install.now.add(const Duration(minutes: 1));
    await install.db(install.sso.prune);
    expect(await charges(admin), isEmpty);
    expect(await charges(manager), isEmpty);
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('changing roles groups or server processes cannot buy more searches', () async {
    await install.db(
      (s) => s.db.unsafeExecute(
        'UPDATE esi_identity SET "characterName"=\'Twins\'',
      ),
    );
    for (var i = 0; i < 30; i++) {
      final reply = await install.search(manager, 'Twins', admin: false);
      expect(reply['ambiguous'], true);
    }
    final denied = await install.search(manager, 'Twins', admin: false);
    expect(denied['limited'], true);
    expect(denied['matches'], isEmpty);
    expect(denied['ambiguous'], isNot(true));
    await install.db(
      (s) => s.db.unsafeExecute(
        'INSERT INTO access_group_member ("groupId","accountId") VALUES (1,${manager.account})',
      ),
    );
    await install.start();
    final who = await install.signIn(12);
    final limited = await install.search(
      who,
      'Twins',
      group: '20',
      role: 'manager',
    );
    expect(limited['limited'], true);
    expect(limited['matches'], isEmpty);
    expect(await charges(who), hasLength(30));
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('a revoked delegation after charging consumes the slot but releases nothing', () async {
    final reply = await install.asPilot(manager, (s) async {
      final observed = ObservedDatabaseSession(
        s,
        transactionNumber: 3,
        beforeTransaction: () async {
          expect(await charges(manager), hasLength(1));
          await install.db(
            (other) =>
                other.db.unsafeExecute('DELETE FROM access_group_manager'),
          );
        },
      );
      try {
        return await install.endpoint.groupSearch(
          observed,
          '10',
          GroupRole.member,
          false,
          'Pilot 11',
        );
      } finally {
        await observed.close();
      }
    });
    expect(reply.status, AccessStatus.denied);
    expect(reply.matches, isEmpty);
    expect(await charges(manager), hasLength(1));
  });

  test(
    'a failed admission cannot read names or queue a later lookup',
    () async {
      Future<void> ddl(String sql) =>
          install.db((s) => s.db.unsafeExecute(sql));
      await ddl(
        'ALTER TABLE access_group_search_window RENAME TO inaccessible',
      );
      try {
        final reply = await install.search(manager, 'Pilot 11', admin: false);
        expect(reply['status'], 'unavailable');
        expect(reply['matches'], isEmpty);
      } finally {
        await ddl(
          'ALTER TABLE inaccessible RENAME TO access_group_search_window',
        );
      }
      expect(await charges(manager), isEmpty);
      expect(
        (await install.search(
          manager,
          'Pilot 11',
          group: '20',
          admin: false,
        ))['status'],
        'denied',
      );
      expect(
        (await install.search(
          manager,
          'Pilot 11',
          role: 'manager',
          admin: false,
        ))['status'],
        'denied',
      );
      expect(await charges(manager), isEmpty);
    },
  );
}
