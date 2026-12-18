part of 'privacy_scope.dart';

/// Whom an ESI call receipt belongs to, fixed when the call was admitted
/// (design D8).
///
/// The attribution is never resolved again when the receipt is written, so a
/// receipt delayed past an unlink, a transfer or an exclusion still lands
/// against what dispatch admission saw.
sealed class ReceiptAttribution {
  const ReceiptAttribution._();

  /// The attribution of a call that dispatch admitted.
  ///
  /// A call to a route that needs no authentication is [PublicReceipt]. An
  /// authenticated call admitted for an [account] and a [character] is
  /// [AttributedReceipt], with the character's [ownershipGeneration] and the
  /// account's [accountExcluded] stamp as admission sampled them. An
  /// authenticated call without both is [UnattributedReceipt].
  factory ReceiptAttribution.admitted({
    required bool authenticated,
    int? account,
    int? character,
    int ownershipGeneration = 0,
    bool? accountExcluded,
  }) => switch ((authenticated, account, character)) {
    (false, _, _) => const PublicReceipt._(),
    (true, final account?, final character?) => AttributedReceipt._(
      account: account,
      character: character,
      ownershipGeneration: ownershipGeneration,
      accountExcluded: accountExcluded,
    ),
    (true, _, _) => const UnattributedReceipt._(),
  };

  /// Writes the receipt under this attribution: the receipt append entry
  /// point.
  ///
  /// Runs [write] in a short transaction of its own, with an [Opener] that
  /// works only until [write] ends. There is no scope check at append time.
  /// Returns whether [write] stored the receipt, and nothing else. An error
  /// from [write] propagates to the caller.
  Future<bool> record(
    Session session,
    Future<bool> Function(Opener open) write,
  ) => session.db.transaction((transaction) async {
    final open = Opener._(session, transaction);
    try {
      return await write(open);
    } finally {
      open._close();
    }
  });
}

/// A receipt of an authenticated call admitted for an account's character.
///
/// The receipt shows in that account's own call log while the character is
/// still linked, unblocked and on the same ownership generation, and counts
/// toward private totals under the aggregate's eligibility rule.
final class AttributedReceipt extends ReceiptAttribution {
  const AttributedReceipt._({
    required this.account,
    required this.character,
    required this.ownershipGeneration,
    required this.accountExcluded,
  }) : super._();

  /// The account admission found for the call.
  final int account;

  /// The character the call was made for.
  final int character;

  /// The character's ownership generation at admission.
  final int ownershipGeneration;

  /// The account's exclusion from private totals at admission, if admission
  /// sampled it.
  final bool? accountExcluded;
}

/// A receipt of a call to a public route, which has no owner.
///
/// It counts toward public totals and shows in no one's call log.
final class PublicReceipt extends ReceiptAttribution {
  const PublicReceipt._() : super._();
}

/// A receipt of a known authenticated call refused without a principal.
///
/// It stays out of private totals and out of every call log.
final class UnattributedReceipt extends ReceiptAttribution {
  const UnattributedReceipt._() : super._();
}
