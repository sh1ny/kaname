part of 'privacy_scope.dart';

/// Streams a public topic to a client, checking the delivery scope before
/// every send (design D2 rule 9, ADR 0014).
///
/// The bus message only wakes the stream up. Each send reads the value
/// installed at that moment through [stream]'s `installed`, and sends it only
/// when its revision is higher than the last one this stream sent and the
/// topic's [DeliveryScope] passes it. A stream that has ended never subscribes
/// to the bus or sends, even if it is listened to later.
abstract final class PublicDelivery {
  /// Builds the stream for [topic].
  ///
  /// The controller is synchronous: the value checked is the value handed to
  /// Serverpod in the same step, with no queued delivery in between. The bus
  /// listener starts when the stream is listened to, subscribing first so no
  /// change falls between the snapshot and the subscription, then sends the
  /// installed value once [firstInstalled] completes.
  ///
  /// [expiry] starts the stream's life timer and receives the callback that
  /// ends the stream; the timer is cancelled when the stream ends. Whatever
  /// ends the stream (expiry, the client's cancel) removes the bus listener
  /// and calls [onEnd] once; [onServerEnd] follows when the server, not the
  /// client, ended it. [onListened] and [onSent] report each step.
  ///
  /// Throws an [ArgumentError] for a [topic] that is not
  /// [TopicVisibility.public], before it starts the timer or subscribes:
  /// scoped data leaves only through [ScopedDelivery].
  static Stream<T> stream<T>({
    required Session session,
    required RealtimeBus bus,
    required Topic<T> topic,
    required DeliveryScope<T> scope,
    required T? Function() installed,
    required int Function(T message) revisionOf,
    required Future<void> firstInstalled,
    required Timer Function(void Function() expire) expiry,
    required void Function() onListened,
    required void Function() onSent,
    required void Function() onEnd,
    required void Function() onServerEnd,
  }) {
    if (topic.visibility != TopicVisibility.public) {
      throw ArgumentError.value(topic, 'topic', 'not public');
    }
    final controller = StreamController<T>(sync: true);
    StreamSubscription<T>? busSubscription;
    late final Timer timer;
    var open = true;
    var lastRevision = -1;

    void sendDue() {
      final current = installed();
      if (!open || current == null || revisionOf(current) <= lastRevision) {
        return;
      }
      if (!scope.passes(current)) return;
      lastRevision = revisionOf(current);
      onSent();
      controller.add(current);
    }

    Future<void> end({required bool closeController}) async {
      if (!open) return;
      open = false;
      timer.cancel();
      onEnd();
      // Everything above and the close below happen in the caller's step,
      // with no await in between.
      final cancelled = busSubscription?.cancel();
      Future<void>? closed;
      if (closeController) {
        closed = controller.close();
        onServerEnd();
      }
      await cancelled;
      await closed;
    }

    timer = expiry(() => unawaited(end(closeController: true)));
    controller
      ..onListen = () {
        if (!open) return;
        onListened();
        busSubscription = bus
            .subscribe(topic)
            .listen(
              (_) => sendDue(),
              onError: (Object error) {
                session.log(
                  'announcement stream: bus error: $error',
                  level: LogLevel.warning,
                );
              },
            );
        unawaited(firstInstalled.then((_) => sendDue()));
      }
      ..onCancel = () => end(closeController: false);
    return controller.stream;
  }

  /// A stream that ends at once, without an event or an error.
  static Stream<T> ended<T>() => const Stream.empty();
}
