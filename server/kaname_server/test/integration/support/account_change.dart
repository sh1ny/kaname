// Reads the result of a member-account change in tests: a refusal before any
// lock, or the outcome the privacy module opens for delivery.
import 'package:kaname_server/src/esi/member_accounts.dart';
import 'package:kaname_server/src/esi/sso_sessions.dart';
import 'package:kaname_server/src/generated/protocol.dart';
import 'package:kaname_server/src/privacy/privacy_scope.dart';

/// Names the session [actor] acts as, by the exact numbers.
SessionRef byId(MemberActor actor) => SessionById(actor.session, actor.account);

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
