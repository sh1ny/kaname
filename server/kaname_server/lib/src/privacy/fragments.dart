/// The owner-filtered table fragments and the SQL table names (ADR 0027,
/// design D1).
///
/// This is the one privacy file that names tables in SQL. A scoped read never
/// names a personal table: it reads `${scope.table(PersonalTable.x)}`, a
/// subquery that selects the table's non-internal columns and holds every
/// condition of the table's visibility predicate for `@scope_account`. The
/// scope binds that parameter itself (`PrivacyScope.query`).
///
/// Inside a fragment `t` is the filtered row and `o` the owner row it is
/// checked against. Each fragment keeps the column names of its table, so a
/// reader writes `FROM ${scope.table(...)} AS v` and selects `v."status"` as
/// it did from the table.
library;

import 'catalogue.dart';

/// The SQL name of a personal table.
extension PersonalTableName on PersonalTable {
  /// The table's name in SQL.
  String get sqlName => switch (this) {
    PersonalTable.memberAccount => 'member_account',
    PersonalTable.esiIdentity => 'esi_identity',
    PersonalTable.esiSession => 'esi_session',
    PersonalTable.esiTokenVault => 'esi_token_vault',
    PersonalTable.esiHolderAssignment => 'esi_holder_assignment',
    PersonalTable.esiScopeOptIn => 'esi_scope_opt_in',
    PersonalTable.esiCallLogEntry => 'esi_call_log_entry',
    PersonalTable.esiCallLogExclusion => 'esi_call_log_exclusion',
    PersonalTable.characterAffiliation => 'character_affiliation',
    PersonalTable.accessGroupMember => 'access_group_member',
    PersonalTable.accessGroupManager => 'access_group_manager',
    PersonalTable.accessGroupSession => 'access_group_session',
    PersonalTable.accessGroupSearchWindow => 'access_group_search_window',
  };
}

/// The SQL name of an org or public table.
extension SharedTableName on SharedTable {
  /// The table's name in SQL.
  String get sqlName => switch (this) {
    SharedTable.accessGroup => 'access_group',
    SharedTable.accessGroupGrant => 'access_group_grant',
    SharedTable.esiCallLogSeal => 'esi_call_log_seal',
    SharedTable.sdeAdminOperation => 'sde_admin_operation',
    SharedTable.sdeSettingWrite => 'sde_setting_write',
    SharedTable.sharingPolicyVersion => 'sharing_policy_version',
    SharedTable.sdeBuild => 'sde_build',
    SharedTable.sdeBuildDiff => 'sde_build_diff',
    SharedTable.sdeBuildRevision => 'sde_build_revision',
    SharedTable.sdeBundle => 'sde_bundle',
    SharedTable.sdeBundleBytes => 'sde_bundle_bytes',
    SharedTable.sdeCheck => 'sde_check',
    SharedTable.sdeImport => 'sde_import',
    SharedTable.sdeRecord => 'sde_record',
    SharedTable.sdeSwitch => 'sde_switch',
    SharedTable.sdeCategory => 'sde_category',
    SharedTable.sdeConstellation => 'sde_constellation',
    SharedTable.sdeDogmaAttribute => 'sde_dogma_attribute',
    SharedTable.sdeDogmaAttributeCategory => 'sde_dogma_attribute_category',
    SharedTable.sdeDogmaEffect => 'sde_dogma_effect',
    SharedTable.sdeDogmaUnit => 'sde_dogma_unit',
    SharedTable.sdeGroup => 'sde_group',
    SharedTable.sdeMarketGroup => 'sde_market_group',
    SharedTable.sdeMetaGroup => 'sde_meta_group',
    SharedTable.sdeRegion => 'sde_region',
    SharedTable.sdeSolarSystem => 'sde_solar_system',
    SharedTable.sdeType => 'sde_type',
    SharedTable.sdeTypeDogma => 'sde_type_dogma',
  };
}

/// The fragment that reads [table] for the scope's account.
///
/// Only `PrivacyScope.table` should call this: SQL that holds a fragment
/// runs only through `PrivacyScope.query`, which binds `@scope_account`.
String personalFragment(PersonalTable table) => switch (table) {
  PersonalTable.memberAccount => _memberAccount,
  PersonalTable.esiIdentity => _esiIdentity,
  PersonalTable.esiSession => _esiSession,
  PersonalTable.esiTokenVault => _esiTokenVault,
  PersonalTable.esiHolderAssignment => _esiHolderAssignment,
  PersonalTable.esiScopeOptIn => _esiScopeOptIn,
  PersonalTable.esiCallLogEntry => _esiCallLogEntry,
  PersonalTable.esiCallLogExclusion => _esiCallLogExclusion,
  PersonalTable.characterAffiliation => _characterAffiliation,
  PersonalTable.accessGroupMember => _accessGroupMember,
  PersonalTable.accessGroupManager => _accessGroupManager,
  PersonalTable.accessGroupSession => _accessGroupSession,
  PersonalTable.accessGroupSearchWindow => _accessGroupSearchWindow,
};

/// The fragment that reads [table] for an own-account key (design D14).
///
/// It equals [personalFragment] bound to `@own_account`, which only
/// `OwnKey.query` supplies, except that the identity and holder fragments
/// also select their `steering` columns and the holder fragment projects
/// `proofMatches` against `@own_proof` instead of the secret digest.
String ownFragment(PersonalTable table) => switch (table) {
  PersonalTable.esiIdentity => _ownEsiIdentity,
  PersonalTable.esiHolderAssignment => _ownEsiHolderAssignment,
  _ => personalFragment(table).replaceAll('@scope_account', '@own_account'),
};

