/// The class catalogue: what every stored column and protocol model holds
/// (ADR 0027, design D5).
///
/// Tables are named here by enum value, never by SQL text: the SQL names live
/// in `fragments.dart`, the one privacy file that names tables in SQL. The
/// catalogue is `const`, so the bypass check can read it without running it.
library;

import 'package:kaname_core/kaname_core.dart';

/// What a stored column holds.
///
/// A column of a personal table holds one [DataClass] ([PersonalColumn]) or
/// is [internal]. A column of an org or public table is [org] or [internal];
/// its table's [SharedTableKind] says who may read it.
sealed class ColumnClass {
  const ColumnClass._();
}

/// A column that holds data of [dataClass] about a character or account.
final class PersonalColumn extends ColumnClass {
  /// Classes the column as [dataClass].
  const PersonalColumn(this.dataClass) : super._();

  /// The class of the data the column holds.
  final DataClass dataClass;
}

/// A column that holds an install or organisation record, or public data.
final class OrgColumn extends ColumnClass {
  const OrgColumn._() : super._();
}

/// A column no read for a person may select: a secret, a digest or an
/// operational fact only server code needs.
///
/// Scope fragments never select one. Where readers need a fact about an
/// internal column, the fragment projects that fact instead (see
/// [DerivedFact]). Only an own-account key's fragment selects a [steering]
/// one (design D14); a secret one is never selected.
final class InternalColumn extends ColumnClass {
  const InternalColumn._({this.steering = false}) : super._();

  /// Whether the column steers sign-in decisions about its owner's own rows,
  /// so an own-account key's fragment may select it.
  final bool steering;
}

/// The class of an org or public column.
const ColumnClass org = OrgColumn._();

/// The class of an internal column.
const ColumnClass internal = InternalColumn._();

/// The class of an internal column an own-account key may read (design D14).
const ColumnClass steering = InternalColumn._(steering: true);

const _characters = PersonalColumn(DataClass.charactersAndAlts);
const _affiliation = PersonalColumn(DataClass.corporationAndAlliance);
const _groups = PersonalColumn(DataClass.memberStateAndGroups);
const _requests = PersonalColumn(DataClass.esiRequestHistory);
const _devices = PersonalColumn(DataClass.signedInDevices);
const _permissions = PersonalColumn(DataClass.permissions);

/// A table that holds data about a character or account.
///
/// A scoped read names one only through `scope.table(...)`, which filters it
/// by the table's [PersonalTableEntry.visibility] for the viewer's account.
enum PersonalTable {
  /// `member_account`: the Kaname account and its main.
  memberAccount,

  /// `esi_identity`: a character linked to an account.
  esiIdentity,

  /// `esi_session`: a signed-in device.
  esiSession,

  /// `esi_token_vault`: a character's stored EVE credential.
  esiTokenVault,

  /// `esi_holder_assignment`: who holds a character's EVE access.
  esiHolderAssignment,

  /// `esi_scope_opt_in`: a character's consent to an optional permission.
  esiScopeOptIn,

  /// `esi_call_log_entry`: a receipt of an EVE request.
  esiCallLogEntry,

  /// `esi_call_log_exclusion`: an account left out of totals.
  esiCallLogExclusion,

  /// `character_affiliation`: a character's corporation and alliance.
  characterAffiliation,

  /// `access_group_member`: an account's membership of a group.
  accessGroupMember,

  /// `access_group_manager`: an account's management of a group.
  accessGroupManager,

  /// `access_group_session`: a session's group-reference key.
  accessGroupSession,

  /// `access_group_search_window`: an account's assignment search limit.
  accessGroupSearchWindow,
}

/// Who may read an org or public table.
enum SharedTableKind {
  /// Members of the install: organisation and install records.
  org,

  /// Anyone: static data and its status.
  public,
}

/// A table that holds no data about a character or account.
enum SharedTable {
  /// `access_group`: a group's name and state.
  accessGroup(SharedTableKind.org),

  /// `access_group_grant`: the capabilities a group grants.
  accessGroupGrant(SharedTableKind.org),

