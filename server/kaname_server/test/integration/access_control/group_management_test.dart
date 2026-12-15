import 'dart:async';

import 'package:kaname_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../support/observed_database_session.dart';
import '../support/scratch_database.dart';
import 'access_test_install.dart';

const _grant = 'static-data.admin';
const _hang = Timeout(Duration(minutes: 3));

void main() {
  late AccessTestInstall install;
  late AccessPilot admin;
  late AccessPilot manager;
  late AccessPilot target;
  late String group;

  Future<String> create(String label) =>
      install.publishers(admin, label: label);

  setUpAll(() async {
    install = AccessTestInstall(await ScratchDatabase.create());
  });
  tearDownAll(() => install.database.drop());
  setUp(() async {
    await install.start();
    addTearDown(install.stop);
    await install.reset();
    admin = await install.signIn(11);
    manager = await install.signIn(12);
    target = await install.signIn(13);
    group = await create('Publishers');
  });

  Future<AccessStatus> setMember(
    AccessPilot actor,
    String groupId,
    String character,
  ) async {
    final isAdmin = actor == admin;
    final ref = await install.selection(
      actor,
      int.parse(character),
      group: group,
      admin: isAdmin,
    );
    final revision = await install.revision(actor);
    return (await install.asPilot(
      actor,
      (s) => install.endpoint.groupAssignment(
        s,
        groupId,
        GroupRole.member,
        isAdmin,
        true,
        ref,
        revision,
      ),
    )).status;
  }

  Future<AccessStatus> delegate(bool assigned) => install.assign(
    admin,
    12,
    group: group,
    role: GroupRole.manager,
    add: assigned,
  );

  Future<AccessStatus> archive() async => (await install.asPilot(
    admin,
    (s) async =>
        install.endpoint.groupArchive(s, group, await install.revision(admin)),
  )).status;

  test('A disabled group grants nothing', () async {
    expect(await setMember(admin, group, '13'), AccessStatus.ok);
    expect(await delegate(true), AccessStatus.ok);
    expect((await install.summary(target)).capabilityIds, contains(_grant));
    expect((await install.summary(manager)).managesGroups, isTrue);
    expect(await archive(), AccessStatus.ok);
    expect(await install.assignments(group), 0);
    expect(
      (await install.summary(target)).capabilityIds,
      isNot(contains(_grant)),
    );
    expect((await install.summary(manager)).managesGroups, isFalse);
    final archived = await install.db(
      (s) => AccessGroupRow.db.findById(s, int.parse(group)),
    );
    expect(archived?.archivedAt, isNotNull);
  });

  test('An archive cannot complete', () async {
    expect(await setMember(admin, group, '13'), AccessStatus.ok);
    expect(await delegate(true), AccessStatus.ok);
    await install.db((s) async {
      await s.db.unsafeExecute('''
        CREATE FUNCTION refuse_archive() RETURNS trigger LANGUAGE plpgsql AS
        \$\$ BEGIN RAISE EXCEPTION 'fixture archive refusal'; END; \$\$
        ''');
      await s.db.unsafeExecute('''
        CREATE TRIGGER refuse_archive BEFORE UPDATE OF "archivedAt" ON access_group
        FOR EACH ROW EXECUTE FUNCTION refuse_archive()
        ''');
    });
    addTearDown(
      () => install.db((s) async {
        await s.db.unsafeExecute('DROP TRIGGER refuse_archive ON access_group');
        await s.db.unsafeExecute('DROP FUNCTION refuse_archive()');
      }),
    );
    expect(await archive(), isNot(AccessStatus.ok));
    expect(await install.assignments(group), 3);
    expect((await install.summary(target)).capabilityIds, contains(_grant));
    expect((await install.summary(manager)).managesGroups, isTrue);
  });

  test('A manager adds a member only in their assigned group', () async {
    final other = await create('Other');
    expect(await delegate(true), AccessStatus.ok);
    final ref = await install.selection(
      manager,
      13,
      group: group,
      admin: false,
    );
    expect(
      (await install.assignment(
        manager,
        ref,
        group: group,
        admin: false,
      ))['status'],
      'ok',
    );
    expect(
      (await install.assignment(
        manager,
        ref,
        group: other,
        admin: false,
      ))['status'],
      'denied',
    );
    expect((await install.summary(target)).capabilityIds, contains(_grant));
    expect(
      (await install.summary(manager)).capabilityIds,
      isNot(contains(_grant)),
    );
    final page = await install.asPilot(
      manager,
      (s) => install.endpoint.groupIndex(s, null, null),
    );
    expect(page.groups.map((g) => g.id), [group]);
    expect(page.groups.single.grants, isNull);
    final members = await install.asPilot(
      manager,
      (s) => install.endpoint.groupPeople(s, group, GroupRole.member, null),
    );
    expect(members.people.single.name, 'Pilot 13');
  });

  test('A manager tries to broaden their authority', () async {
    expect(await delegate(true), AccessStatus.ok);
    final protected = (await install.asPilot(
      admin,
      (s) => install.endpoint.groupIndex(s, null, null),
    )).groups.singleWhere((g) => g.isProtected).id;
    await install.asPilot(manager, (s) async {
      expect(
        (await install.endpoint.groupRename(s, group, 'Changed', '0')).status,
        AccessStatus.denied,
      );
      expect(
        (await install.endpoint.groupRight(
          s,
          group,
          _grant,
          false,
          '0',
        )).status,
        AccessStatus.denied,
      );
      expect(
        (await install.endpoint.groupAssignment(
          s,
          group,
          GroupRole.manager,
          false,
          true,
          'invalid',
          '0',
        )).status,
        AccessStatus.denied,
      );
      expect(
        (await install.endpoint.groupArchive(s, group, '0')).status,
        AccessStatus.denied,
      );
      for (final role in [GroupRole.member, GroupRole.administrator]) {
        expect(
          (await install.endpoint.groupAssignment(
            s,
            protected,
            role,
            true,
            true,
            'invalid',
            '0',
          )).status,
          AccessStatus.denied,
        );
      }
      expect(
        (await install.endpoint.groupPeople(
          s,
          group,
          GroupRole.manager,
          null,
        )).status,
        AccessStatus.denied,
      );
    });
    expect(await install.assignments(group), 2);
    expect((await install.summary(target)).capabilityIds, isEmpty);
  });

  test('Delegation is withdrawn before admission', () async {
    expect(await delegate(true), AccessStatus.ok);
    final checked = Completer<void>();
    final release = Completer<void>();
    final ref = await install.selection(
      manager,
      13,
      group: group,
      admin: false,
    );
    final version = await install.revision(manager);
    final pending = install.asPilot(manager, (s) async {
      final observed = ObservedDatabaseSession(
        s,
        beforeCommit: () async {
          checked.complete();
          await release.future;
        },
      );
      addTearDown(observed.close);
      return install.endpoint.groupAssignment(
        observed,
        group,
        GroupRole.member,
        false,
        true,
        ref,
        version,
      );
    });
    try {
      await Future.any([
        checked.future,
        pending.then(
          (r) => fail('Membership edit settled before preflight: ${r.status}'),
        ),
      ]);
      expect(await delegate(false), AccessStatus.ok);
    } finally {
      release.complete();
    }
    expect((await pending).status, AccessStatus.denied);
    expect((await install.summary(target)).capabilityIds, isEmpty);
  }, timeout: _hang);

  test('An unrelated target does not reveal whether it exists', () async {
    expect(await delegate(true), AccessStatus.ok);
    final unrelated = await create('Unrelated');
    final locked = Completer<void>();
    final release = Completer<void>();
    final lock = install.db(
      (s) => s.db.transaction((tx) async {
        await s.db.unsafeQuery(
          'SELECT id FROM access_group WHERE id = $unrelated FOR UPDATE',
          transaction: tx,
        );
        locked.complete();
        await release.future;
      }),
    );
    try {
      expect(await setMember(manager, '9999', '13'), AccessStatus.denied);
      expect(
        (await install.assignment(
          manager,
          'malformed',
          group: unrelated,
          admin: false,
        ))['status'],
        'denied',
      );
      await Future.any([
        locked.future,
        lock.then((_) => fail('Unrelated group lock settled early')),
      ]);
      expect(await setMember(manager, unrelated, '13'), AccessStatus.denied);
    } finally {
      release.complete();
      await lock;
    }
  }, timeout: _hang);

  test('A singleton account with product data cannot be absorbed', () async {
    expect(await setMember(admin, group, '13'), AccessStatus.ok);
    expect(await install.link(manager, 13), isFalse);
    expect((await install.summary(target)).capabilityIds, contains(_grant));
  });

  test('An archived group no longer prevents absorption', () async {
    expect(await setMember(admin, group, '13'), AccessStatus.ok);
    expect(await archive(), AccessStatus.ok);
    expect(await install.link(manager, 13), isTrue);
    expect((await install.summary(target)).status, AccessStatus.denied);
  });

  test('An assignment and standalone retirement race', () async {
    final checked = Completer<void>();
    final release = Completer<void>();
    final ref = await install.selection(admin, 13, group: group);
    final version = await install.revision(admin);
    final pending = install.asPilot(admin, (s) async {
      final observed = ObservedDatabaseSession(
        s,
        beforeCommit: () async {
          checked.complete();
          await release.future;
        },
      );
      addTearDown(observed.close);
      return install.endpoint.groupAssignment(
        observed,
        group,
        GroupRole.member,
        true,
        true,
        ref,
        version,
      );
    });
    try {
      await Future.any([
        checked.future,
        pending.then(
          (r) => fail('Assignment settled before preflight: ${r.status}'),
        ),
      ]);
      expect(await install.link(manager, 13), isTrue);
    } finally {
      release.complete();
    }
    expect((await pending).issue, GroupIssue.moved);
    expect(await install.assignments(group), 1);
  }, timeout: _hang);

  test(
    'An assignment and standalone retirement race: assignment commits first',
    () async {
      final linkReady = Completer<void>();
      final releaseLink = Completer<void>();
      final pending = install.link(
        manager,
        13,
        observe: (s) => ObservedDatabaseSession(
          s,
          beforeTransaction: () async {
            linkReady.complete();
            await releaseLink.future;
          },
        ),
      );
      try {
        await Future.any([
          linkReady.future,
          pending.then((_) => fail('Link settled before its transaction')),
        ]);
        expect(await setMember(admin, group, '13'), AccessStatus.ok);
      } finally {
        releaseLink.complete();
      }
      expect(await pending, isFalse);
      expect((await install.summary(target)).capabilityIds, contains(_grant));
    },
    timeout: _hang,
  );

  test('Group and assignment pages advance without losing large IDs', () async {
    await install.db(
      (s) => s.db.unsafeExecute('''
      INSERT INTO access_group (id, label)
      SELECT n, 'Group ' || n FROM generate_series(9007199254740993::bigint, 9007199254741043::bigint) n
      '''),
    );
    final first = await install.asPilot(
      admin,
      (s) => install.endpoint.groupIndex(s, null, null),
    );
    final second = await install.asPilot(
      admin,
      (s) => install.endpoint.groupIndex(s, null, first.next),
    );
    expect(first.groups, hasLength(50));
    expect(second.groups.map((g) => g.id), [
      '9007199254741042',
      '9007199254741043',
      group,
    ]);
    expect(second.next, isNull);
    await install.db(
      (s) => s.db.unsafeExecute('''
      INSERT INTO member_account (id) VALUES (9007199254740993);
      INSERT INTO esi_identity (id,"accountId","characterId",owner,"characterName",blocked)
        VALUES (9007199254740993,9007199254740993,9007199254740993,'synthetic','Pilot 9007199254740993',false);
      UPDATE member_account SET "mainIdentityId"=id WHERE id=9007199254740993;
      '''),
    );
    expect(await setMember(admin, group, '9007199254740993'), AccessStatus.ok);
    final members = await install.asPilot(
      admin,
      (s) => install.endpoint.groupPeople(s, group, GroupRole.member, null),
    );
    expect(members.people.single.portrait, '9007199254740993');
  });
}
