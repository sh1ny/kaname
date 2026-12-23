import 'dart:async';

import 'package:kaname_client/kaname_client.dart';

import 'access_client.dart';

/// One cancellable read. A retry consumes the original request's budget.
final class AccessRead<T> {
  AccessRead(AccessClient source, this._timer, this._delay)
    : _client = source.open();
  final Client _client;
  final Timer Function(Duration, void Function()) _timer;
  final Duration Function() _delay;
  final _answer = Completer<T?>();
  Timer? _deadline, _retry;

  /// Null means no current answer. HTTP refusals retain their status.
  Future<T?> run(
    Future<T> Function(EndpointAccessControl) read, {
    bool retryBusy = true,
  }) {
    _deadline = _timer(AccessClient.budget, cancel);
    unawaited(_attempt(read, retryBusy));
    return _answer.future;
  }

  Future<void> _attempt(
    Future<T> Function(EndpointAccessControl) read,
    bool first,
  ) async {
    if (_answer.isCompleted) return;
    try {
      final result = await read(_client.accessControl);
      if (_answer.isCompleted) return;
      if (!first || !_busy(result)) {
        _answer.complete(result);
        _close();
        return;
      }
    } on ServerpodClientHttpException catch (e, stack) {
      if (_answer.isCompleted) return;
      if (!first || e.statusCode != 429) {
        _answer.completeError(e, stack);
        _close();
        return;
      }
    } on Object {
      // Connection loss, an unrecognized server reply or a decoding failure.
      cancel();
      return;
    }
    _retry = _timer(
      _delay(),
      () => scheduleMicrotask(() => _attempt(read, false)),
    );
  }

  bool _busy(T item) => switch (item) {
    AccessSummary(:final status) ||
    AccessGroupPage(:final status) ||
    GroupPeople(:final status) ||
    SharingPolicyPage(:final status) ||
    SharingPolicyVersions(:final status) ||
    SharingGroupPage(:final status) => status == AccessStatus.busy,
    _ => false,
  };

  /// Do not enqueue an obsolete retry even if its timer just fired.
  bool get retryScheduled => _retry != null;

  /// Invalidate the reply before aborting its transport.
  void cancel() {
    if (_answer.isCompleted) return;
    _answer.complete(null);
    _close();
  }

  void _close() {
    _deadline?.cancel();
    _retry?.cancel();
    _client.close();
  }
}
