import 'dart:async';

import 'package:kaname_server/src/generated/protocol.dart';
import 'package:serverpod/serverpod.dart' show QueryParameters;
import 'package:test/test.dart';

import '../support/observed_database_session.dart';
import '../support/scratch_database.dart';
import 'access_test_install.dart';

void main() {
  late AccessTestInstall install;
  late AccessPilot admin;
  setUpAll(() async {
    install = AccessTestInstall(await ScratchDatabase.create());
    await install.start();
  });
  setUp(() async {
    await install.reset();
    admin = await install.signIn(11);
  });
  tearDownAll(() async {
    await install.stop();
    await install.database.drop();
  });

  Future<void> seed() => install.db((s) async {
    await s.db.unsafeExecute('''
      INSERT INTO access_group (id,label) VALUES
        (10,'Zulu'),(11,'Alpha'),(12,'ALPHA');
      INSERT INTO member_account (id) SELECT i FROM generate_series(100,151) i;
      INSERT INTO esi_identity (id,"accountId","characterId",owner,"characterName",blocked)
        SELECT i,i,i+1000,'fixture','Same',false FROM generate_series(100,150) i;
      UPDATE member_account SET "mainIdentityId"=id WHERE id BETWEEN 100 AND 150;
      INSERT INTO access_group_member ("groupId","accountId","addedIdentityId")
        SELECT 10,i,i FROM generate_series(100,150) i ORDER BY i;
      INSERT INTO access_group_member ("groupId","accountId") VALUES (10,151),(11,100);
      INSERT INTO access_group_manager ("groupId","accountId") VALUES (10,100);
    ''');
  });

  Future<Map<String, Object?>> index(AccessPilot who, {String? group}) =>
      install.rpc(who, 'groupIndex', {'groupId': group, 'after': null});
  Future<Map<String, Object?>> people(
    AccessPilot who, {
    String group = '10',
    String role = 'member',
    String? after,
  }) => install.rpc(who, 'groupPeople', {
    'groupId': group,
    'role': role,
    'after': after,
  });
  test('a successful summary advertises the same role as empty and populated pages', () async {
    await seed();
    expect((await install.rpc(admin, 'summary', {}))['groupProtocol'], 1);
    expect((await index(admin))['admin'], isTrue);
    expect((await people(admin, group: '12'))['admin'], isTrue);
  });
  List<Map<String, Object?>> items(
    Map<String, Object?> reply, [
    String key = 'people',
  ]) => (reply[key]! as List<Object?>).cast<Map<String, Object?>>();

  test(
    'stable cursors cover protected ordinary named and unnamed rows once',
    () async {
      await seed();
      final list = items(await index(admin), 'groups');
      expect(list.map((g) => g['id']), ['1', '11', '12', '10']);
      expect(list.map((g) => g['memberCount']), [1, 1, 0, 52]);
      final first = await people(admin);
      expect(items(first), hasLength(50));
      final last = await people(admin, after: first['next']! as String);
      expect(items(last).map((p) => p['name']), ['Same', null]);
      expect(items(last).first['portrait'], '1150');
      expect(last['next'], isNull);
    },
  );

  test(
    'a removed assignment or archived group cannot silently end a continuation',
    () async {
      await seed();
      await install.db(
        (s) => s.db.unsafeExecute('''
      INSERT INTO access_group (id,label) SELECT i,'Test ' || i FROM generate_series(100,151) i;
    '''),
      );
      final groups = await index(admin);
      final afterGroup = items(groups, 'groups').last['id']! as String;
      final afterPerson = (await people(admin))['next']! as String;
      await install.db(
        (s) => s.db.unsafeExecute('''
      DELETE FROM access_group_member WHERE "groupId"=10 AND "accountId"=149;
      UPDATE access_group SET "archivedAt"=now() WHERE id=$afterGroup;
    '''),
      );
      expect((await people(admin, after: afterPerson))['status'], 'invalid');
      final more = await install.rpc(admin, 'groupIndex', {
        'groupId': null,
        'after': groups['next'],
      });
      expect(more['status'], 'invalid');
      expect((await people(admin))['next'], isNotNull);
      expect((await index(admin))['next'], isNotNull);
    },
  );
  test('admin replies contain only the selected role and permitted account details', () async {
    await seed();
    await install.signIn(11);
    final protected = items(await index(admin, group: '1'), 'groups').single;
    expect(protected['activeAdmins'], 1);
    final me = items(await people(admin, group: '1', role: 'administrator'))
        .single;
    expect(me['own'], true);
    expect(me['name'], 'Pilot 11');
    final managers = items(await people(admin, role: 'manager'));
    expect(managers.single['name'], 'Same');
    expect(managers.single['account'], containsPair('eligible', true));
    expect((await people(admin, group: '1'))['status'], 'invalid');
  });

  test(
    'assignment state never widens the viewer roster or returns affiliations',
    () async {
      await install.start(
        environment: {
          'KANAME_ORG_TREE': 'corporation:40',
          'KANAME_MEMBER_STATE_RULES': 'tree=member',
        },
      );
      await seed();
      await install.db(
        (s) => s.db.unsafeExecute('''
        INSERT INTO character_affiliation
          ("identityId","corporationId","observedAt","lookupOrder")
          VALUES (100,40,@now,1)
      ''', parameters: QueryParameters.named({'now': install.now})),
      );
      final list = items(await people(admin));
      final person = list.first;
      expect(person['account'], {
        '__className__': 'GroupAccount',
        'state': MemberState.member.name,
        'eligible': true,
      });
      expect(list[1]['account'], containsPair('state', MemberState.none.name));
      expect(
        person.keys,
        unorderedEquals([
          '__className__',
          'key',
          'own',
          'name',
          'portrait',
          'account',
          'position',
          'equalNames',
          'remove',
        ]),
      );
      expect(person['remove'], isA<String>());
    },
  );

  test('a delegated detail omits managers even when several manage the group', () async {
    final delegate = await install.signIn(12);
    await seed();
    await install.db(
      (s) => s.db.unsafeExecute(
        'INSERT INTO access_group_manager ("groupId","accountId") VALUES (10,${delegate.account})',
      ),
    );
    final ordinary = items(await index(admin, group: '10'), 'groups').single;
    expect(ordinary['managerCount'], 2);
    expect(ordinary['memberCount'], 52);
    final limited = items(await index(delegate, group: '10'), 'groups').single;
    expect(
      limited.keys,
      unorderedEquals([
        '__className__',
        'label',
        'id',
        'isProtected',
        'memberCount',
      ]),
    );
    expect(limited['memberCount'], 52);
    expect((await people(delegate, role: 'manager'))['status'], 'denied');
  });
  test(
    'manager projection never substitutes a main or explains a missing name',
    () async {
      final delegate = await install.signIn(12);
      final target = await install.signIn(13);
      expect(await install.link(target, 14), isTrue);
      await install.db(
        (s) => s.db.unsafeExecute('''
      INSERT INTO access_group (id,label) VALUES (10,'Visible'),(11,'Hidden');
      INSERT INTO access_group_manager ("groupId","accountId") VALUES (10,${delegate.account});
      INSERT INTO access_group_member ("groupId","accountId","addedIdentityId")
        SELECT 10,"accountId",id FROM esi_identity WHERE "characterId"=14;
    '''),
      );
      expect((await index(delegate))['admin'], isFalse);
      expect((await people(delegate))['admin'], isFalse);
      final visible = items(await index(delegate), 'groups').single;
      expect(visible['label'], 'Visible');
      expect(visible['memberCount'], 1);
      expect(
        visible.keys,
        isNot(contains(anyOf('grants', 'managerCount', 'activeAdmins'))),
      );
      final person = items(await people(delegate)).single;
      expect(person['name'], 'Pilot 14');
      expect(person['portrait'], '14');
      expect(
        person.keys,
        unorderedEquals([
          '__className__',
          'key',
          'name',
          'portrait',
          'own',
          'remove',
        ]),
      );
      await install.signIn(14, owner: 'moved');
      final missing = items(await people(delegate)).single;
      expect(
        missing.keys,
        unorderedEquals(['__className__', 'key', 'own', 'remove']),
      );
      expect(missing['key'], person['key']);
      expect(items(await people(admin)).single['name'], 'Pilot 13');
    },
  );

  test(
    'same-name positions count only the authorized list before paging',
    () async {
      await seed();
      final first = await people(admin);
      expect(items(first).first['position'], 1);
      expect(items(first).first['equalNames'], 51);
      final last = items(await people(admin, after: first['next']! as String));
      expect(last.first['position'], 51);
      expect(last.last['equalNames'], isNull);
      expect(
        items(await people(admin, group: '11')).single['equalNames'],
        isNull,
      );
    },
  );

  test(
    'cross-group and stale reads reveal nothing even with a valid old cursor',
    () async {
      final delegate = await install.signIn(12);
      await seed();
      await install.db(
        (s) => s.db.unsafeExecute('''
      INSERT INTO access_group_manager ("groupId","accountId") VALUES (10,${delegate.account});
    '''),
      );
      final cursor = (await people(delegate))['next']! as String;
      // The delegate still has a live grant, just not for either target.
      for (final group in ['11', '99']) {
        final page = await people(delegate, group: group);
        expect(page['status'], 'denied');
        expect(items(page), isEmpty);
        final matches = await install.search(
          delegate,
          'Same',
          group: group,
          admin: false,
        );
        expect(matches['status'], 'denied');
        expect(matches['matches'], isEmpty);
        expect(matches['ambiguous'], isNot(true));
      }
      expect((await people(admin, after: cursor))['status'], 'invalid');
      final own = (await people(admin))['next']! as String;
      expect(
        (await people(admin, after: own, group: '11'))['status'],
        'invalid',
      );
      expect(
        (await people(admin, after: own, role: 'manager'))['status'],
        'invalid',
      );
      await install.db(
        (s) => s.db.unsafeExecute(
          'UPDATE access_group SET "archivedAt"=@now WHERE id=10',
          parameters: QueryParameters.named({'now': install.now}),
        ),
      );
      for (final group in ['10', '11', '99']) {
        final reply = await people(delegate, group: group, after: cursor);
        expect(reply['status'], 'denied');
        expect(items(reply), isEmpty);
      }
    },
  );

  test('two first reads share one usable session context across concurrent commits', () async {
    await install.db(
      (s) => s.db.unsafeExecute('''
      INSERT INTO access_group (label)
      SELECT 'Test ' || lpad(i::text,2,'0') FROM generate_series(1,50) i
    '''),
    );
    final both = Completer<void>();
    var started = 0;
    Future<String> first() => install.asPilot(admin, (s) async {
      final probe = ObservedDatabaseSession(
        s,
        afterBegin: (_) async {
          if (++started == 2) both.complete();
          await both.future;
        },
      );
      try {
        final page = await install.endpoint.groupIndex(probe, null, null);
        expect(page.status, AccessStatus.ok);
        return page.next!;
      } finally {
        await probe.close();
      }
    });
    final cursors = await Future.wait([first(), first()]);
    expect(cursors.first, isNot(cursors.last));
    final other = await install.signIn(11);
    await install.start();
    Future<AccessGroupPage> read(AccessPilot viewer, String cursor) => install
        .asPilot(viewer, (s) => install.endpoint.groupIndex(s, null, cursor));
    for (final cursor in cursors) {
      expect(cursor.length, lessThan(1024));
      expect((await read(admin, cursor)).groups.single.label, 'Test 50');
      expect((await read(other, cursor)).status, AccessStatus.invalid);
      final flipped =
          '${cursor.startsWith('A') ? 'B' : 'A'}${cursor.substring(1)}';
      expect((await read(admin, flipped)).status, AccessStatus.invalid);
    }
    expect((await read(admin, 'x' * 1025)).status, AccessStatus.invalid);
    await install.db((s) async {
      await s.db.unsafeExecute('DELETE FROM esi_session');
      expect(await GroupSessionRow.db.count(s), 0);
    });
    expect((await read(admin, cursors.first)).status, AccessStatus.denied);
  }, timeout: const Timeout(Duration(minutes: 3)));
}
