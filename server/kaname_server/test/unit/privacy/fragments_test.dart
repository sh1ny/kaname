import 'package:kaname_server/src/privacy/catalogue.dart';
import 'package:kaname_server/src/privacy/fragments.dart';
import 'package:test/test.dart';

/// The SQL table name of every personal table, as the models declare it.
const _personalNames = {
  PersonalTable.memberAccount: 'member_account',
  PersonalTable.esiIdentity: 'esi_identity',
  PersonalTable.esiSession: 'esi_session',
  PersonalTable.esiTokenVault: 'esi_token_vault',
  PersonalTable.esiHolderAssignment: 'esi_holder_assignment',
  PersonalTable.esiScopeOptIn: 'esi_scope_opt_in',
  PersonalTable.esiCallLogEntry: 'esi_call_log_entry',
  PersonalTable.esiCallLogExclusion: 'esi_call_log_exclusion',
  PersonalTable.characterAffiliation: 'character_affiliation',
  PersonalTable.accessGroupMember: 'access_group_member',
  PersonalTable.accessGroupManager: 'access_group_manager',
  PersonalTable.accessGroupSession: 'access_group_session',
  PersonalTable.accessGroupSearchWindow: 'access_group_search_window',
};

/// Collapses runs of whitespace, so layout never decides a match.
String _flat(String sql) => sql.replaceAll(RegExp(r'\s+'), ' ').trim();

/// The fragment's parts: its select items, table and predicate.
({List<String> select, String table, String where}) _parts(String fragment) {
  final match = RegExp(r'^\(SELECT (.+?) FROM (\w+) AS t WHERE (.+)\)$')
      .firstMatch(_flat(fragment));
  if (match == null) fail('not a fragment: $fragment');
  return (
    select: [for (final item in match.group(1)!.split(',')) item.trim()],
    table: match.group(2)!,
    where: match.group(3)!,
  );
}

/// The SQL each visibility condition must appear as in its fragment.
///
/// `t` is the filtered row and `o` the owner row it is checked against.
List<String> _conditionSql(VisibilityCondition condition) =>
    switch (condition) {
      OwnerColumn(:final column) => ['t."$column" = @scope_account::bigint'],
      OwnerJoin(:final column, :final through, :final throughColumn) => [
        'EXISTS (SELECT 1 FROM ${_personalNames[through]} AS o '
            'WHERE o."$throughColumn" = t."$column" '
            'AND o."accountId" = @scope_account::bigint',
      ],
      CharacterLinked(:final characterColumn) => [
        'EXISTS (SELECT 1 FROM esi_identity AS o '
            'WHERE o."characterId" = t."$characterColumn" '
            'AND o."accountId" = @scope_account::bigint',
      ],
      CharacterUnblocked() => ['AND NOT o."blocked"'],
      SameOwnershipGeneration(:final generationColumn) => [
        'AND o."ownershipGeneration" = t."$generationColumn"',
      ],
      SameEveOwner(:final ownerColumn) => ['AND o."owner" = t."$ownerColumn"'],
    };

