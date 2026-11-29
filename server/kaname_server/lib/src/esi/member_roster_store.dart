import 'dart:convert';

import 'package:serverpod/serverpod.dart';

import '../affiliation/member_state_reader.dart';
import '../generated/protocol.dart';
import 'member_account_endpoint.dart' show memberWireId;
import 'sso_sessions.dart';

/// Viewer scope for the account roster and its affiliation data (ADR 0006).
final class MemberRosterStore {
  /// Uses only the current server's exact session authority.
  const MemberRosterStore();

  static const _pageSize = 50;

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
