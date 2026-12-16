import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../server/data/server_address.dart';
import '../../server/logic/server_status.dart';
import '../data/account_types.dart';
import 'account.dart';
import 'session_platform.dart';
import 'sign_in.dart';

/// The no-access page owns only the current check, never the viewer.
sealed class AccessCheck {
  const AccessCheck();
}

/// The last confirmed denial. No time means the pilot hasn't pressed Check.
final class AccessDenied extends AccessCheck {
  const AccessDenied([this.checkedAt]);
  final DateTime? checkedAt;
}

/// The existing viewer is being checked without blocking Sign out or Return.
final class AccessPending extends AccessCheck {
  const AccessPending();
}

/// The current standing could not be established.
final class AccessUnknown extends AccessCheck {
  const AccessUnknown();
}

/// A manual recheck for this gate and credential only.
final gateCheckProvider = NotifierProvider.autoDispose<GateCheck, AccessCheck>(
  GateCheck.new,
);

/// Shares one request until an answer, timeout or viewer change.
final class GateCheck extends Notifier<AccessCheck> {
  Future<void>? _pending;
  @override
  AccessCheck build() {
    ref.watch(connectedAccountBindingProvider);
    ref.watch(accountProvider.select((a) => a is AccountIdle));
    _pending = null;
    return const AccessDenied();
  }

  /// Asks about the signed-in session without starting a new sign-in.
  Future<void> check() => _pending ??= _read();

  Future<void> _read() async {
    final active = ref;
    state = const AccessPending();
    final known = await active
        .read(accountProvider.notifier)
        .reloadViewer(checkingAccess: true);
    if (!active.mounted) return;
    _pending = null;
    state = known
        ? AccessDenied(active.read(serverCheckClockProvider)().toLocal())
        : const AccessUnknown();
  }
}

/// What the app shows in place of, or around, its frame.
sealed class GateState {
  const GateState();
}

/// The frame is shown.
final class GateOpen extends GateState {
  /// Creates the state.
  const GateOpen();
}

/// The first viewer check has not answered.
final class GateConfirming extends GateState {
  /// Creates the state.
  const GateConfirming();
}

/// The sign-in page.
final class GateSignIn extends GateState {
  /// Creates the state.
  const GateSignIn();
}

/// The sign-in page with its waiting note.
final class GateWaiting extends GateState {
  /// Creates the state.
  const GateWaiting();
}

/// A sign-out the server has not confirmed.
final class GateSignOutUnconfirmed extends GateState {
  /// Creates the state.
  const GateSignOutUnconfirmed({required this.sending});

  /// Whether a request is in flight.
  final bool sending;
}

/// An unlink recovery is in progress.
final class GateRecovering extends GateState {
  /// Creates the state.
  const GateRecovering({required this.revoking});

  /// Whether a request is in flight.
  final bool revoking;
}

/// Signed in with no access.
final class GateNoAccess extends GateState {
  /// Creates the state.
  const GateNoAccess();
}

/// The server could not be reached before sign-in.
final class GateUnreachable extends GateState {
  /// Creates the state.
  const GateUnreachable();
}

/// The gate's state, projected from the account, the sign-in flow and the
/// server's health (design D6).
///
/// A web tab and a desktop or phone app with a server address are gated; an
/// app with no server keeps its frame (carried constraint C7). Reading the
/// server status here starts the first health check at app start, with the
/// frame unmounted.
final gateProvider = Provider<GateState>((ref) {
  final target = ref.watch(serverTargetProvider);
  if (target is NoServer) {
    ref.watch(accountProvider);
    return const GateOpen();
  }
  final status = ref.watch(serverStatusProvider);
  final account = ref.watch(accountProvider);
  final flow = ref.watch(signInProvider);
  final web = ref.watch(webSessionPlatformProvider) != null;
  switch (account) {
    case AccountSignOutUnconfirmed(:final sending):
      return GateSignOutUnconfirmed(sending: sending);
    case AccountUnlinkRecovery(:final revoking) when account.connected == null:
      return GateRecovering(revoking: revoking);
    case AccountViewerUnconfirmed():
      return const GateUnreachable();
    default:
      break;
  }
  final connected = account.connected;
  if (connected != null) {
    return connected.pilot.standing == AccountStanding.noAccess
        ? const GateNoAccess()
        : const GateOpen();
  }
  if (web) {
    switch (flow.phase) {
      case SignInPhase.confirming:
        return const GateConfirming();
      case SignInPhase.unreachable:
        return const GateUnreachable();
      case SignInPhase.ready:
        break;
    }
    final waiting = flow.signInAttempt;
    return waiting != null && waiting.shown
        ? const GateWaiting()
        : const GateSignIn();
  }
  if (account case AccountIdle(:final check, :final sessionEnded)) {
    if (check == NativeCheck.checking) return const GateConfirming();
    if (check == NativeCheck.unreachable) return const GateUnreachable();
    if (check == NativeCheck.locked ||
        check == NativeCheck.blocked ||
        sessionEnded) {
      return const GateSignIn();
    }
  }
  if (target is ConfiguredServer && status is Unreachable) {
    return const GateUnreachable();
  }
  return const GateSignIn();
});
