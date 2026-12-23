// Without a sharing policy a viewer sees only their own account's personal
// data (privacy-scope spec, "Without a policy a viewer sees own data and org
// records"). The call-log reads here go through the endpoint, so they cross
// the live-session lookup, the scope's owner-filtered receipts and the
// delivery exit together.
import 'dart:convert';

import 'package:kaname_esi_sso/kaname_esi_sso.dart'
    show ScopeLevel, ScopePolicy;
import 'package:kaname_server/src/affiliation/member_state_reader.dart';
import 'package:kaname_server/src/affiliation/org_tree_config.dart';
import 'package:kaname_server/src/esi/character_permission.dart';
import 'package:kaname_server/src/esi/esi_call_log_endpoint.dart';
import 'package:kaname_server/src/esi/esi_call_log_store.dart'
    show EsiCallLogStore;
import 'package:kaname_server/src/esi/sso_sessions.dart';
import 'package:kaname_server/src/generated/protocol.dart';
import 'package:kaname_server/src/privacy/privacy_scope.dart';
import 'package:kaname_server/src/sharing/sharing_policy_store.dart';
import 'package:serverpod/serverpod.dart';
import 'package:test/test.dart';

import '../support/account_link.dart';
import '../support/character_fixture.dart';
import '../support/opener.dart' show testStore;
import '../support/ordered_account.dart';
import '../support/test_access.dart';
import '../test_tools/serverpod_test_tools.dart';

const _assets = 'GetCharactersCharacterIdAssets';

/// One signed-in account: its id, its exact session and its characters.
typedef _Pilot = ({int account, int session, List<int> characters});

