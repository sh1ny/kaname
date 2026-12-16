import 'package:kaname_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../support/observed_database_session.dart';
import '../support/scratch_database.dart';
import 'access_test_install.dart';

const _grant = 'static-data.admin';
const _request = 'abcdef0123456789abcdef0123456789';

void main() {
  late AccessTestInstall install;
  late AccessPilot admin, other;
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
    other = await install.signIn(12);
    await install.db(
      (s) => s.db.unsafeExecute('''
      INSERT INTO access_group_member ("groupId","accountId") VALUES(1,${other.account});
      INSERT INTO access_group (id,label) VALUES (10,'Ten'),(20,'Twenty');
      INSERT INTO access_group_grant ("groupId","capabilityId") VALUES(10,'older.right');
    '''),
    );
  });
  Future<Map<String, Object?>> edit(
    AccessPilot who,
    String method,
    Map<String, Object?> args, {
    String? revision,
  }) async => install.rpc(who, method, {
    'revision': revision ?? await install.revision(who),
    ...args,
  });
  Future<AccessGroup> ten() async => (await install.asPilot(
    admin,
    (s) => install.endpoint.groupIndex(s, '10', null),
  )).groups.single;
  Future<Map<String, Object?>> create(String name) =>
      edit(admin, 'groupCreate', {'label': name, 'request': _request});
  Future<Map<String, Object?>> rename(String name, {String id = '10'}) =>
      edit(other, 'groupRename', {'label': name, 'groupId': id});
  Future<Map<String, Object?>> grant(
    bool value, {
    String id = '10',
    String right = _grant,
  }) => edit(admin, 'groupRight', {
    'groupId': id,
    'right': right,
    'enabled': value,
  });
  test(
    'the write receipt carries the authorized name and rights as committed',
    () async {
      final renamed = (await rename('Maps'))['group'] as Map<String, Object?>?;
      expect(renamed?['label'], 'Maps');
      final granted = (await grant(true))['group'] as Map<String, Object?>?;
      expect(granted?['grants'], unorderedEquals(['older.right', _grant]));
      expect(granted?['label'], 'Maps');
    },
  );
  for (final renameFirst in [true, false]) {
    test(
      'a waiting edit observes the committed ${renameFirst ? 'name' : 'right'}',
      () async {
        final answer = await install.asPilot(renameFirst ? admin : other, (
          s,
        ) async {
          final observed = ObservedDatabaseSession(
            s,
            transactionNumber: 2,
            beforeTransaction: () async {
              final first = await (renameFirst ? rename('Fresh') : grant(true));
              expect(first['status'], 'ok');
            },
          );
          try {
            return await (renameFirst
                ? install.endpoint.groupRight(observed, '10', _grant, true, '0')
                : install.endpoint.groupRename(observed, '10', 'Fresh', '0'));
          } finally {
            await observed.close();
          }
        });
        expect(answer.status, AccessStatus.ok);
        final row = await ten();
        expect(row.label, 'Fresh');
        expect(row.grants, unorderedEquals(['older.right', _grant]));
      },
    );
  }
  test('two opposite changes to the same grant serialize without erasing any other right', () async {
    final left = await install.asPilot(other, (s) async {
      final observed = ObservedDatabaseSession(
        s,
        transactionNumber: 2,
        beforeTransaction: () async {
          expect((await grant(true))['status'], 'ok');
          expect((await ten()).grants, contains(_grant));
        },
      );
      try {
        return await install.endpoint.groupRight(
          observed,
          '10',
          _grant,
          false,
          '0',
        );
      } finally {
        await observed.close();
      }
    });
    expect(left.status, AccessStatus.ok);
    expect((await ten()).grants, ['older.right']);
  });
  test('an archived name becomes available only at commit', () async {
    final archived = await install.asPilot(other, (s) async {
      final observed = ObservedDatabaseSession(
        s,
        transactionNumber: 2,
        beforeCommit: () async {
          expect((await create('TEN'))['issue'], 'taken');
          expect((await ten()).grants, ['older.right']);
        },
      );
      try {
        return await install.endpoint.groupArchive(observed, '10', '0');
      } finally {
        await observed.close();
      }
    });
    expect(archived.status, AccessStatus.ok);
    final created = await create('  Ten ');
    expect(created['status'], 'ok');
    final key = created['groupId']! as String;
    expect(key, isNot('10'));
    expect(await install.assignments(key), 0);
    final group = (await install.asPilot(
      admin,
      (s) => install.endpoint.groupIndex(s, key, null),
    )).groups.single;
    expect(group.label, 'Ten');
    expect(group.memberCount, 0);
    expect(group.grants, isEmpty);
  });
  test(
    'concurrent folded claims have one winner across create and rename',
    () async {
      final replies = await Future.wait([
        create(' New Name '),
        rename('NEW NAME'),
      ]);
      expect(
        replies.map((r) => r['issue'] ?? r['status']),
        unorderedEquals(['ok', 'taken']),
      );
      expect((await ten()).grants, ['older.right']);
      final result = await install.db(
        (s) => s.db.unsafeQuery(
          "SELECT count(*) FROM access_group WHERE lower(label)='new name'",
        ),
      );
      expect(result.single.single, 1);
    },
  );
  test(
    'legacy duplicates keep their keys and do not release the reserved name',
    () async {
      expect((await rename(' tEn '))['status'], 'ok');
      await install.db(
        (s) => s.db.unsafeExecute(
          "INSERT INTO access_group (id,label) VALUES (21,'TEN'),(22,'administrators')",
        ),
      );
      for (final label in ['Ten', 'ADMINISTRATORS']) {
        expect((await rename(label))['issue'], 'taken');
        expect((await create(label))['issue'], 'taken');
      }
      expect((await ten()).label, 'tEn');
      expect((await ten()).grants, ['older.right']);
      expect((await grant(true, id: '22'))['status'], 'ok');
      expect((await grant(true, id: '1'))['status'], 'invalid');
    },
  );
  test(
    'a simultaneous rename and grant preserve both changes and other rights',
    () async {
      final raced = await Future.wait([rename('Brand New'), grant(true)]);
      expect(raced.map((r) => r['status']), everyElement('ok'));
      expect((await ten()).label, 'Brand New');
      expect((await ten()).grants, unorderedEquals(['older.right', _grant]));
      expect((await grant(false))['status'], 'ok');
      expect((await ten()).grants, ['older.right']);
      expect((await ten()).label, 'Brand New');
    },
  );
  test(
    'invalid scalar lengths characters and forbidden edits leave no change',
    () async {
      for (final length in [1, 80]) {
        expect((await rename('𐐷' * length))['status'], 'ok');
      }
      for (final label in ['  ', '𐐷' * 81, 'before\x00after']) {
        expect((await rename(label))['status'], 'invalid');
      }
      for (final key in [
        'unknown',
        'access.admin',
        'access.group.membership',
      ]) {
        expect((await grant(true, right: key))['status'], 'invalid');
      }
      expect((await rename('Forbidden', id: '1'))['status'], 'invalid');
      expect(
        (await edit(admin, 'groupArchive', {'groupId': '1'}))['status'],
        'invalid',
      );
      expect((await ten()).label, '𐐷' * 80);
      expect((await ten()).grants, ['older.right']);
    },
  );
}
