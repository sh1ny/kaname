import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:kaname_esi_sso/kaname_esi_sso.dart';
import 'package:serverpod/serverpod.dart';

import '../access_control/access_group_store.dart';

import '../affiliation/member_state_reader.dart';
import '../generated/protocol.dart';
import '../privacy/catalogue.dart';
import '../privacy/privacy_scope.dart';
import 'character_permission.dart';
import 'member_account_endpoint.dart' show memberWireId;
import 'organisation_labels.dart';
import 'sso_sessions.dart';

/// A roster read: the privacy scope it was made with, or `null` when no live
/// session was found, and the reply.
///
/// A reply with a scope goes out through `Delivery.scoped`; one without
/// holds an outcome only and goes out through `Delivery.status`.
typedef RosterRead<T> = ({PrivacyScope? scope, T page});

/// What removing a character does to its account's member state: the rank
/// now, the rank left after, and the name to warn about.
typedef MemberConsequence = ({
  MemberState rank,
  MemberState remaining,
  String? name,
});

/// [MemberRosterStore.ownConsequence] for one pod: reads through the
/// caller's own account key (design D14).
typedef OwnConsequence = Future<MemberConsequence> Function(
  OwnKey key,
  int identity,
);

/// One own identity as the legacy roster page shows it.
typedef _Identity = ({int id, int character, String name, bool blocked});

/// Which of the scope's own identities a read selects.
enum _IdentityFilter {
  /// The account's main and the signing character.
  anchors,

  /// One page after a character cursor.
  page,
}

/// Viewer scope for the account roster and its affiliation data (ADR 0006,
/// ADR 0027).
final class MemberRosterStore {
  /// Uses only the current server's exact session authority.
  const MemberRosterStore();

  static const _pageSize = 50;

  static final _policies = Expando<ScopePolicy>();
  static final _cursorKey = Hmac(sha256, utf8.encode(newOAuthProof()));
  static final _incarnation = newOAuthProof().substring(0, 12);

  /// What removing [identity] from [account] does to its member state, read
  /// inside the caller's own mutation [open].
  static Future<MemberConsequence> consequence(
    Opener open,
    int account,
    int identity,
  ) =>
      MemberStateReader.forPod(open.session.serverpod)
          .consequence(open, account, identity);

  /// The member-state consequence reader of [pod], for an own-account read
  /// (design D14). Take it before the read starts: a key holder names no
  /// pod.
  static OwnConsequence ownConsequence(Serverpod pod) =>
      MemberStateReader.forPod(pod).ownConsequence;

  /// Bind only the server's own immutable policy and scheduler.
  static void install(
    Serverpod pod,
    ScopePolicy? policy,
    OrganisationLabels? labels,
  ) {
    _policies[pod] = policy;
    OrganisationLabels.bind(pod, labels);
  }

  static String _digest(String input) => base64Url
      .encode(_cursorKey.convert(utf8.encode(input)).bytes)
      .replaceAll('=', '');

  static OrderedRosterPage _empty(OrderedRosterStatus status) =>
      OrderedRosterPage(status: status, characters: []);