  /// `esi_call_log_seal`: the last sealed totals window.
  esiCallLogSeal(SharedTableKind.org),

  /// `sde_admin_operation`: an administrator's static-data operation.
  sdeAdminOperation(SharedTableKind.org),

  /// `sde_setting_write`: a write of the automatic-update setting.
  sdeSettingWrite(SharedTableKind.org),

  /// `sharing_policy_version`: a version of the sharing policy.
  sharingPolicyVersion(SharedTableKind.org),

  /// `sde_build`: a stored static-data build.
  sdeBuild(SharedTableKind.public),

  /// `sde_build_diff`: a comparison of two builds.
  sdeBuildDiff(SharedTableKind.public),

  /// `sde_build_revision`: the build-set revision.
  sdeBuildRevision(SharedTableKind.public),

  /// `sde_bundle`: a built static-data bundle.
  sdeBundle(SharedTableKind.public),

  /// `sde_bundle_bytes`: a bundle's bytes.
  sdeBundleBytes(SharedTableKind.public),

  /// `sde_check`: a check for a newer build.
  sdeCheck(SharedTableKind.public),

  /// `sde_import`: an import record.
  sdeImport(SharedTableKind.public),

  /// `sde_record`: a raw static-data record.
  sdeRecord(SharedTableKind.public),

  /// `sde_switch`: a switch between builds.
  sdeSwitch(SharedTableKind.public),

  /// `sde_category`.
  sdeCategory(SharedTableKind.public),

  /// `sde_constellation`.
  sdeConstellation(SharedTableKind.public),

  /// `sde_dogma_attribute`.
  sdeDogmaAttribute(SharedTableKind.public),

  /// `sde_dogma_attribute_category`.
  sdeDogmaAttributeCategory(SharedTableKind.public),

  /// `sde_dogma_effect`.
  sdeDogmaEffect(SharedTableKind.public),

  /// `sde_dogma_unit`.
  sdeDogmaUnit(SharedTableKind.public),

  /// `sde_group`.
  sdeGroup(SharedTableKind.public),

  /// `sde_market_group`.
  sdeMarketGroup(SharedTableKind.public),

  /// `sde_meta_group`.
  sdeMetaGroup(SharedTableKind.public),

  /// `sde_region`.
  sdeRegion(SharedTableKind.public),

  /// `sde_solar_system`.
  sdeSolarSystem(SharedTableKind.public),

  /// `sde_type`.
  sdeType(SharedTableKind.public),

  /// `sde_type_dogma`.
  sdeTypeDogma(SharedTableKind.public);

  const SharedTable(this.kind);

  /// Who may read the table.
  final SharedTableKind kind;
}

/// One condition of a personal table's visibility predicate.
///
/// A row is visible to a viewer only when every condition of its table holds
/// for the viewer's account. `fragments.dart` writes each condition into the
/// table's fragment; a fragment without one of them is a finding.
sealed class VisibilityCondition {
  const VisibilityCondition._();
}

/// The row's [column] holds the viewer's account.
final class OwnerColumn extends VisibilityCondition {
  /// Owns rows through [column].
  const OwnerColumn(this.column) : super._();

  /// The column that holds the owning account.
  final String column;
}

/// The row's [column] matches [throughColumn] of a [through] row whose
/// `accountId` is the viewer's account.
final class OwnerJoin extends VisibilityCondition {
  /// Owns rows through a join from [column] to [through]'s [throughColumn].
  const OwnerJoin({
    required this.column,
    required this.through,
    required this.throughColumn,
  }) : super._();

  /// The row's column that names the owner row.
  final String column;

  /// The table whose `accountId` owns the row.
  final PersonalTable through;

  /// The column of [through] that [column] matches.
  final String throughColumn;
}

/// The receipt's [characterColumn] is a character linked to the viewer's
/// account now.
final class CharacterLinked extends VisibilityCondition {
  /// Requires the character in [characterColumn] to be linked.
  const CharacterLinked(this.characterColumn) : super._();

  /// The row's character number column.
  final String characterColumn;
}

