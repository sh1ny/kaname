import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaname_client/kaname_client.dart';

import '../../access_control/logic/access_visibility.dart';
import '../../server/data/server_address.dart';
import '../../server/logic/server_status.dart';
import '../../settings/settings_sections.dart';
import '../data/call_log_client.dart';
import '../data/session_credential.dart';
import 'account.dart';
import 'session_platform.dart';

/// One client for the verified viewer at the current configured server only.
final callLogAccessProvider = Provider<CallLogAccess?>((ref) {
  // A grant reload within the same viewer must not interrupt own history.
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

/// Private history for one visit, viewer and membership.
sealed class CallLogState {
  const CallLogState();
}

/// No verified viewer can read history.
final class CallLogHidden extends CallLogState {
  const CallLogHidden();
}

/// The viewer can request a new first page.
final class CallLogIdle extends CallLogState {
  const CallLogIdle();
}

/// The viewer is waiting for the first page or its continuation.
final class CallLogLoading extends CallLogState {
  const CallLogLoading([this.previous]);

  /// Rows retained only for an older-page request.
  final CallLogOwn? previous;
}

/// The receipts loaded in this visit, newest first.
final class CallLogOwn extends CallLogState {
  const CallLogOwn(this.page);

  /// Loaded receipts and the cursor of the next older page, if any.
  final EsiCallLogPage page;
}

/// A refused or unanswered read, with no error or other-viewer details.
final class CallLogFailed extends CallLogState {
  const CallLogFailed({this.busy = false, this.previous});

  final bool busy;

  /// Retains the rows and original cursor if an older-page request failed.
  final CallLogOwn? previous;
}

/// The current viewer's private history. Admin totals are independent.
final callLogProvider = NotifierProvider<CallLogNotifier, CallLogState>(
  CallLogNotifier.new,
);

/// Loads on entry and discards results from previous visits or memberships.
final class CallLogNotifier extends Notifier<CallLogState> {
  CallLogAccess? _source;
  CallLogAccess? _target;
  int _epoch = 0;
  bool _onPage = false;
  bool _loadOnEntry = false;

  SessionCredential? _openedFor;
  bool _opened = false;
  bool _restartNext = false;

  /// Mark an open history for restart at the next membership epoch.
  /// [resumeRestart] waits for a check of the original viewer.
  void restartOnNextEpoch() {
    if (_opened) _restartNext = true;
  }

  /// Restarts at the first page only after the viewer has been confirmed.
  void resumeRestart() {
    if (!_restartNext) return;
    _restartNext = false;
    if (_source == null ||
        ref.read(connectedAccountSessionProvider)?.credential != _openedFor) {
      return;
    }
    _loadOnEntry = false;
    unawaited(own());
  }

  @override
  CallLogState build() {
    final epoch = ++_epoch;
    ref.watch(membershipEpochProvider);
    final suspended = ref.watch(membershipReadSuspendedProvider);
    final source = ref.watch(callLogAccessProvider);
    final credential = ref.watch(connectedAccountBindingProvider)?.credential;
    final visible = ref.watch(
      connectedAccessVisibilityProvider.select(
        (path) => path == ownRequestsPath,
      ),
    );
    if (!visible && _onPage) {
      _restartNext = false;
      _opened = false;
      _openedFor = null;
      _loadOnEntry = false;
    } else if (visible && (!_onPage || !identical(source, _target))) {
      _loadOnEntry = true;
    }
    _onPage = visible;
    _target = source;
    // An announced restart waits for a confirmed viewer, including through
    // a membership read fence. A different credential cannot resume it.
    if (!suspended) {
      if (source == null || credential != _openedFor) _restartNext = false;
      _opened = false;
    }
    _source = suspended ? null : source;
    if (_source == null) return const CallLogHidden();
    if (_loadOnEntry && !_restartNext) {
      _loadOnEntry = false;
      scheduleMicrotask(() {
        if (ref.mounted &&
            ref.read(connectedAccessVisibilityProvider) == ownRequestsPath &&
            state is CallLogIdle &&
            epoch == _epoch) {
          unawaited(own());
        }
      });
    }
    return const CallLogIdle();
  }

  /// Loads a fresh first page or retries the displayed older-page cursor.
  Future<void> own({bool older = false}) async {
    final before = state;
    final source = _source;
    if (source == null ||
        before is CallLogLoading ||
        ref.read(membershipReadSuspendedProvider)) {
      return;
    }
    final previous = older
        ? switch (before) {
            CallLogOwn() => before,
            CallLogFailed(:final previous) => previous,
            _ => null,
          }
        : null;
    final after = previous?.page.next;
    if (older && after == null) return;
    _opened = true;
    _openedFor = ref.read(connectedAccountSessionProvider)?.credential;
    final epoch = ++_epoch;
    final revision = ref.read(membershipEpochProvider);
    state = CallLogLoading(previous);
    CallLogState result;
    var checkSession = false;
    try {
      final answer = await source.own(after);
      result = answer.status != 'ok'
          ? CallLogFailed(busy: answer.status == 'busy', previous: previous)
          : CallLogOwn(
              previous == null
                  ? answer
                  : answer.copyWith(
                      rows: [...previous.page.rows, ...answer.rows],
                    ),
            );
    } on ServerpodClientHttpException catch (error) {
      checkSession =
          sessionRefusalOf(error.statusCode) == SessionRefusal.checkSession;
      result = CallLogFailed(previous: previous);
    } on Object {
      result = CallLogFailed(previous: previous);
    }
    if (!ref.mounted ||
        epoch != _epoch ||
        revision != ref.read(membershipEpochProvider) ||
        ref.read(membershipReadSuspendedProvider) ||
        !identical(ref.read(callLogAccessProvider), source)) {
      return;
    }
    state = result;
    if (checkSession) {
      if (ref.read(connectedAccountSessionProvider) case final session?) {
        unawaited(ref.read(accountProvider.notifier).checkSession(session));
      }
    }
  }
}
