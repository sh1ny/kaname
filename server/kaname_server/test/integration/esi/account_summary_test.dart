import 'package:kaname_esi_sso/kaname_esi_sso.dart';
import 'package:kaname_server/src/affiliation/member_state_reader.dart';
import 'package:kaname_server/src/affiliation/org_tree_config.dart';
import 'package:test/test.dart';

import '../support/character_fixture.dart';
import '../support/ordered_account.dart';
import '../support/test_access.dart';

void main() {
  late CharacterFixture f;
  void rules(String tree, String policy) {
    final env = {'KANAME_ORG_TREE': tree, 'KANAME_MEMBER_STATE_RULES': policy};
    MemberStateReader.install(f.pod.pod, readOrgTree(env), env);
  }

  setUp(() async {
    f = CharacterFixture();
    await f.start(policy: ScopePolicy.personalSkills, admin: false);
    rules('corporation:40', 'tree=member,corporation:41=guest');
  });
  test('Linked characters have different roles', () async {
    await f.affiliation(409, 40);
    await f.affiliation(410, 41);
    final page = await f.ordered(bearer: f.alt);
    expect(page.cards.map((c) => c['state']), ['member', 'guest']);
    expect(page.field('access')['rank'], 'member');
    expect(page.field('access')['treeId'], '40');
    expect(f.wires, isEmpty);
  });
  test('Blocked or externally controlled character', () async {
    await f.seed();
    await f.sql('UPDATE esi_identity SET blocked=true WHERE "characterId"=410');
    await f.sql("UPDATE esi_token_vault SET status='dead'");
    final page = await f.ordered();
    expect(page['renewals'], 0);
    expect(page.cards.last['blocked'], true);
    expect(page.cards.last.field('reading')['canRead'], false);
    expect(page.toString(), isNot(contains('alt-owner')));
  });
  test('Limited and interrupted reading', () async {
    await f.seed();
    await f.sql("UPDATE esi_holder_assignment SET phase='toDevice'");
    final card = (await f.ordered()).cards.last.field('reading');
    expect(card['phase'], 'toDevice');
    expect(card['permission'], 'saved');
    expect(card['canRead'], false);
  });
  test(
    'Policy drift, unavailable evidence or a temporary EVE failure',
    () async {
      await f.seed();
      await f.sql("UPDATE esi_token_vault SET status='dead'");
      expect((await f.ordered())['renewals'], 1);
      await f.sql("UPDATE esi_scope_opt_in SET \"policyFingerprint\"='old'");
      final page = await f.ordered();
      expect(page['renewals'], 0);
      expect(page.cards.last.field('reading')['permission'], 'renew');
      await f.sql('UPDATE esi_token_vault SET generation=generation+1');
      expect((await f.ordered()).cards.last['reading'], isNull);
    },
  );
  test('Main and signer do not supply the account\'s rank', () async {
    await f.pad();
    await f.affiliation(509, 40);
    final page = await f.ordered(bearer: f.alt);
    final access = page.field('access');
    expect(access['rank'], 'member');
    expect(page.ids, isNot(contains('509')));
    expect(
      (access['contributors']! as List<Object?>)
          .cast<Map<String, Object?>>()
          .single['name'],
      'Equal',
    );
  });
  test('Removing the last contributor of a rank', () async {
    await f.use(
      (s) =>
          s.db.transaction((tx) => assignTestAdministrator(s, tx, f.account)),
    );
    await f.affiliation(409, 41);
    await f.affiliation(410, 40);
    final details = await f.details();
    expect(details['rank'], 'member');
    expect(details['remainingRank'], 'guest');
    expect(details['remainingName'], 'Fixture');
    await f.affiliation(409, 40);
    expect((await f.details())['remainingRank'], 'member');
  });
  test('Bounded explanation and older removal check', () async {
    await f.pad();
    rules('alliance:123', 'tree=member');
    await f.sql(
      '''INSERT INTO character_affiliation ("identityId","corporationId","allianceId","observedAt","lookupOrder") SELECT id, 100 + id % 4,123,'2026-01-01',1 FROM esi_identity WHERE "accountId"=${f.account} AND "characterId" < 421''',
    );
    final summary = (await f.ordered()).field('access');
    expect(summary['contributorCount'], 12);
    expect(summary['corporationCount'], 4);
    final contributors = (summary['contributors']! as List<Object?>)
        .cast<Map<String, Object?>>();
    expect(contributors, hasLength(3));
    expect(contributors.first['name'], 'Fixture');
  });
  test('An explicit guest without an organisation', () async {
    rules('', 'corporation:41=guest');
    await f.affiliation(410, 41);
    final summary = (await f.ordered()).field('access');
    expect(summary['rank'], 'guest');
    expect(summary['tree'], 'unconfigured');
  });
  test('Coalition, unavailable name or no contributor', () async {
    rules('coalition:50,51', 'tree=member');
    final summary = (await f.ordered()).field('access');
    expect(summary['tree'], 'coalition');
    expect(summary['contributorCount'], 0);
  });
  Future<void> memberships(int count) async {
    await f.sql(
      '''WITH added AS (INSERT INTO access_group (label) SELECT 'Team ' || n FROM generate_series(1,$count) n RETURNING id) INSERT INTO access_group_member ("groupId","accountId") SELECT id, ${f.account} FROM added''',
    );
  }

  test('An account belongs to and manages different groups', () async {
    await memberships(3);
    await f.sql(
      '''UPDATE access_group SET "archivedAt"='2026-01-01' WHERE label='Team 3' ''',
    );
    await f.sql(
      '''WITH added AS (INSERT INTO access_group (label) VALUES ('Managed') RETURNING id) INSERT INTO access_group_manager ("groupId","accountId") SELECT id, ${f.account} FROM added''',
    );
    expect((await f.ordered()).field('access')['groups'], ['Team 1', 'Team 2']);
  });
  test('Ten active memberships', () async {
    await memberships(10);
    final summary = (await f.ordered()).field('access');
    expect(summary['groupCount'], 10);
    expect(summary['groups'], [
      'Team 1',
      'Team 10',
      'Team 2',
      'Team 3',
      'Team 4',
      'Team 5',
    ]);
  });
}
