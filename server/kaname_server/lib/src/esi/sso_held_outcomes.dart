import '../privacy/privacy_scope.dart' show IssuedCredential, Sealed;
import 'member_accounts.dart';

/// How a web attempt settled (design D4).
enum SsoOutcomeKind {
  /// A sign-in succeeded.
  signedIn,

  /// A sign-in succeeded for an account with no member standing.
  guest,

  /// A sign-in succeeded for an account with no access.
  noAccess,

  /// The pilot cancelled at CCP.
  cancelled,

  /// The attempt failed.
  failed,

  /// CCP could not be reached.
  eveDown,

  /// The attempt expired unclaimed or its session ended.
  ended,

  /// A permission request was granted.
  granted,

  /// Verified EVE approval for a different character.
  wrongCharacter,

  /// EVE approved the intended character without Skills.
  missingSkills,

  /// A permission request was not granted.
  notGranted,

  /// A character was linked.
  linked,

  /// A character was not linked.
  notLinked,

  /// The character belongs to another account.
  onAnotherAccount,

  /// The character's ownership changed.
  ownershipChanged,

  /// A write failed part-way and may have committed.
  ///
  /// Only the callback page shows it: it is never held, so the starting tab
  /// reads `unknown` for the same attempt.
  unconfirmed,
}

/// An addition kept for the tab that started the attempt: who may collect it,
/// what was added and the sealed Undo proof the write issued, if any.
typedef SsoAddition = ({
  MemberActor actor,
  Linked link,
  Sealed<IssuedCredential>? credential,
});

/// What a link write returned to the request that ran it.
typedef LinkReply = ({
  MemberLinkResult result,
  Map<String, Object?>? reply,
  Sealed<IssuedCredential>? held,
});

/// A settled outcome kept for the tab that started the attempt.
final class SsoHeldOutcome {
  /// Creates an outcome of [kind] for [characterName].
  ///
  /// A sign-in also carries the issued session's [sessionRef].
  const SsoHeldOutcome(
    this.kind, {
    this.characterName,
    this.sessionRef,
    this.mismatch,
    this.addition,
  });

  /// Kept only in this process and never exposed through generic completion.
  final SsoAddition? addition;

  /// Server-only selectors for the named-session lookup, never in [toJson].
  final ({int session, int target, int revision, int approved})? mismatch;

  /// How the attempt settled.
  final SsoOutcomeKind kind;

  /// The character the outcome names, when it names one.
  final String? characterName;

  /// The reference of the session a sign-in issued.
  final String? sessionRef;

  /// The reply body for `complete`.
  Map<String, Object?> toJson() => {
    'status': 'settled',
    'outcome': kind.name,
    'characterName': ?characterName,
    'sessionRef': ?sessionRef,
  };
}

/// The answer to `complete` for an attempt that may no longer be live.
sealed class SsoCompletionAnswer {
  const SsoCompletionAnswer();

  /// The reply body.
  Map<String, Object?> toJson();
}

/// The attempt is still live and has not settled.
final class SsoCompletionPending extends SsoCompletionAnswer {
  /// Creates the answer.
  const SsoCompletionPending();

  @override
  Map<String, Object?> toJson() => {'status': 'pending'};
}

/// The attempt settled and its outcome is still held.
final class SsoCompletionSettled extends SsoCompletionAnswer {
  /// Creates the answer for [outcome].
  const SsoCompletionSettled(this.outcome);

  /// The held outcome.
  final SsoHeldOutcome outcome;

  @override
  Map<String, Object?> toJson() => outcome.toJson();
}

/// Nothing is known: a restart, an eviction or the end of the hold lost the
/// evidence. It never means that nothing changed.
final class SsoCompletionUnknown extends SsoCompletionAnswer {
  /// Creates the answer.
  const SsoCompletionUnknown();

  @override
  Map<String, Object?> toJson() => {'status': 'unknown'};
}

/// Settled web outcomes, kept for five minutes and at most 128 at a time.
///
/// Held outcomes count against no attempt limit. Expiry reads the injected
/// clock, never the system clock.
final class SsoHeldOutcomes {
  /// Creates a store reading time from [now].
  SsoHeldOutcomes(this._now);

  /// How long an outcome is held after it settles.
  static const hold = Duration(minutes: 5);

  /// The most outcomes held; the oldest is dropped first.
  static const capacity = 128;

  final DateTime Function() _now;
  final _held = <String, _Held>{};

  /// The number of outcomes currently held, expired ones included until
  /// the next store or read drops them.
  int get length => _held.length;

  /// Holds [outcome] for [attemptId], answerable to [proofDigest].
  ///
  /// The hold runs [hold] from [settledAt], which defaults to now; an outcome
  /// whose hold already ended is not stored. When the store is full, the
  /// entry whose hold ends first is dropped.
  ///
  /// The caller stores before it sends the callback reply.
  void store(
    String attemptId,
    String proofDigest,
    SsoHeldOutcome outcome, {
    DateTime? settledAt,
  }) {
    final now = _now();
    _dropExpired(now);
    _held.remove(attemptId);
    final until = (settledAt ?? now).add(hold);
    if (!now.isBefore(until)) return;
    _held[attemptId] = _Held(proofDigest, outcome, until);
    while (_held.length > capacity) {
      final first = _held.entries.reduce(
        (a, b) => b.value.until.isBefore(a.value.until) ? b : a,
      );
      _held.remove(first.key);
    }
  }

  /// The held outcome for [attemptId] when [proofMatches] accepts its proof
  /// digest and the hold has not ended, otherwise `null`.
  SsoHeldOutcome? read(
    String attemptId,
    bool Function(String proofDigest) proofMatches,
  ) {
    _dropExpired(_now());
    final held = _held[attemptId];
    return held != null && proofMatches(held.proofDigest) ? held.outcome : null;
  }

  /// Whether an outcome is held for [attemptId], whoever may read it.
  bool holds(String attemptId) {
    _dropExpired(_now());
    return _held.containsKey(attemptId);
  }

  void _dropExpired(DateTime now) =>
      _held.removeWhere((_, held) => !now.isBefore(held.until));
}

final class _Held {
  const _Held(this.proofDigest, this.outcome, this.until);
  final String proofDigest;
  final SsoHeldOutcome outcome;
  final DateTime until;
}