/// The linked character of [CharacterLinked] is not blocked.
final class CharacterUnblocked extends VisibilityCondition {
  /// Requires the linked character to be unblocked.
  const CharacterUnblocked() : super._();
}

/// The row's [generationColumn] is the linked character's current ownership
/// generation, so rows from an earlier ownership stay hidden.
final class SameOwnershipGeneration extends VisibilityCondition {
  /// Requires the generation in [generationColumn] to be current.
  const SameOwnershipGeneration(this.generationColumn) : super._();

  /// The row's ownership generation column.
  final String generationColumn;
}

/// The row's [ownerColumn] is the joined identity's current EVE owner, so a
/// consent given under an earlier owner stays hidden.
final class SameEveOwner extends VisibilityCondition {
  /// Requires the EVE owner in [ownerColumn] to be current.
  const SameEveOwner(this.ownerColumn) : super._();

  /// The row's EVE owner column.
  final String ownerColumn;
}

/// A fact a fragment projects about an internal column, in place of the
/// column.
final class DerivedFact {
  /// Projects [name] from internal [column].
  const DerivedFact(this.name, this.column);

  /// The projected name readers select.
  final String name;

  /// The internal column the fact is about.
  final String column;
}

/// A personal table's catalogue entry.
final class PersonalTableEntry {
  /// Catalogues a table's [columns], [visibility] and [facts].
  const PersonalTableEntry({
    required this.columns,
    required this.visibility,
    this.facts = const [],
  });

  /// Every column of the table and its class.
  final Map<String, ColumnClass> columns;

  /// The conditions a row must meet for the viewer to see it.
  final List<VisibilityCondition> visibility;

  /// Facts the fragment projects about internal columns.
  final List<DerivedFact> facts;
}