void main() {
  withServerpod(
    'Own data without a sharing policy',
    rollbackDatabase: RollbackDatabase.disabled,
    (builder, endpoints) {
      final now = DateTime.utc(2090, 3, 10, 12);
      late Session session;

      TestSessionBuilder signed(_Pilot pilot) => builder.copyWith(
        authentication: AuthenticationOverride.authenticationInfo(
          '${pilot.account}',
          {},
          authId: '${pilot.session}',
        ),
      );

      /// Inserts an account whose first character is its main and signer.
      Future<_Pilot> pilot(List<int> characters) => session.db.transaction((
        tx,
      ) async {
        final identities = [
          for (final character in characters)
            await SsoIdentityRow.db.insertRow(
              session,
              SsoIdentityRow(
                characterId: character,
                owner: 'own-data-$character',
                characterName: 'Pilot $character',
                blocked: false,
              ),
              transaction: tx,
            ),
        ];
        final account = (await MemberAccountRow.db.insertRow(
          session,
          MemberAccountRow(mainIdentityId: identities.first.id),
          transaction: tx,
        )).id!;
        for (final identity in identities) {
          await SsoIdentityRow.db.updateRow(
            session,
            identity.copyWith(accountId: account),
            transaction: tx,
          );
        }
        final signer = await SsoSessionRow.db.insertRow(
          session,
          SsoSessionRow(
            digest: 'own-data-${characters.first}',
            identityId: identities.first.id!,
            accountId: account,
            expiresAt: DateTime.utc(2100),
          ),
          transaction: tx,
        );
        return (account: account, session: signer.id!, characters: characters);
      });

      Future<void> receipt(
        DateTime at, {
        required int? member,
        required int character,
        int ownershipGeneration = 0,
      }) => EsiCallLogRow.db.insertRow(
        session,
        EsiCallLogRow(
          recordedAt: at,
          operation: _assets,
          outcome: 'success',
          status: 200,
          cost: 1,
          latencyMicros: 10,
          memberId: member,
          characterId: character,
          ownershipGeneration: ownershipGeneration,
        ),
      );

      setUp(() async {
        session = builder.build();
        addTearDown(session.close);
        await session.db.unsafeExecute(
          'TRUNCATE esi_call_log_entry, esi_call_log_exclusion, '
          'esi_call_log_seal, esi_session, access_group_session, '
          'access_group_search_window, character_affiliation, esi_identity, '
          'member_account, access_group, access_group_member, '
          'access_group_manager, access_group_grant',
        );
        SsoSessions(now: () => now).bind(session.serverpod);
        bindTestAccess(session.serverpod);
        // A fresh reader per test: no busy slot or cached page carries over.
        EsiCallLogReads(EsiCallLogStore(now: () => now))
            .bind(session.serverpod);
      });

      test('administrator call log holds only own receipts', () async {
        final admin = await pilot([10, 11, 12]);
        final other = await pilot([20]);
        await session.db.transaction(
          (tx) => assignTestAdministrator(session, tx, admin.account),
        );
        await session.db.unsafeExecute(
          'UPDATE esi_identity SET blocked = true WHERE "characterId" = 12',
        );
        final hour = now.subtract(const Duration(hours: 1));
        // Own receipts on the main and on a linked alt.
        await receipt(hour, member: admin.account, character: 10);
        await receipt(hour, member: admin.account, character: 11);
        // A blocked alt of the administrator's own account.
        await receipt(hour, member: admin.account, character: 12);
        // Another account's receipt in the same period.
        await receipt(hour, member: other.account, character: 20);
        // Attributed to the administrator, but the character now sits on the
        // other account: the receipt's character is not linked to the viewer.
        await receipt(hour, member: admin.account, character: 20);
        // The administrator's character, attributed to the other account.
        await receipt(hour, member: other.account, character: 10);
        // The administrator's own character from an earlier ownership.
        await receipt(
          hour,
          member: admin.account,
          character: 10,
          ownershipGeneration: 3,
        );
        // An authenticated receipt without an owner.
        await receipt(hour, member: null, character: 10);

        final page = await endpoints.esiCallLog.ownRows(signed(admin), null);

        expect(page.status, 'ok');
        expect(page.next, isNull);
        expect(
          page.rows.map((row) => row.characterId),
          unorderedEquals(['10', '11']),
        );
        final otherPage = await endpoints.esiCallLog.ownRows(
          signed(other),
          null,
        );
        expect(otherPage.rows.map((row) => row.characterId), ['20']);
      });

      /// Installs the organisation tree and member-state rules.
      void rules(String tree, String policy) {
        final env = {
          'KANAME_ORG_TREE': tree,
          'KANAME_MEMBER_STATE_RULES': policy,
        };
        MemberStateReader.install(session.serverpod, readOrgTree(env), env);
      }

      /// Records [corporation] for [character] as the affiliation job does.
      Future<void> affiliate(int character, int corporation) async {
        final identity = (await SsoIdentityRow.db.findFirstRow(
          session,
          where: (t) => t.characterId.equals(character),
        ))!.id!;
        final store = testStore(session);
        final saved = await store.save(await store.allocateOrder(), now, [
          (identityId: identity, corporationId: corporation, allianceId: null),
        ]);
        expect(saved, isTrue);
      }

      /// Adds [account] to a new group called [label].
      Future<void> member(int account, String label) async {
        final group = await AccessGroupRow.db.insertRow(
          session,
          AccessGroupRow(label: label),
        );
        await AccessGroupMemberRow.db.insertRow(
          session,
          AccessGroupMemberRow(groupId: group.id!, accountId: account),
        );
      }

      List<String> ids(List<OrderedCharacter> cards) => [
        for (final card in cards) card.characterId,
      ];

      test('borrowed cursors return own rows or denied', () async {
        // The owner's second character sorts after every lender character.
        final owner = await pilot([30, 2000]);
        final lender = await pilot([40]);
        for (final hours in [1, 3, 5]) {
          await receipt(
            now.subtract(Duration(hours: hours)),
            member: owner.account,
            character: 30,
          );
        }
        for (final hours in [2, 4]) {
          await receipt(
            now.subtract(Duration(hours: hours)),
            member: lender.account,
            character: 40,
          );
        }
        final lent = await endpoints.esiCallLog.ownRows(signed(lender), null);
        expect(lent.rows, hasLength(2));

        for (final borrowed in lent.rows.map((row) => row.cursor)) {
          final page = await endpoints.esiCallLog.ownRows(
            signed(owner),
            borrowed,
          );
          expect(page.status, 'ok');
          expect(page.rows.map((row) => row.characterId).toSet(), {'30'});
          // A cursor is only a position: the rows after it are the owner's.
          expect(
            page.rows.every(
              (row) => row.recordedAt.isBefore(borrowed.recordedAt),
            ),
            isTrue,
          );
          expect(page.rows, isNotEmpty);
        }

        final forged = await endpoints.esiCallLog.ownRows(
          signed(owner),
          EsiCallLogCursor(recordedAt: now, id: 'not-a-number'),
        );
        expect(forged.status, 'denied');
        expect(forged.rows, isEmpty);

        // Roster cursors: a lender with 51 characters has a second page.
        final crowd = await pilot([for (var c = 1000; c < 1051; c++) c]);
        final ordered = await endpoints.memberRoster.ordered(
          signed(crowd),
          null,
        );
        expect(ordered.next, isNotNull);
        final borrowedOrdered = await endpoints.memberRoster.ordered(
          signed(owner),
          ordered.next,
        );
        expect(borrowedOrdered.status, OrderedRosterStatus.denied);
        expect(borrowedOrdered.characters, isEmpty);
        expect(borrowedOrdered.main, isNull);

        final legacy = await endpoints.memberRoster.page(signed(crowd), null);
        expect(legacy.next, '1049');
        final borrowedPage = await endpoints.memberRoster.page(
          signed(owner),
          legacy.next,
        );
        expect(borrowedPage.status, MemberRosterStatus.ok);
        expect(borrowedPage.accountId, '${owner.account}');
        // A page cursor is only a position: the rows after it are the owner's.
        expect(borrowedPage.characters.map((c) => c.characterId), ['2000']);
        expect(borrowedPage.main!.characterId, '30');
      });

      test('roster and counts hold only own account', () async {
        rules('corporation:40', 'tree=member');
        final viewer = await pilot([50, 51]);
        final other = await pilot([60, 61, 62]);
        // Both accounts hold characters in the same corporation.
        for (final character in [50, 51, 60, 61, 62]) {
          await affiliate(character, 40);
        }
        await member(viewer.account, 'Logistics');
        await member(other.account, 'Scouts');

        final page = await endpoints.memberRoster.ordered(signed(viewer), null);

        expect(page.status, OrderedRosterStatus.ok);
        expect(ids(page.characters), ['50', '51']);
        expect(page.main!.characterId, '50');
        expect(page.signing!.characterId, '50');
        expect(page.total, 2);
        expect(page.renewals, 0);
        final access = page.access!;
        expect(access.rank, MemberState.member);
        expect(access.contributorCount, 2);
        expect(access.corporationCount, 1);
        expect(
          access.contributors.map((c) => c.characterId),
          unorderedEquals(['50', '51']),
        );
        expect(access.groups, ['Logistics']);
        expect(access.groupCount, 1);

        final legacy = await endpoints.memberRoster.page(signed(viewer), null);
        expect(legacy.status, MemberRosterStatus.ok);
        expect(legacy.accountId, '${viewer.account}');
        expect(legacy.accountState, MemberState.member);
        expect(legacy.characters.map((c) => c.characterId), ['50', '51']);
        expect(legacy.next, isNull);

        for (final reply in [page.toString(), legacy.toString()]) {
          for (final foreign in ['Pilot 60', 'Pilot 61', 'Pilot 62']) {
            expect(reply, isNot(contains(foreign)));
          }
          expect(reply, isNot(contains('Scouts')));
        }
      });

      test('own-key helpers find a foreign and a missing character alike '
          '(design D14)', () async {
        rules('corporation:40', 'tree=member');
        final viewer = await pilot([50, 51]);
        // "Pilot 5" sorts before "Pilot 51": a consequence read that saw
        // the other account would name it as the remaining character.
        await pilot([5]);
        for (final character in [50, 51, 5]) {
          await affiliate(character, 40);
        }
        final rows = {
          for (final row in await SsoIdentityRow.db.find(session))
            row.characterId: row,
        };

        final read = await session.db.transaction((tx) async {
          final scope = (await PrivacyScopes.resolve(
            session,
            tx,
            (open) async => LiveViewer.forTest(
              viewer.account,
              viewer.session,
              transaction: tx,
            ),
          ))!;
          final sealed = await OwnRead.run(session, scope.readKey(), (
            key,
          ) async {
            final consequence = MemberStateReader.forPod(session.serverpod)
                .ownConsequence;
            return (
              identities: [
                for (final id in [50, 5, 999])
                  (await SsoSessions.ownIdentity(key, id))?.characterId,
              ],
              characters: [
                for (final id in [50, 5, 999])
                  await key.ownCharacter(id) != null,
              ],
              permissions: [
                for (final id in [50, 5])
                  await CharacterPermission.readOwn(key, rows[id]!) != null,
              ],
              owned: await consequence(key, rows[50]!.id!),
              foreign: await consequence(key, rows[5]!.id!),
            );
          });
          return OwnRead.open(session, sealed);
        });

        expect(read.identities, [50, null, null]);
        expect(read.characters, [true, false, false]);
        expect(read.permissions, [true, false]);
        expect(read.owned.rank, MemberState.member);
        expect(read.owned.remaining, MemberState.member);
        expect(read.owned.name, 'Pilot 51');
        // Another account's identity is not a target: the remaining own
        // character is still the best of the viewer's own.
        expect(read.foreign.name, 'Pilot 50');
      });

      test('org tree and group list are returned as before', () async {
        rules('corporation:40', 'tree=member');
        final admin = await pilot([70]);
        await affiliate(70, 40);
        await session.db.transaction(
          (tx) => assignTestAdministrator(session, tx, admin.account),
        );
        await member(admin.account, 'Logistics');
        final outsider = await pilot([71]);
        await member(outsider.account, 'Scouts');

        final page = await endpoints.memberRoster.ordered(signed(admin), null);

        expect(page.status, OrderedRosterStatus.ok);
        expect(page.access!.tree, 'corporation');
        expect(page.access!.treeId, '40');
        // The roster lists the viewer's own memberships, sorted by label.
        expect(page.access!.groups, ['Administrators', 'Logistics']);
        expect(page.access!.groupCount, 2);

        // The group list is an org record: the administrator lists every
        // group, the ones they are not in included.
        final index = await endpoints.accessControl.groupIndex(
          signed(admin),
          null,
          null,
        );
        expect(index.status, AccessStatus.ok);
        expect(
          index.groups.map((g) => g.label),
          containsAll(['Administrators', 'Logistics', 'Scouts']),
        );
      });

      test("affiliation change reaches only the owner's roster", () async {
        final owner = await pilot([80]);
        final other = await pilot([90]);
        final before = await endpoints.memberRoster.ordered(
          signed(owner),
          null,
        );
        expect(before.characters.single.affiliation, isNull);

        await affiliate(80, 41);

        final after = await endpoints.memberRoster.ordered(signed(owner), null);
        expect(after.characters.single.affiliation!.corporationId, '41');
        final legacy = await endpoints.memberRoster.page(signed(owner), null);
        expect(legacy.characters.single.affiliation!.corporationId, '41');

        final elsewhere = await endpoints.memberRoster.ordered(
          signed(other),
          null,
        );
        expect(ids(elsewhere.characters), ['90']);
        expect(elsewhere.characters.single.affiliation, isNull);
        expect(elsewhere.toString(), isNot(contains('41')));
        final otherLegacy = await endpoints.memberRoster.page(
          signed(other),
          null,
        );
        expect(otherLegacy.toString(), isNot(contains('"41"')));
        expect(otherLegacy.characters.single.affiliation, isNull);
      });
    },
  );

  group('Own data through the HTTP route', () {
    late CharacterFixture f;

    setUp(() async {
      f = CharacterFixture();
      await f.start(policy: ScopePolicy.personalSkills);
    });

    /// Adds a second account whose characters are [characters], signed in
    /// with the first.
    Future<int> otherAccount(List<int> characters) async {
      final info = await f.use(
        (s) => addTestSigner(
          s,
          character: characters.first,
          digest: ssoDigest('other-${characters.first}'),
          now: f.now,
          admin: false,
        ),
      );
      final account = int.parse(info.userIdentifier);
      for (final character in characters.skip(1)) {
        await f.sql(
          'INSERT INTO esi_identity ("characterId","accountId",owner,'
          '"characterName",blocked) VALUES '
          "($character,$account,'other','Elsewhere $character',false)",
        );
      }
      return account;
    }

    test('foreign skills are notAuthorized with no EVE request', () async {
      await otherAccount([500]);
      final foreign = await f.readSkills(id: 500);
      final missing = await f.readSkills(id: 999);

      expect(foreign.statusCode, 403, reason: foreign.body);
      expect(jsonDecode(foreign.body), {'status': 'notAuthorized'});
      // The same reply as a character that doesn't exist.
      expect(missing.statusCode, foreign.statusCode);
      expect(missing.body, foreign.body);
      expect(f.wires, isEmpty);
    });

    test('the widest and the empty audiences give an administrator equal '
        'replies', () async {
      final required = ScopePolicy.forSkills(1, ScopeLevel.required);
      final other = await otherAccount([500, 501]);
      EsiCallLogReads(f.history).bind(f.pod.pod);
      await f.seed(requiredPolicy: required);
      await f.seed(id: 500, requiredPolicy: required);
      await f.use((s) async {
        for (final (member, character) in [(f.account, 410), (other, 500)]) {
          await EsiCallLogRow.db.insertRow(
            s,
            EsiCallLogRow(
              recordedAt: f.now,
              operation: _assets,
              outcome: 'success',
              status: 200,
              cost: 1,
              latencyMicros: 10,
              memberId: member,
              characterId: character,
              ownershipGeneration: 0,
            ),
          );
        }
      });
      final policies = SharingPolicyStore.forPod(f.pod.pod)!;
      await policies.importAtStart(f.pod.pod);

      /// Saves every kind at Required for [everyone] or for nobody, and
      /// returns what the administrator then reads.
      Future<List<String>> read(int base, {required bool everyone}) async {
        final saved = await f.signedIn(
          (s) => policies.save(s, base, [
            for (final kind in SharingKind.values)
              SharingRule(
                kind: kind,
                level: SharingLevel.required,
                administrators: everyone,
                everyMember: everyone,
                groupIds: [],
              ),
          ]),
        );
        expect(saved, isA<SharingSaved>());
        final cards = await f.requestRoster();
        final roster = await f.requestRoster(path: 'memberRoster/page');
        final log = await f.requestRoster(
          path: 'esiCallLog',
          body: '{"method":"ownRows","after":null}',
        );
        final foreign = await f.readSkills(id: 500);
        for (final reply in [cards, roster, log]) {
          expect(reply.statusCode, 200, reason: reply.body);
          expect(reply.body, contains('410'));
        }
        expect(jsonDecode(foreign.body), {'status': 'notAuthorized'});
        return [cards.body, roster.body, log.body, foreign.body];
      }

      final nobody = await read(1, everyone: false);
      final everyone = await read(2, everyone: true);

      expect(everyone, nobody);
      expect((await f.ordered()).ids, unorderedEquals(['409', '410']));
      for (final foreign in ['500', '501', 'Elsewhere']) {
        expect(everyone.join(), isNot(contains(foreign)));
      }
      expect(f.wires, isEmpty);
    });

    test('link refusal names another account only after fresh proof', () async {
      f.skills = false;
      await otherAccount([411, 412]);
      // Without proof the member can only name the character: main
      // selection and details give the same reply as for no character.
      expect(await f.promote(411, '409'), 'refused');
      expect(await f.promote(999, '409'), 'refused');
      final foreignDetails = await f.post('character-access', {
        'characterId': '411',
      });
      final missingDetails = await f.post('character-access', {
        'characterId': '999',
      });
      expect(foreignDetails.statusCode, missingDetails.statusCode);
      expect(foreignDetails.body, missingDetails.body);
      expect(foreignDetails.body, isNot(contains('Elsewhere')));

      // With fresh EVE proof of that character, the refusal names it.
      f.approvedOwner = 'access-fixture';
      expect(await f.link(411), {
        'status': 'onAnotherAccount',
        'characterName': 'Name in JWT',
      });
      expect((await f.ordered()).ids, unorderedEquals(['409', '410']));
    });

    test('proven link absorbs a standalone account', () async {
      f.skills = false;
      final old = await otherAccount([411]);
      f.approvedOwner = 'access-fixture';

      final link = await f.link(411);

      expect(link['status'], 'absorbed');
      expect(link['characterId'], '411');
      expect((await f.ordered()).ids, unorderedEquals(['409', '410', '411']));
      expect(await f.use((s) => MemberAccountRow.db.findById(s, old)), isNull);
    });
  });
}
