// Without a sharing policy a viewer sees only their own account's personal
// data (privacy-scope spec, "Without a policy a viewer sees own data and org
// records"). The call-log reads here go through the endpoint, so they cross
// the live-session lookup, the scope's owner-filtered receipts and the
// delivery exit together.
import 'package:kaname_server/src/esi/esi_call_log_endpoint.dart';
import 'package:kaname_server/src/esi/esi_call_log_store.dart'
    show EsiCallLogStore;
import 'package:kaname_server/src/esi/sso_sessions.dart';
import 'package:kaname_server/src/generated/protocol.dart';
import 'package:serverpod/serverpod.dart';
import 'package:test/test.dart';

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

      test('borrowed cursors return own rows or denied', () async {
        final owner = await pilot([30]);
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
      });
    },
  );
}