/// Every personal table: its columns, owner and visibility conditions.
const Map<PersonalTable, PersonalTableEntry> personalTables = {
  PersonalTable.memberAccount: PersonalTableEntry(
    columns: {
      'id': _characters,
      'mainIdentityId': _characters,
      'mainGeneration': _characters,
    },
    visibility: [OwnerColumn('id')],
  ),
  PersonalTable.esiIdentity: PersonalTableEntry(
    columns: {
      'id': _characters,
      'characterId': _characters,
      'owner': steering,
      'characterName': _characters,
      'blocked': _characters,
      'accountId': _characters,
      'wasDetached': steering,
      'ownershipGeneration': _characters,
      'authorityRevision': _permissions,
      'membershipRevision': _characters,
      'awaitingSignIn': _permissions,
      'transferRuntime': steering,
      'transferAttempt': steering,
      'linkDigest': internal,
      'linkExpiresAt': internal,
    },
    visibility: [OwnerColumn('accountId')],
  ),
  PersonalTable.esiSession: PersonalTableEntry(
    columns: {
      'id': _devices,
      'digest': internal,
      'identityId': _devices,
      'accountId': _devices,
      'expiresAt': _devices,
      'ref': _devices,
      'entryKey': _devices,
      'client': _devices,
      'system': _devices,
      'lastUsedAt': _devices,
    },
    visibility: [OwnerColumn('accountId')],
  ),
  PersonalTable.esiTokenVault: PersonalTableEntry(
    columns: {
      'id': _permissions,
      'characterId': _permissions,
      'holderKind': _permissions,
      'holderId': _permissions,
      'generation': _permissions,
      'status': _permissions,
      'sealedCredential': internal,
      'fence': internal,
      'leaseUntil': _permissions,
    },
    visibility: [
      OwnerJoin(
        column: 'characterId',
        through: PersonalTable.esiIdentity,
        throughColumn: 'characterId',
      ),
    ],
    facts: [DerivedFact('credentialPresent', 'sealedCredential')],
  ),
  PersonalTable.esiHolderAssignment: PersonalTableEntry(
    columns: {
      'id': _permissions,
      'characterId': _permissions,
      'phase': _permissions,
      'generation': _permissions,
      'vaultGeneration': _permissions,
      'proofDigest': internal,
      'grantFingerprint': _permissions,
      'requestedScopes': _permissions,
      'takeClosures': steering,
      'lastTakeClosureAt': steering,
      'takeOwnershipGeneration': steering,
    },
    visibility: [
      OwnerJoin(
        column: 'characterId',
        through: PersonalTable.esiIdentity,
        throughColumn: 'characterId',
      ),
    ],
  ),
  PersonalTable.esiScopeOptIn: PersonalTableEntry(
    columns: {
      'id': _permissions,
      'identityId': _permissions,
      'owner': internal,
      'scopeClass': _permissions,
      'policyFingerprint': _permissions,
    },
    visibility: [
      OwnerJoin(
        column: 'identityId',
        through: PersonalTable.esiIdentity,
        throughColumn: 'id',
      ),
      SameEveOwner('owner'),
    ],
  ),
  PersonalTable.esiCallLogEntry: PersonalTableEntry(
    columns: {
      'id': _requests,
      'recordedAt': _requests,
      'operation': _requests,
      'outcome': _requests,
      'status': _requests,
      'cost': _requests,
      'latencyMicros': _requests,
      'bucket': _requests,
      'memberId': _requests,
      'characterId': _requests,
      'accountExcluded': _requests,
      'ownershipGeneration': _requests,
    },
    visibility: [
      OwnerColumn('memberId'),
      CharacterLinked('characterId'),
      CharacterUnblocked(),
      SameOwnershipGeneration('ownershipGeneration'),
    ],
  ),
  PersonalTable.esiCallLogExclusion: PersonalTableEntry(
    columns: {'id': _requests, 'excludedAt': _requests},
    visibility: [OwnerColumn('id')],
  ),
  PersonalTable.characterAffiliation: PersonalTableEntry(
    columns: {
      'id': _affiliation,
      'identityId': _affiliation,
      'corporationId': _affiliation,
      'allianceId': _affiliation,
      'observedAt': _affiliation,
      'lookupOrder': internal,
    },
    visibility: [
      OwnerJoin(
        column: 'identityId',
        through: PersonalTable.esiIdentity,
        throughColumn: 'id',
      ),
    ],
  ),
  PersonalTable.accessGroupMember: PersonalTableEntry(
    columns: {
      'id': _groups,
      'groupId': _groups,
      'accountId': _groups,
      'addedIdentityId': _groups,
    },
    visibility: [OwnerColumn('accountId')],
  ),
  PersonalTable.accessGroupManager: PersonalTableEntry(
    columns: {
      'id': _groups,
      'groupId': _groups,
      'accountId': _groups,
      'addedIdentityId': _groups,
    },
    visibility: [OwnerColumn('accountId')],
  ),
  PersonalTable.accessGroupSession: PersonalTableEntry(
    columns: {
      'id': _devices,
      'sessionId': _devices,
      'secret': internal,
      'revision': _devices,
    },
    visibility: [
      OwnerJoin(
        column: 'sessionId',
        through: PersonalTable.esiSession,
        throughColumn: 'id',
      ),
    ],
  ),
  PersonalTable.accessGroupSearchWindow: PersonalTableEntry(
    columns: {
      'id': _groups,
      'accountId': _groups,
      'admitted': internal,
      'lastSearch': internal,
    },
    visibility: [OwnerColumn('accountId')],
  ),
};

