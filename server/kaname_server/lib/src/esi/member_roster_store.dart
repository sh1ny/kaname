import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:kaname_esi_sso/kaname_esi_sso.dart';
import 'package:serverpod/serverpod.dart';

import '../access_control/access_group_store.dart';

import '../affiliation/member_state_reader.dart';
import '../generated/protocol.dart';
import 'character_permission.dart';
import 'member_account_endpoint.dart' show memberWireId;
import 'organisation_labels.dart';
import 'sso_sessions.dart';

/// Viewer scope for the account roster and its affiliation data (ADR 0006).
final class MemberRosterStore {
  /// Uses only the current server's exact session authority.
  const MemberRosterStore();

  static const _pageSize = 50;

  static final _policies = Expando<ScopePolicy>();
  static final _labels = Expando<OrganisationLabels>();
  static final _cursorKey = Hmac(sha256, utf8.encode(newOAuthProof()));
  static final _incarnation = newOAuthProof().substring(0, 12);

  /// Bind only the server's own immutable policy and scheduler.
  static void install(
    Serverpod pod,
    ScopePolicy? policy,
    OrganisationLabels? labels,
  ) {
    _policies[pod] = policy;
    _labels[pod] = labels;
  }

  /// Current rank and the rank without the selected character, for unlink.
  static Future<({MemberState rank, MemberState remaining, String? name})>
  consequence(Session session, Transaction tx, int account, int identity) =>
      MemberStateReader.forPod(session.serverpod)
          .consequence(session, tx, account, identity);

  static String _digest(String input) => base64Url
      .encode(_cursorKey.convert(utf8.encode(input)).bytes)
      .replaceAll('=', '');

  static OrderedRosterPage _empty(OrderedRosterStatus status) =>
      OrderedRosterPage(status: status, characters: []);

