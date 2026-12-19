import 'dart:convert';

import 'package:kaname_esi_sso/kaname_esi_sso.dart' show newOAuthProof;
import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../privacy/catalogue.dart';
import '../privacy/privacy_scope.dart';
import 'org_tree_config.dart';

/// One declaration in the order the installed member-state rules evaluate.
typedef InstalledMemberRule = ({
  InstalledPolicySelector selector,
  String? subject,
  MemberState state,
});

/// The installed tree and rule declarations, without any account observations.
final class InstalledMemberPolicy {
  const InstalledMemberPolicy._(this.tree, this.rules, this.boot);

  /// The parsed tree shared by admission and configuration projection.
  final OrgTree tree;

  /// Exact selectors in precedence order, without the unmatched outcome.
  final List<InstalledMemberRule> rules;

  /// An opaque stamp for this installed policy, changed on every boot.
  final String boot;

  /// Reads only the parsed startup configuration. An unbound pod has none.
  static InstalledMemberPolicy? forPod(Serverpod pod) =>
      MemberStateReader._installed[pod]?._configuration;

  /// Typed shape of the tree, independent of admission or its rules.
  InstalledTreeKind get installedTreeKind => switch (tree) {
    CorporationOrgTree() => InstalledTreeKind.corporation,
    AllianceOrgTree() => InstalledTreeKind.alliance,
    CoalitionOrgTree() => InstalledTreeKind.coalition,
    UnconfiguredOrgTree() => InstalledTreeKind.unconfigured,
  };

  /// Public organisation subject. Coalitions have no single EVE ID.
  int? get treeId => switch (tree) {
    CorporationOrgTree(:final corporationId) => corporationId,
    AllianceOrgTree(:final allianceId) => allianceId,
    _ => null,
  };
}

/// Derives member state from authoritative inputs at read time (ADR 0021).
///
/// This is an internal reader, not a viewer scope. Outbound roster data must
/// use the own-account roster store, and a failure is not a state of none.
final class MemberStateReader {
  const MemberStateReader._(this._policy, [this._configuration]);

  final InstalledMemberPolicy? _configuration;

  /// Declared organisation shape in the existing roster response.
  String get treeKind =>
      (_configuration?.installedTreeKind ?? InstalledTreeKind.unconfigured)
          .name;

  /// Public organisation subject. Coalitions have no single EVE ID.
  int? get treeId => _configuration?.treeId;

  static const _setting = 'KANAME_MEMBER_STATE_RULES';
  static const _maxBytes = 16 * 1024;
  static const _invalid = FormatException(
    'Invalid KANAME_MEMBER_STATE_RULES: expected at most 16 KiB of unique '
    'comma-separated tree=<state>, corporation:<id>=<state>, or '
    'alliance:<id>=<state> rules. Use member, guest, or none and positive '
    'decimal IDs.',
  );
  static final _decimal = RegExp(r'^[0-9]+$');
  static final _installed = Expando<MemberStateReader>();
  static const _noRules = MemberStateReader._(null);

  final Map<String, Object?>? _policy;

  /// Validates and binds the immutable deployment policy before listening.
  ///
  /// Throws [FormatException] without including the raw operator setting.
  static void install(
    Serverpod pod,
    OrgTree tree,
    Map<String, String> environment,
  ) {
    _installed[pod] = _parse(tree, environment[_setting]);
  }

  /// The rules for [pod]; an unconfigured pod has no rules.
  static MemberStateReader forPod(Serverpod pod) => _installed[pod] ?? _noRules;

