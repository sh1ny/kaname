import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:kaname_server/src/esi/member_roster_store.dart';
import 'package:kaname_server/src/esi/organisation_labels.dart';
import 'package:kaname_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../support/scratch_database.dart';
import 'access_test_install.dart';

const _hang = Timeout(Duration(minutes: 3));
final _declarations = <String, String>{
  'KANAME_ORG_TREE':
      'coalition:${List.generate(53, (i) => 99000001 + i).join(',')}',
  'KANAME_MEMBER_STATE_RULES':
      'alliance:99000002=member,corporation:98000001=guest,tree=none',
};

void main() {
  late AccessTestInstall install;

  setUpAll(
    () async => install = AccessTestInstall(await ScratchDatabase.create()),
  );
  tearDownAll(() => install.database.drop());
  setUp(() async {
    await install.start(environment: _declarations);
    addTearDown(install.stop);
    await install.reset();
  });

  Future<Map<String, Object?>> read(
    String method, {
    AccessPilot? actor,
    Map<String, Object?> data = const {},
  }) async {
    final response = await http.post(
      Uri.parse('${install.baseUrl}accessControl/$method'),
      headers: {
        'content-type': 'application/json',
        if (actor != null) 'authorization': 'Bearer ${actor.bearer}',
      },
      body: jsonEncode(data),
    );
    expect(response.statusCode, 200, reason: '$method accepts bounded JSON');
    return jsonDecode(response.body) as Map<String, Object?>;
  }

  Future<Map<String, Object?>> policy(
    AccessPilot? actor, {
    String kind = 'tree',
    String? after,
  }) => read(
    'installedPolicy',
    actor: actor,
    data: {'kind': kind, 'after': after},
  );

  List<Map<String, Object?>> rows(Map<String, Object?> reply) =>
      (reply['rows']! as List<Object?>).cast<Map<String, Object?>>();

  test('Policy is requested without authority', () async {
    final admin = await install.signIn(11);
    final delegated = await install.signIn(12);
    final staticOnly = await install.signIn(13);
    final group = await install.asPilot(
      admin,
      (s) => install.endpoint.create(s, 'Fixture static data', [
        'static-data.admin',
      ]),
    );
    expect(group.status, AccessStatus.ok);
    expect(
      (await install.asPilot(
        admin,
        (s) => install.endpoint.setManager(
          s,
          group.groupId!,
          delegated.account,
          true,
        ),
      )).status,
      AccessStatus.ok,
    );
    expect(
      (await install.asPilot(
        admin,
        (s) => install.endpoint.setMember(
          s,
          group.groupId!,
          staticOnly.account,
          true,
        ),
      )).status,
      AccessStatus.ok,
    );
    expect((await install.summary(delegated)).managesGroups, isTrue);
    expect((await install.summary(staticOnly)).capabilityIds, [
      'static-data.admin',
    ]);
    var requests = 0;
    await install.db(
      (s) async => MemberRosterStore.install(
        s.serverpod,
        null,
        OrganisationLabels(
          now: () => install.now,
          lookup: (_) async {
            requests++;
            return (name: 'Fixture alliance', ticker: 'FIX');
          },
        ),
      ),
    );
    for (final actor in [null, delegated, staticOnly]) {
      final reply = await policy(actor);
      expect(reply['status'], 'denied');
      expect(rows(reply), isEmpty);
      expect(reply['boot'], isNull);
    }
    await install.db((s) => install.sso.signOut(s, admin.bearer));
    final ended = await policy(admin);
    expect(ended['status'], 'denied');
    expect(rows(ended), isEmpty);
    expect(requests, 0);
    final replacement = await install.signIn(11);
    expect((await policy(replacement))['status'], 'ok');
    expect(requests, greaterThan(0));
    expect((await policy(admin))['status'], 'denied');
  }, timeout: _hang);

  test('The caller cannot read sweep status', () async {
    final admin = await install.signIn(11);
    final other = await install.signIn(16);
    expect((await read('affiliationSweep', actor: admin))['phase'], 'disabled');
    for (final actor in [null, other]) {
      final reply = await read('affiliationSweep', actor: actor);
      expect(reply, containsPair('status', 'denied'));
      expect(reply['phase'], isNull);
      expect(reply['startedAt'], isNull);
      expect(reply['finishedAt'], isNull);
    }
  }, timeout: _hang);

  test('Tree and rules preserve installed order and reject a cursor from another boot', () async {
    final admin = await install.signIn(11);
    final first = await policy(admin);
    expect(first, containsPair('status', 'ok'));
    expect(first, containsPair('tree', 'coalition'));
    expect(first, containsPair('coalitionSize', 53));
    expect(
      rows(first).map((r) => r['subject']),
      List.generate(50, (i) => '${99000001 + i}'),
    );
    expect(rows(first).map((r) => r['nameState']), everyElement('unavailable'));
    final after = first['next'] as String;
    final second = await policy(admin, after: after);
    expect(rows(second).map((r) => r['subject']), [
      '99000051',
      '99000052',
      '99000053',
    ]);
    expect(second['next'], isNull);
    final rules = await policy(admin, kind: 'rules');
    expect(rows(rules).map((r) => (r['selector'], r['state'])), [
      ('corporation', 'guest'),
      ('alliance', 'member'),
      ('inTree', 'none'),
    ]);
    expect(
      (await policy(admin, kind: 'rules', after: after))['status'],
      'invalid',
    );
    final invalid = await policy(admin, after: '${first['boot']}.tree.100');
    expect(invalid['status'], 'invalid');
    expect(rows(invalid), isEmpty);
    await install.start(
      environment: const {
        'KANAME_ORG_TREE': 'alliance:99000002',
        'KANAME_MEMBER_STATE_RULES': 'tree=guest',
      },
    );
    final stopped = await policy(admin, after: after);
    expect(stopped['status'], 'notFound');
    expect(rows(stopped), isEmpty);
    final changed = await policy(admin, kind: 'rules');
    expect(changed['boot'], isNot(first['boot']));
    expect(changed['coalitionSize'], isNull);
    expect(
      rows(changed).map((r) => (r['selector'], r['subject'], r['state'])),
      [('inTree', '99000002', 'guest')],
    );
  }, timeout: _hang);

  test(
    'A refreshed slice distinguishes available names from an answered miss',
    () async {
      final admin = await install.signIn(11);
      final reply = Completer<void>();
      var lookups = 0;
      final resolver = OrganisationLabels(
        now: () => install.now,
        lookup: (key) async {
          lookups++;
          await reply.future;
          return key.id == 99000001
              ? (name: 'Fixture alliance', ticker: 'FIX')
              : (name: null, ticker: null);
        },
      );
      await install.db(
        (s) async => MemberRosterStore.install(s.serverpod, null, resolver),
      );
      final account = int.parse(admin.account);
      final session = int.parse(admin.auth.authId);
      String? reference;
      try {
        expect((await policy(null))['status'], 'denied');
        expect(lookups, 0);
        final first = await policy(admin);
        expect(rows(first).take(2).map((r) => r['nameState']), [
          'pending',
          'pending',
        ]);
        reference = resolver.start(account, session, {
          (alliance: true, id: 99000001),
          (alliance: true, id: 99000002),
        }).reference;
      } finally {
        reply.complete();
      }
      await resolver.collect(account, session, reference!);
      final refreshed = await policy(admin);
      expect(rows(refreshed).take(2).map((r) => (r['nameState'], r['name'])), [
        ('available', 'Fixture alliance'),
        ('missing', null),
      ]);
    },
    timeout: _hang,
  );

  test('Admin labels never evict a roster collection', () async {
    final admin = await install.signIn(11);
    final release = Completer<void>();
    final resolver = OrganisationLabels(
      now: () => install.now,
      lookup: (key) async {
        await release.future;
        return (name: 'Fixture ${key.id}', ticker: 'FIX');
      },
    );
    await install.db(
      (s) async => MemberRosterStore.install(s.serverpod, null, resolver),
    );
    final account = int.parse(admin.account);
    final session = int.parse(admin.auth.authId);
    final references = [
      for (var index = 1; index <= 4; index++)
        resolver.start(account, session, {
          (alliance: true, id: index),
        }).reference!,
    ];
    try {
      final first = await policy(admin);
      expect(first['reference'], isNull);
      expect(rows(first).first['nameState'], 'pending');
    } finally {
      release.complete();
    }
    for (final reference in references) {
      expect(await resolver.collect(account, session, reference), hasLength(1));
    }
  }, timeout: _hang);
}