  /// Reads a bounded prefix extension in the caller's repeatable-read snapshot.
  /// Every authoritative fact affecting card content or order belongs in the
  /// digest (C8), not observation time or a cached public name.
  Future<OrderedRosterPage> ordered(
    Session session,
    Transaction tx,
    String? after,
  ) async {
    final auth = session.authenticated;
    final account = auth == null ? null : memberWireId(auth.userIdentifier);
    final actor = auth == null ? null : memberWireId(auth.authId);
    final sessions = SsoSessions.forPod(session.serverpod);
    if (account == null || actor == null || sessions == null) {
      return _empty(OrderedRosterStatus.denied);
    }
    final viewer = await sessions.viewerById(
      session,
      actor,
      account,
      transaction: tx,
    );
    if (viewer == null) return _empty(OrderedRosterStatus.denied);
    var offset = 0;
    String? expected;
    String sign(String body) => _digest('$account:$actor:$body');
    if (after != null) {
      if (after.split('.') case [
        final boot,
        final slice,
        final hash,
        final signature,
      ]) {
        if (boot != _incarnation) return _empty(OrderedRosterStatus.restart);
        final pos = memberWireId(slice);
        if (pos == null ||
            pos % _pageSize != 0 ||
            signature != sign('$boot.$slice.$hash')) {
          return _empty(OrderedRosterStatus.denied);
        }
        offset = pos;
        expected = hash;
      } else {
        return _empty(OrderedRosterStatus.denied);
      }
    }
    final reader = MemberStateReader.forPod(session.serverpod);
    final rank = reader.rosterRanks;
    final groups = await AccessGroupStore.ownMemberships(session, tx, account);
    final policy = _policies[session.serverpod];
    final mode = policy == null
        ? 'unavailable'
        : policy.reservationScopes.isEmpty
        ? 'disabled'
        : policy.requiresSkills
        ? 'required'
        : 'optional';
    final signer = viewer.identity.id!;
    final rows = await session.db.unsafeQuery(
      '''
      WITH ranks AS (${rank.sql}), facts AS (
        SELECT i.id,i."characterId" AS character,i."characterName" AS name,i.blocked,
          i."authorityRevision" AS revision,i."ownershipGeneration",i."awaitingSignIn",
          m."mainIdentityId"=i.id AS is_main,i.id=@signer::bigint AS is_signer,
          COALESCE(r.rank,0) AS rank,a."corporationId" AS corp,a."allianceId" AS alliance,a."observedAt" AS observed,
          h.phase,h.generation,h."vaultGeneration",o.id AS consent,v.generation AS credential_generation,
          ${CharacterPermission.rosterFacts}
        FROM esi_identity i JOIN member_account m ON m.id=i."accountId"
          LEFT JOIN ranks r ON r.id=i.id
          LEFT JOIN character_affiliation a ON a."identityId"=i.id
          LEFT JOIN esi_holder_assignment h ON h."characterId"=i."characterId"
          LEFT JOIN esi_scope_opt_in o ON o."identityId"=i.id AND o.owner=i.owner AND o."scopeClass"=@scope::text
          LEFT JOIN esi_token_vault v ON v."characterId"=i."characterId"
        WHERE i."accountId"=@account::bigint
      ), ordered AS (
        SELECT facts.*,row_number() OVER (ORDER BY is_main DESC,
          COALESCE(current_grant AND permission='renew',false) DESC,lower(name) COLLATE "C",character) AS pos,
          row_number() OVER (PARTITION BY rank ORDER BY is_main DESC,lower(name) COLLATE "C",character) AS contributor,
          max(rank) OVER () AS highest
        FROM facts
      ), stats AS (
        SELECT count(*) AS total,count(*) FILTER (WHERE current_grant AND permission='renew') AS renewals,
          count(*) FILTER(WHERE rank=highest AND rank>0) AS eligible,
          count(DISTINCT corp) FILTER(WHERE rank=highest AND rank>0) AS corps,
          encode(sha256(string_agg(sha256(convert_to((to_jsonb(o)-'observed')::text,'UTF8')),''::bytea ORDER BY pos)),'hex') AS digest
        FROM ordered o
      )
      SELECT character,name,blocked,rank,corp,alliance,observed,revision,phase,generation,permission,current_grant,
        is_main,is_signer,pos,highest,contributor,total,renewals,eligible,corps,digest
      FROM ordered CROSS JOIN stats
      WHERE (pos>@offset::bigint AND pos<=@end::bigint) OR is_main OR is_signer
         OR (rank=highest AND rank>0 AND contributor<=3)
      ORDER BY pos
    ''',
      parameters: QueryParameters.named({
        ...rank.parameters,
        'account': account,
        'signer': signer,
        'offset': offset,
        'end': offset + _pageSize,
        'mode': mode,
        'fingerprint': policy?.fingerprint,
        'scopes': jsonEncode(
          policy?.reservationScopes.toList() ?? const <String>[],
        ),
        'scope': ScopeClass.characterSkills.name,
      }),
      transaction: tx,
    );
    if (rows.isEmpty) return _empty(OrderedRosterStatus.unavailable);
    final stats = rows.first;
    final total = stats[17] as int;
    final hash = _digest(
      jsonEncode([
        stats[21],
        groups.names,
        groups.count,
        mode,
        policy?.fingerprint,
        reader.treeKind,
        reader.treeId,
      ]),
    );
    if (expected != null && (hash != expected || offset >= total)) {
      return _empty(OrderedRosterStatus.restart);
    }
    final highest = stats[15] as int;
    OrderedCharacter? main, signing;
    final characters = <OrderedCharacter>[];
    final contributors = <int, MemberCharacter>{};
    for (final row in rows) {
      final permission = row[10] as String?;
      final current = row[11] as bool;
      final card = OrderedCharacter(
        characterId: row[0].toString(),
        name: row[1] as String,
        blocked: row[2] as bool,
        state: MemberState.values[row[3] as int],
        revision: row[7].toString(),
        affiliation: row[4] == null
            ? null
            : MemberAffiliation(
                corporationId: row[4].toString(),
                allianceId: row[5]?.toString(),
                observedAt: (row[6] as DateTime).toUtc(),
              ),
        reading: permission == null
            ? null
            : RosterReading(
                phase: (row[8] as String?) ?? 'unassigned',
                generation: (row[9] ?? 0).toString(),
                policy: mode,
                permission: permission,
                canRead: current && permission == 'saved',
                needsRenewal: current && permission == 'renew',
              ),
      );
      if (row[12] == true) main = card;
      if (row[13] == true) signing = card;
      final pos = row[14] as int;
      if (pos > offset && pos <= offset + _pageSize) characters.add(card);
      final index = row[16] as int;
      if (highest > 0 && row[3] == highest && index <= 3) {
        contributors[index] = MemberCharacter(
          characterId: card.characterId,
          name: card.name,
          blocked: card.blocked,
          affiliation: card.affiliation,
        );
      }
    }
    if (main == null || signing == null) {
      return _empty(OrderedRosterStatus.unavailable);
    }
    final position = offset + characters.length;
    final body = '$_incarnation.$position.$hash';
    return OrderedRosterPage(
      status: OrderedRosterStatus.ok,
      main: main,
      signing: signing,
      characters: characters,
      total: total,
      renewals: stats[18] as int,
      next: position < total ? '$body.${sign(body)}' : null,
      access: RosterAccess(
        rank: MemberState.values[highest],
        tree: reader.treeKind,
        treeId: reader.treeId?.toString(),
        contributors: [
          for (var i = 1; i <= contributors.length; i++) contributors[i]!,
        ],
        contributorCount: stats[19] as int,
        corporationCount: stats[20] as int,
        groups: groups.names,
        groupCount: groups.count,
      ),
    );
  }

