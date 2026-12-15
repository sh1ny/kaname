import 'dart:async';

import 'package:kaname_server/src/generated/protocol.dart';
import 'package:test/test.dart';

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
    other = await install.signIn(11);
    await install.db(
      (s) => s.db.unsafeExecute('''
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
  Future<Map<String, Object?>> check(String revision, {String? request}) =>
      edit(admin, 'groupCheck', {
        'request': request,
        'groupId': request == null ? '10' : null,
      }, revision: revision);
  test(
    'lost Add and Remove replies reconcile the exact role beyond page one',
    () async {
      await install.signIn(13);
      for (final role in GroupRole.values) {
        final group = role == GroupRole.administrator ? '1' : '10';
        final table = role == GroupRole.manager
            ? 'access_group_manager'
            : 'access_group_member';
        final start = 100 + role.index * 100;
        await install.db(
          (s) => s.db.unsafeExecute('''
        INSERT INTO member_account (id) SELECT i FROM generate_series($start,$start+50) i;
        INSERT INTO esi_identity (id,"accountId","characterId",owner,"characterName",blocked)
          SELECT i,i,i+1000,'fixture','A Person',false FROM generate_series($start,$start+50) i;
        UPDATE member_account SET "mainIdentityId"=id WHERE id BETWEEN $start AND $start+50;
        INSERT INTO $table ("groupId","accountId") SELECT $group,i FROM generate_series($start,$start+50) i;
      '''),
        );
        final selection = await install.selection(
          admin,
          13,
          group: group,
          role: role,
        );
        final revision = await install.revision(admin);
        await install.assignment(admin, selection, group: group, role: role);
        final checked = await install.assignment(
          admin,
          selection,
          group: group,
          role: role,
          check: true,
          version: revision,
        );
        expect(checked['inserted'], isNull);
        final person = checked['person']! as Map<String, Object?>;
        expect(person['portrait'], '13');
        final remove = person['remove']! as String;
        final before = checked['revision']! as String;
        await install.assignment(
          admin,
          remove,
          group: group,
          role: role,
          add: false,
          version: before,
        );
        final gone = await install.assignment(
          admin,
          remove,
          group: group,
          role: role,
          add: false,
          check: true,
          version: before,
        );
        expect(gone['status'], 'ok');
        expect(gone['person'], isNull);
      }
    },
  );
  test(
    'Check closes the revision before an overtaken command can commit',
    () async {
      final old = await install.revision(admin);
      final pending = Completer<void>();
      final delayed = pending.future.then(
        (_) => edit(admin, 'groupRename', {
          'groupId': '10',
          'label': 'Too late',
        }, revision: old),
      );
      final first = await check(old);
      pending.complete();
      expect(first['status'], 'ok');
      expect(first['groupId'], '10');
      expect(first['revision'], isNot(old));
      expect((await delayed)['issue'], 'stale');
      expect((await ten()).label, 'Ten');
      final closed = await check(
        first['revision']! as String,
        request: _request,
      );
      expect(closed['status'], 'ok');
      expect(closed['groupId'], isNull);
      expect(
        (await edit(admin, 'groupCreate', {
          'label': 'Late',
          'request': _request,
        }, revision: first['revision']! as String))['issue'],
        'stale',
      );
    },
  );
  test(
    'a second tab must reload rather than overwrite through an old revision',
    () async {
      final old = await install.revision(admin);
      final results = await Future.wait([
        for (final label in ['Left', 'Right'])
          edit(admin, 'groupRename', {
            'groupId': '10',
            'label': label,
          }, revision: old),
      ]);
      expect(
        results.map((r) => r['issue'] ?? r['status']),
        unorderedEquals(['ok', 'stale']),
      );
      final saved = await ten();
      expect(saved.label, results.first['status'] == 'ok' ? 'Left' : 'Right');
      expect(
        (await edit(admin, 'groupRename', {
          'groupId': '10',
          'label': 'Reloaded',
        }))['status'],
        'ok',
      );
      expect((await ten()).label, 'Reloaded');
    },
  );
  test(
    'an off-page creation survives restart, rename and name reuse',
    () async {
      final old = await install.revision(admin);
      final created = await edit(admin, 'groupCreate', {
        'label': 'Existing',
        'request': _request,
      }, revision: old);
      final id = created['groupId']! as String;
      await edit(other, 'groupRename', {'groupId': id, 'label': 'Zulu'});
      final reused = await edit(other, 'groupCreate', {
        'label': 'Existing',
        'request': _request,
      });
      expect(reused['groupId'], isNot(id));
      await install.db(
        (s) => s.db.unsafeExecute(
          "INSERT INTO access_group (id,label) SELECT i,'A '||i FROM generate_series(100,160) i",
        ),
      );
      await install.start();
      final checked = await check(old, request: _request);
      expect(checked['groupId'], id);
      expect(checked['revision'], created['revision']);
      final group = await install.asPilot(
        admin,
        (s) => install.endpoint.groupIndex(s, id, null),
      );
      expect(group.groups.single.label, 'Zulu');
    },
  );
  test(
    'checking rename, right and archive reads the current state without replay',
    () async {
      var old = await install.revision(admin);
      await edit(admin, 'groupRename', {'label': 'Changed', 'groupId': '10'});
      await edit(other, 'groupRename', {'label': 'Again', 'groupId': '10'});
      expect((await check(old))['groupId'], '10');
      expect((await ten()).label, 'Again');
      old = await install.revision(admin);
      await edit(admin, 'groupRight', {
        'right': _grant,
        'enabled': true,
        'groupId': '10',
      });
      await edit(other, 'groupRight', {
        'right': _grant,
        'enabled': false,
        'groupId': '10',
      });
      expect((await check(old))['groupId'], '10');
      expect((await ten()).grants, ['older.right']);
      old = await install.revision(admin);
      await edit(admin, 'groupArchive', {'groupId': '10'});
      expect((await check(old))['groupId'], isNull);
      await install.db(
        (s) => s.db.unsafeExecute(
          'ALTER TABLE access_group_session RENAME TO inaccessible',
        ),
      );
      try {
        expect((await check(old))['status'], 'unavailable');
      } finally {
        await install.db(
          (s) => s.db.unsafeExecute(
            'ALTER TABLE inaccessible RENAME TO access_group_session',
          ),
        );
      }
    },
  );
}
