part of 'privacy_scope.dart';

/// The exits through which data reaches a person (design D2).
///
/// Every endpoint return, route response, stream send and public bus
/// delivery takes its value from one of these calls. The calls hand the value
/// through; the bypass check reads them to match each exit with what the
/// function holds. None accepts a [Sealed] value, whatever its type.
abstract final class Delivery {
  /// Sends [value] to [scope]'s own viewer.
  ///
  /// [value] is read through [scope]'s tables or derived from them, so it
  /// belongs to that viewer. Throws an [ArgumentError] for a [Sealed] value.
  static T scoped<T>(PrivacyScope scope, T value) => _plain(value);

  /// Sends public or org data, which holds no personal field.
  ///
  /// Throws an [ArgumentError] for a [Sealed] value.
  static T public<T>(T value) => _plain(value);

  /// Sends an outcome without personal fields, or an empty reply whose
  /// personal fields are all absent, `null` or empty.
  ///
  /// Throws an [ArgumentError] for a [Sealed] value.
  static T status<T>(T value) => _plain(value);

  /// Sends the outcome of the caller's own mutation, sealed by
  /// [PrivacyScope.mutate] or [PrivacyScopes.mutateProven].
  ///
  /// Throws an [ArgumentError] when the outcome's type is not catalogued as
  /// an outcome ([protocolModels] of kind [ModelKind.outcome], or
  /// [serverOutcomes]), or when [OwnRead.run] sealed it (design D14).
  static T outcome<T>(Sealed<T> sealed) {
    final value = _notOwnRead(sealed)._value;
    final name = '${value.runtimeType}';
    if (protocolModels[name] != ModelKind.outcome &&
        !serverOutcomes.contains(name)) {
      throw ArgumentError.value(name, 'sealed', 'not a catalogued outcome');
    }
    return _plain(value);
  }

  /// Sends an assignment reply, built with [scope] (design D9).
  ///
  /// [value] holds only the fields [scope]'s role may see, because it was
  /// built through [scope]. Throws an [ArgumentError] for a [Sealed] value.
  ///
  /// With [reply], [value] is a mutation's outcome and goes out with the
  /// projection the same command built through [AssignmentScope.project], as
  /// one [AccessMutation] (design D8): status, revision and insertion flag
  /// from the outcome, the pinned person and the group receipt from the
  /// projection. Throws an [ArgumentError] when another scope built the
  /// projection or [value] is not an [AccessMutation].
  static T assignment<T>(
    AssignmentScope scope,
    T value, {
    AssignmentProjection? reply,
  }) {
    if (reply == null) return _plain(value);
    if (!identical(reply._scope, scope) || value is! AccessMutation) {
      throw ArgumentError.value(reply, 'reply', 'not built by this scope');
    }
    return _plain(
      value.copyWith(
        status: reply.status == AccessStatus.ok ? null : reply.status,
        person: reply._person,
        group: reply._group,
      ),
    ) as T;
  }

  /// Sends the credential [sealed] holds, only to the request that started
  /// the sign-in that issued it (design D11).
  ///
  /// [recipient] is the session of the request asking. Throws an
  /// [ArgumentError] for a credential issued to another request's session.
  static Map<String, Object?> issue(
    Session recipient,
    Sealed<IssuedCredential> sealed,
  ) {
    if (!identical(_notOwnRead(sealed)._recipient, recipient)) {
      throw ArgumentError.value(sealed, 'sealed', 'issued to another request');
    }
    return sealed._value.reply;
  }

  /// Sends the credential a mutation issued with its outcome, only to the
  /// request that started it (design D11), or `null` when it issued none.
  ///
  /// [recipient] is the session of the request asking. Throws an
  /// [ArgumentError] when the credential was issued to another request.
  static Map<String, Object?>? issued(
    Session recipient,
    Sealed<Object?> outcome,
  ) {
    final credential = outcome._credential;
    return credential == null ? null : issue(recipient, credential);
  }

  /// Sends the groups of [aggregate] that [threshold] releases, in order.
  ///
  /// An [AccountsAggregate] goes out only when its eligible distinct accounts
  /// reach [threshold]; a group below it is left out with no marker, count
  /// or reason. A [PublicAggregate] always goes out. Only the groups' values
  /// leave: never the account counts. Throws an [ArgumentError] for a value
  /// [OwnRead.run] sealed (design D14).
  static List<T> release<T>(
    Sealed<List<AggregateRow<T>>> aggregate,
    PrivacyThreshold threshold,
  ) => [
    for (final row in _notOwnRead(aggregate)._value)
      if (switch (row) {
        AccountsAggregate(:final eligibleAccounts) => threshold.released(
          eligibleAccounts,
        ),
        PublicAggregate() => true,
      })
        row.value,
  ];

  /// Throws for a value an own-account read sealed: it opens only through
  /// [OwnRead.open], for the request that ran the read (design D14).
  static Sealed<T> _notOwnRead<T>(Sealed<T> sealed) {
    if (sealed._ownRead) {
      throw ArgumentError.value(sealed, 'sealed', 'an own-account read');
    }
    return sealed;
  }

  static T _plain<T>(T value) {
    if (value is Sealed<Object?>) {
      throw ArgumentError('A sealed value is never delivered.');
    }
    return value;
  }
}
