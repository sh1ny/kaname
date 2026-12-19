// The privacy scope is made from the live session the request signed with
// (privacy-scope spec, "The scope is made from the live session"). Each read
// here crosses the real HTTP stack: authentication, the route or endpoint,
// the scope and the delivery exit.
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:kaname_esi_sso/kaname_esi_sso.dart';
import 'package:kaname_server/src/esi/sso_sessions.dart' show ssoDigest;
import 'package:test/test.dart';

import '../support/character_fixture.dart';
import '../support/test_access.dart';

typedef _Json = Map<String, Object?>;

void main() {
  late CharacterFixture f;
  late String other;
  late int otherAccount;

  setUp(() async {
    f = CharacterFixture();
    // The main account is an administrator: the scope holds for them too.
    await f.start();
    other = newOAuthProof();
    otherAccount = await f.use((s) async {
      final info = await addTestSigner(
        s,
        character: 500,
        digest: ssoDigest(other),
        admin: false,
      );
      return int.parse(info.userIdentifier);
    });
    // Each account has one receipt from the last hour.
    await f.sql('''
      INSERT INTO esi_call_log_entry ("recordedAt", operation, outcome, status,
        cost, "latencyMicros", "memberId", "characterId", "ownershipGeneration")
      VALUES
        (clock_timestamp() AT TIME ZONE 'UTC' - interval '1 hour',
         'GetCharactersCharacterIdAssets', 'success', 200, 1, 10,
         ${f.account}, 409, 0),
        (clock_timestamp() AT TIME ZONE 'UTC' - interval '1 hour',
         'GetCharactersCharacterIdAssets', 'success', 200, 1, 10,
         $otherAccount, 500, 0)
    ''');
  });

  Future<http.Response> rpc(String path, String bearer, _Json body) =>
      f.client.post(
        Uri.parse('${f.pod.baseUrl}$path'),
        headers: f.headers(bearer: bearer),
        body: jsonEncode(body),
      );

  /// The four addresses of the scenario, each read with [bearer].
  Future<Map<String, http.Response>> readAll(String bearer) async => {
    'call log': await rpc('esiCallLog/ownRows', bearer, {'after': null}),
    'roster': await rpc('memberRoster/ordered', bearer, {'after': null}),
    'devices': await f.post('sessions', '{}', bearer: bearer),
    'permissions': await f.post('character-access', {
      'characterId': '410',
    }, bearer: bearer),
  };

  _Json body(http.Response reply) => jsonDecode(reply.body) as _Json;

  test('live session reads its own call log, roster, devices and '
      'permissions', () async {
    final replies = await readAll(f.main);
    for (final MapEntry(:key, :value) in replies.entries) {
      expect(value.statusCode, 200, reason: '$key: ${value.body}');
    }

    final log = body(replies['call log']!);
    expect(log['status'], 'ok');
    expect(
      (log['rows']! as List<Object?>).map((r) => (r! as _Json)['characterId']),
      ['409'],
    );

    final roster = body(replies['roster']!);
    expect(roster['status'], 'ok');
    expect(
      (roster['characters']! as List<Object?>).map(
        (c) => (c! as _Json)['characterId'],
      ),
      unorderedEquals(['409', '410']),
    );
    expect(roster['total'], 2);

    final devices = body(replies['devices']!);
    expect(devices['status'], 'ok');
    // The account's two sessions: the main's and the linked pilot's.
    expect(
      (devices['entries']! as List<Object?>).map(
        (e) => (e! as _Json)['characterName'],
      ),
      unorderedEquals(['Fixture', 'Linked pilot']),
    );

    final permissions = body(replies['permissions']!);
    expect(permissions['characterName'], 'Linked pilot');

    // Nothing of the other account reaches any of the four replies.
    for (final MapEntry(:key, :value) in replies.entries) {
      expect(value.body, isNot(contains('"500"')), reason: key);
      expect(value.body, isNot(contains('"$otherAccount"')), reason: key);
    }
  });

  test('revoked bearer gets denied and no rows on every address', () async {
    // The other account's session stays live, so a leak would have rows.
    await f.sql(
      'DELETE FROM esi_session WHERE digest = \'${ssoDigest(f.main)}\'',
    );

    final replies = await readAll(f.main);

    final log = replies['call log']!;
    expect(log.statusCode, 200, reason: log.body);
    expect(body(log)['status'], 'denied');
    expect(body(log)['rows'], isEmpty);
    for (final address in ['roster', 'devices', 'permissions']) {
      final reply = replies[address]!;
      expect(reply.statusCode, 401, reason: '$address: ${reply.body}');
      expect(reply.body, isNot(contains('characterId')), reason: address);
      expect(reply.body, isNot(contains('entries')), reason: address);
    }
  });

  test("transferred character's old session gets a denied roster", () async {
    // The linked pilot moves to the other account. Its old session still
    // names the first account.
    await f.sql(
      'UPDATE esi_identity SET "accountId" = $otherAccount '
      'WHERE "characterId" = 410',
    );

    final reply = await rpc('memberRoster/ordered', f.alt, {'after': null});

    expect(reply.statusCode, 401, reason: reply.body);
    for (final character in ['409', '410', '500']) {
      expect(reply.body, isNot(contains('"$character"')));
    }
    // The new owner's own session still reads its roster with the pilot.
    final owner = await rpc('memberRoster/ordered', other, {'after': null});
    expect(owner.statusCode, 200, reason: owner.body);
    expect(
      (body(owner)['characters']! as List<Object?>).map(
        (c) => (c! as _Json)['characterId'],
      ),
      unorderedEquals(['500', '410']),
    );
  });

  /// Between a viewer lookup and the target decision after it, the viewing
  /// session is revoked and the other account's pilot moves onto this
  /// account. Returns how many live lookups ran after that barrier.
  Future<int Function()> revokeAndLinkAtBarrier(
    void Function(Future<void> Function() barrier) install,
  ) async {
    int? atBarrier;
    var lookups = 0;
    f.onLiveLookup = () => lookups++;
    install(() async {
      atBarrier = lookups;
      await f.sql(
        'DELETE FROM esi_session WHERE digest = \'${ssoDigest(f.main)}\'',
      );
      await f.sql(
        'UPDATE esi_identity SET "accountId" = ${f.account} '
        'WHERE "characterId" = 500',
      );
    });
    return () => lookups - atBarrier!;
  }

  test('Skills refusal before the gate comes from the viewer lookup '
      'snapshot', () async {
    // The refusal reads the snapshot the viewer came from, where the session
    // was live and the pilot foreign. The gate is never entered: its
    // admission would look the session up again.
    final after = await revokeAndLinkAtBarrier(
      (barrier) => f.afterSkillsViewer = barrier,
    );
    final reply = await f.readSkills(id: 500);
    expect(reply.statusCode, 403, reason: reply.body);
    expect(body(reply), {'status': 'notAuthorized'});
    expect(after(), 0);
    expect(f.wires, isEmpty);
  });

  test('Handoff preparation refusal comes from the viewer lookup '
      'snapshot', () async {
    // The barrier runs inside the preparation's transaction, after the
    // viewer lookup and before the target decision. Neither the refusal nor
    // the revision check may see the move: the pilot reads as foreign, with
    // no stale-target answer and no preparation lookup.
    final after = await revokeAndLinkAtBarrier(
      (barrier) => f.afterMoveLookup = barrier,
    );
    final reply = await f.post('character-move', {
      'action': 'prepare',
      'characterId': '500',
      'revision': '7',
    });
    expect(reply.statusCode, 403, reason: reply.body);
    expect(body(reply), {'status': 'notAuthorized'});
    expect(after(), 0);
  });

  test('Handoff preparation judges an owned target from one '
      'snapshot', () async {
    // The owned pilot's revision changes after the viewer lookup. The
    // preliminary check still sees revision 0, so the answer is not
    // staleTarget; the handoff's own check then refuses the changed target.
    f.afterMoveLookup = () => f.sql(
      'UPDATE esi_identity SET "authorityRevision" = 1 '
      'WHERE "characterId" = 410',
    );
    final reply = await f.post('character-move', {
      'action': 'prepare',
      'characterId': '410',
      'revision': '0',
    });
    expect(reply.statusCode, 403, reason: reply.body);
    expect(body(reply), {'status': 'notAuthorized'});
  });

  test('the devices page keeps its live-lookup count', () async {
    // Design D6: the list reservation's lookup plus the page's own.
    var lookups = 0;
    f.onLiveLookup = () => lookups++;
    addTearDown(() => f.onLiveLookup = null);
    final reply = await f.post('sessions', '{}', bearer: f.main);
    expect(reply.statusCode, 200, reason: reply.body);
    expect(lookups, 2);
  });
}
