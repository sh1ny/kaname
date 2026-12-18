part of 'privacy_scope.dart';

/// One group of an aggregate, such as one route's totals.
///
/// An aggregate is a count or sum over personal rows the reader may not see
/// one by one. Each group says whether it counts personal rows, and if so
/// how many eligible distinct accounts stand behind it, so that
/// [Delivery.release] can leave out the groups below the threshold.
sealed class AggregateRow<T> {
  const AggregateRow._(this.value);

  /// The group's released form, such as a route with its total and errors.
  final T value;
}

/// A group computed over personal rows, with the number of eligible distinct
/// accounts that contribute to it.
///
/// Which accounts are eligible is the aggregate's own rule (for route totals:
/// attributed, not excluded and sharing no character with another account).
/// Alts count once: [eligibleAccounts] counts accounts, not characters.
final class AccountsAggregate<T> extends AggregateRow<T> {
  /// Creates a group of [value] that [eligibleAccounts] accounts contribute.
  const AccountsAggregate(super.value, {required this.eligibleAccounts})
    : super._();

  /// The number of eligible distinct accounts behind the group.
  final int eligibleAccounts;
}

/// A group computed over public rows only, which no threshold holds back.
final class PublicAggregate<T> extends AggregateRow<T> {
  /// Creates a group of [value] over public rows.
  const PublicAggregate(super.value) : super._();
}

/// The aggregate entry point (design D3 and D8): computes an aggregate over
/// personal rows and seals it until [Delivery.release] applies the
/// threshold.
abstract final class Aggregates {
  /// Runs [compute] in [transaction] and seals the groups it returns.
  ///
  /// The [Opener] that [compute] receives works only until [compute] ends.
  /// The caller owns [transaction], its isolation and its statement budget.
  /// An error from [compute] propagates to the caller, which keeps its
  /// existing mapping of it.
  static Future<Sealed<List<AggregateRow<T>>>> compute<T>(
    Session session,
    Transaction transaction,
    Future<List<AggregateRow<T>>> Function(Opener open) compute,
  ) async {
    final open = Opener._(session, transaction);
    try {
      return Sealed._(List.unmodifiable(await compute(open)));
    } finally {
      open._close();
    }
  }
}
