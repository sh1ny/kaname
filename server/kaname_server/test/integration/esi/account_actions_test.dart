import 'package:kaname_esi_sso/kaname_esi_sso.dart';
import 'package:kaname_server/src/affiliation/member_state_reader.dart';
import 'package:kaname_server/src/affiliation/org_tree_config.dart';
import 'package:kaname_server/src/esi/member_accounts.dart';
import 'package:kaname_server/src/esi/sso_sessions.dart';
import 'package:kaname_server/src/generated/protocol.dart';
import 'package:kaname_server/src/privacy/privacy_scope.dart';
import 'package:test/test.dart';

import '../support/account_change.dart';
import '../support/account_link.dart';
import '../support/character_fixture.dart';
import '../support/ordered_account.dart';
import '../support/test_access.dart';

void main() {
  late CharacterFixture f;
  setUp(() async {
    f = CharacterFixture();
    await f.start(policy: ScopePolicy.personalSkills);
    f.skills = false;
  });
  test('Choosing a main from details', () async {
    expect(await f.promote(410, '409', revision: '1'), 'refused');
    expect(await f.promote(410, '409'), 'mainChanged');
    final page = await f.ordered();
    expect(page.field('main')['characterId'], '410');
    expect(page.field('signing')['characterId'], '409');
    expect(await f.promote(409, '409'), 'refused');
  });
  test('The signer is removed', () async {
    expect(
      await f.detachChecked(await f.details(), bearer: f.alt),
      'selfUnlinked',
    );
    expect((await f.requestRoster(bearer: f.alt)).statusCode, 401);
    expect((await f.ordered()).ids, ['409']);
  });
  test('Removing the last contributor of a rank', () async {
    const env = {
      'KANAME_ORG_TREE': 'corporation:40',
      'KANAME_MEMBER_STATE_RULES': 'tree=member,corporation:41=guest',
    };
    MemberStateReader.install(f.pod.pod, readOrgTree(env), env);
    await f.affiliation(410, 40);
    await f.affiliation(409, 41);
    final original = await f.details();
    await f.affiliation(409, 40);
    expect(await f.detachChecked(original), 'refused');
    expect((await f.ordered()).ids, contains('410'));
    expect(await f.detachChecked(await f.details()), 'unlinked');
  });
  test('Link a new alt', () async {
    final link = await f.link(411);
    expect(link['status'], 'added');
    expect(link['characterId'], '411');
    expect(link['characterName'], 'Name in JWT');
    expect(
      DateTime.parse(link['expiresAt']! as String),
      f.now.add(const Duration(minutes: 5)),
    );
    expect((await f.link(412, current: false)), {'status': 'linked'});
    final persisted = await f.use(
      (s) => s.db.unsafeQuery(
        'SELECT "linkDigest" FROM esi_identity WHERE "characterId"=411',
      ),
    );
    expect(persisted.single.single, isNotNull);
    expect(persisted.single.single, isNot(link['undoProof']));
  });
  test('Existing, ineligible or transferred character', () async {
    expect((await f.link(410))['status'], 'alreadyLinked');
    final other = await f.use(
      (s) => addTestSigner(
        s,
        character: 411,
        digest: ssoDigest('other'),
        now: f.now,
      ),
    );
    f.approvedOwner = 'access-fixture';
    await f.sql(
      '''INSERT INTO esi_identity ("characterId","accountId",owner,"characterName",blocked) VALUES (412,${other.userIdentifier},'other','Elsewhere',false)''',
    );
    expect(await f.link(411), {
      'status': 'onAnotherAccount',
      'characterName': 'Name in JWT',
    });
    f.approvedOwner = 'new-owner';
    expect(await f.link(410), {
      'status': 'ownershipChanged',
      'characterName': 'Name in JWT',
    });
    expect((await f.ordered()).ids, ['409']);
  });
  test('An eligible standalone account closes', () async {
    final old = await f.use(
      (s) => addTestSigner(
        s,
        character: 411,
        digest: ssoDigest('standalone'),
        now: f.now,
        admin: false,
      ),
    );
    f.approvedOwner = 'access-fixture';
    final link = await f.link(411);
    expect(link['status'], 'absorbed');
    expect(await f.undo(link), 'undone');
    expect(
      await f.use(
        (s) => MemberAccountRow.db.findById(s, int.parse(old.userIdentifier)),
      ),
      isNull,
    );
  });
  test('Undo keeps permissions', () async {
    final link = await f.link(411);
    await f.seed(id: 411);
    await f.sql(
      'UPDATE esi_identity SET "authorityRevision"="authorityRevision"+1 WHERE "characterId"=411',
    );
    expect(await f.undo(link), 'undone');
    final row = await f.use(
      (s) => s.db.unsafeQuery(
        '''SELECT i."accountId", i."linkDigest", v.status, h.phase, o.id FROM esi_identity i JOIN esi_token_vault v USING ("characterId") JOIN esi_holder_assignment h USING ("characterId") JOIN esi_scope_opt_in o ON o."identityId"=i.id WHERE i."characterId"=411''',
      ),
    );
    expect(row.single, [null, null, 'active', 'serverHeld', isNotNull]);
  });
  test('Undo before the notice expires', () async {
    final link = await f.link(411);
    f.now = f.now.add(const Duration(minutes: 4));
    final replies = await Future.wait([f.undo(link), f.undo(link)]);
    expect(replies, unorderedEquals(['undone', 'refused']));
    expect((await f.ordered()).ids, ['409', '410']);
  });
  test('Expired or superseded proof', () async {
    final old = await f.link(411);
    expect(await f.undo(old, bearer: f.alt), 'refused');
    expect(await f.promote(410, '409'), 'mainChanged');
    expect(await f.promote(409, '410'), 'mainChanged');
    expect(await f.undo(old), 'refused');
    expect(await f.detachChecked(await f.details(id: 411)), 'unlinked');
    final relink = await f.link(411);
    expect(await f.undo(old), 'refused');
    f.now = f.now.add(const Duration(minutes: 5));
    expect(await f.undo(relink), 'expired');
    expect((await f.ordered()).ids, contains('411'));
  });
  test('Refused or late Undo against a changed roster', () async {
    final receipt = await f.link(411);
    final expired = await f.use((s) async {
      final viewer = (await f.sessions.viewerForRefresh(s, f.main))!;
      final store = MemberAccounts(
        f.sessions,
        f.history,
        afterActorLock: (_, _) async {
          f.now = f.now.add(const Duration(minutes: 5));
        },
      );
      return undoOf(
        store.undo(
          s,
          SessionById(LiveViewer.forTest(f.account, viewer.sessionId)),
          411,
          receipt['undoProof']! as String,
        ),
      );
    });
    expect(expired.name, 'expired');
    expect((await f.ordered()).ids, contains('411'));
  });
}
