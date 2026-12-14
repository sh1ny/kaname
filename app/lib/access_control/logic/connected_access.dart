import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaname_client/kaname_client.dart';

import '../../esi_sso/data/session_credential.dart';
import '../../esi_sso/logic/account.dart';
import '../../esi_sso/logic/session_platform.dart';
import '../../server/data/secure_for_admin.dart';
import '../../server/data/server_address.dart';
import '../../server/logic/server_status.dart';
import '../data/access_client.dart';
import 'access_visibility.dart';

/// Capability checked for manual static-data actions and settings writes.
const staticDataAdminPermission = 'static-data.admin';

/// Capability checked independently for the ESI route totals.
const esiRouteTotalsPermission = 'esi.call-log.totals';

/// Capability for editing groups and appointing access administrators.
const accessAdminPermission = 'access.admin';

/// A client bound to the exact current session, not a way to obtain authority.
final connectedAccessClientProvider = Provider<AccessClient?>((ref) {
  final viewer = ref.watch(connectedAccountSessionProvider);
  if (ref.watch(serverTargetProvider) case ConfiguredServer(:final uri)
      when viewer != null) {
    if ((isSecureForAdmin(uri), viewer.credentialFor(uri)) case (
      true,
      final SessionCredential credential,
    )) {
      final client = AccessClient(
        uri,
        credential,
        factory: ref.watch(kanameClientFactoryProvider),
      );
      ref.onDispose(client.close);
      return client;
    }
  }
  return null;
});

/// Presentation grants for this exact connection. Every server action rechecks.
sealed class ConnectedAccessState {
  const ConnectedAccessState({this.afterWrite});

  /// Outcome to report after an access-changing write forces a new snapshot.
  final AccessStatus? afterWrite;

  /// Whether this confirmed snapshot can display the privileged controls.
  bool allows(String id) => switch (this) {
    AccessReady(:final summary) => summary.capabilityIds.contains(id),
    _ => false,
  };
}

/// No secure, signed-in connection is available.
final class AccessDisconnected extends ConnectedAccessState {
  const AccessDisconnected._();
}

/// Access is unconfirmed. Prior labels for the same viewer are not grants.
final class AccessLoading extends ConnectedAccessState {
  const AccessLoading._([this.previousCapabilityIds]);

  /// Capabilities used only to preserve Admin labels during a recheck.
  final List<String>? previousCapabilityIds;
}

/// The connected server could not confirm access, including on older servers.
final class AccessUnavailable extends ConnectedAccessState {
  const AccessUnavailable._({this.refused = false, super.afterWrite});

  /// The server refused this viewer's operation, rather than timing out.
  final bool refused;
}

/// Recheck a lost write or restore focus after confirmed removal.
typedef AccessAssignmentReview = ({
  AccessGroup group,
  AccessAssignmentKind kind,
  int? removedAt,
});

/// Identity (not value equality) is the fence for one set of protected replies.
final class AccessReady extends ConnectedAccessState {
  /// Holds the confirmed result of one exact-session read.
  const AccessReady(this.summary, {super.afterWrite, this.assignmentReview});

  /// Grants and management rights returned by the connected server.
  final AccessSummary summary;

  /// Target only. Read assignments again before presenting the selection.
  final AccessAssignmentReview? assignmentReview;
}

/// One presentation authority shared by group settings, static data and ESI.
final connectedAccessProvider =
    NotifierProvider<ConnectedAccess, ConnectedAccessState>(
      ConnectedAccess.new,
    );

/// Schedules the one delayed access summary retry.
final accessSummaryRetryTimerProvider =
    Provider<Timer Function(Duration, void Function())>((ref) => Timer.new);

/// Delay before retrying an access summary refused by the ingress as busy.
final accessSummaryRetryDelayProvider = Provider<Duration Function()>((ref) {
  final random = Random();
  return () => Duration(milliseconds: 1000 + random.nextInt(2001));
});

/// Refreshes and invalidates the live access snapshot without signing out.
final class ConnectedAccess extends Notifier<ConnectedAccessState> {
  int _read = 0;
  int? _summaryGeneration;
  Timer? _retry;
  Completer<bool>? _retryReady;
  bool _requested = false;
  AccessClient? _writing;
  ({AccessStatus status, AccessAssignmentReview? assignment})? _writeOutcome;

  @override
  ConnectedAccessState build() {
    final client = ref.watch(connectedAccessClientProvider);
    final viewer = ref.watch(connectedAccountSessionProvider);
    final generation = ++_read;
    _summaryGeneration = null;
    _requested = false;
    _writing = null;
    _writeOutcome = null;
    ref.onDispose(_cancelRetry);
    if (client == null || viewer == null) return const AccessDisconnected._();
    ref.listen(connectedAccessVisibilityProvider, (before, path) {
      if (path == null) {
        _invalidate();
        _requested = false;
        _loading();
      } else if (before == null ||
          before == accessManagementPath && path.startsWith('/settings/') ||
          (isAccessDestination(path) &&
              !(before == adminLandingPath && state is AccessReady))) {
        unawaited(_requestRead());
      }
    });
    if (ref.read(connectedAccessVisibilityProvider) != null) {
      scheduleMicrotask(() {
        if (ref.mounted && _read == generation) unawaited(refresh());
      });
    }
    return const AccessLoading._();
  }

  /// Discards the old grants and rechecks after any submitted write.
  ///
  /// Repeated presses share an ongoing check. A new protected visit, unlike a
  /// repeat press, supersedes earlier evidence.
  Future<void> refresh() {
    if (_requested || _summaryGeneration != null) return Future.value();
    return _requestRead();
  }