/// Every column of every org and public table.
const Map<SharedTable, Map<String, ColumnClass>> sharedTables = {
  SharedTable.accessGroup: {
    'id': org,
    'label': org,
    'systemKey': org,
    'archivedAt': org,
    'creationDigest': internal,
  },
  SharedTable.accessGroupGrant: {
    'id': org,
    'groupId': org,
    'capabilityId': org,
  },
  SharedTable.esiCallLogSeal: {'id': org, 'windowEnd': org},
  SharedTable.sdeAdminOperation: {
    'id': org,
    'operationId': org,
    'kind': org,
    'expectedRevision': org,
    'state': org,
    'outcome': org,
    'failureReason': org,
    'activeBuild': org,
    'changedBuilds': org,
    'createdAt': org,
    'endedAt': org,
  },
  SharedTable.sdeSettingWrite: {
    'id': org,
    'writeId': org,
    'autoUpdate': org,
    'createdAt': org,
  },
  SharedTable.sharingPolicyVersion: {
    'id': org,
    'version': org,
    'createdAt': org,
    'source': org,
    'esiRevision': org,
    'rules': org,
  },
  SharedTable.sdeBuild: {
    'id': org,
    'build': org,
    'state': org,
    'importedAt': org,
    'activeMarker': org,
    'previousMarker': org,
    'held': org,
  },
  SharedTable.sdeBuildDiff: {
    'id': org,
    'fromBuild': org,
    'toBuild': org,
    'createdAt': org,
    'outcome': org,
    'failureReason': org,
    'report': org,
    'reportBytes': org,
  },
  SharedTable.sdeBuildRevision: {'id': org, 'revision': org},
  SharedTable.sdeBundle: {
    'id': org,
    'build': org,
    'outcome': org,
    'reason': org,
    'formatMajor': org,
    'formatMinor': org,
    'sha256': org,
    'size': org,
    'builtAt': org,
  },
  SharedTable.sdeBundleBytes: {
    'id': org,
    'build': org,
    'sha256': org,
    'bytes': org,
  },
  SharedTable.sdeCheck: {
    'id': org,
    'checkedAt': org,
    'trigger': org,
    'lookupStarted': org,
    'lookupStartedAt': org,
    'latestBuild': org,
    'outcome': org,
    'failureReason': org,
  },
  SharedTable.sdeImport: {
    'id': org,
    'build': org,
    'source': org,
    'startedAt': org,
    'finishedAt': org,
    'outcome': org,
    'failureReason': org,
    'fileCounts': org,
    'drift': org,
    'badRecords': org,
    'knownIds': org,
    'fieldCheck': org,
  },
  SharedTable.sdeRecord: {
    'id': org,
    'build': org,
    'file': org,
    'line': org,
    'key': org,
    'record': org,
  },
  SharedTable.sdeSwitch: {
    'id': org,
    'kind': org,
    'fromBuild': org,
    'toBuild': org,
    'at': org,
    'outcome': org,
    'failureReason': org,
  },
  SharedTable.sdeCategory: {
    'id': org,
    'build': org,
    'sdeId': org,
    'name': org,
    'published': org,
    'iconId': org,
    'raw': org,
  },
  SharedTable.sdeConstellation: {
    'id': org,
    'build': org,
    'sdeId': org,
    'regionId': org,
    'name': org,
    'factionId': org,
    'raw': org,
  },
  SharedTable.sdeDogmaAttribute: {
    'id': org,
    'build': org,
    'sdeId': org,
    'name': org,
    'displayName': org,
    'attributeCategoryId': org,
    'unitId': org,
    'defaultValue': org,
    'published': org,
    'highIsGood': org,
    'stackable': org,
    'raw': org,
  },
  SharedTable.sdeDogmaAttributeCategory: {
    'id': org,
    'build': org,
    'sdeId': org,
    'name': org,
    'description': org,
    'raw': org,
  },
  SharedTable.sdeDogmaEffect: {
    'id': org,
    'build': org,
    'sdeId': org,
    'name': org,
    'displayName': org,
    'effectCategoryId': org,
    'published': org,
    'isOffensive': org,
    'isAssistance': org,
    'raw': org,
  },
  SharedTable.sdeDogmaUnit: {
    'id': org,
    'build': org,
    'sdeId': org,
    'name': org,
    'displayName': org,
    'description': org,
    'raw': org,
  },
  SharedTable.sdeGroup: {
    'id': org,
    'build': org,
    'sdeId': org,
    'categoryId': org,
    'name': org,
    'published': org,
    'raw': org,
  },
  SharedTable.sdeMarketGroup: {
    'id': org,
    'build': org,
    'sdeId': org,
    'name': org,
    'parentGroupId': org,
    'hasTypes': org,
    'iconId': org,
    'raw': org,
  },
  SharedTable.sdeMetaGroup: {
    'id': org,
    'build': org,
    'sdeId': org,
    'name': org,
    'iconId': org,
    'raw': org,
  },
  SharedTable.sdeRegion: {
    'id': org,
    'build': org,
    'sdeId': org,
    'name': org,
    'factionId': org,
    'raw': org,
  },
  SharedTable.sdeSolarSystem: {
    'id': org,
    'build': org,
    'sdeId': org,
    'constellationId': org,
    'regionId': org,
    'name': org,
    'securityStatus': org,
    'securityClass': org,
    'raw': org,
  },
  SharedTable.sdeType: {
    'id': org,
    'build': org,
    'sdeId': org,
    'groupId': org,
    'name': org,
    'published': org,
    'volume': org,
    'capacity': org,
    'portionSize': org,
    'mass': org,
    'marketGroupId': org,
    'metaGroupId': org,
    'raw': org,
  },
  SharedTable.sdeTypeDogma: {'id': org, 'build': org, 'sdeId': org, 'raw': org},
};

