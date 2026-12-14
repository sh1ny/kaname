import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import 'esi_call_log_store.dart';
import 'member_accounts.dart';
import 'sso_sessions.dart';

final _idShape = RegExp(r'^[1-9][0-9]{0,18}$');

/// Parses a positive decimal wire ID without a lossy web number conversion.
int? memberWireId(String value) =>
    _idShape.hasMatch(value) ? int.tryParse(value, radix: 10) : null;

/// Account mutations over generated, origin-bound, authenticated RPC.
final class MemberAccountEndpoint extends Endpoint {
  static final _callLog = EsiCallLogStore();

  @override
  bool get requireLogin => true;

  /// Changes the main without changing either session or authority.
  Future<MemberAccountMutation> makeMain(Session session, String characterId) =>
      _change(session, characterId, null);

  /// Detaches only the membership and assignment the pilot confirmed. All
  /// fields are required so an old app cannot silently choose to keep access.
  Future<MemberAccountMutation> unlinkCharacter(
    Session session,
    String characterId,
    String revision,
    String assignmentGeneration,
    String phase,
    bool removePermissions,
  ) async {
    final version = revision == '0' ? 0 : memberWireId(revision);
    final generation = assignmentGeneration == '0'
        ? 0
        : memberWireId(assignmentGeneration);
    if (version == null ||
        generation == null ||
        phase.length > 20 ||
        (generation == 0) != (phase == 'unassigned')) {
      return MemberAccountMutation(status: MemberAccountStatus.refused);
    }
    return _change(session, characterId, (
      revision: version,
      generation: generation,
      phase: phase,
      remove: removePermissions,
    ));
  }

  /// Use the target and current main seen by this version of the account page.
  Future<MemberAccountMutation> chooseMain(
    Session session,
    String characterId,
    String revision,
    String expectedMain,
  ) {
    final version = revision == '0' ? 0 : memberWireId(revision);
    final main = memberWireId(expectedMain);
    if (version == null || main == null) return _refused();
    return _change(
      session,
      characterId,
      null,
      revision: version,
      expectedMain: main,
    );
  }

  /// Check the exact consequence shown when the removal dialog opened.
  Future<MemberAccountMutation> removeCharacter(
    Session session,
    String characterId,
    String revision,
    String assignmentGeneration,
    String phase,
    bool removePermissions,
    String expectedMain,
    String rank,
    String remainingRank,
    String? remainingName,
  ) {
    final version = revision == '0' ? 0 : memberWireId(revision);
    final generation = assignmentGeneration == '0'
        ? 0
        : memberWireId(assignmentGeneration);
    final main = memberWireId(expectedMain);
    final before = MemberState.values.asNameMap()[rank];
    final after = MemberState.values.asNameMap()[remainingRank];
    if (main == null ||
        before == null ||
        after == null ||
        version == null ||
        generation == null ||
        phase.length > 20 ||
        (generation == 0) != (phase == 'unassigned')) {
      return _refused();
    }
    return _change(
      session,
      characterId,
      (
        revision: version,
        generation: generation,
        phase: phase,
        remove: removePermissions,
      ),
      expectedMain: main,
      effect: (rank: before, remaining: after, name: remainingName),
    );
  }

  static Future<MemberAccountMutation> _refused() async =>
      MemberAccountMutation(status: MemberAccountStatus.refused);

  Future<MemberAccountMutation> _change(
    Session session,
    String characterId,
    UnlinkChoice? choice, {
    int? revision,
    int? expectedMain,
    RemovalEffect? effect,
  }) async {
    final auth = session.authenticated;
    final sessions = SsoSessions.forPod(session.serverpod);
    final account = auth == null ? null : memberWireId(auth.userIdentifier);
    final id = auth == null ? null : memberWireId(auth.authId);
    if (sessions == null || account == null || id == null) {
      return MemberAccountMutation(status: MemberAccountStatus.denied);
    }
    final character = memberWireId(characterId);
    if (character == null) {
      return MemberAccountMutation(status: MemberAccountStatus.refused);
    }
    try {
      final viewer = await sessions.viewerById(session, id, account);
      if (viewer == null) {
        return MemberAccountMutation(status: MemberAccountStatus.denied);
      }
      final actor = (
        account: account,
        session: id,
        character: viewer.identity.characterId,
      );
      final accounts = MemberAccounts(sessions, _callLog);
      final result = choice != null
          ? await accounts.unlink(
              session,
              actor,
              character,
              choice,
              effect: effect,
              expectedMain: expectedMain,
            )
          : await accounts.makeMain(
              session,
              actor,
              character,
              revision: revision,
              expectedMain: expectedMain,
            );
      return MemberAccountMutation(status: result);
    } on Exception {
      return MemberAccountMutation(status: MemberAccountStatus.unavailable);
    }
  }
}