  static MemberStateReader _parse(OrgTree tree, String? value) {
    final incarnation = newOAuthProof();
    if (value == null || value.isEmpty) {
      return MemberStateReader._(
        null,
        InstalledMemberPolicy._(tree, const [], incarnation),
      );
    }
    // Valid input is all ASCII, so its byte and code-unit counts are equal.
    if (value.length > _maxBytes) throw _invalid;
    final corporations = <String, int>{};
    final alliances = <String, int>{};
    int? inTree;
    for (final entry in value.split(',')) {
      final (selector, rank) = switch (entry.split('=')) {
        [final key, 'none'] => (key, 0),
        [final key, 'guest'] => (key, 1),
        [final key, 'member'] => (key, 2),
        _ => throw _invalid,
      };
      switch (selector.split(':')) {
        case ['tree'] when inTree == null:
          inTree = rank;
        case ['corporation', final id]:
          _add(corporations, id, rank);
        case ['alliance', final id]:
          _add(alliances, id, rank);
        case _:
          throw _invalid;
      }
    }
    final corporation = switch (tree) {
      CorporationOrgTree(:final corporationId) => corporationId,
      UnconfiguredOrgTree() || AllianceOrgTree() || CoalitionOrgTree() => null,
    };
    final treeAlliances = switch (tree) {
      AllianceOrgTree(:final allianceId) => {allianceId.toString(): true},
      CoalitionOrgTree(:final allianceIds) => {
        for (final id in allianceIds) id.toString(): true,
      },
      UnconfiguredOrgTree() || CorporationOrgTree() => const <String, bool>{},
    };
    return MemberStateReader._(
      {
        'corporations': jsonEncode(corporations),
        'alliances': jsonEncode(alliances),
        'treeCorporation': corporation,
        'treeAlliances': jsonEncode(treeAlliances),
        'treeRank': inTree,
      },
      InstalledMemberPolicy._(
        tree,
        List.unmodifiable([
          for (final entry in corporations.entries)
            (
              selector: InstalledPolicySelector.corporation,
              subject: entry.key,
              state: _state(entry.value),
            ),
          for (final entry in alliances.entries)
            (
              selector: InstalledPolicySelector.alliance,
              subject: entry.key,
              state: _state(entry.value),
            ),
          if (inTree case final rank?)
            (
              selector: InstalledPolicySelector.inTree,
              subject: null,
              state: _state(rank),
            ),
        ]),
        incarnation,
      ),
    );
  }

  static MemberState _state(int rank) => switch (rank) {
    2 => MemberState.member,
    1 => MemberState.guest,
    _ => MemberState.none,
  };

  static void _add(Map<String, int> rules, String digits, int rank) {
    final id = _decimal.hasMatch(digits)
        ? int.tryParse(digits, radix: 10)
        : null;
    if (id == null || id <= 0) throw _invalid;
    final key = id.toString();
    if (rules.containsKey(key)) throw _invalid;
    rules[key] = rank;
  }

  /// Reads the full state of an internally authorized [accountId].
  ///
  /// The caller owns the transaction and its statement budget. Errors from
  /// Postgres propagate so callers never substitute a partial result.
  Future<MemberState> readAccount(Opener open, int accountId) async {
    final rank = boundRankFor('@account::bigint');
    if (rank == null) return MemberState.none;
    final rows = await open.session.db.unsafeQuery(
      rank.sql,
      parameters: QueryParameters.named({
        ...rank.parameters,
        'account': accountId,
      }),
      transaction: open.transaction,
    );
    return _rank(rows.single.single);
  }

  static MemberState _rank(Object? value) => switch (value) {
    0 => MemberState.none,
    1 => MemberState.guest,
    2 => MemberState.member,
    _ => throw StateError('Invalid member-state rank.'),
  };

  /// Supplies the authoritative state projection to the live capability gate.
  ///
  /// [accountSql] is a module-owned SQL expression, never request input.
  /// The projection yields 0 for none, 1 for guest and 2 for member.
  ({String sql, Map<String, Object?> parameters})? boundRankFor(
    String accountSql,
  ) {
    final policy = _policy;
    if (policy == null) return null;
    return (
      sql:
          '''SELECT COALESCE(MAX(rank),0) FROM (${_rankRows(accountSql: accountSql)}) AS ranked''',
      parameters: policy,
    );
  }

  /// Projection for the authenticated roster, including per-character ranks.
  ({String sql, Map<String, Object?> parameters}) get rosterRanks => (
    sql: _policy == null ? _noRanks : _rankRows(accountSql: '@account::bigint'),
    parameters: _policy ?? const {},
  );

  /// Per-character ranks of [scope]'s own characters, read through the
  /// scope's tables.
  ///
  /// The SQL runs only through [PrivacyScope.query], in the scope's
  /// transaction.
  ({String sql, Map<String, Object?> parameters}) scopedRanks(
    PrivacyScope scope,
  ) => (
    sql: _policy == null
        ? _noRanks
        : _rankRows(
            identities: scope.table(PersonalTable.esiIdentity),
            affiliations: scope.table(PersonalTable.characterAffiliation),
          ),
    parameters: _policy ?? const {},
  );

