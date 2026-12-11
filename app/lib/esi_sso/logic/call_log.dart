import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaname_client/kaname_client.dart';

import '../../access_control/logic/connected_access.dart';
import '../../server/data/server_address.dart';
import '../../server/logic/server_status.dart';
import '../data/call_log_client.dart';
import '../data/session_credential.dart';
import 'account.dart';
import 'session_platform.dart';

/// One client for the verified viewer at the current configured server only.
final callLogAccessProvider = Provider<CallLogAccess?>((ref) {
  // Bound to the exact credential, not to the viewer object, so a plain grant
  // that reloads the holder keeps the open history (design D12).
  final bound = ref.watch(connectedAccountBindingProvider);
  final server = ref.watch(serverTargetProvider);
  if (bound == null || server is! ConfiguredServer) return null;
  final (:origin, :credential) = bound;
  if (origin != server.uri.origin) return null;
  final client = ClientCallLog(
    server.uri,
    credential,
    factory: ref.watch(kanameClientFactoryProvider),
  );
  ref.onDispose(client.close);
  return client;
});

/// Current page only; no retained history across sessions or server changes.
sealed class CallLogState {
  const CallLogState();
}

/// No connected viewer.
final class CallLogHidden extends CallLogState {
  const CallLogHidden();
}

/// The viewer has not asked for a page yet.
final class CallLogIdle extends CallLogState {
  const CallLogIdle();
}

/// One currently pending page read.
final class CallLogLoading extends CallLogState {
  const CallLogLoading();
}

/// The private page this viewer asked to see.
final class CallLogOwn extends CallLogState {
  /// Wraps just the displayed page and its next cursor.
  const CallLogOwn(this.page);

  /// Current viewer's page.
  final EsiCallLogPage page;
}

/// A route-only aggregate page for current admins.
final class CallLogTotals extends CallLogState {
  /// Wraps the released window result.
  const CallLogTotals(this.page);

  /// No character or member identifiers.
  final EsiRouteCountPage page;
}

/// A fixed status, with no diagnostic or request data.
final class CallLogFailed extends CallLogState {
  /// [busy] can be retried by the same viewer.
  const CallLogFailed({this.busy = false});

  /// Whether this was an admission refusal.
  final bool busy;
}

/// Controls the current bounded view of the server call log.
final callLogProvider = NotifierProvider<CallLogNotifier, CallLogState>(
  CallLogNotifier.new,
);

/// Discards any response whose source is no longer the connected viewer.
final class CallLogNotifier extends Notifier<CallLogState> {
  CallLogAccess? _source;
  int _epoch = 0;
  CallLogOwn? _lastOwn;
  AccessReady? _totalsAccess;

  /// The credential whose own history is open, while it is.
  SessionCredential? _openedFor;
  bool _opened = false;
  bool _restartNext = false;

  /// Asks that an open own history start again at its first page, for the
  /// session it shows now, once [resumeRestart] says the viewer check has
  /// confirmed which session that is (design D12).
  ///
  /// The epoch moves first and the viewer reply may replace the session
  /// object, so nothing is requested until then. A view that is not open stays
  /// idle; so does any epoch change nobody announced here, such as an unlink.
  void restartOnNextEpoch() {
    if (_opened) _restartNext = true;
  }

  /// Starts the requested restart, if one waits and the confirmed session is
  /// still the one the history was open for.
  ///
  /// Called after the viewer reload that follows a write outcome finished.
  /// Another session, or none, leaves the view idle.
  void resumeRestart() {
    if (!_restartNext) return;
    _restartNext = false;
    if (_source == null ||
        ref.read(connectedAccountSessionProvider)?.credential != _openedFor) {
      return;
    }
    unawaited(own());
  }

  @override
  CallLogState build() {
    _epoch++;
    ref.watch(membershipEpochProvider);
    final suspended = ref.watch(membershipReadSuspendedProvider);
    final source = ref.watch(callLogAccessProvider);
    final credential = ref.watch(connectedAccountBindingProvider)?.credential;
    _lastOwn = null;
    _totalsAccess = null;
    // A restart waits for the viewer check and is for the session it
    // confirms: another session, or none, leaves the view idle. A read fence
    // defers the decision.
    if (!suspended) {
      if (source == null || credential != _openedFor) _restartNext = false;
      _opened = false;
    }
    ref.listen(connectedAccessProvider, (_, next) {
      if (_totalsAccess == null || identical(_totalsAccess, next)) return;
      _totalsAccess = null;
      _epoch++;
      state = _lastOwn ?? const CallLogIdle();
    });
    _source = suspended ? null : source;
    return _source == null ? const CallLogHidden() : const CallLogIdle();
  }

  /// Loads the latest or next older page, never both at the same time.
  Future<void> own({bool older = false}) async {
    final source = _source;
    final before = state;
    if (source == null ||
        before is CallLogLoading ||
        ref.read(membershipReadSuspendedProvider)) {
      return;
    }
    final after = older && before is CallLogOwn ? before.page.next : null;
    if (older && after == null) return;
    _totalsAccess = null;
    _opened = true;
    _openedFor = ref.read(connectedAccountSessionProvider)?.credential;
    await _load(source, () async {
      final answer = await source.own(after);
      return answer.status == 'ok'
          ? CallLogOwn(answer)
          : CallLogFailed(busy: answer.status == 'busy');
    });
  }

  /// Requests the fixed-window admin comparison without caller filters.
  Future<void> totals() async {
    final source = _source;
    final access = ref.read(connectedAccessProvider);
    if (source == null ||
        access is! AccessReady ||
        !access.allows(esiRouteTotalsPermission) ||
        state is CallLogLoading ||
        ref.read(membershipReadSuspendedProvider)) {
      return;
    }
    _totalsAccess = access;
    await _load(source, () async {
      final answer = await source.totals();
      if (answer.status == 'denied' && ref.mounted) {
        ref.read(connectedAccessProvider.notifier).refuse(access);
      }
      return answer.status == 'ok'
          ? CallLogTotals(answer)
          : CallLogFailed(busy: answer.status == 'busy');
    });
  }

  Future<void> _load(
    CallLogAccess source,
    Future<CallLogState> Function() load,
  ) async {
    final epoch = ++_epoch;
    final revision = ref.read(membershipEpochProvider);
    state = const CallLogLoading();
    CallLogState result;
    var checkSession = false;
    try {
      result = await load();
    } on ServerpodClientHttpException catch (error) {
      // A 403 is a refusal the panel shows; 401 and 409 ask for a session
      // check (design D8).
      checkSession =
          sessionRefusalOf(error.statusCode) == SessionRefusal.checkSession;
      result = const CallLogFailed();
    } on Object {
      result = const CallLogFailed();
    }
    if (!ref.mounted ||
        epoch != _epoch ||
        revision != ref.read(membershipEpochProvider) ||
        ref.read(membershipReadSuspendedProvider) ||
        !identical(ref.read(callLogAccessProvider), source)) {
      return;
    }
    if (_totalsAccess case final access?
        when !identical(access, ref.read(connectedAccessProvider))) {
      return;
    }
    if (result case final CallLogOwn own) _lastOwn = own;
    state = result;
    if (checkSession) {
      if (ref.read(connectedAccountSessionProvider) case final session?) {
        unawaited(ref.read(accountProvider.notifier).checkSession(session));
      }
    }
  }
}
