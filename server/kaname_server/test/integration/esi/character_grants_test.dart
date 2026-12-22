import 'dart:convert';

import 'package:kaname_esi_sso/kaname_esi_sso.dart';
import 'package:kaname_server/src/esi/sso_sessions.dart';
import 'package:kaname_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../support/character_fixture.dart';
import '../support/opener.dart';

void main() {
  late CharacterFixture f;
  setUp(() => f = CharacterFixture());

  Future<void> retired({int id = 410}) async {
    final details = await f.details(id: id);
    expect(details, containsPair('permission', 'none'));
    expect(details['canRead'], false);
    expect(details['canRemove'], false);
    expect(details['revision'], '1');
    await f.use((s) async {
      final target = (await SsoIdentityRow.db.findFirstRow(
        s,
        where: (t) => t.characterId.equals(id),
      ))!;
      expect(target.accountId, f.account);
      expect(
        await SsoOptInRow.db.count(
          s,
          where: (t) => t.identityId.equals(target.id!),
        ),
        0,
      );
      final row = (await SsoHolderRow.db.findFirstRow(
        s,
        where: (t) => t.characterId.equals(id),
      ))!;
      expect(
        [row.vaultGeneration, row.grantFingerprint, row.requestedScopes],
        [null, null, null],
      );
      expect(
        [row.generation, row.takeClosures, row.proofDigest],
        [7, 3, ssoDigest('saved proof')],
      );
      final grant = (await EsiTokenVaultRow.db.findFirstRow(
        s,
        where: (t) => t.characterId.equals(id),
      ))!;
      expect(
        [
          grant.status,
          grant.generation,
          grant.sealedCredential,
          grant.leaseUntil,
          grant.fence,
        ],
        ['parked', 2, null, null, 0],
      );
      expect(
        await inOpener(s, (open) => f.grants.liveAuthorization(open, target)),
        isNull,
      );
    });
    expect(f.exchanges, 0);
  }

  test('Remove required Skills', () async {
    final policy = ScopePolicy.parse(
      '{"revision":2,"enabledModules":["personalSkills"],"classes":{"characterSkills":"required"}}',
    )!;
    await f.start(policy: policy);
    await f.seed(requiredPolicy: policy);
    await f.seed(id: 409, requiredPolicy: policy);
    await f.sql(
      'UPDATE esi_token_vault SET "leaseUntil" = now(), fence = 3 WHERE "characterId" = 410',
    );
    expect((await f.details())['canRead'], true);
    final result = await f.remove();
    expect(jsonDecode(result.body), {'status': 'removed'});
    await retired();
    expect((await f.details(id: 409, bearer: f.alt))['canRead'], true);
    expect((await f.remove(id: 409, bearer: f.alt)).statusCode, 200);
    await retired(id: 409);
  });

  test('A removal whose lock wait spends the budget erases nothing '
      '(design D6)', () async {
    await f.start(policy: ScopePolicy.personalSkills);
    await f.seed();
    expect((await f.details())['canRemove'], true);
    // The eight-second budget runs out while the character lock is held.
    f.afterCharacterLock = (_) async {
      f.now = f.now.add(const Duration(seconds: 8));
    };

    final removal = await f.remove();
    final stale = await f.remove(revision: '5');

    // Both are budget expiries, not a removal or a stale target.
    expect(removal.statusCode, 503, reason: removal.body);
    expect(stale.statusCode, 503, reason: stale.body);
    expect(await f.use((s) => SsoOptInRow.db.count(s)), 1);
  });

  test('A session that expires in the lock wait stays ended', () async {
    await f.start(policy: ScopePolicy.personalSkills);
    await f.seed();
    final start = f.now;
    var lookups = 0;
    // Past the alt session's expiry once the lock is held, so the actor
    // lookup deletes it; the clock then steps back before the next lookup.
    f.afterCharacterLock = (_) async {
      f.now = start.add(const Duration(days: 2));
      f.onLiveLookup = () {
        if (++lookups == 2) f.now = start;
      };
    };
    final reply = await f.remove(bearer: f.alt);
    f.afterCharacterLock = null;
    f.onLiveLookup = null;
    expect(reply.statusCode, 401, reason: reply.body);
    expect(lookups, 2);
    final sessions = await f.use(
      (s) => SsoSessionRow.db.count(
        s,
        where: (t) => t.digest.equals(ssoDigest(f.alt)),
      ),
    );
    expect(sessions, 0);
    expect((await f.details())['canRead'], true);
  });

  test('A refusal with no permission to remove looks up once', () async {
    await f.start(policy: ScopePolicy.personalSkills);
    await f.seed();
    expect((await f.remove()).statusCode, 200);
    await retired();
    var lookups = 0;
    f.onLiveLookup = () => lookups++;
    final stale = await f.remove();
    final staleLookups = lookups;
    lookups = 0;
    final reply = await f.remove(revision: '1');
    f.onLiveLookup = null;
    expect(stale.body, contains('staleTarget'));
    expect(reply.statusCode, 403, reason: reply.body);
    // The lock saw the live session, so neither refusal looks it up again
    // (design D6).
    expect(lookups, staleLookups);
  });

  test('Remove optional Skills and approve again', () async {
    await f.start(policy: ScopePolicy.personalSkills);
    await f.seed();
    expect((await f.details())['canRead'], true);
    expect((await f.remove()).statusCode, 200);
    await retired();
    expect((await f.remove()).body, contains('staleTarget'));
    var lookups = 0;
    f.onLiveLookup = () => lookups++;
    expect(
      (await f.post('opt-in', {'enabled': true}, bearer: f.alt)).statusCode,
      200,
    );
    // The route's lookup and the one under the identity lock (design D6).
    expect(lookups, 2);
    f.onLiveLookup = null;
    final restored = await f.details();
    expect(restored['permission'], 'consent');
    expect(restored['canRead'], false);
    expect(restored['canAllow'], true);
  });

  test('Removal fails before commit', () async {
    await f.start(policy: ScopePolicy.personalSkills);
    await f.seed();
    final before = await f.details();
    await f.sql(
      'ALTER TABLE esi_identity ADD CONSTRAINT fixture_revision CHECK ("authorityRevision" = 0)',
    );
    expect((await f.remove()).statusCode, 503);
    expect(await f.details(), before);
    expect(before['canRead'], true);
  });

  test('Remove access for a blocked target', () async {
    await f.start(policy: ScopePolicy.personalSkills);
    await f.seed();
    await f.sql(
      'UPDATE esi_identity SET blocked = TRUE WHERE "characterId" = 410',
    );
    final details = await f.details();
    expect(details['blocked'], true);
    expect(details['canRead'], false);
    expect(details['canAllow'], false);
    expect(details['canRemove'], true);
    expect((await f.remove()).statusCode, 200);
    await retired();
    expect((await f.details())['blocked'], true);
  });

  for (final (label, policy, expected) in [
    ('An existing grant outlives the policy', null, 'unavailable'),
    (
      'A valid policy disables Skills',
      ScopePolicy.parse('{"revision":2,"enabledModules":[],"classes":{}}')!,
      'disabled',
    ),
  ]) {
    test(label, () async {
      await f.start(policy: policy);
      await f.seed();
      final detail = await f.details();
      expect(detail['policy'], expected);
      expect(detail['permission'], 'saved');
      expect(detail['canAllow'], false);
      expect(detail['canRead'], false);
      await f.sql(
        "UPDATE esi_token_vault SET status='dead', \"sealedCredential\"=NULL",
      );
      expect((await f.details())['permission'], 'renew');
      expect((await f.remove()).statusCode, 200);
      await retired();
    });
  }

  test('Consent exists without a grant', () async {
    await f.start(policy: ScopePolicy.personalSkills);
    await f.seed(consentOnly: true);
    final details = await f.details();
    expect(details['permission'], 'consent');
    expect(details['canRead'], false);
    expect(details['canMove'], false);
    expect((await f.remove()).statusCode, 200);
    final after = await f.details();
    expect(after['permission'], 'none');
    expect(after['revision'], '1');
  });

  test('Control returned without a new approval', () async {
    await f.start(policy: ScopePolicy.personalSkills);
    await f.seed();
    await f.sql('DELETE FROM esi_scope_opt_in');
    await f.sql(
      "UPDATE esi_token_vault SET status='parked', generation=2, \"sealedCredential\"=NULL",
    );
    await f.sql("UPDATE esi_holder_assignment SET phase='serverReserved'");
    final details = await f.details();
    expect(details['permission'], 'none');
    expect(details['canAllow'], true);
    expect(details['canRemove'], false);
    expect((await f.remove()).statusCode, 403);
  });

  test('a mismatched active generation never reports absent or retires a different grant', () async {
    await f.start(policy: ScopePolicy.personalSkills);
    await f.seed();
    await f.sql('UPDATE esi_token_vault SET generation=2');
    expect(
      (await f.post('character-access', {'characterId': '410'})).statusCode,
      503,
    );
    expect((await f.remove()).statusCode, 503);
    await f.use((s) async {
      expect((await EsiTokenVaultRow.db.findFirstRow(s))!.status, 'active');
      expect(await SsoOptInRow.db.count(s), 1);
    });
  });

  test(
    'Fresh scoped authorization commits the grant and holder together',
    () async {
      await f.start(policy: ScopePolicy.personalSkills);
      final attempt = await f.begin();
      f.beforeGrantCommit = () async => throw StateError('rollback');
      expect((await f.callback(attempt)).statusCode, 503);
      expect((await f.details())['revision'], '0');
      await f.use((s) async {
        expect(await SsoOptInRow.db.count(s), 0);
        expect(await SsoHolderRow.db.count(s), 0);
        expect(await EsiTokenVaultRow.db.count(s), 0);
      });
    },
  );

  test('Optional permission with no previous consent', () async {
    await f.start(policy: ScopePolicy.personalSkills);
    final a = await f.begin();
    expect((await f.details())['permission'], 'none');
    expect((await f.callback(a)).statusCode, 200);
    expect((await f.details())['canRead'], true);
    expect((await f.details())['revision'], '1');
    expect((await f.remove(revision: '1')).statusCode, 200);
    expect((await f.details())['canRead'], false);
    expect((await f.callback(await f.begin(revision: '2'))).statusCode, 200);
    expect((await f.details())['canRead'], true);
  });

  test("The main approves an alt's permission", () async {
    await f.start(policy: ScopePolicy.personalSkills);
    final a = await f.begin(native: true);
    final page = await f.callback(a);
    expect(
      page.body,
      contains(
        'Enter this code only in the Kaname app that started sign-in. Do not share it.',
      ),
    );
    final code = RegExp('<code>([^<]+)</code>').firstMatch(page.body)![1]!;
    expect((await f.complete(a, code: code)).statusCode, 200);
    expect((await f.details())['canRead'], true);
    expect((await f.details(id: 409))['permission'], 'none');
    expect(await f.use((s) => SsoSessionRow.db.count(s)), 2);
  });

  test('EVE approves the wrong character', () async {
    await f.start(policy: ScopePolicy.personalSkills);
    f.approvedCharacter = 409;
    final a = await f.begin();
    await f.callback(a);
    expect(await f.outcome(a), 'wrongCharacter');
    expect((await f.details())['revision'], '0');
    expect((await f.details(id: 409))['revision'], '0');
  });

  for (final (label, sql) in [
    (
      'Target eligibility changes while EVE is open',
      'UPDATE esi_identity SET blocked=TRUE WHERE "characterId"=410',
    ),
    (
      'A changed character list does not revive an attempt',
      'UPDATE esi_identity SET "authorityRevision"=2 WHERE "characterId"=410',
    ),
    ('The signer is revoked while EVE is open', 'DELETE FROM esi_session'),
    (
      'Unlinked target',
      'UPDATE esi_identity SET "accountId"=NULL WHERE "characterId"=410',
    ),
    (
      'Newer owner',
      'UPDATE esi_identity SET "ownershipGeneration"=2 WHERE "characterId"=410',
    ),
  ]) {
    test(label, () async {
      await f.start(policy: ScopePolicy.personalSkills);
      final a = await f.begin();
      await f.sql(sql);
      expect((await f.callback(a)).statusCode, 403);
      expect(await f.use((s) => SsoOptInRow.db.count(s)), 0);
      expect(await f.use((s) => EsiTokenVaultRow.db.count(s)), 0);
    });
  }

  test("The target's own fresh proof reveals a transfer", () async {
    await f.start(policy: ScopePolicy.personalSkills);
    await f.seed();
    f.approvedOwner = 'other-owner';
    final a = await f.begin();
    await f.callback(a);
    expect(await f.outcome(a), 'ownershipChanged');
    expect((await f.details(id: 409))['characterId'], '409');
    final target = await f.use(
      (s) => SsoIdentityRow.db.findFirstRow(
        s,
        where: (t) => t.characterId.equals(410),
      ),
    );
    expect(target!.accountId, isNull);
    expect(target.awaitingSignIn, true);
    expect(target.ownershipGeneration, 1);
    expect(await f.use((s) => SsoOptInRow.db.count(s)), 0);
    expect(
      (await f.use((s) => EsiTokenVaultRow.db.findFirstRow(s)))!.status,
      'parked',
    );
  });

  for (final consent in [true, false]) {
    test('A late exchange races removal: consent alone $consent', () async {
      await f.start(policy: ScopePolicy.personalSkills);
      await f.seed(consentOnly: consent);
      final a = await f.begin();
      f.beforeExchange = () async {
        expect((await f.remove()).statusCode, 200);
      };
      expect((await f.callback(a)).statusCode, 403);
      expect((await f.details())['permission'], 'none');
      expect((await f.details())['revision'], '1');
    });
  }

  test('Two approvals or a replay arrive out of order', () async {
    await f.start(policy: ScopePolicy.personalSkills);
    final older = await f.begin();
    final newer = await f.begin();
    expect((await f.callback(newer)).statusCode, 200);
    expect((await f.callback(older)).statusCode, 403);
    expect((await f.callback(newer)).statusCode, 400);
    expect((await f.details())['revision'], '1');
    expect((await f.details())['canRead'], true);
  });
}