  /// Reads the full state of [scope]'s own account through its tables.
  ///
  /// The caller owns the transaction and its statement budget. Errors from
  /// Postgres propagate so callers never substitute a partial result.
  Future<MemberState> readScope(
    Session session,
    Transaction transaction,
    PrivacyScope scope,
  ) async {
    if (_policy == null) return MemberState.none;
    final ranks = scopedRanks(scope);
    final rows = await scope.query(
      session,
      'SELECT COALESCE(MAX(rank),0) FROM (${ranks.sql}) AS ranked',
      parameters: ranks.parameters,
      transaction: transaction,
    );
    return _rank(rows.single.single);
  }

  static const _noRanks = 'SELECT NULL::bigint AS id, 0 AS rank WHERE false';

  static String _rankRows({
    String? accountSql,
    String identities = 'esi_identity',
    String affiliations = 'character_affiliation',
  }) =>
      '''
      SELECT i.id, COALESCE(NULLIF(
        COALESCE(
          (@corporations::jsonb ->> a."corporationId"::text)::int,
          (@alliances::jsonb ->> a."allianceId"::text)::int,
          CASE WHEN inside_tree THEN @treeRank::int END
        ), CASE WHEN NOT inside_tree THEN 2 END),0) AS rank
      FROM $identities AS i
      JOIN $affiliations AS a ON a."identityId" = i.id
      CROSS JOIN LATERAL (
        SELECT a."corporationId" IS NOT DISTINCT FROM @treeCorporation::bigint
          OR COALESCE(jsonb_exists(@treeAlliances::jsonb, a."allianceId"::text), false)
          AS inside_tree
      ) AS tree
      WHERE ${accountSql == null ? '' : 'i."accountId" = $accountSql AND '}NOT i.blocked
      ''';

  /// Computes both sides of the removal warning without exposing other accounts.
  Future<({MemberState rank, MemberState remaining, String? name})> consequence(
    Opener open,
    int account,
    int identity,
  ) async {
    if (_policy == null) return _noConsequence;
    final projection = rosterRanks;
    final result = await open.session.db.unsafeQuery(
      _consequenceSql(projection.sql, 'esi_identity'),
      parameters: QueryParameters.named({
        ...projection.parameters,
        'account': account,
        'target': identity,
      }),
      transaction: open.transaction,
    );
    return _consequence(result.single);
  }

  /// [consequence] read through the caller's own account [key] (design D14).
  Future<({MemberState rank, MemberState remaining, String? name})>
  ownConsequence(OwnKey key, int identity) async {
    if (_policy == null) return _noConsequence;
    final identities = key.table(PersonalTable.esiIdentity);
    final result = await key.query(
      _consequenceSql(
        _rankRows(
          identities: identities,
          affiliations: key.table(PersonalTable.characterAffiliation),
        ),
        identities,
      ),
      parameters: {..._policy, 'target': identity},
    );
    return _consequence(result.single);
  }

  static const _noConsequence = (
    rank: MemberState.none,
    remaining: MemberState.none,
    name: null,
  );

  static String _consequenceSql(String ranks, String identities) =>
      '''
      WITH ranks AS ($ranks)
      SELECT COALESCE((SELECT MAX(rank) FROM ranks),0), candidate.rank, candidate."characterName"
      FROM (VALUES (1)) AS seed(n) LEFT JOIN LATERAL (
        SELECT rank, i."characterName" FROM ranks r JOIN $identities i ON r.id=i.id
        WHERE r.id<>@target::bigint AND rank>0
        ORDER BY rank DESC,lower(i."characterName") COLLATE "C",i."characterId" LIMIT 1
      ) candidate ON true
    ''';

  static ({MemberState rank, MemberState remaining, String? name}) _consequence(
    List<Object?> row,
  ) => (
    rank: MemberState.values[row[0] as int],
    remaining: MemberState.values[(row[1] as int?) ?? 0],
    name: row[2] as String?,
  );
}
