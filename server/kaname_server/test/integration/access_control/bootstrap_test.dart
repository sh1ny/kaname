import 'dart:async';

import 'package:kaname_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../support/observe_postgres_lock.dart';
import '../support/observed_database_session.dart';
import '../support/scratch_database.dart';
import 'access_test_install.dart';

const _hang = Timeout(Duration(minutes: 3));
const _admin = 'access.admin';

void main() {
  late AccessTestInstall install;

  Future<void> expectAdministrator(AccessPilot expected) async {
    final actual = await install.db((s) async {
      final groups = await AccessGroupRow.db.find(
        s,
        where: (t) => t.systemKey.equals('administrators'),
      );
      expect(groups, hasLength(1));
      final members = await AccessGroupMemberRow.db.find(
        s,
        where: (t) => t.groupId.equals(groups.single.id!),
      );
      return members.map((row) => row.accountId.toString()).toList();
    });
    expect(actual, [expected.account]);
  }

  Future<int> protectedCount() => install.db(
    (s) => AccessGroupRow.db.count(
      s,
      where: (t) => t.systemKey.equals('administrators'),
    ),
  );

  setUpAll(() async {
    install = AccessTestInstall(await ScratchDatabase.create());
  });
  tearDownAll(() => install.database.drop());
  setUp(() async {
    await install.start(bootstrap: {11, 12});
    addTearDown(install.stop);
    await install.reset();
  });

  test('Two listed signers race on an upgraded database', () async {
    final firstReady = Completer<int>();
    late int holder;
    final allowCommit = Completer<void>();
    final first = install.signIn(
      11,
      observe: (s) => ObservedDatabaseSession(
        s,
        afterBegin: (tx) async {
          final rows = await s.db.unsafeQuery(
            'SELECT pg_backend_pid()',
            transaction: tx,
          );
          holder = rows.single.single as int;
        },
        beforeCommit: () async {
          firstReady.complete(holder);
          await allowCommit.future;
        },
      ),
    );
    late Future<AccessPilot> second;
    try {
      final backend = await Future.any([
        firstReady.future,
        first.then((_) => fail('First sign-in settled before commit barrier')),
      ]);
      second = withPostgresWaitBarrier(
        () => install.signIn(
          12,
          observe: (s) => ObservedDatabaseSession(s, unboundedFirstLock: true),
        ),
      );
      await install.db(
        (s) => observePostgresLock(
          s,
          backend,
          second,
          queryPrefix: 'INSERT INTO access_group (',
        ),
      );
    } finally {
      allowCommit.complete();
    }
    final winner = await first;
    final other = await second;
    await expectAdministrator(winner);
    expect(
      (await install.summary(winner)).capabilityIds,
      containsAll([_admin, 'esi.call-log.totals', 'static-data.admin']),
    );
    expect((await install.summary(other)).capabilityIds, isEmpty);
  }, timeout: _hang);

  test('The first eligible sign-in rolls back', () async {
    await expectLater(
      install.signIn(
        11,
        observe: (s) => ObservedDatabaseSession(
          s,
          beforeCommit: () async =>
              throw const FormatException('fixture abort'),
        ),
      ),
      throwsFormatException,
    );
    expect(await protectedCount(), 0);
    expect(await install.db((s) => SsoSessionRow.db.count(s)), 0);
    final winner = await install.signIn(12);
    await expectAdministrator(winner);
  });

  test(
    'A known transferred character tries to claim the unused bootstrap',
    () async {
      await install.start(bootstrap: {});
      final previous = await install.signIn(11);
      await install.start(bootstrap: {11, 12});
      final transferred = await install.signIn(11, owner: 'new-owner');
      expect(transferred.account, isNot(previous.account));
      expect((await install.summary(transferred)).capabilityIds, isEmpty);
      expect(await protectedCount(), 0);
      final eligible = await install.signIn(12);
      await expectAdministrator(eligible);
    },
  );

  test('Configuration changes after bootstrap', () async {
    final winner = await install.signIn(11);
    await install.start(bootstrap: {12});
    final listed = await install.signIn(12);
    expect((await install.summary(winner)).capabilityIds, contains(_admin));
    expect((await install.summary(listed)).capabilityIds, isEmpty);
    await expectAdministrator(winner);
  });

  test(
    'an appointment needs an unblocked signer but not an active session',
    () async {
      final first = await install.signIn(11);
      final second = await install.signIn(12);
      const role = GroupRole.administrator;
      final ref = await install.selection(first, 12, group: '1', role: role);
      await install.db(
        (s) => s.db.unsafeExecute(
          'UPDATE esi_identity SET blocked=true WHERE "characterId"=12',
        ),
      );
      expect(
        (await install.assignment(first, ref, group: '1', role: role))['issue'],
        'ineligible',
      );
      await expectAdministrator(first);
      await install.db(
        (s) => s.db.unsafeExecute('''
      UPDATE esi_identity SET blocked=false WHERE "characterId"=12;
      DELETE FROM esi_session WHERE "accountId"=${second.account};
    '''),
      );
      expect(
        (await install.assignment(
          first,
          ref,
          group: '1',
          role: role,
        ))['status'],
        'ok',
      );
      final removal = await install.removal(first, 11, group: '1', role: role);
      await install.db(
        (s) => s.db.unsafeExecute(
          'UPDATE esi_identity SET blocked=true WHERE "characterId"=12',
        ),
      );
      expect(
        (await install.assignment(
          first,
          removal,
          group: '1',
          role: role,
          add: false,
        ))['status'],
        'lastAdministrator',
      );
      await install.db(
        (s) => s.db.unsafeExecute(
          'UPDATE esi_identity SET blocked=false WHERE "characterId"=12',
        ),
      );
      expect(
        (await install.assignment(
          first,
          removal,
          group: '1',
          role: role,
          add: false,
        ))['status'],
        'ok',
      );
      await expectAdministrator(second);
      expect((await install.summary(first)).managesGroups, false);
    },
  );

  test('a revoked session cannot appoint an administrator', () async {
    final first = await install.signIn(11);
    await install.signIn(12);
    const role = GroupRole.administrator;
    final ref = await install.selection(first, 12, group: '1', role: role);
    await install.db(
      (s) => s.db.unsafeExecute(
        'DELETE FROM esi_session WHERE id=${first.auth.authId}',
      ),
    );
    final refused = await install.assignment(
      first,
      ref,
      group: '1',
      role: role,
      version: '0',
    );
    expect(refused['status'], 'denied');
    await expectAdministrator(first);
  });
  test('Another administrator takes over', () async {
    final first = await install.signIn(11);
    final replacement = await install.signIn(12);
    expect(
      await install.assign(first, 11, add: false),
      AccessStatus.lastAdministrator,
    );
    expect(await install.assign(first, 12), AccessStatus.ok);
    expect(await install.assign(first, 11, add: false), AccessStatus.ok);
    expect(
      (await install.summary(replacement)).capabilityIds,
      contains(_admin),
    );
    expect((await install.summary(first)).capabilityIds, isEmpty);
    await expectAdministrator(replacement);
  });

  test('The last signing character transfers', () async {
    final admin = await install.signIn(11);
    final next = await install.signIn(11, owner: 'new-owner');
    final otherListed = await install.signIn(12);
    expect((await install.summary(admin)).status, AccessStatus.denied);
    expect((await install.summary(next)).capabilityIds, isEmpty);
    expect((await install.summary(otherListed)).capabilityIds, isEmpty);
    await expectAdministrator(admin);
  });

  test('Two administrators try to remove themselves', () async {
    final first = await install.signIn(11);
    final second = await install.signIn(12);
    expect(await install.assign(first, 12), AccessStatus.ok);
    const role = GroupRole.administrator;
    final removeFirst = await install.removal(
      first,
      11,
      group: '1',
      role: role,
    );
    final removeSecond = await install.removal(
      second,
      12,
      group: '1',
      role: role,
    );
    final firstRevision = await install.revision(first);
    final secondRevision = await install.revision(second);
    final locked = Completer<int>();
    final release = Completer<void>();
    final removing = install.asPilot(first, (s) async {
      late int backend;
      final observed = ObservedDatabaseSession(
        s,
        transactionNumber: 2, // The write, not preflight.
        afterBegin: (tx) async {
          final rows = await s.db.unsafeQuery(
            'SELECT pg_backend_pid()',
            transaction: tx,
          );
          backend = rows.single.single as int;
        },
        beforeCommit: () async {
          locked.complete(backend);
          await release.future;
        },
      );
      addTearDown(observed.close);
      return install.endpoint.groupAssignment(
        observed,
        '1',
        role,
        true,
        false,
        removeFirst,
        firstRevision,
      );
    });
    late final Future<AccessMutation> pending;
    try {
      final holder = await Future.any([
        locked.future,
        removing.then((r) => fail('First removal settled early: ${r.status}')),
      ]);
      pending = withPostgresWaitBarrier(
        () => install.asPilot(second, (s) async {
          final observed = ObservedDatabaseSession(
            s,
            afterAccountLock: (tx) async {
              // Only the whole-test hang guard applies to the intentional wait.
              await s.db.unsafeExecute(
                'SET LOCAL lock_timeout = 0',
                transaction: tx,
              );
              await s.db.unsafeExecute(
                'SET LOCAL statement_timeout = 0',
                transaction: tx,
              );
            },
          );
          addTearDown(observed.close);
          return install.endpoint.groupAssignment(
            observed,
            '1',
            role,
            true,
            false,
            removeSecond,
            secondRevision,
          );
        }),
      );
      await install.db((s) => observePostgresLock(s, holder, pending));
    } finally {
      release.complete();
      expect((await removing).status, AccessStatus.ok);
    }
    expect((await pending).status, AccessStatus.lastAdministrator);
    await expectAdministrator(second);
  }, timeout: _hang);

  test(
    'A replacement administrator loses its last signer before removal',
    () async {
      final first = await install.signIn(11);
      final second = await install.signIn(12);
      expect(await install.assign(first, 12), AccessStatus.ok);
      await install.signIn(12, owner: 'new-owner');
      expect(
        await install.assign(first, 11, add: false),
        AccessStatus.lastAdministrator,
      );
      expect((await install.summary(first)).capabilityIds, contains(_admin));
      expect((await install.summary(second)).status, AccessStatus.denied);
    },
  );
}