/// What a protocol model holds, and so how it may leave the server.
enum ModelKind {
  /// Data about a character or account: sent only through a scope, an
  /// assignment scope, an issued credential or a released aggregate.
  personal,

  /// An organisation or install record, for members of the install.
  org,

  /// Data anyone may read.
  public,

  /// A status or outcome with no personal field: an enum, or the reply to
  /// the caller's own mutation.
  outcome,
}

/// Every protocol model without a table, by class name.
///
/// Table models are catalogued column by column in [personalTables] and
/// [sharedTables].
const Map<String, ModelKind> protocolModels = {
  // Access control.
  'AccessGroup': ModelKind.personal,
  'AccessGroupPage': ModelKind.personal,
  'AccessMutation': ModelKind.personal,
  'AccessStatus': ModelKind.outcome,
  'AccessSummary': ModelKind.personal,
  'AffiliationSweepPhase': ModelKind.org,
  'AffiliationSweepReport': ModelKind.org,
  'GroupAccount': ModelKind.personal,
  'GroupIssue': ModelKind.outcome,
  'GroupMatch': ModelKind.personal,
  'GroupPeople': ModelKind.personal,
  'GroupPerson': ModelKind.personal,
  'GroupRole': ModelKind.personal,
  'GroupSearch': ModelKind.personal,
  'InstallNameState': ModelKind.org,
  'InstallPolicyKind': ModelKind.org,
  'InstalledPolicyPage': ModelKind.org,
  'InstalledPolicyRow': ModelKind.org,
  'InstalledPolicySelector': ModelKind.org,
  'InstalledTreeKind': ModelKind.org,
  'SharingGroup': ModelKind.org,
  'SharingGroupPage': ModelKind.org,
  'SharingKind': ModelKind.org,
  'SharingLevel': ModelKind.org,
  'SharingPolicyPage': ModelKind.org,
  'SharingPolicySave': ModelKind.org,
  'SharingPolicySource': ModelKind.org,
  'SharingPolicyVersion': ModelKind.org,
  'SharingPolicyVersions': ModelKind.org,
  'SharingRule': ModelKind.org,
  'SharingSaveOutcome': ModelKind.org,
  // Affiliation jobs.
  'AffiliationFirstKnownArgs': ModelKind.personal,
  'AffiliationSweepArgs': ModelKind.org,
  // EVE sign-in, roster and call log.
  'EsiCallLogCursor': ModelKind.personal,
  'EsiCallLogReceipt': ModelKind.personal,
  'EsiCallLogPage': ModelKind.personal,
  'EsiRouteCount': ModelKind.personal,
  'EsiRouteCountPage': ModelKind.personal,
  'MemberAccountMutation': ModelKind.outcome,
  'MemberAccountStatus': ModelKind.outcome,
  'MemberAffiliation': ModelKind.personal,
  'MemberCharacter': ModelKind.personal,
  'MemberRosterPage': ModelKind.personal,
  'MemberRosterStatus': ModelKind.outcome,
  'MemberState': ModelKind.personal,
  'OrderedCharacter': ModelKind.personal,
  'OrderedRosterPage': ModelKind.personal,
  'OrderedRosterStatus': ModelKind.outcome,
  'OrganisationLabel': ModelKind.public,
  'RosterAccess': ModelKind.personal,
  'RosterReading': ModelKind.personal,
  // Health.
  'DependencyStatus': ModelKind.public,
  'HealthReport': ModelKind.public,
  // Static data.
  'AdminAnswer': ModelKind.org,
  'AdminAnswerOutcome': ModelKind.org,
  'AdminOperationAnswer': ModelKind.org,
  'AdminOperationReadState': ModelKind.org,
  'AdminOperationView': ModelKind.org,
  'BundleAnnouncement': ModelKind.public,
  'BundleAnnouncementNamed': ModelKind.public,
  'BundleAnnouncementNone': ModelKind.public,
  'NoWrites': ModelKind.public,
  'PublicReason': ModelKind.public,
  'SdeAdminOperationKind': ModelKind.org,
  'SdeAdminOperationOutcome': ModelKind.org,
  'SdeAdminOperationState': ModelKind.org,
  'SdeBuildDiffOutcome': ModelKind.public,
  'SdeBuildState': ModelKind.public,
  'SdeBundleOutcome': ModelKind.public,
  'SdeCheckOutcome': ModelKind.public,
  'SdeCheckTrigger': ModelKind.public,
  'SdeImportOutcome': ModelKind.public,
  'SdeImportSource': ModelKind.public,
  'SdeSwitchKind': ModelKind.public,
  'SdeSwitchOutcome': ModelKind.public,
  'SettingRevision': ModelKind.public,
  'StaticDataCcpLatest': ModelKind.public,
  'StaticDataChangeReport': ModelKind.public,
  'StaticDataCheckStatus': ModelKind.public,
  'StaticDataDiffStatus': ModelKind.public,
  'StaticDataImportStatus': ModelKind.public,
  'StaticDataReportChanges': ModelKind.public,
  'StaticDataReportFile': ModelKind.public,
  'StaticDataReportFileStatus': ModelKind.public,
  'StaticDataReportOutcome': ModelKind.public,
  'StaticDataStatus': ModelKind.public,
  'StaticDataStatusUnavailable': ModelKind.public,
  'StaticDataSwitchStatus': ModelKind.public,
  'WriteRevision': ModelKind.org,
};

