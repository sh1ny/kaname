import 'dart:convert';

import 'package:kaname_server/src/esi/sso_handoff.dart';
import 'package:kaname_server/src/esi/sso_sessions.dart';
import 'package:kaname_server/src/generated/protocol.dart';
import 'package:serverpod/serverpod.dart';
import 'package:test/test.dart';

import '../support/scratch_database.dart';
import 'access_test_install.dart';

typedef _Json = Map<String, Object?>;

const _matchKeys = {
  'name',
  'portrait',
  'assigned',
  'selection',
  'main',
  'isMain',
  'state',
  'position',
  'equalNames',
};
const _personKeys = {
  'key',
  'own',
  'name',
  'portrait',
  'position',
  'equalNames',
  'account',
  'remove',
};

void main() {
  late AccessTestInstall install;
  late AccessPilot admin, manager, target;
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
    target = await install.signIn(13);
    await install.db(
      (s) => s.db.unsafeExecute('''
      INSERT INTO access_group (id,label) VALUES (10,'Ten'),(20,'Twenty');
      INSERT INTO access_group_manager ("groupId","accountId") VALUES (10,${manager.account});
    '''),
    );
  });
  Future<void> sql(String command) =>
      install.db((s) => s.db.unsafeExecute(command));
  Set<String> keys(Object? value) =>
      (value! as _Json).keys.toSet()..remove('__className__');
  List<_Json> list(Object? value) => [
    for (final item in value! as List<Object?>) item! as _Json,
  ];
  Future<List<GroupPerson>> members(AccessPilot actor) async =>
      (await install.asPilot(
        actor,
        (s) => install.endpoint.groupPeople(s, '10', GroupRole.member, null),
      )).people;

  test('administrator search fields', () async {
    await sql('''
      INSERT INTO member_account (id) SELECT i FROM generate_series(100,106) i;
      INSERT INTO esi_identity (id,"accountId","characterId",owner,"characterName",blocked)
        SELECT i,i,i+1000,'fixture','Zed Pilot '||i,false FROM generate_series(100,106) i;
      UPDATE member_account SET "mainIdentityId"=id WHERE id BETWEEN 100 AND 106;
      INSERT INTO character_affiliation ("identityId","corporationId","allianceId","observedAt","lookupOrder")
        SELECT i,98000042,99000042,now(),i FROM generate_series(100,106) i;
    ''');
    final reply = await install.search(admin, 'zed pil');
    expect(reply['status'], 'ok');
    expect(reply['more'], true);
    expect(
      keys(reply),
      everyElement(isIn({'status', 'matches', 'more', 'ambiguous', 'limited'})),
    );
    final matches = list(reply['matches']);
    expect(matches, hasLength(5));
    for (final match in matches) {
      expect(keys(match), everyElement(isIn(_matchKeys)));
      expect(
        keys(match),
        containsAll(['name', 'portrait', 'main', 'isMain', 'state']),
      );
      final shown = jsonEncode({...match}..remove('selection'));
      for (final leaked in ['98000042', '99000042', 'accountId']) {
        expect(shown, isNot(contains(leaked)));
      }
    }
  });

  test('manager search outside managed groups is denied', () async {
    final reply = await install.search(
      manager,
      'Pilot 13',
      admin: false,
      group: '20',
    );
    expect(reply['status'], 'denied');
    expect(list(reply['matches']), isEmpty);
  });

  test('member without a role gets no people', () async {
    final reply = await install.rpc(target, 'groupPeople', {
      'groupId': '10',
      'role': 'member',
      'after': null,
    });
    expect(reply['status'], 'denied');
    expect(list(reply['people']), isEmpty);
  });

  Future<_Json> managerAdds() async {
    final ref = await install.selection(manager, 13, admin: false);
    final added = await install.assignment(manager, ref, admin: false);
    expect(added['status'], 'ok');
    expect(added['inserted'], true);
    return added;
  }

  test('manager Add result holds only name, portrait and controls', () async {
    final person = (await managerAdds())['person']! as _Json;
    expect(keys(person), everyElement(isIn(_personKeys)));
    expect(keys(person), containsAll(['key', 'own', 'name', 'portrait']));
    expect(keys(person), isNot(contains('account')));
    expect(person['name'], 'Pilot 13');
    expect(person['portrait'], '13');
    expect(person['remove'], isA<String>());
  });

  test('rename receipt holds member and manager counts only', () async {
    final renamed = await install.rpc(admin, 'groupRename', {
      'groupId': '10',
      'label': 'Renamed',
      'revision': await install.revision(admin),
    });
    expect(renamed['status'], 'ok');
    final group = renamed['group']! as _Json;
    expect(group['label'], 'Renamed');
    expect(group['memberCount'], 0);
    expect(group['managerCount'], 1);
    expect(keys(group), isNot(contains('activeAdmins')));
    expect(
      keys(group),
      everyElement(
        isIn({
          'id',
          'label',
          'isProtected',
          'grants',
          'memberCount',
          'managerCount',
        }),
      ),
    );
  });

  test('protected group index holds member and active-admin counts', () async {
    final index = await install.rpc(admin, 'groupIndex', {
      'groupId': null,
      'after': null,
    });
    final groups = list(index['groups']);
    final protected = groups.singleWhere((g) => g['isProtected'] == true);
    expect(protected['memberCount'], 1);
    expect(protected['activeAdmins'], 1);
    expect(keys(protected), isNot(contains('managerCount')));
    final ordinary = groups.singleWhere((g) => g['id'] == '10');
    expect(ordinary['managerCount'], 1);
    expect(keys(ordinary), isNot(contains('activeAdmins')));
  });

  test('delegated Add receipt holds the member count only', () async {
    final group = (await managerAdds())['group']! as _Json;
    expect(group['memberCount'], 1);
    expect(keys(group), {'id', 'label', 'isProtected', 'memberCount'});
  });

  test('permission change between search and Check is invisible', () async {
    _Json shape(_Json reply) => {...reply}..remove('revision');
    final (:grants, :handoff) = install.writers();
    final writes = <String, Future<void> Function(Session, SsoViewer)>{
      'skills': (s, viewer) async =>
          expect(await grants.optIn(s, viewer, true), isTrue),
      'reading': (s, viewer) async => expect(
        await handoff.joinStandalone(
          s,
          viewer,
          'a' * 43,
          ssoDigest('${viewer.identity.characterId}:same-owner'),
        ),
        SsoHandoffStatus.released,
      ),
    };
    var character = 14;
    for (final (who, privileged) in [(admin, true), (manager, false)]) {
      for (final MapEntry(key: name, value: write) in writes.entries) {
        final selected = await install.signIn(++character);
        Future<int> authority() => install.db(
          (s) async => (await SsoIdentityRow.db.findFirstRow(
            s,
            where: (t) => t.characterId.equals(character),
          ))!.authorityRevision,
        );
        Future<_Json> check({required bool change}) async {
          final ref = await install.selection(
            who,
            character,
            admin: privileged,
          );
          final version = await install.revision(who);
          if (change) {
            final before = await authority();
            await install.db(
              (s) async =>
                  write(s, (await install.sso.viewer(s, selected.bearer))!),
            );
            expect(await authority(), before + 1, reason: name);
          }
          final reply = await install.assignment(
            who,
            ref,
            admin: privileged,
            check: true,
            version: version,
          );
          expect(reply['revision'], isNot(version));
          return reply;
        }

        final unchanged = await check(change: false);
        final changed = await check(change: true);
        expect(shape(changed), shape(unchanged), reason: name);
        expect(changed['issue'], isNull, reason: name);
      }
    }
  });

  test('leave and rejoin makes the selection moved', () async {
    expect(await install.link(target, 14), isTrue);
    final ref = await install.selection(manager, 14, admin: false);
    final version = await install.revision(manager);
    expect(await install.unlink(target, 14), MemberAccountStatus.unlinked);
    expect(await install.link(target, 14), isTrue);
    final checked = await install.assignment(
      manager,
      ref,
      admin: false,
      check: true,
      version: version,
    );
    expect(checked['issue'], 'moved');
    expect(checked['person'], isNull);
    final added = await install.assignment(manager, ref, admin: false);
    expect(added['issue'], 'moved');
    expect(await members(admin), isEmpty);
  });

  test(
    'pre-upgrade selection is refused and recovers only an existing assignment',
    () async {
      // The old format's revision field is never compared or shown, so any
      // value gives the same answers.
      final old = await install.legacySelection(
        manager,
        13,
        admin: false,
        revision: 999,
      );
      final matching = await install.legacySelection(manager, 13, admin: false);
      for (final reference in [old, matching]) {
        final added = await install.assignment(
          manager,
          reference,
          admin: false,
        );
        expect(added['issue'], 'moved');
        expect(added['person'], isNull);
        expect(await members(admin), isEmpty);
      }
      final noRow = await install.assignment(
        manager,
        old,
        admin: false,
        check: true,
      );
      expect(noRow['issue'], 'moved');
      expect(noRow['person'], isNull);
      // An Add that committed before the upgrade is still recovered.
      await sql('''
        INSERT INTO access_group_member ("groupId","accountId","addedIdentityId")
        SELECT 10,"accountId",id FROM esi_identity WHERE "characterId"=13
      ''');
      final found = await install.assignment(
        manager,
        old,
        admin: false,
        check: true,
      );
      expect(found['issue'], isNull);
      final person = found['person']! as _Json;
      expect(person['portrait'], '13');
      expect(person['remove'], isA<String>());
    },
  );

  test('delegated rename is denied with no group', () async {
    final denied = await install.rpc(manager, 'groupRename', {
      'groupId': '10',
      'label': 'Mine',
      'revision': await install.revision(manager),
    });
    expect(denied['status'], 'denied');
    expect(denied['group'], isNull);
    expect(denied['groupId'], isNull);
    final index = await install.rpc(admin, 'groupIndex', {
      'groupId': '10',
      'after': null,
    });
    expect(list(index['groups']).single['label'], 'Ten');
  });

  test('managed group of three shows its member count', () async {
    await sql('''
      INSERT INTO member_account (id) SELECT i FROM generate_series(100,102) i;
      INSERT INTO esi_identity (id,"accountId","characterId",owner,"characterName",blocked)
        SELECT i,i,i+1000,'fixture','Member '||i,false FROM generate_series(100,102) i;
      UPDATE member_account SET "mainIdentityId"=id WHERE id BETWEEN 100 AND 102;
      INSERT INTO access_group_member ("groupId","accountId")
        SELECT 10,i FROM generate_series(100,102) i;
    ''');
    final index = await install.rpc(manager, 'groupIndex', {
      'groupId': null,
      'after': null,
    });
    final group = list(index['groups']).single;
    expect(group['memberCount'], 3);
    expect(keys(group), {'id', 'label', 'isProtected', 'memberCount'});
  });
}