  /// Discards evidence contradicted by a protected read for this viewer only.
  ///
  /// The next explicit or foreground check may confirm access again.
  void refuseRead(AccessReady issuedUnder, {SessionRefusal? refusal}) {
    if (!identical(state, issuedUnder)) return;
    final viewer = ref.read(connectedAccountSessionProvider);
    _invalidate();
    _requested = false;
    state = const AccessUnavailable._();
    if (refusal == SessionRefusal.checkSession && viewer != null) {
      unawaited(ref.read(accountProvider.notifier).checkSession(viewer));
    }
  }

  Future<void> _requestRead() {
    if (ref.read(connectedAccessClientProvider) == null) return Future.value();
    _invalidate();
    _requested = true;
    _loading();
    return _drain();
  }

  void _loading() {
    final previous = switch (state) {
      AccessReady(:final summary) => summary.capabilityIds,
      AccessLoading(:final previousCapabilityIds) => previousCapabilityIds,
      _ => null,
    };
    state = AccessLoading._(previous);
  }

  void _invalidate() {
    ++_read;
    _cancelRetry();
  }

  void _cancelRetry() {
    _retry?.cancel();
    _retry = null;
    _retryReady?.complete(false);
    _retryReady = null;
  }

  Future<bool> _waitToRetry() {
    final ready = _retryReady = Completer<bool>();
    _retry = ref.read(accessSummaryRetryTimerProvider)(
      ref.read(accessSummaryRetryDelayProvider)(),
      () {
        _retry = null;
        _retryReady = null;
        ready.complete(true);
      },
    );
    return ready.future;
  }

  Future<void> _drain() async {
    if (!_requested || _summaryGeneration != null || _writing != null) return;
    final client = ref.read(connectedAccessClientProvider);
    final viewer = ref.read(connectedAccountSessionProvider);
    if (client == null || viewer == null) return;
    _requested = false;
    final generation = _summaryGeneration = _read;
    AccessSummary? result;
    var checkSession = false;
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        result = await client.summary();
      } on ServerpodClientHttpException catch (error) {
        if (error.statusCode == 429 &&
            attempt == 0 &&
            _isCurrent(generation, client) &&
            await _waitToRetry() &&
            _isCurrent(generation, client)) {
          continue;
        }
        checkSession =
            sessionRefusalOf(error.statusCode) == SessionRefusal.checkSession;
      } on Object {
        // An older server and a temporarily unavailable one both deny controls.
      }
      break;
    }
    if (!ref.mounted ||
        _summaryGeneration != generation ||
        !identical(ref.read(connectedAccessClientProvider), client)) {
      return;
    }
    _summaryGeneration = null;
    if (_read != generation) {
      await _drain();
      return;
    }
    if (checkSession) {
      unawaited(ref.read(accountProvider.notifier).checkSession(viewer));
    }
    final account = viewer.pilot.memberId;
    final afterWrite = _writeOutcome;
    _writeOutcome = null;
    state = switch (result) {
      final reply?
          when reply.status == AccessStatus.ok && reply.accountId == account =>
        AccessReady(
          reply,
          afterWrite: afterWrite?.status,
          assignmentReview: afterWrite?.assignment,
        ),
      _ => AccessUnavailable._(afterWrite: afterWrite?.status),
    };
  }

  bool _isCurrent(int generation, AccessClient client) =>
      ref.mounted &&
      _read == generation &&
      identical(ref.read(connectedAccessClientProvider), client);

  /// Runs one write for [snapshot] and reconciles it before another read.
  ///
  /// Returns a refusal for the current page, or null when refreshed, revoked
  /// or no longer the same viewer. A lost reply is not a failed write: read
  /// the server's current assignments instead of replaying the mutation.
  /// [assignment] names the group and role to refresh if the reply is lost.
  Future<AccessStatus?> write(
    AccessReady snapshot,
    Future<AccessMutation> Function() send, {
    AccessAssignmentReview? assignment,
  }) async {
    final client = ref.read(connectedAccessClientProvider);
    if (client == null || _writing != null || !identical(state, snapshot)) {
      return null;
    }
    _writing = client;
    final viewer = ref.read(connectedAccountSessionProvider);
    AccessStatus status;
    var checkSession = false;
    try {
      status = (await send()).status;
    } on ServerpodClientHttpException catch (error) {
      // 401, 403 and 409 all mean the write did not run: a 403 is a refusal
      // that leaves the session alone, the others ask for a session check
      // (design D8).
      final refusal = sessionRefusalOf(error.statusCode);
      checkSession = refusal == SessionRefusal.checkSession;
      status = refusal == null
          ? AccessStatus.notConfirmed
          : AccessStatus.denied;
    } on Object {
      status = AccessStatus.notConfirmed;
    }
    if (!ref.mounted ||
        !identical(ref.read(connectedAccessClientProvider), client)) {
      return null;
    }
    _writing = null;
    final recheck =
        !identical(state, snapshot) ||
        status == AccessStatus.ok ||
        status == AccessStatus.notConfirmed;
    if (status == AccessStatus.denied) {
      _invalidate();
      _requested = false;
      state = const AccessUnavailable._();
      if (checkSession && viewer != null) {
        unawaited(ref.read(accountProvider.notifier).checkSession(viewer));
      }
      return null;
    }
    if (!recheck) return status;
    _writeOutcome = (
      status: status,
      assignment:
          status == AccessStatus.notConfirmed ||
              status == AccessStatus.ok && assignment?.removedAt != null
          ? assignment
          : null,
    );
    if (ref.read(connectedAccessVisibilityProvider) != null) {
      await _requestRead();
    }
    return null;
  }

  /// Clears only the generation that received a server-side refusal.
  void refuse(AccessReady snapshot) {
    if (!identical(state, snapshot)) return;
    _invalidate();
    _requested = false;
    state = const AccessUnavailable._(refused: true);
  }
}
