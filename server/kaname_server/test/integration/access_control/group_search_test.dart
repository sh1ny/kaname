import 'dart:async';
import 'dart:io';

import 'package:serverpod/serverpod.dart' show QueryParameters;
import 'package:test/test.dart';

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
  Future<void> rename(int id, String name) => install.db(
    (s) => s.db.unsafeExecute(
      'UPDATE esi_identity SET "characterName"=@name WHERE "characterId"=@id',
      parameters: QueryParameters.named({'id': id, 'name': name}),
    ),
  );
  List<Map<String, Object?>> hits(Map<String, Object?> reply) {
    expect(reply['status'], 'ok');
    return (reply['matches']! as List<Object?>).cast<Map<String, Object?>>();
  }

  Future<Map<String, Object?>> exact(String name) =>
      install.search(manager, name, admin: false);

  test(
    'search uses only local RPC and never logs the request or selection',
    () async {
      final caller = Zone.current;
      final destinations = <Uri>[];
      addTearDown(install.start);
      await HttpOverrides.runZoned(
        () async {
          await install.start(logSessions: true);
          try {
            await rename(11, 'Only This Pilot');
            final hit = hits(await exact('Only This Pilot')).single;
            expect(hit['selection'], isA<String>());
            final logs = await install.db(
              (s) => s.db.unsafeQuery(
                "SELECT count(*) FROM serverpod_session_log WHERE endpoint='accessControl'",
              ),
            );
            expect(logs.single.single, 0);
          } finally {
            await install.stop();
          }
        },
        createHttpClient: (context) =>
            caller.run(() => HttpClient(context: context))
              ..findProxy = (uri) {
                destinations.add(uri);
                if (uri.host != '127.0.0.1') {
                  throw StateError('Unexpected external request');
                }
                return 'DIRECT';
              },
      );
      expect(destinations.map((u) => u.path), ['/accessControl/groupSearch']);
    },
  );

  test('a failing search never logs its query', () async {
    const sentinel = 'Sentinel Search Text';
    addTearDown(install.start);
    await install.start(logSessions: true);
    await rename(11, sentinel);
    // Only the search reads this column, so the fault comes from the query
    // that carries the search text.
    Future<void> column(String from, String to) => install.db(
      (s) => s.db.unsafeExecute(
        'ALTER TABLE esi_identity RENAME COLUMN "$from" TO "$to"',
      ),
    );
    await column('membershipRevision', 'brokenRevision');
    addTearDown(() => column('brokenRevision', 'membershipRevision'));

    expect((await exact(sentinel))['status'], 'unavailable');
    final index = await install.rpc(admin, 'groupIndex', {
      'groupId': null,
      'after': null,
    });
    expect(index['status'], 'ok', reason: 'sign-in and admission still work');
    final logged = await install.db(
      (s) => s.db.unsafeQuery('''
        SELECT to_jsonb(l)::text FROM serverpod_log AS l
        UNION ALL SELECT to_jsonb(q)::text FROM serverpod_query_log AS q
        UNION ALL SELECT to_jsonb(e)::text FROM serverpod_session_log AS e
      '''),
    );
    expect([
      for (final row in logged) row.single! as String,
    ], isNot(anyElement(contains(sentinel))));
  });

  test(
    'word prefixes return exact matches first then at most five suggestions',
    () async {
      await rename(11, 'One');
      await rename(12, 'AA one two');
      for (final id in [21, 22, 23, 24]) {
        expect(await install.link(admin, id), isTrue);
        await rename(id, 'Z$id ONE');
      }
      final reply = await install.search(admin, ' onE ');
      expect(reply['more'], true);
      final rows = hits(reply);
      expect(rows.map((r) => r['name']), [
        'One',
        'AA one two',
        'Z21 ONE',
        'Z22 ONE',
        'Z23 ONE',
      ]);
      expect(rows.last['main'], 'One');
      expect(rows.last['isMain'], false);
      expect(rows.first['isMain'], true);
      expect(rows.last['state'], 'none');
      expect(rows.first['position'], isNull);
      expect(rows.last['portrait'], '23');
      expect(rows.last['selection'], isNot(rows[2]['selection']));
      expect(
        hits(await install.search(admin, 'ONE t')).single['name'],
        'AA one two',
      );
    },
  );
  test(
    'only full case-insensitive matches produce a restricted manager result',
    () async {
      expect(hits(await exact('Pilot')), isEmpty);
      expect(hits(await exact('ilot 11')), isEmpty);
      final row = hits(await exact('pILoT 11')).single;
      expect(
        row.keys,
        unorderedEquals([
          '__className__',
          'name',
          'portrait',
          'assigned',
          'selection',
        ]),
      );
      expect(row['name'], 'Pilot 11');
      expect(row['portrait'], '11');
      expect(row['selection'], isA<String>());
      expect(row['assigned'], false);
      expect((await install.search(manager, 'Pilot 11'))['status'], 'denied');
      expect(
        (await install.search(admin, 'Pilot 11', admin: false))['status'],
        'denied',
      );
    },
  );
  test('ambiguous manager searches disclose neither rows nor membership', () async {
    expect(hits(await exact('Pilot 11')), isNotEmpty);
    await rename(12, 'PILOT 11');
    await install.db(
      (s) => s.db.unsafeExecute(
        'INSERT INTO access_group_member ("groupId","accountId") VALUES (10,${manager.account})',
      ),
    );
    final reply = await exact('Pilot 11');
    expect(reply['ambiguous'], true);
    expect(reply['matches'], isEmpty);
    expect(
      reply.keys,
      unorderedEquals([
        '__className__',
        'status',
        'matches',
        'ambiguous',
        'more',
        'limited',
      ]),
    );
    final rows = hits(await install.search(admin, 'pilot 11'));
    expect(rows.map((r) => r['portrait']), ['11', '12']);
    expect(rows.first['assigned'], false);
    expect(rows.last['assigned'], true);
    expect(rows.last['selection'], isNull);
  });
  test('admin numbered names include the sixth identical character but no query total', () async {
    for (final id in [16, 13, 15, 14]) {
      await install.signIn(id);
    }
    await install.db(
      (s) => s.db.unsafeExecute(
        'UPDATE esi_identity SET "characterName"=\'Same Name\'',
      ),
    );
    for (final query in ['Same Name', 'NAM']) {
      final reply = await install.search(admin, query);
      final rows = hits(reply);
      expect(
        reply.keys,
        unorderedEquals([
          '__className__',
          'status',
          'matches',
          'ambiguous',
          'more',
          'limited',
        ]),
      );
      expect(reply['more'], true);
      expect(rows.map((r) => r['equalNames']), everyElement(6));
      expect(rows.map((r) => r['position']), [1, 2, 3, 4, 5]);
      expect(rows.map((r) => r['portrait']), ['11', '12', '13', '14', '15']);
    }
  });
  test('short and unregistered names and literal wildcard characters cannot broaden search', () async {
    for (final name in [' ab   ', ' aa', '', '  a𐐷 ', 'a' * 129]) {
      expect((await install.search(admin, name))['status'], 'invalid');
    }
    for (final name in ['ilo', 'Pil%', 'P_l', 'UNKNOWN', 'X.*']) {
      expect(hits(await install.search(admin, name)), isEmpty);
    }
    await rename(12, 'Jr 100% Done');
    expect(hits(await install.search(admin, '100%')).single['portrait'], '12');
    await install.db(
      (s) => s.db.unsafeExecute(
        'UPDATE esi_identity SET "accountId"=NULL WHERE "characterId"=12',
      ),
    );
    expect(hits(await install.search(admin, '100%')), isEmpty);
  });
  test('an alt reports only existing membership in the selected role', () async {
    expect(await install.link(admin, 13), isTrue);
    await install.db(
      (s) => s.db.unsafeExecute(
        'INSERT INTO access_group_member ("groupId","accountId") VALUES (10,${admin.account})',
      ),
    );
    final row = hits(await exact('Pilot 13')).single;
    expect(
      row.keys,
      unorderedEquals(['__className__', 'name', 'portrait', 'assigned']),
    );
    expect(row['name'], 'Pilot 13');
    expect(row['assigned'], true);
    expect(
      hits(await install.search(admin, 'Pilot 13', role: 'manager'))
          .single['assigned'],
      false,
    );
    expect(
      hits(await install.search(admin, 'Pilot 13', group: '20'))
          .single['assigned'],
      false,
    );
  });
}
