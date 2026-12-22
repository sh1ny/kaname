// Own-only classes never reach another viewer (privacy-scope spec, "Own-only
// classes never reach another viewer"). Signed-in devices and permissions
// stay on their own account whatever the viewer's capabilities, and stored
// secrets reach no reply.
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:kaname_esi_sso/kaname_esi_sso.dart';
import 'package:kaname_server/src/esi/esi_call_log_endpoint.dart'
    show EsiCallLogReads;
import 'package:kaname_server/src/esi/sso_sessions.dart'
    show ssoDigest, ssoSessionRef;
import 'package:serverpod/serverpod.dart' show QueryParameters;
import 'package:test/test.dart';

import '../support/character_fixture.dart';
import '../support/test_access.dart';

typedef _Json = Map<String, Object?>;

void main() {
  late CharacterFixture f;
  late String other;

  setUp(() async {
    f = CharacterFixture();
    // The main account is an access administrator.
    await f.start(policy: ScopePolicy.personalSkills);
    other = newOAuthProof();
    await f.use(
      (s) => addTestSigner(
        s,
        character: 500,
        digest: ssoDigest(other),
        admin: false,
      ),
    );
  });

  _Json body(http.Response reply) {
    expect(reply.statusCode, 200, reason: reply.body);
    return jsonDecode(reply.body) as _Json;
  }

  Future<String> entryOf(String bearer) => f.use(
    (s) async =>
        (await s.db.unsafeQuery(
              'SELECT "entryKey"::text FROM esi_session WHERE digest = @digest',
              parameters: QueryParameters.named({'digest': ssoDigest(bearer)}),
            )).single.single!
            as String,
  );

  Future<bool> live(String bearer) => f.use(
    (s) async => (await s.db.unsafeQuery(
      'SELECT 1 FROM esi_session WHERE digest = @digest',
      parameters: QueryParameters.named({'digest': ssoDigest(bearer)}),
    )).isNotEmpty,
  );

  test('devices list and revoke stay on own account', () async {
    final foreign = await entryOf(other);

    final list = body(await f.post('sessions', '{}'));
    final entries = (list['entries']! as List<Object?>).cast<_Json>();
    expect(
      entries.map((e) => e['characterName']),
      unorderedEquals(['Fixture', 'Linked pilot']),
    );
    expect(entries.map((e) => e['entry']), isNot(contains(foreign)));

    // Revoking another account's session reads as a missing session.
    final revoked = body(await f.post('revoke-session', {'entry': foreign}));
    final missing = body(
      await f.post('revoke-session', {
        'entry': '00000000-0000-4000-8000-000000000000',
      }),
    );
    expect(revoked, {'status': 'absent'});
    expect(missing, revoked);
    expect(await live(other), isTrue);
  });

  test('no reply holds tokens, digests or a device-list session '
      'reference', () async {
    await f.seed();
    final skills = (await f.readSkills()).body;
    await f.drainReceipts();
    EsiCallLogReads(f.history).bind(f.pod.pod);
    final replies = <String, String>{
      'skills': skills,
      for (final (name, path, request) in [
        ('viewer', 'viewer', '{}'),
        ('devices', 'sessions', '{}'),
        ('roster', 'memberRoster/ordered', '{"after":null}'),
        ('call log', 'esiCallLog/ownRows', '{"after":null}'),
      ])
        name: jsonEncode(
          body(
            path.contains('/')
                ? await f.client.post(
                    Uri.parse('${f.pod.baseUrl}$path'),
                    headers: f.headers(),
                    body: request,
                  )
                : await f.post(path, request),
          ),
        ),
    };
    // Each reply read the seeded records, so its silence about secrets
    // means something.
    expect(jsonDecode(replies['skills']!), containsPair('totalSp', 1200));
    expect(replies['viewer'], contains('"characterName":"Fixture"'));
    expect(replies['devices'], contains('"characterName":"Linked pilot"'));
    expect(replies['roster'], contains('"name":"Linked pilot"'));
    expect(replies['call log'], contains('GetCharactersCharacterIdSkills'));
    final secrets = [
      'test-access-410',
      'test-refresh-410',
      ssoDigest('saved proof'),
      for (final bearer in [f.main, f.alt, other]) ...[
        bearer,
        ssoDigest(bearer),
      ],
    ];
    for (final MapEntry(:key, :value) in replies.entries) {
      for (final secret in secrets) {
        expect(value, isNot(contains(secret)), reason: key);
      }
    }
    // The device list names its rows by entry handle, never by reference.
    for (final bearer in [f.main, f.alt]) {
      expect(
        replies['devices'],
        isNot(contains(ssoSessionRef(ssoDigest(bearer)))),
      );
    }
  });

  /// Signs `character` in through the real begin, callback and (for native)
  /// complete exchanges.
  Future<({http.Response callback, Approval attempt})> signInPage() async {
    f.skills = false;
    f.approvedCharacter = 410;
    f.approvedOwner = 'alt-owner';
    final proof = newOAuthProof();
    final begin = await f.post('begin', {
      'proofDigest': ssoDigest(proof),
      'native': false,
    }, custom: f.headers()..remove('authorization'));
    expect(begin.statusCode, 200, reason: begin.body);
    final data = jsonDecode(begin.body) as _Json;
    final state = Uri.parse(data['authorizationUrl']! as String)
        .queryParameters['state']!;
    final attempt = (
      proof: proof,
      attempt: data['attemptId']! as String,
      state: state,
      cookie: begin.headers['set-cookie']?.split(';').first,
    );
    return (callback: await f.callback(attempt), attempt: attempt);
  }

  test('web sign-in and viewer carry the own session reference', () async {
    final (:callback, :attempt) = await signInPage();
    expect(callback.statusCode, 200, reason: callback.body);
    final bearer = RegExp(r'__Host-kaname-session=([^;]+)')
        .firstMatch(callback.headers['set-cookie']!)![1]!;
    final ref = ssoSessionRef(ssoDigest(bearer));
    final page = RegExp(
      r'<script type="application/json" id="kaname-data">(.*?)</script>',
      dotAll: true,
    ).firstMatch(callback.body)![1]!;
    expect((jsonDecode(page) as _Json)['sessionRef'], ref);

    // The viewer reply names the same session by the same reference, to the
    // session's own holder.
    final viewer = body(
      await f.post(
        'viewer',
        '{}',
        custom: f.cookie(bearer)..remove('x-kaname-session'),
      ),
    );
    expect(viewer['sessionRef'], ref);
    expect(viewer['characterName'], 'Name in JWT');
    for (final reply in [callback.body, jsonEncode(viewer)]) {
      expect(reply, isNot(contains(ssoDigest(bearer))));
    }

    // Another holder's device list never carries it, though the entry is
    // listed.
    final devices = (await f.post('sessions', '{}')).body;
    expect(devices, isNot(contains(ref)));
    expect(devices, contains('Name in JWT'));
  });

  test('native sign-in reply keeps its shape', () async {
    f.skills = false;
    f.approvedCharacter = 410;
    f.approvedOwner = 'alt-owner';
    final proof = newOAuthProof();
    final begin = await f.post('begin', {
      'proofDigest': ssoDigest(proof),
      'native': true,
      'nativeReturn': 1,
      'delivery': 'code',
    }, custom: f.headers()..remove('authorization'));
    expect(begin.statusCode, 200, reason: begin.body);
    final started = jsonDecode(begin.body) as _Json;
    final approval = (
      proof: proof,
      attempt: started['attemptId']! as String,
      state: Uri.parse(started['authorizationUrl']! as String)
          .queryParameters['state']!,
      cookie: begin.headers['set-cookie']?.split(';').first,
    );
    final callback = await f.callback(approval);
    expect(callback.statusCode, 200, reason: callback.body);
    final code = RegExp('<code>([^<]+)</code>').firstMatch(callback.body)![1]!;
    final reply = await f.post('complete', {
      'proof': approval.proof,
      'attemptId': approval.attempt,
      'code': code,
    }, custom: f.headers()..remove('authorization'));
    expect(reply.statusCode, 200, reason: reply.body);
    final data = jsonDecode(reply.body) as _Json;
    // Today's native shape: the bearer, the member and the character, with
    // no expiry, no session reference and no authority.
    expect(data.keys, [
      'session',
      'memberId',
      'characterId',
      'characterName',
      'admin',
    ]);
    expect(data['session'], matches(RegExp(r'^[A-Za-z0-9_-]{20,}$')));
    expect(data['memberId'], '${f.account}');
    expect(data['characterId'], '410');
    expect(data['admin'], false);
    expect(
      reply.body,
      isNot(contains(ssoSessionRef(ssoDigest(data['session']! as String)))),
    );
    expect(reply.body, isNot(contains(ssoDigest(data['session']! as String))));
  });

  test('group people carry no permission, holder or token state', () async {
    // The member holds a saved permission and a server-held token; another
    // account manages the group and reads it.
    await f.seed();
    await f.sql('''
      INSERT INTO access_group (id, label) VALUES (10, 'Alpha');
      INSERT INTO access_group_member ("groupId", "accountId", "addedIdentityId")
        SELECT 10, ${f.account}, id FROM esi_identity WHERE "characterId" = 410;
      INSERT INTO access_group_manager ("groupId", "accountId")
        SELECT 10, "accountId" FROM esi_identity WHERE "characterId" = 500;
    ''');
    final reply = await f.client.post(
      Uri.parse('${f.pod.baseUrl}accessControl/groupPeople'),
      headers: f.headers(bearer: other),
      body: jsonEncode({'groupId': '10', 'role': 'member', 'after': null}),
    );
    final page = body(reply);
    expect(page['status'], 'ok');
    final people = (page['people']! as List<Object?>).cast<_Json>();
    expect(people.single['own'], false, reason: 'the manager reads another');
    expect(people.single['portrait'], '410', reason: 'the seeded member');
    // Only the named person: no permission, holder, token or session fields.
    final fields = <String>{};
    void walk(Object? node) {
      switch (node) {
        case _Json():
          for (final MapEntry(:key, :value) in node.entries) {
            fields.add(key);
            walk(value);
          }
        case List<Object?>():
          node.forEach(walk);
        default:
      }
    }

    walk(page);
    expect(
      fields.where(
        (name) => RegExp(
          'permission|holder|phase|token|vault|digest|authority|ownership|'
          'session|scope|consent|fingerprint|proof',
          caseSensitive: false,
        ).hasMatch(name),
      ),
      isEmpty,
    );
    for (final stored in [
      'serverHeld',
      'esi-skills',
      'test-access-410',
      'test-refresh-410',
    ]) {
      expect(reply.body, isNot(contains(stored)));
    }
  });
}
