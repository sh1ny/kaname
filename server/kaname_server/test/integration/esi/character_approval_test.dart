import 'dart:convert';

import 'package:kaname_esi_sso/kaname_esi_sso.dart';
import 'package:kaname_server/src/esi/sso_sessions.dart';
import 'package:kaname_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../support/character_fixture.dart';
import '../support/ordered_account.dart';
import '../support/test_access.dart';

void main() {
  late CharacterFixture f;
  setUp(() async {
    f = CharacterFixture();
    await f.start(policy: ScopePolicy.personalSkills);
  });

  test('EVE rejects a previously successful grant', () async {
    await f.seed();
    expect((await f.readSkills()).statusCode, 200);
    await f.sql("UPDATE esi_token_vault SET status='dead'");
    final page = await f.ordered();
    expect(page['renewals'], 1);
    expect(page.cards.last.field('reading')['needsRenewal'], true);
    expect(page.cards.last.field('reading')['canRead'], false);
    expect((await f.details())['needsRenewal'], true);
    await f.sql('DELETE FROM esi_scope_opt_in');
    expect((await f.details())['needsRenewal'], false);
    expect((await f.ordered())['renewals'], 0);
  });

  test('The main is not the affected character', () async {
    await f.seed();
    await f.sql("UPDATE esi_token_vault SET status='dead'");
    final a = await f.begin();
    f.approvedCharacter = 409;
    await f.callback(a);
    expect(await f.outcome(a), 'wrongCharacter');
    expect((await f.ordered(bearer: f.alt))['renewals'], 1);
    f.approvedCharacter = 410;
    final renewal = await f.begin();
    await f.callback(renewal);
    expect(await f.outcome(renewal), 'granted');
    expect((await f.ordered(bearer: f.alt))['renewals'], 0);
  });

  test('a cancelled or stale Allow cannot leave consent or broaden a later request', () async {
    final attempt = await f.begin();
    final reply = await f.client.get(
      f.uri('callback?error=access_denied&state=${attempt.state}'),
      headers: f.headers()
        ..remove('authorization')
        ..addAll({'cookie': attempt.cookie!}),
    );
    expect(reply.statusCode, 400);
    expect(await f.outcome(attempt), 'cancelled');
    final stale = await f.post('character-allow', {
      'characterId': '410',
      'permission': 'skills',
      'revision': '1',
      'proofDigest': 'a' * 64,
      'native': true,
      'nativeReturn': 1,
      'delivery': 'code',
    });
    expect(jsonDecode(stale.body), {'status': 'staleTarget'});
    expect((await f.details())['permission'], 'none');
    expect(f.exchanges, 0);
  });

  test('Native approval reports a verified transfer', () async {
    f.approvedOwner = 'new-owner';
    final a = await f.begin(native: true);
    final page = await f.callback(a);
    final code = RegExp('<code>([^<]+)</code>').firstMatch(page.body)![1]!;
    final reply = await f.complete(a, code: code);
    expect(reply.statusCode, 200);
    expect(jsonDecode(reply.body), {'status': 'ownershipChanged'});
    final row = await f.use(
      (s) => SsoIdentityRow.db.findFirstRow(
        s,
        where: (t) => t.characterId.equals(410),
      ),
    );
    expect(row!.accountId, isNull);
    expect(row.awaitingSignIn, isTrue);
    expect(await f.use((s) => SsoOptInRow.db.count(s)), 0);
    expect(await f.use((s) => EsiTokenVaultRow.db.count(s)), 0);
    expect((await f.complete(a, code: code)).statusCode, 400);
  });

  test('another session cannot finish a valid native grant', () async {
    final a = await f.begin(native: true);
    final page = await f.callback(a);
    final code = RegExp('<code>([^<]+)</code>').firstMatch(page.body)![1]!;
    expect((await f.complete(a, code: code, bearer: f.alt)).statusCode, 403);
    expect((await f.details())['permission'], 'none');
    expect((await f.details(id: 409))['permission'], 'none');
    // Rejecting another session must not consume the initiating app's grant.
    expect((await f.complete(a, code: code)).statusCode, 200);
    final revision = (await f.details())['revision']! as String;
    expect((await f.readSkills(revision: revision)).statusCode, 200);
  });

  Future<void> unchanged({int sessions = 2}) async {
    expect(await f.use((s) => SsoOptInRow.db.count(s)), 0);
    expect(await f.use((s) => EsiTokenVaultRow.db.count(s)), 0);
    expect(await f.use((s) => SsoHolderRow.db.count(s)), 0);
    expect(await f.use((s) => SsoSessionRow.db.count(s)), sessions);
  }

  for (final wrong in [true, false]) {
    final reason = wrong ? 'wrongCharacter' : 'missingSkills';
    test(
      'The native refusal page tells the pilot to enter the code: $reason',
      () async {
        f.skills = false;
        if (wrong) f.approvedCharacter = 409;
        final a = await f.begin(native: true);
        final response = await f.callback(a);
        expect(
          response.body,
          contains(
            wrong
                ? 'You approved as another character. Enter this code in Kaname, then try again there.'
                : "EVE didn't give Kaname the Skills permission. Enter this code in Kaname, then try again there.",
          ),
        );
        expect(
          response.body,
          contains(
            'Enter this code only in the Kaname app that started sign-in. Do not share it.',
          ),
        );
        expect(response.body, isNot(contains('Name in JWT')));
        expect(response.body, isNot(contains('refresh-secret')));
        final code = RegExp('<code>([^<]+)</code>')
            .firstMatch(response.body)![1]!;
        final invalid = await f.complete(
          a,
          code: code.startsWith('A') ? 'B' * 22 : 'A' * 22,
        );
        expect(invalid.statusCode, 400);
        expect(jsonDecode(invalid.body), {'status': 'invalidCode'});
        final reply = await f.complete(a, code: code);
        expect(jsonDecode(reply.body), {
          'status': reason,
          if (wrong) 'characterName': 'Fixture',
        });
        expect((await f.complete(a, code: code)).statusCode, 400);
        await unchanged();
      },
    );

    test(
      wrong
          ? 'A wrong approval ends in the EVE tab'
          : 'EVE returns too little access',
      () async {
        f.skills = false;
        if (wrong) f.approvedCharacter = 409;
        final a = await f.begin();
        final page = await f.callback(a);
        expect(
          page.body,
          contains(
            wrong
                ? 'You approved as another character, so go back to Kaname and try again there.'
                : "EVE didn't give Kaname the Skills permission. Nothing was saved.",
          ),
        );
        expect(page.body, contains('You can close this tab.'));
        expect(page.body, isNot(contains('Name in JWT')));
        expect(page.body, isNot(contains('<code>')));
        expect(jsonDecode((await f.complete(a)).body), {
          'status': 'settled',
          'outcome': reason,
        });
        await unchanged();
      },
    );
  }

  for (final (label, character) in [
    ('The connected app approved the wrong alt', 409),
    ('The approved character is outside this account', 411),
    ('The approved character has never signed in here', 412),
  ]) {
    test(label, () async {
      if (character == 411) {
        await f.use(
          (s) => addTestSigner(
            s,
            character: character,
            digest: ssoDigest(newOAuthProof()),
          ),
        );
      }
      f.approvedCharacter = character;
      final a = await f.begin();
      await f.callback(a);
      final input = {
        'characterId': '410',
        'attemptId': a.attempt,
        'proof': a.proof,
      };
      final named = await f.post(
        'character-mismatch',
        input,
        custom: f.cookie(f.main),
      );
      expect(jsonDecode(named.body), {
        'status': 'wrongCharacter',
        if (character == 409) 'characterName': 'Fixture',
      });
      final other = await f.post(
        'character-mismatch',
        input,
        custom: f.cookie(f.alt),
      );
      expect(other.statusCode, 403);
      final forged = await f.post('character-mismatch', {
        ...input,
        'proof': newOAuthProof(),
      }, custom: f.cookie(f.main));
      expect(forged.statusCode, 403);
      final local = await f.post('character-mismatch', {
        'characterId': '410',
        'approvedCharacter': '$character',
      });
      expect(local.body, named.body);
      f.now = f.now.add(const Duration(minutes: 5));
      expect(
        (await f.post(
          'character-mismatch',
          input,
          custom: f.cookie(f.main),
        )).statusCode,
        403,
      );
      await unchanged(sessions: character == 411 ? 3 : 2);
    });
  }

  test(
    'A different character approved on EVE: the target has since left',
    () async {
      final a = await f.begin();
      f.approvedCharacter = 409;
      await f.callback(a);
      await f.sql(
        'UPDATE esi_identity SET "authorityRevision"=2 WHERE "characterId"=410',
      );
      final lookup = await f.post('character-mismatch', {
        'characterId': '410',
        'attemptId': a.attempt,
        'proof': a.proof,
      }, custom: f.cookie(f.main));
      expect(lookup.statusCode, 403);
      expect(lookup.body, isNot(contains('Fixture')));
    },
  );

  test(
    'A native server approval returns the wrong character or too little access',
    () async {
      f.approvedCharacter = 409;
      final a = await f.begin(native: true);
      final result = await f.callback(a);
      final code = RegExp('<code>([^<]+)</code>').firstMatch(result.body)![1]!;
      final forged = await f.complete(a, code: code, bearer: f.alt);
      expect(forged.statusCode, 403);
      expect(forged.body, isNot(contains('Fixture')));
      final correct = await f.complete(a, code: code);
      expect(jsonDecode(correct.body), {
        'status': 'wrongCharacter',
        'characterName': 'Fixture',
      });
      await unchanged();
    },
  );

  test(
    'Approval with too little access expires with its native attempt',
    () async {
      f.skills = false;
      final a = await f.begin(native: true);
      final page = await f.callback(a);
      final code = RegExp('<code>([^<]+)</code>').firstMatch(page.body)![1]!;
      f.now = f.now.add(const Duration(minutes: 5));
      expect((await f.complete(a, code: code)).statusCode, 400);
      await unchanged();
    },
  );
}