/// Server types, not protocol models, that hold only the outcome of the
/// caller's own mutation (design D8): enums, revision tokens and identifiers
/// from the caller's own scope or fresh proof, never another account's
/// values.
///
/// [protocolModels] of kind [ModelKind.outcome] are outcomes too.
const Set<String> serverOutcomes = {
  // Remote sign-out.
  'SessionRevokeOutcome',
  // Link after fresh proof.
  'MemberLinkResult',
  'Linked',
  'LinkOwnershipChanged',
  'LinkRefused',
  'OnAnotherAccount',
  // Undo of a link.
  'UndoResult',
  // A scoped grant after fresh proof, and an opt-in change.
  'SsoGrantResult',
  'Granted',
  'GrantOwnershipChanged',
  'GrantRefused',
  'OptInResult',
  // A holder handoff step.
  'SsoHandoffStatus',
  // A removed skill permission.
  'PermissionRemoval',
};

/// Server types that hold only the operational end state of a background job
/// (design D2, D8): an enum or a count with no personal field.
///
/// [BackgroundWork.end] opens a sealed value of one of these types, and no
/// other.
const Set<String> operationalEnds = {
  // The affiliation sweep.
  'SweepEnd',
  // Pruning of receipts, sessions and search windows.
  'PrunedBatch',
};

/// Every live EVE operation the server calls that returns data about a
/// character, by its generated client method, and the class of that data
/// (ADR 0027, design D5).
///
/// The bypass check fails a call to an operation missing here, or classed
/// other than its data.
const Map<String, DataClass> liveSources = {
  // A character's skills, read for a viewer through a CharacterRead.
  'getCharactersCharacterIdSkills': DataClass.skills,
  // The anonymous affiliation lookup, run only by the affiliation sweep.
  'postCharactersAffiliation': DataClass.corporationAndAlliance,
};