void main() {
  test('every personal table has a fragment over its own table', () {
    expect(_personalNames.keys, unorderedEquals(PersonalTable.values));
    for (final table in PersonalTable.values) {
      expect(table.sqlName, _personalNames[table], reason: table.name);
      expect(_parts(personalFragment(table)).table, _personalNames[table]);
    }
  });

  test('every fragment selects exactly the columns that are not internal, '
      'and its derived facts', () {
    for (final MapEntry(key: table, value: entry) in personalTables.entries) {
      final selectable = [
        for (final MapEntry(key: column, value: use) in entry.columns.entries)
          if (use is! InternalColumn) 't."$column"',
        for (final DerivedFact(:name, :column) in entry.facts)
          't."$column" IS NOT NULL AS "$name"',
      ];
      expect(
        _parts(personalFragment(table)).select,
        unorderedEquals(selectable),
        reason: table.name,
      );
    }
  });

  test('every fragment holds every condition of its visibility predicate', () {
    for (final MapEntry(key: table, value: entry) in personalTables.entries) {
      final where = _parts(personalFragment(table)).where;
      expect(entry.visibility, isNotEmpty, reason: table.name);
      for (final condition in entry.visibility) {
        for (final sql in _conditionSql(condition)) {
          expect(where, contains(sql), reason: '${table.name}: $condition');
        }
      }
    }
  });

  test('each personal table is filtered by its owner column or owner join', () {
    VisibilityCondition owner(PersonalTable table) =>
        personalTables[table]!.visibility.first;
    for (final (table, column) in [
      (PersonalTable.memberAccount, 'id'),
      (PersonalTable.esiIdentity, 'accountId'),
      (PersonalTable.esiSession, 'accountId'),
      (PersonalTable.esiCallLogEntry, 'memberId'),
      (PersonalTable.esiCallLogExclusion, 'id'),
      (PersonalTable.accessGroupMember, 'accountId'),
      (PersonalTable.accessGroupManager, 'accountId'),
      (PersonalTable.accessGroupSearchWindow, 'accountId'),
    ]) {
      expect(
        owner(table),
        isA<OwnerColumn>().having((c) => c.column, 'column', column),
        reason: table.name,
      );
    }
    for (final (table, column, through, throughColumn) in [
      (
        PersonalTable.esiTokenVault,
        'characterId',
        PersonalTable.esiIdentity,
        'characterId',
      ),
      (
        PersonalTable.esiHolderAssignment,
        'characterId',
        PersonalTable.esiIdentity,
        'characterId',
      ),
      (
        PersonalTable.esiScopeOptIn,
        'identityId',
        PersonalTable.esiIdentity,
        'id',
      ),
      (
        PersonalTable.characterAffiliation,
        'identityId',
        PersonalTable.esiIdentity,
        'id',
      ),
      (
        PersonalTable.accessGroupSession,
        'sessionId',
        PersonalTable.esiSession,
        'id',
      ),
    ]) {
      expect(
        owner(table),
        isA<OwnerJoin>()
            .having((c) => c.column, 'column', column)
            .having((c) => c.through, 'through', through)
            .having((c) => c.throughColumn, 'throughColumn', throughColumn),
        reason: table.name,
      );
    }
  });

  test('call-log receipts need a linked, unblocked character on the same '
      'ownership generation', () {
    final where = _flat(personalFragment(PersonalTable.esiCallLogEntry));
    for (final condition in [
      't."memberId" = @scope_account::bigint',
      'o."characterId" = t."characterId"',
      'o."accountId" = @scope_account::bigint',
      'NOT o."blocked"',
      'o."ownershipGeneration" = t."ownershipGeneration"',
    ]) {
      expect(where, contains(condition));
    }
    expect(personalTables[PersonalTable.esiCallLogEntry]!.visibility, [
      isA<OwnerColumn>(),
      isA<CharacterLinked>(),
      isA<CharacterUnblocked>(),
      isA<SameOwnershipGeneration>(),
    ]);
  });

  test('the vault fragment projects credentialPresent, the lease, holder '
      'and generation, never the credential', () {
    final select = _parts(personalFragment(PersonalTable.esiTokenVault)).select;
    expect(
      select,
      containsAll([
        't."sealedCredential" IS NOT NULL AS "credentialPresent"',
        't."leaseUntil"',
        't."holderKind"',
        't."holderId"',
        't."generation"',
        't."status"',
      ]),
    );
    expect(select, isNot(contains('t."sealedCredential"')));
    expect(select, isNot(contains('t."fence"')));
  });

  test('internal columns are not selectable through any fragment', () {
    for (final (table, column) in [
      (PersonalTable.esiSession, 'digest'),
      (PersonalTable.esiIdentity, 'linkDigest'),
      (PersonalTable.accessGroupSession, 'secret'),
    ]) {
      expect(personalTables[table]!.columns[column], same(internal));
      final select = _parts(personalFragment(table)).select;
      expect(
        select.where((item) => item.contains('"$column"')),
        isEmpty,
        reason: '${table.name}.$column',
      );
    }
    for (final MapEntry(key: table, value: entry) in personalTables.entries) {
      final select = _parts(personalFragment(table)).select;
      expect(
        select.where((item) => item.contains('*')),
        isEmpty,
        reason: '${table.name} selects every column',
      );
      final facts = {for (final fact in entry.facts) fact.column};
      for (final MapEntry(key: column, value: use) in entry.columns.entries) {
        if (use is! InternalColumn || facts.contains(column)) continue;
        expect(
          select.where((item) => item.contains('"$column"')),
          isEmpty,
          reason: '${table.name}.$column',
        );
      }
    }
  });

  test('every fragment binds the account only through @scope_account', () {
    for (final table in PersonalTable.values) {
      final fragment = personalFragment(table);
      final names = {
        for (final match in RegExp(r'@(\w+)').allMatches(fragment))
          match.group(1),
      };
      expect(names, {'scope_account'}, reason: table.name);
    }
  });

  test('every shared table has its model table name', () {
    expect(SharedTable.accessGroup.sqlName, 'access_group');
    expect(SharedTable.accessGroupGrant.sqlName, 'access_group_grant');
    expect(SharedTable.esiCallLogSeal.sqlName, 'esi_call_log_seal');
    expect(
      SharedTable.sdeDogmaAttributeCategory.sqlName,
      'sde_dogma_attribute_category',
    );
    final names = {for (final table in SharedTable.values) table.sqlName};
    expect(names, hasLength(SharedTable.values.length));
    for (final table in SharedTable.values) {
      expect(sharedTables[table], isNotNull, reason: table.name);
      if (table.name.startsWith('sde')) {
        expect(table.sqlName, startsWith('sde_'), reason: table.name);
      }
    }
  });
}