  /// Start anonymous lookups only after the account transaction has closed.
  OrderedRosterPage withLabels(Session session, OrderedRosterPage page) {
    final resolver = _labels[session.serverpod];
    final auth = session.authenticated;
    if (resolver == null ||
        page.status != OrderedRosterStatus.ok ||
        auth == null) {
      return page;
    }
    final keys = <OrganisationKey>{
      if (page.access?.treeId case final id?)
        (id: int.parse(id), alliance: page.access!.tree == 'alliance'),
    };
    void include(MemberAffiliation? affiliation) {
      if (affiliation == null) return;
      keys.add((id: int.parse(affiliation.corporationId), alliance: false));
      if (affiliation.allianceId case final id?) {
        keys.add((id: int.parse(id), alliance: true));
      }
    }

    for (final card in page.characters) {
      include(card.affiliation);
    }
    include(page.main?.affiliation);
    include(page.signing?.affiliation);
    for (final contributor in page.access!.contributors) {
      include(contributor.affiliation);
    }
    final batch = resolver.start(
      int.parse(auth.userIdentifier),
      int.parse(auth.authId),
      keys,
    );
    page.labels = batch.labels;
    page.labelRequest = batch.reference;
    return page;
  }

  /// Collect only the authenticated session's outstanding batch, never arbitrary IDs.
  Future<List<OrganisationLabel>> labels(
    Session session,
    String reference,
  ) async {
    final resolver = _labels[session.serverpod];
    final auth = session.authenticated;
    if (resolver == null || auth == null) return [];
    return await resolver.collect(
          int.parse(auth.userIdentifier),
          int.parse(auth.authId),
          reference,
        ) ??
        [];
  }

  /// Reads the viewer's own page, affiliations and account state together.
  ///
  /// The caller owns the repeatable-read transaction and statement budget.
  /// Rechecks the exact authenticated session and never widens scope for admins.
  Future<MemberRosterPage> read(
    Session session,
    Transaction tx,
    int? cursor,
  ) async {
    final auth = session.authenticated;
    final sessions = SsoSessions.forPod(session.serverpod);
    final accountId = auth == null ? null : memberWireId(auth.userIdentifier);
    final sessionId = auth == null ? null : memberWireId(auth.authId);
    if (sessions == null || accountId == null || sessionId == null) {
      return _failure(MemberRosterStatus.denied);
    }
    final viewer = await sessions.viewerById(
      session,
      sessionId,
      accountId,
      transaction: tx,
    );
    if (viewer == null) return _failure(MemberRosterStatus.denied);

    final account = viewer.accountId;
    final signing = viewer.identity;
    final stored = await MemberAccountRow.db.findById(
      session,
      account,
      transaction: tx,
    );
    final mainId = stored?.mainIdentityId;
    if (mainId == null) return _failure(MemberRosterStatus.unavailable);
    final main = signing.id == mainId
        ? signing
        : await SsoIdentityRow.db.findById(session, mainId, transaction: tx);
    if (main == null || main.accountId != account) {
      return _failure(MemberRosterStatus.unavailable);
    }
    final rows = await SsoIdentityRow.db.find(
      session,
      where: (t) =>
          t.accountId.equals(account) & (t.characterId > (cursor ?? 0)),
      orderBy: (t) => t.characterId,
      limit: _pageSize + 1,
      transaction: tx,
    );
    final hasNext = rows.length > _pageSize;
    final visible = hasNext ? rows.take(_pageSize) : rows;
    final affiliations = await _affiliations(session, tx, account, {
      mainId,
      signing.id!,
      for (final row in visible) row.id!,
    });
    final state = await MemberStateReader.forPod(session.serverpod)
        .readAccount(session, tx, account);
    final mainView = _project(main, affiliations[mainId]);
    final signerView = signing.id == mainId
        ? mainView
        : _project(signing, affiliations[signing.id]);
    return MemberRosterPage(
      status: MemberRosterStatus.ok,
      accountId: account.toString(),
      accountState: state,
      main: mainView,
      signing: signerView,
      characters: [
        for (final row in visible)
          if (row.id == mainId)
            mainView
          else if (row.id == signing.id)
            signerView
          else
            _project(row, affiliations[row.id]),
      ],
      next: hasNext ? rows[_pageSize - 1].characterId.toString() : null,
    );
  }

  static Future<Map<int, MemberAffiliation>> _affiliations(
    Session session,
    Transaction tx,
    int account,
    Set<int> identities,
  ) async {
    final rows = await session.db.unsafeQuery(
      '''
      SELECT a."identityId", a."corporationId", a."allianceId", a."observedAt"
      FROM character_affiliation AS a
      JOIN esi_identity AS i ON i.id = a."identityId"
      WHERE i."accountId" = @account::bigint
        AND a."identityId" IN (
          SELECT value::bigint FROM jsonb_array_elements_text(@ids::jsonb)
        )
      ''',
      parameters: QueryParameters.named({
        'account': account,
        'ids': jsonEncode(identities.toList(growable: false)),
      }),
      transaction: tx,
    );
    return {
      for (final row in rows)
        row[0] as int: MemberAffiliation(
          corporationId: (row[1] as int).toString(),
          allianceId: (row[2] as int?)?.toString(),
          observedAt: (row[3] as DateTime).toUtc(),
        ),
    };
  }

  static MemberRosterPage _failure(MemberRosterStatus status) =>
      MemberRosterPage(status: status, characters: []);

  static MemberCharacter _project(
    SsoIdentityRow identity,
    MemberAffiliation? affiliation,
  ) => MemberCharacter(
    characterId: identity.characterId.toString(),
    name: identity.characterName,
    blocked: identity.blocked,
    affiliation: affiliation,
  );
}
