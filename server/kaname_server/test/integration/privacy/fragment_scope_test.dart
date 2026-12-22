// Every personal table, read through its fragment, gives a viewer scope only
// its own account's rows (design D2, D3). Two accounts hold one row each in
// every table; each viewer must see exactly its own.
import 'package:kaname_server/src/privacy/catalogue.dart';
import 'package:kaname_server/src/privacy/fragments.dart';
import 'package:kaname_server/src/privacy/privacy_scope.dart';
import 'package:serverpod/serverpod.dart';
import 'package:test/test.dart';

import '../support/character_fixture.dart';

const _accounts = [900, 901];

/// One row per account in every personal table, keyed by its own id: the
/// account's index plus 9000 (characters 90000 and up).
Future<void> _seed(Session s, Transaction tx) async {
  for (final (index, account) in _accounts.indexed) {
    final id = 9000 + index;
    final character = 90000 + index;
    await s.db.unsafeExecute('''
      INSERT INTO member_account (id) VALUES ($account);
      INSERT INTO esi_identity
        (id, "characterId", owner, "characterName", blocked, "accountId")
      VALUES ($id, $character, 'owner-$id', 'Pilot $id', false, $account);
      INSERT INTO esi_session (id, digest, "identityId", "accountId", "expiresAt")
      VALUES ($id, 'digest-$id', $id, $account,
        (now() AT TIME ZONE 'UTC') + interval '1 hour');
      INSERT INTO esi_token_vault
        (id, "characterId", "holderKind", "holderId", generation, status, fence)
      VALUES ($id, $character, 'server', 'holder-$id', 1, 'active', 1);
      INSERT INTO esi_holder_assignment (id, "characterId", phase, generation)
      VALUES ($id, $character, 'server', 1);
      INSERT INTO esi_scope_opt_in
        (id, "identityId", owner, "scopeClass", "policyFingerprint")
      VALUES ($id, $id, 'owner-$id', 'personal', 'policy');
      INSERT INTO esi_call_log_entry
        (id, "recordedAt", operation, outcome, "latencyMicros", "memberId",
         "characterId", "ownershipGeneration")
      SELECT $id, now() AT TIME ZONE 'UTC', 'op', 'ok', 1, $account,
        $character, "ownershipGeneration"
      FROM esi_identity WHERE id = $id;
      INSERT INTO esi_call_log_exclusion (id, "excludedAt")
      VALUES ($account, now() AT TIME ZONE 'UTC');
      INSERT INTO character_affiliation
        (id, "identityId", "corporationId", "observedAt", "lookupOrder")
      VALUES ($id, $id, 42, now() AT TIME ZONE 'UTC', 1);
      INSERT INTO access_group (id, label) VALUES ($id, 'Group $id');
      INSERT INTO access_group_member (id, "groupId", "accountId")
      VALUES ($id, $id, $account);
      INSERT INTO access_group_manager (id, "groupId", "accountId")
      VALUES ($id, $id, $account);
      INSERT INTO access_group_session (id, "sessionId", secret)
      VALUES ($id, $id, '\\x00'::bytea);
      INSERT INTO access_group_search_window
        (id, "accountId", admitted, "lastSearch")
      VALUES ($id, $account, '[]'::json, now() AT TIME ZONE 'UTC');
    ''', transaction: tx);
  }
  // Rows no viewer may see: each breaks one condition of its fragment.
  await s.db.unsafeExecute('''
    INSERT INTO esi_identity
      (id, "characterId", owner, "characterName", blocked, "accountId")
    VALUES (9002, 90002, 'owner-9002', 'Blocked 9002', true, 900);
    -- An opt-in from the character's former owner, and one on account 901's
    -- character that names account 900's owner.
    INSERT INTO esi_scope_opt_in
      (id, "identityId", owner, "scopeClass", "policyFingerprint")
    VALUES (9100, 9000, 'former-owner', 'corporation', 'policy'),
      (9101, 9001, 'owner-9000', 'corporation', 'policy');
    -- Receipts: another member on 900's character, 900 as member on 901's
    -- character, a former ownership generation, and a blocked character.
    INSERT INTO esi_call_log_entry
      (id, "recordedAt", operation, outcome, "latencyMicros", "memberId",
       "characterId", "ownershipGeneration")
    SELECT r.id, now() AT TIME ZONE 'UTC', 'op', 'ok', 1, r.member,
      r.character, i."ownershipGeneration" + r.shift
    FROM (VALUES (9100, 901, 90000, 0), (9101, 900, 90001, 0),
        (9102, 900, 90000, 1), (9103, 900, 90002, 0))
      AS r (id, member, character, shift)
    JOIN esi_identity AS i ON i."characterId" = r.character;
  ''', transaction: tx);
}

void main() {
  late CharacterFixture f;

  setUp(() async {
    f = CharacterFixture();
    await f.start();
  });

  test('every personal fragment gives each viewer only its own row', () async {
    final seen = await f.use(
      (s) => s.db.transaction((tx) async {
        await _seed(s, tx);
        final seen = <(int, PersonalTable), List<int>>{};
        for (final (index, account) in _accounts.indexed) {
          final scope = (await PrivacyScopes.resolve(
            s,
            tx,
            (open) async =>
                LiveViewer.forTest(account, 9000 + index, transaction: tx),
          ))!;
          for (final table in PersonalTable.values) {
            final rows = await scope.query(
              s,
              'SELECT r.id FROM ${scope.table(table)} AS r ORDER BY r.id',
              transaction: tx,
            );
            seen[(account, table)] = [for (final row in rows) row[0]! as int];
          }
        }
        return seen;
      }),
    );
    for (final (index, account) in _accounts.indexed) {
      for (final table in PersonalTable.values) {
        final own = switch (table) {
          PersonalTable.memberAccount ||
          PersonalTable.esiCallLogExclusion => [account],
          // The blocked character is still the account's own identity.
          PersonalTable.esiIdentity when account == 900 => [9000, 9002],
          _ => [9000 + index],
        };
        expect(seen[(account, table)], own, reason: '$table for $account');
      }
    }
  });

  // Design D14: a key fragment binds `@own_account`, which only
  // `OwnKey.query` supplies, so a viewer scope cannot run one.
  test('a key fragment does not run through scope.query', () async {
    for (final table in PersonalTable.values) {
      final outcome = await f.use(
        (s) => s.db.transaction((tx) async {
          final scope = (await PrivacyScopes.resolve(
            s,
            tx,
            (open) async => LiveViewer.forTest(900, 9000, transaction: tx),
          ))!;
          try {
            final rows = await scope.query(
              s,
              'SELECT r.id FROM ${ownFragment(table)} AS r',
              transaction: tx,
            );
            return 'ran: ${rows.length} rows';
          } on Object catch (error) {
            return error.toString();
          }
        }),
      );
      // The driver refuses the statement before sending it: the key's own
      // parameters are unbound.
      expect(
        outcome,
        matches(RegExp('Missing variable for `own_(account|proof)`')),
        reason: '$table',
      );
    }
  });
}