  /// Reads a bounded prefix extension in the caller's repeatable-read snapshot.
  /// Every authoritative fact affecting card content or order belongs in the
  /// digest (C8), not observation time or a cached public name.
  ///
  /// The scope comes from the exact session's live lookup in [tx]; every
  /// personal row is read through it.
  Future<RosterRead<OrderedRosterPage>> rosterOrdered(
    Session session,
    Transaction tx,
    String? after,
  ) async {
    final scope = await _scope(session, tx);
    if (scope == null) {
      return (scope: null, page: _empty(OrderedRosterStatus.denied));
    }
    final account = scope.account;
    final actor = scope.sessionId;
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
        if (boot != _incarnation) {
          return (scope: scope, page: _empty(OrderedRosterStatus.restart));
        }
        final pos = memberWireId(slice);
        if (pos == null ||
            pos % _pageSize != 0 ||
            signature != sign('$boot.$slice.$hash')) {
          return (scope: scope, page: _empty(OrderedRosterStatus.denied));
        }
        offset = pos;
        expected = hash;
      } else {
        return (scope: scope, page: _empty(OrderedRosterStatus.denied));
      }
    }
    final reader = MemberStateReader.forPod(session.serverpod);
    final rank = reader.scopedRanks(scope);
    final groups = await AccessGroupStore.ownMemberships(session, tx, scope);
    final policy = _policies[session.serverpod];
    final mode = policy == null
        ? 'unavailable'
        : policy.reservationScopes.isEmpty
        ? 'disabled'
        : policy.requiresSkills
        ? 'required'
        : 'optional';
    final rows = await scope.query(
      session,
      '''
      WITH ranks AS (${rank.sql}), facts AS (
        SELECT i.id,i."characterId" AS character,i."characterName" AS name,i.blocked,
          i."authorityRevision" AS revision,i."ownershipGeneration",i."awaitingSignIn",
          m."mainIdentityId"=i.id AS is_main,
          i.id=(SELECT "identityId" FROM ${scope.table(PersonalTable.esiSession)} AS s
            WHERE s.id=@session::bigint) AS is_signer,
          COALESCE(r.rank,0) AS rank,a."corporationId" AS corp,a."allianceId" AS alliance,a."observedAt" AS observed,
          h.phase,h.generation,h."vaultGeneration",o.id AS consent,v.generation AS credential_generation,
          ${CharacterPermission.rosterFacts}
        FROM ${scope.table(PersonalTable.esiIdentity)} i
          JOIN ${scope.table(PersonalTable.memberAccount)} m ON m.id=i."accountId"
          LEFT JOIN ranks r ON r.id=i.id
          LEFT JOIN ${scope.table(PersonalTable.characterAffiliation)} a ON a."identityId"=i.id
          LEFT JOIN ${scope.table(PersonalTable.esiHolderAssignment)} h ON h."characterId"=i."characterId"
          LEFT JOIN ${scope.table(PersonalTable.esiScopeOptIn)} o ON o."identityId"=i.id AND o."scopeClass"=@scope::text
          LEFT JOIN ${scope.table(PersonalTable.esiTokenVault)} v ON v."characterId"=i."characterId"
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
      parameters: {
        ...rank.parameters,
        'session': actor,
        'offset': offset,
        'end': offset + _pageSize,
        'mode': mode,
        'fingerprint': policy?.fingerprint,
        'scopes': jsonEncode(
          policy?.reservationScopes.toList() ?? const <String>[],
        ),
        'scope': ScopeClass.characterSkills.name,
      },
      transaction: tx,
    );
    if (rows.isEmpty) {
      return (scope: scope, page: _empty(OrderedRosterStatus.unavailable));
    }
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
      return (scope: scope, page: _empty(OrderedRosterStatus.restart));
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
      return (scope: scope, page: _empty(OrderedRosterStatus.unavailable));
    }
    final position = offset + characters.length;
    final body = '$_incarnation.$position.$hash';
    return (
      scope: scope,
      page: OrderedRosterPage(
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
      ),
    );
  }

  /// Start anonymous lookups only after the account transaction has closed.
  ///
  /// The batch is bound to [scope]'s exact account and session.
  OrderedRosterPage withLabels(
    Session session,
    PrivacyScope scope,
    OrderedRosterPage page,
  ) {
    final resolver = OrganisationLabels.forPod(session.serverpod);
    if (resolver == null || page.status != OrderedRosterStatus.ok) {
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
    final batch = resolver.start(scope.account, scope.sessionId, keys);
    page.labels = batch.labels;
    page.labelRequest = batch.reference;
    return page;
  }

  /// Collects only the request's own outstanding batch, never arbitrary IDs.
  ///
  /// The scope is the one authentication bound to this exact call
  /// ([PrivacyScopes.ofRequest]); this makes no live lookup of its own, and
  /// waits for the public lookups with no transaction open.
  Future<RosterRead<List<OrganisationLabel>>> rosterLabels(
    Session session,
    String reference,
  ) async {
    final resolver = OrganisationLabels.forPod(session.serverpod);
    final scope = PrivacyScopes.ofRequest(session);
    if (resolver == null || scope == null) {
      return (scope: null, page: <OrganisationLabel>[]);
    }
    final found = await resolver.collect(
      scope.account,
      scope.sessionId,
      reference,
    );
    return (scope: scope, page: found ?? <OrganisationLabel>[]);
  }

  /// Makes the scope from the exact authenticated session's live lookup in
  /// [tx], or returns `null` when it is gone.
  static Future<PrivacyScope?> _scope(Session session, Transaction tx) {
    final credential = SessionCredential.ofRequest(session);
    final sessions = SsoSessions.forPod(session.serverpod);
    if (credential == null || sessions == null) return Future.value();
    return PrivacyScopes.resolve(
      session,
      tx,
      (open) => _live(open, sessions, credential),
    );
  }

  static Future<LiveViewer?> _live(
    Opener open,
    SsoSessions sessions,
    RequestCredential credential,
  ) async {
    final live = await sessions.viewerById(open, credential);
    return live?.live;
  }

  /// Reads the viewer's own page, affiliations and account state together.
  ///
  /// The caller owns the repeatable-read transaction and statement budget.
  /// Rechecks the exact authenticated session and never widens scope for
  /// admins: every row is read through the scope that recheck makes.
  Future<RosterRead<MemberRosterPage>> rosterPage(
    Session session,
    Transaction tx,
    int? cursor,
  ) async {
    final scope = await _scope(session, tx);
    if (scope == null) {
      return (scope: null, page: _failure(MemberRosterStatus.denied));
    }
    RosterRead<MemberRosterPage> unavailable() =>
        (scope: scope, page: _failure(MemberRosterStatus.unavailable));
    final anchors = await scope.query(
      session,
      '''
      SELECT m."mainIdentityId", s."identityId"
      FROM ${scope.table(PersonalTable.memberAccount)} AS m
      CROSS JOIN ${scope.table(PersonalTable.esiSession)} AS s
      WHERE s.id = @session::bigint
      ''',
      parameters: {'session': scope.sessionId},
      transaction: tx,
    );
    if (anchors.isEmpty) return unavailable();
    final mainId = anchors.single[0] as int?;
    final signerId = anchors.single[1] as int;
    if (mainId == null) return unavailable();
    final named = {
      for (final row in await _identities(
        session,
        tx,
        scope,
        _IdentityFilter.anchors,
        {'main': mainId, 'signer': signerId},
      ))
        row.id: row,
    };
    final main = named[mainId];
    final signing = named[signerId];
    if (main == null || signing == null) return unavailable();
    final rows = await _identities(session, tx, scope, _IdentityFilter.page, {
      'after': cursor ?? 0,
    });
    final hasNext = rows.length > _pageSize;
    final visible = hasNext ? rows.take(_pageSize) : rows;
    final affiliations = await _affiliations(session, tx, scope, {
      mainId,
      signerId,
      for (final row in visible) row.id,
    });
    final state = await MemberStateReader.forPod(session.serverpod)
        .readScope(session, tx, scope);
    final mainView = _project(main, affiliations[mainId]);
    final signerView = signerId == mainId
        ? mainView
        : _project(signing, affiliations[signerId]);
    return (
      scope: scope,
      page: MemberRosterPage(
        status: MemberRosterStatus.ok,
        accountId: scope.account.toString(),
        accountState: state,
        main: mainView,
        signing: signerView,
        characters: [
          for (final row in visible)
            if (row.id == mainId)
              mainView
            else if (row.id == signerId)
              signerView
            else
              _project(row, affiliations[row.id]),
        ],
        next: hasNext ? rows[_pageSize - 1].character.toString() : null,
      ),
    );
  }

  /// Reads the scope's own identities that match [filter].
  static Future<List<_Identity>> _identities(
    Session session,
    Transaction tx,
    PrivacyScope scope,
    _IdentityFilter filter,
    Map<String, Object?> parameters,
  ) async {
    final where = switch (filter) {
      _IdentityFilter.anchors => 'id IN (@main::bigint, @signer::bigint)',
      _IdentityFilter.page =>
        '"characterId" > @after::bigint ORDER BY "characterId" '
            'LIMIT ${_pageSize + 1}',
    };
    return [
      for (final row in await scope.query(
        session,
        '''
      SELECT id, "characterId", "characterName", blocked
      FROM ${scope.table(PersonalTable.esiIdentity)} AS i
      WHERE $where
      ''',
        parameters: parameters,
        transaction: tx,
      ))
        (
          id: row[0] as int,
          character: row[1] as int,
          name: row[2] as String,
          blocked: row[3] as bool,
        ),
    ];
  }

  static Future<Map<int, MemberAffiliation>> _affiliations(
    Session session,
    Transaction tx,
    PrivacyScope scope,
    Set<int> identities,
  ) async {
    final rows = await scope.query(
      session,
      '''
      SELECT a."identityId", a."corporationId", a."allianceId", a."observedAt"
      FROM ${scope.table(PersonalTable.characterAffiliation)} AS a
      WHERE a."identityId" IN (
        SELECT value::bigint FROM jsonb_array_elements_text(@ids::jsonb)
      )
      ''',
      parameters: {'ids': jsonEncode(identities.toList(growable: false))},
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
    _Identity identity,
    MemberAffiliation? affiliation,
  ) => MemberCharacter(
    characterId: identity.character.toString(),
    name: identity.name,
    blocked: identity.blocked,
    affiliation: affiliation,
  );
}
