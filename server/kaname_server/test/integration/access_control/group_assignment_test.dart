import 'package:kaname_server/src/generated/protocol.dart';
import 'package:test/test.dart';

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
  late AccessPilot target;
  setUp(() async {
    target = await install.signIn(13);
  });
  Future<void> sql(String command) =>
      install.db((s) => s.db.unsafeExecute(command));
  Future<List<GroupPerson>> members(AccessPilot actor) async =>
      (await install.asPilot(
        actor,
        (s) => install.endpoint.groupPeople(s, '10', GroupRole.member, null),
      )).people;
  test('an invalid choice or protected grant changes no assignment', () async {
    final ref = await install.selection(admin, 13);
    final tab = await install.signIn(11);
    for (final response in [
      await install.assignment(tab, ref),
      await install.assignment(admin, '42'),
      await install.assignment(admin, ref, group: '20'),
      await install.assignment(admin, ref, role: GroupRole.manager),
      await install.assignment(admin, ref, add: false),
      await install.assignment(admin, ref.substring(1)),
    ]) {
      expect(response['status'], 'invalid');
      expect(response['person'], isNull);
    }
    expect(
      (await install.asPilot(
        admin,
        (s) => install.endpoint.groupRight(s, '10', 'access.admin', true, '0'),
      )).status,
      AccessStatus.invalid,
    );
    expect(await install.assignments('10'), 1);
    expect(await install.assignments('20'), 0);
  });
  test('adding by alt binds its identity but gives access to the account', () async {
    expect(await install.link(target, 14), isTrue);
    final alt = await install.signIn(14);
    final ref = await install.selection(manager, 14, admin: false);
    await sql(
      'INSERT INTO access_group_grant ("groupId","capabilityId") VALUES(10,\'static-data.admin\')',
    );
    final added = await install.assignment(manager, ref, admin: false);
    expect(added['inserted'], true);
    final summary = added['group'] as Map<String, Object?>?;
    expect(summary?['memberCount'], 1);
    expect(summary, isNot(contains('grants')));
    expect(summary, isNot(contains('managerCount')));
    expect(summary, isNot(contains('activeAdmins')));
    expect((await members(manager)).single.name, 'Pilot 14');
    expect((await members(admin)).single.name, 'Pilot 13');
    for (final who in [target, alt]) {
      expect(
        (await install.summary(who)).capabilityIds,
        contains('static-data.admin'),
      );
    }
    await sql(
      'UPDATE member_account SET "mainIdentityId"=(SELECT id FROM esi_identity WHERE "characterId"=14) WHERE id=${target.account}',
    );
    expect((await members(manager)).single.account, isNull);
    expect((await members(admin)).single.name, 'Pilot 14');
    final own = await install.selection(manager, 12, admin: false);
    expect(
      (await install.assignment(manager, own, admin: false))['inserted'],
      true,
    );
    expect(
      (await install.summary(manager)).capabilityIds,
      contains('static-data.admin'),
    );
  });
  test(
    'a transferred detached renamed or reattached match cannot authorize Add',
    () async {
      for (final i in [14, 15, 16]) {
        expect(await install.link(target, i), isTrue);
        final ref = await install.selection(admin, i);
        if (i == 14) {
          await install.signIn(i, owner: 'transfer');
        }
        if (i == 15) {
          await sql(
            'UPDATE esi_identity SET "characterName"=\'New Name\' WHERE "characterId"=15',
          );
        }
        if (i == 16) {
          await sql(
            'UPDATE esi_identity SET "accountId"=NULL,"authorityRevision"="authorityRevision"+1 WHERE "characterId"=16',
          );
          expect((await install.assignment(admin, ref))['issue'], 'moved');
          expect(await install.link(target, 16), isTrue);
        }
        expect((await install.assignment(admin, ref))['issue'], 'moved');
      }
      expect(await members(admin), isEmpty);
    },
  );
  test('an intervening second exact match prevents Add before membership disclosure', () async {
    final ref = await install.selection(manager, 13, admin: false);
    await sql(
      'UPDATE esi_identity SET "characterName"=\'PILOT 13\' WHERE "characterId"=12',
    );
    await sql(
      'INSERT INTO access_group_member ("groupId","accountId") VALUES (10,${manager.account})',
    );
    final refused = await install.assignment(manager, ref, admin: false);
    expect(refused['issue'], 'ambiguous');
    expect(refused['person'], isNull);
    expect((await members(admin)).single.name, 'PILOT 13');
  });
  for (final issue in ['moved', 'ambiguous']) {
    test(
      'Check closes a lost Add without offering an invalid choice: $issue',
      () async {
        final choice = await install.selection(manager, 13, admin: false);
        final revision = await install.revision(manager);
        if (issue == 'moved') {
          await install.signIn(13, owner: 'transfer');
        } else {
          await sql(
            'UPDATE esi_identity SET "characterName"=\'Pilot 13\' WHERE "characterId"=12',
          );
        }
        final answer = await install.assignment(
          manager,
          choice,
          admin: false,
          check: true,
          version: revision,
        );
        expect(answer['issue'], issue);
        expect(answer['person'], isNull);
        expect(answer['revision'], isNot(revision));
        expect(
          (await install.assignment(
            manager,
            choice,
            admin: false,
            version: revision,
          ))['issue'],
          'stale',
        );
        expect(await members(manager), isEmpty);
      },
    );
  }
  for (final change in [
    'transfer',
    'unlink',
    'rename',
    'ambiguity',
    'ended session',
  ]) {
    test('a waiting Add rechecks $change after preflight', () async {
      expect(await install.link(target, 14), isTrue);
      final ref = await install.selection(manager, 14, admin: false);
      final version = await install.revision(manager);
      final answer = await install.asPilot(manager, (s) async {
        final observed = ObservedDatabaseSession(
          s,
          transactionNumber: 2,
          beforeTransaction: () async {
            switch (change) {
              case 'transfer':
                await install.signIn(14, owner: 'moved');
              case 'unlink':
                await sql(
                  'UPDATE esi_identity SET "accountId"=NULL,"authorityRevision"="authorityRevision"+1 WHERE "characterId"=14',
                );
              case 'rename':
                await sql(
                  "UPDATE esi_identity SET \"characterName\"='Changed' WHERE \"characterId\"=14",
                );
              case 'ambiguity':
                await sql(
                  "UPDATE esi_identity SET \"characterName\"='Pilot 14' WHERE \"characterId\"=12",
                );
              case 'ended session':
                await sql(
                  'DELETE FROM esi_session WHERE id=${manager.auth.authId}',
                );
            }
          },
        );
        try {
          return await install.endpoint.groupAssignment(
            observed,
            '10',
            GroupRole.member,
            false,
            true,
            ref,
            version,
          );
        } finally {
          await observed.close();
        }
      });
      if (change == 'ended session') {
        expect(answer.status, AccessStatus.denied);
      } else {
        expect(
          answer.issue,
          change == 'ambiguity' ? GroupIssue.ambiguous : GroupIssue.moved,
        );
      }
      expect(await members(admin), isEmpty);
    });
  }
  test('transfer after Add cannot retarget Undo to the new account', () async {
    expect(await install.link(target, 14), isTrue);
    final ref = await install.selection(manager, 14, admin: false);
    final created = await install.assignment(manager, ref, admin: false);
    final remove =
        (created['person']! as Map<String, Object?>)['remove']! as String;
    await install.signIn(14, owner: 'changed');
    expect((await members(manager)).single.name, isNull);
    expect(
      (await install.assignment(
        manager,
        remove,
        admin: false,
        add: false,
      ))['status'],
      'ok',
    );
    expect(await members(admin), isEmpty);
  });
  test('the winning insert owns provenance and its Undo cannot remove a replacement', () async {
    expect(await install.link(target, 14), isTrue);
    final a = await install.selection(admin, 13);
    final b = await install.selection(manager, 14, admin: false);
    final replies = await Future.wait([
      install.assignment(admin, a),
      install.assignment(manager, b, admin: false),
    ]);
    expect(replies.map((r) => r['inserted']), unorderedEquals([true, false]));
    final adminWon = replies.first['inserted'] == true;
    expect((await members(manager)).single.portrait, adminWon ? '13' : '14');
    final winner = replies.singleWhere((r) => r['inserted'] == true);
    final remove =
        (winner['person']! as Map<String, Object?>)['remove']! as String;
    final actor = adminWon ? admin : manager;
    expect(
      (await install.assignment(
        actor,
        remove,
        admin: adminWon,
        add: false,
      ))['status'],
      'ok',
    );
    expect((await install.assignment(admin, a))['inserted'], true);
    expect(
      (await install.assignment(
        actor,
        remove,
        admin: adminWon,
        add: false,
      ))['issue'],
      'replaced',
    );
    expect((await members(manager)).single.name, 'Pilot 13');
  });
}
