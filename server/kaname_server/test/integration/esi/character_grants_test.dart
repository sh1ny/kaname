import 'dart:convert';

import 'package:kaname_esi_sso/kaname_esi_sso.dart';
import 'package:kaname_server/src/esi/sso_sessions.dart';
import 'package:kaname_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../support/character_fixture.dart';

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
      expect(await f.grants.liveAuthorization(s, target), isNull);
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

  test('Remove optional Skills and approve again', () async {
    await f.start(policy: ScopePolicy.personalSkills);
    await f.seed();
    expect((await f.details())['canRead'], true);
    expect((await f.remove()).statusCode, 200);
    await retired();
    expect((await f.remove()).body, contains('staleTarget'));
    expect(
      (await f.post('opt-in', {'enabled': true}, bearer: f.alt)).statusCode,
      200,
    );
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
}
