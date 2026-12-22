part of 'privacy_scope.dart';

/// Publishes scoped wake-ups, only after the commit they follow (design D2
/// rule 9, D4).
///
/// A run or mutation queues a [ScopedMessage] with [Opener.wakeAfterCommit];
/// this publishes the queue once the run's transaction has committed, and
/// never for one that rolls back. It never publishes for a commit whose
/// outcome is unknown: the [SettlementGate] gates the affected pairs instead,
/// and nothing is published late. A failed publication ends the open streams
/// of the message's account and class, with the log reason "wake-up lost";
/// the mutation's reply is unchanged because its change did commit.
final class ScopedWakes {
  /// Publishes on [topic] through [bus]; [gate] closes the streams a lost
  /// wake-up or an unconfirmed commit affects.
  ScopedWakes({
    required this.bus,
    required this.topic,
    required this.gate,
    required this._log,
  });

  /// The bus the wake-ups go to.
  final RealtimeBus bus;

  /// The scoped topic every wake-up of this process goes to.
  final Topic<ScopedMessage> topic;

  /// The gate that closes and reopens scoped admission.
  final SettlementGate gate;

  final void Function(String message) _log;

  /// Runs after a run's own transaction returned, before its wake-ups are
  /// published; a throw stands for a commit whose acknowledgment was lost.
  @visibleForTesting
  Future<void> Function()? afterCommit;

  static final _installed = Expando<ScopedWakes>();

  /// Makes [wakes] the publisher of [pod]'s runs.
  static void install(Serverpod pod, ScopedWakes wakes) =>
      _installed[pod] = wakes;

  /// The publisher installed for [session]'s server, or `null`.
  static ScopedWakes? of(Session session) => _installed[session.serverpod];

  /// Publishes [messages] after their transaction committed. Only the
  /// privacy module's settlement path calls it, so no caller can publish
  /// while its transaction is still open (rule 9).
  ///
  /// A publication that fails ends the open streams of its own pair only and
  /// logs "wake-up lost"; the other messages are still published. The
  /// failure is not rethrown.
  Future<void> _publishAfterCommit(Iterable<ScopedMessage> messages) async {
    for (final message in messages.toSet()) {
      try {
        await bus.publish(topic, message);
      } on Object catch (error) {
        _log('scoped wake-up lost (${error.runtimeType})');
        gate.loseStreams((
          message.account,
          message.dataClass,
        ), StreamLoss.wakeLost);
      }
    }
  }

  /// Handles a transaction that queued [messages] and whose commit outcome
  /// is unknown: publishes nothing and gates their pairs.
  void commitUnknown(Iterable<ScopedMessage> messages) {
    _log('scoped change unconfirmed');
    gate.changeUnconfirmed({
      for (final message in messages) (message.account, message.dataClass),
    });
  }
}
