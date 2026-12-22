// Data read without a scope stays sealed (privacy-scope spec, "Data read
// without a scope stays sealed"): an outcome about another account's data
// reads the same as an outcome about data that doesn't exist.
import 'dart:convert';

import 'package:kaname_esi_sso/kaname_esi_sso.dart';
import 'package:kaname_server/src/esi/sso_sessions.dart' show ssoDigest;
import 'package:kaname_server/src/privacy/privacy_scope.dart';
import 'package:serverpod/serverpod.dart' show QueryParameters;
import 'package:test/test.dart';

import '../support/character_fixture.dart';
import '../support/test_access.dart';

void main() {
  late CharacterFixture f;

  setUp(() async {
    f = CharacterFixture();
    await f.start();
  });

  Future<String> entryOf(String bearer) => f.use(
    (s) async =>
        (await s.db.unsafeQuery(
              'SELECT "entryKey"::text FROM esi_session WHERE digest = @digest',
              parameters: QueryParameters.named({'digest': ssoDigest(bearer)}),
            )).single.single!
            as String,
  );

  Future<Object?> revoke(String entry) async {
    final reply = await f.post('revoke-session', {'entry': entry});
    expect(reply.statusCode, 200, reason: reply.body);
    return jsonDecode(reply.body);
  }

  test('foreign session number gets the missing-session reply', () async {
    final other = newOAuthProof();
    await f.use(
      (s) => addTestSigner(
        s,
        character: 500,
        digest: ssoDigest(other),
        admin: false,
      ),
    );
    final foreign = await entryOf(other);

    // The member signs out one of their own other devices.
    final signedOut = await entryOf(f.alt);
    expect(await revoke(signedOut), {'status': 'revoked'});

    final reply = await revoke(foreign);
    expect(reply, {'status': 'absent'});
    // The same reply as a session that doesn't exist, such as the device
    // just signed out.
    expect(await revoke('00000000-0000-4000-8000-000000000000'), reply);
    expect(await revoke(signedOut), reply);
    final still = await f.use(
      (s) => s.db.unsafeQuery(
        'SELECT 1 FROM esi_session WHERE digest = @digest',
        parameters: QueryParameters.named({'digest': ssoDigest(other)}),
      ),
    );
    expect(still, isNotEmpty);
  });

  test('sign-in result reaches only its own request', () async {
    // The issuance entry opens a credential for the session it ran in and
    // for no other.
    await f.use(
      (a) => f.use((b) async {
        final sealed = (await Issuance.run(
          a,
          'test: issue',
          (open) async =>
              commit(const IssuedCredential({'session': 'bearer-a'})),
        ))!;
        expect(() => Delivery.issue(b, sealed), throwsArgumentError);
        expect(Delivery.issue(a, sealed), {'session': 'bearer-a'});
      }),
    );

    // Two sign-ins finishing together each answer with their own character.
    f.skills = false;
    final attempts = <int, ({String proof, String attempt, String code})>{};
    for (final (character, owner) in [
      (410, 'alt-owner'),
      (409, 'access-fixture'),
    ]) {
      f.approvedCharacter = character;
      f.approvedOwner = owner;
      final proof = newOAuthProof();
      final bare = f.headers()..remove('authorization');
      final begin = jsonDecode(
        (await f.post('begin', {
          'proofDigest': ssoDigest(proof),
          'native': true,
          'nativeReturn': 1,
          'delivery': 'code',
        }, custom: bare)).body,
      ) as Map<String, Object?>;
      final state = Uri.parse(begin['authorizationUrl']! as String)
          .queryParameters['state']!;
      final page = await f.callback((
        proof: proof,
        attempt: begin['attemptId']! as String,
        state: state,
        cookie: null,
      ));
      attempts[character] = (
        proof: proof,
        attempt: begin['attemptId']! as String,
        code: RegExp('<code>([^<]+)</code>').firstMatch(page.body)![1]!,
      );
    }
    final replies = await Future.wait([
      for (final MapEntry(value: a) in attempts.entries)
        f.post('complete', {
          'proof': a.proof,
          'attemptId': a.attempt,
          'code': a.code,
        }, custom: f.headers()..remove('authorization')),
    ]);
    final signedIn = [
      for (final reply in replies)
        jsonDecode(reply.body) as Map<String, Object?>,
    ];
    expect(signedIn.map((r) => r['characterId']), ['410', '409']);
    expect(signedIn.map((r) => r['session']).toSet(), hasLength(2));
  });

  test('denied group index names nothing', () async {
    // A group exists, and a signed-in member with no grant over it asks.
    await f.sql("INSERT INTO access_group (id, label) VALUES (10, 'Secret')");
    final plain = newOAuthProof();
    await f.use(
      (s) => addTestSigner(
        s,
        character: 600,
        digest: ssoDigest(plain),
        admin: false,
      ),
    );
    final reply = await f.client.post(
      Uri.parse('${f.pod.baseUrl}accessControl/groupIndex'),
      headers: f.headers(bearer: plain),
      body: jsonEncode({'groupId': null, 'after': null}),
    );
    expect(reply.statusCode, 200, reason: reply.body);
    final page = jsonDecode(reply.body) as Map<String, Object?>;
    expect(page['status'], 'denied');
    expect(reply.body, isNot(contains('Secret')));
    expect(page['groups'] ?? const <Object?>[], isEmpty);
    // A group that does not exist reads the same.
    final absent = await f.client.post(
      Uri.parse('${f.pod.baseUrl}accessControl/groupIndex'),
      headers: f.headers(bearer: plain),
      body: jsonEncode({'groupId': '99', 'after': null}),
    );
    expect(absent.body, reply.body);
  });
}
