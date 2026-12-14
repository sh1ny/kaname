import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaname_client/kaname_client.dart';

import '../../access_control/logic/access_visibility.dart';
import '../../access_control/logic/connected_access.dart';
import '../../server/data/server_address.dart';
import '../../server/logic/server_status.dart';
import '../../settings/settings_sections.dart';
import '../data/rpc_call.dart';
import '../data/status_client.dart';
import 'static_data_notifier.dart';

/// Whether Settings is the current foreground destination.
final staticDataSettingsVisibleProvider =
    NotifierProvider<StaticDataSettingsVisibleNotifier, bool>(
      StaticDataSettingsVisibleNotifier.new,
    );

/// Holds the router and lifecycle visibility shared by Settings' pollers.
class StaticDataSettingsVisibleNotifier extends Notifier<bool> {
  @override
  bool build() {
    final shown = connectedAccessVisibilityProvider.select(
      (path) => path == adminStaticDataPath,
    );
    final allowed = connectedAccessProvider.select(
      (access) => access.allows(staticDataAdminPermission),
    );
    ref.listen(shown, (_, visible) => state = visible && ref.read(allowed));
    ref.listen(allowed, (_, granted) => state = granted && ref.read(shown));
    return ref.read(shown) && ref.read(allowed);
  }

  /// Updates Settings visibility for a caller without the router binding.
  void setVisible(bool visible) => state = visible;
}

/// The injectable client for public server status reads.
final staticDataStatusClientProvider = Provider<StaticDataStatusClient?>((ref) {
  switch (ref.watch(serverTargetProvider)) {
    case ConfiguredServer(:final uri):
      final client = ClientStaticDataStatus(uri);
      ref.onDispose(client.close);
      return client;
    case NoServer() || InvalidServer():
      return null;
  }
});

/// The state of the server status section.
sealed class ServerStaticDataStatusState {
  const ServerStaticDataStatusState();
}

/// The first status read is pending.
final class StatusLoading extends ServerStaticDataStatusState {
  /// Creates a loading state.
  const StatusLoading();
}

/// The latest status and whether another read is pending.
final class StatusShown extends ServerStaticDataStatusState {
  /// Creates a displayed status.
  const StatusShown(this.status, {this.refreshing = false});

  /// The last successful server snapshot.
  final StaticDataStatus status;

  /// Whether a new snapshot is being read.
  final bool refreshing;
}

/// Status could not be read and needs a manual refresh.
final class StatusUnavailable extends ServerStaticDataStatusState {
  /// Creates an unavailable state.
  const StatusUnavailable();
}

/// The server status and its polling controller.
final serverStaticDataStatusProvider =
    NotifierProvider<
      ServerStaticDataStatusNotifier,
      ServerStaticDataStatusState
    >(ServerStaticDataStatusNotifier.new);

/// Reads status one transport call at a time while Settings is visible.
class ServerStaticDataStatusNotifier
    extends Notifier<ServerStaticDataStatusState> {
  StaticDataStatusClient? _client;
  Timer? _timer;
  bool _visible = false;
  bool _inFlight = false;
  bool _pending = false;
  bool _stopped = false;
  bool _disposed = false;
  int _failures = 0;
  int _generation = 0;
  StaticDataStatus? _last;

  @override
  ServerStaticDataStatusState build() {
    _disposed = false;
    _generation++;
    _inFlight = false;
    _pending = false;
    _stopped = false;
    _failures = 0;
    _last = null;
    _client = ref.watch(staticDataStatusClientProvider);
    _visible = ref.read(staticDataSettingsVisibleProvider);
    ref.listen(staticDataSettingsVisibleProvider, (_, visible) {
      _visible = visible;
      _timer?.cancel();
      if (visible && !_stopped) {
        if (!_inFlight) _start();
      } else if (!visible) {
        _pending = false;
      }
    });
    ref.listen(staticDataProvider.select((value) => value.announced), (
      before,
      after,
    ) {
      if (before != after && _visible && !_stopped) _trigger();
    });
    ref.onDispose(() {
      _disposed = true;
      _timer?.cancel();
    });
    if (_visible) scheduleMicrotask(_trigger);
    return const StatusLoading();
  }

  /// Retries the status read, including after automatic polling has stopped.
  void refresh() {
    _stopped = false;
    _failures = 0;
    if (_visible) _trigger();
  }

  void _trigger() {
    if (_disposed || !_visible || _stopped) return;
    _timer?.cancel();
    if (_inFlight) {
      _pending = true;
    } else {
      _start();
    }
  }

  void _start() {
    if (_disposed || !_visible || _stopped) return;
    final client = _client;
    if (client == null) {
      state = const StatusUnavailable();
      _stopped = true;
      return;
    }
    _inFlight = true;
    final generation = ++_generation;
    if (_last != null) state = StatusShown(_last!, refreshing: true);
    final call = client.read();
    unawaited(_finish(call, generation));
  }

  Future<void> _finish(RpcCall<StaticDataStatus> call, int generation) async {
    final answer = await call.answer;
    if (!_disposed && generation == _generation) {
      switch (answer) {
        case RpcAnswered<StaticDataStatus>(:final value):
          _last = value;
          _failures = 0;
          state = StatusShown(value);
        case RpcUnanswered<StaticDataStatus>():
          _failures++;
          if (_failures >= 3) {
            _stopped = true;
            _pending = false;
            state = const StatusUnavailable();
          } else if (_last != null) {
            state = StatusShown(_last!);
          } else {
            state = const StatusUnavailable();
          }
      }
    }
    await call.settled;
    if (_disposed || generation != _generation) return;
    _inFlight = false;
    if (!_visible || _stopped) return;
    if (_pending) {
      _pending = false;
      _start();
    } else {
      _timer = Timer(Duration(seconds: _last?.busy == true ? 5 : 30), _trigger);
    }
  }
}
