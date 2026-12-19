// Reads the result of a member-account change in tests: a refusal before any
// lock, or the outcome the privacy module opens for delivery.
import 'package:kaname_esi_sso/kaname_esi_sso.dart' show CcpVerifiedIdentity;
import 'package:kaname_server/src/esi/member_accounts.dart';
import 'package:kaname_server/src/esi/sso_sessions.dart';
import 'package:kaname_server/src/generated/protocol.dart';
import 'package:kaname_server/src/privacy/privacy_scope.dart';
import 'package:serverpod/serverpod.dart' show Session;

/// Names the session [actor] acts as, by the exact numbers.
SessionRef byId(MemberActor actor) => SessionById(actor.live);

/// Links [claims] as [actor] through [accounts], with the proven key
/// verification makes for an attempt [actor]'s session started.
Future<AccountChange<MemberLinkResult>> linkAs(
  MemberAccounts accounts,
  Session session,
  MemberActor actor,
  CcpVerifiedIdentity claims,
  DateTime expires,
  DateTime Function() now,
  int browserAttempt, {
  bool issueUndo = false,
}) => accounts.link(
  session,
  actor,
  ProvenCharacter.fromProof(
    claims,
    now: claims.expiresAt.subtract(const Duration(microseconds: 1)),
    source: (account: actor.account, session: actor.session),
  )!,
  expires,
  now,
  browserAttempt,
  issueUndo: issueUndo,
);

/// The status a make-main or unlink change reached.
Future<MemberAccountStatus> statusOf(
  Future<AccountChange<MemberAccountStatus>> change,
) async => switch (await change) {
  ChangeRefused(denied: true) => MemberAccountStatus.denied,
  ChangeRefused() => MemberAccountStatus.refused,
  ChangeSettled(:final outcome) => Delivery.outcome(outcome),
};

/// The result an Undo reached.
Future<UndoResult> undoOf(Future<AccountChange<UndoResult>> change) async =>
    switch (await change) {
      ChangeRefused(denied: true) => UndoResult.denied,
      ChangeRefused() => UndoResult.refused,
      ChangeSettled(:final outcome) => Delivery.outcome(outcome),
    };

/// The result a link reached; a proof that had lapsed is a refusal.
Future<MemberLinkResult> linkOf(
  Future<AccountChange<MemberLinkResult>> change,
) async => switch (await change) {
  ChangeRefused() => const LinkRefused(),
  ChangeSettled(:final outcome) => Delivery.outcome(outcome),
};

/// A link and the Undo proof it issued to [session], when it issued one.
Future<({MemberLinkResult result, String? proof})> linkIssuedOf(
  Session session,
  Future<AccountChange<MemberLinkResult>> change,
) async => switch (await change) {
  ChangeRefused() => (result: const LinkRefused(), proof: null),
  ChangeSettled(:final outcome) => (
    result: Delivery.outcome(outcome),
    proof: Delivery.issued(session, outcome)?['undoProof'] as String?,
  ),
};