const _ownEsiIdentity = '''
(SELECT t."id", t."characterId", t."owner", t."characterName", t."blocked",
    t."accountId", t."wasDetached", t."ownershipGeneration",
    t."authorityRevision", t."membershipRevision", t."awaitingSignIn",
    t."transferRuntime", t."transferAttempt"
  FROM esi_identity AS t
  WHERE t."accountId" = @own_account::bigint)''';

const _ownEsiHolderAssignment = '''
(SELECT t."id", t."characterId", t."phase", t."generation",
    t."vaultGeneration", t."grantFingerprint", t."requestedScopes",
    t."takeClosures", t."lastTakeClosureAt", t."takeOwnershipGeneration",
    COALESCE(t."proofDigest" = @own_proof::text, false) AS "proofMatches"
  FROM esi_holder_assignment AS t
  WHERE EXISTS (SELECT 1 FROM esi_identity AS o
    WHERE o."characterId" = t."characterId"
      AND o."accountId" = @own_account::bigint))''';

const _memberAccount = '''
(SELECT t."id", t."mainIdentityId", t."mainGeneration"
  FROM member_account AS t
  WHERE t."id" = @scope_account::bigint)''';

const _esiIdentity = '''
(SELECT t."id", t."characterId", t."characterName", t."blocked",
    t."accountId", t."ownershipGeneration", t."authorityRevision",
    t."membershipRevision", t."awaitingSignIn"
  FROM esi_identity AS t
  WHERE t."accountId" = @scope_account::bigint)''';

const _esiSession = '''
(SELECT t."id", t."identityId", t."accountId", t."expiresAt", t."ref",
    t."entryKey", t."client", t."system", t."lastUsedAt"
  FROM esi_session AS t
  WHERE t."accountId" = @scope_account::bigint)''';

const _esiTokenVault = '''
(SELECT t."id", t."characterId", t."holderKind", t."holderId",
    t."generation", t."status", t."leaseUntil",
    t."sealedCredential" IS NOT NULL AS "credentialPresent"
  FROM esi_token_vault AS t
  WHERE EXISTS (SELECT 1 FROM esi_identity AS o
    WHERE o."characterId" = t."characterId"
      AND o."accountId" = @scope_account::bigint))''';

const _esiHolderAssignment = '''
(SELECT t."id", t."characterId", t."phase", t."generation",
    t."vaultGeneration", t."grantFingerprint", t."requestedScopes"
  FROM esi_holder_assignment AS t
  WHERE EXISTS (SELECT 1 FROM esi_identity AS o
    WHERE o."characterId" = t."characterId"
      AND o."accountId" = @scope_account::bigint))''';

const _esiScopeOptIn = '''
(SELECT t."id", t."identityId", t."scopeClass", t."policyFingerprint"
  FROM esi_scope_opt_in AS t
  WHERE EXISTS (SELECT 1 FROM esi_identity AS o
    WHERE o."id" = t."identityId"
      AND o."accountId" = @scope_account::bigint
      AND o."owner" = t."owner"))''';

const _esiCallLogEntry = '''
(SELECT t."id", t."recordedAt", t."operation", t."outcome", t."status",
    t."cost", t."latencyMicros", t."bucket", t."memberId", t."characterId",
    t."accountExcluded", t."ownershipGeneration"
  FROM esi_call_log_entry AS t
  WHERE t."memberId" = @scope_account::bigint
    AND EXISTS (SELECT 1 FROM esi_identity AS o
      WHERE o."characterId" = t."characterId"
        AND o."accountId" = @scope_account::bigint
        AND NOT o."blocked"
        AND o."ownershipGeneration" = t."ownershipGeneration"))''';

const _esiCallLogExclusion = '''
(SELECT t."id", t."excludedAt"
  FROM esi_call_log_exclusion AS t
  WHERE t."id" = @scope_account::bigint)''';

const _characterAffiliation = '''
(SELECT t."id", t."identityId", t."corporationId", t."allianceId",
    t."observedAt"
  FROM character_affiliation AS t
  WHERE EXISTS (SELECT 1 FROM esi_identity AS o
    WHERE o."id" = t."identityId"
      AND o."accountId" = @scope_account::bigint))''';

const _accessGroupMember = '''
(SELECT t."id", t."groupId", t."accountId", t."addedIdentityId"
  FROM access_group_member AS t
  WHERE t."accountId" = @scope_account::bigint)''';

const _accessGroupManager = '''
(SELECT t."id", t."groupId", t."accountId", t."addedIdentityId"
  FROM access_group_manager AS t
  WHERE t."accountId" = @scope_account::bigint)''';

const _accessGroupSession = '''
(SELECT t."id", t."sessionId", t."revision"
  FROM access_group_session AS t
  WHERE EXISTS (SELECT 1 FROM esi_session AS o
    WHERE o."id" = t."sessionId"
      AND o."accountId" = @scope_account::bigint))''';

const _accessGroupSearchWindow = '''
(SELECT t."id", t."accountId"
  FROM access_group_search_window AS t
  WHERE t."accountId" = @scope_account::bigint)''';
