import 'package:kaname_esi_sso/kaname_esi_sso.dart';
import 'package:kaname_server/src/esi/sso_sessions.dart';
import 'package:test/test.dart';

import '../support/character_fixture.dart';
import '../support/test_access.dart';

void main() {
  late CharacterFixture f;
  setUp(() async {
    f = CharacterFixture();
    await f.start(policy: ScopePolicy.personalSkills);
    await f.seed();
    await f.sql(
      'UPDATE esi_identity SET "ownershipGeneration"=4 WHERE "characterId"=410',
    );
  });

  Future<List<List<Object?>>> stamps() => f.use((s) async {
    final rows = await s.db.unsafeQuery(
      'SELECT "memberId", "characterId", "ownershipGeneration", "accountExcluded" FROM esi_call_log_entry ORDER BY id',
    );
    return [for (final row in rows) row.toList()];
  });

  test('A delayed receipt keeps its admission snapshot', () async {
    f.beforeAppend = () async {
      f.beforeAppend = null;
      await f.sql(
        'INSERT INTO esi_call_log_exclusion(id, "excludedAt") VALUES (${f.account},now())',
      );
    };
    expect((await f.readSkills()).statusCode, 200);
    await f.drainReceipts();
    expect((await f.readSkills(bearer: f.alt)).statusCode, 200);
    await f.drainReceipts();
    expect(await stamps(), [
      [f.account, 410, 4, false],
      [f.account, 410, 4, true],
    ]);
  });

  test("An alt's grant serves another signer's request", () async {
    final other = newOAuthProof();
    final signer = await f.use(
      (s) => addTestSigner(s, character: 411, digest: ssoDigest(other)),
    );
    f.beforeAppend = () async {
      await f.sql(
        'UPDATE esi_identity SET "accountId"=NULL WHERE "characterId"=410',
      );
    };
    expect((await f.readSkills()).statusCode, 200);
    await f.drainReceipts();
    expect(await stamps(), [
      [f.account, 410, 4, false],
    ]);
    expect(await f.visible(f.main), isEmpty);
    await f.sql(
      'UPDATE esi_identity SET "accountId"=${signer.userIdentifier} WHERE "characterId"=410',
    );
    expect(await f.visible(other), isEmpty);
  });

  test("A linked target's receipt is visible", () async {
    expect((await f.readSkills()).statusCode, 200);
    await f.drainReceipts();
    expect(await f.visible(f.main), [410]);
    expect(await f.visible(f.alt), [410]);
    await f.remove();
    expect(await f.visible(f.main), [410]);
    f.now = f.now.add(const Duration(days: 7));
    expect(await f.visible(f.main), isEmpty);
  });

  test('A call admitted before transfer records its receipt late', () async {
    f.beforeAppend = () async {
      await f.sql(
        'UPDATE esi_identity SET "ownershipGeneration"=5 WHERE "characterId"=410',
      );
    };
    expect((await f.readSkills()).statusCode, 200);
    await f.drainReceipts();
    expect(await stamps(), [
      [f.account, 410, 4, false],
    ]);
    expect(await f.visible(f.main), isEmpty);
    expect(await f.visible(f.alt), isEmpty);
  });
}
