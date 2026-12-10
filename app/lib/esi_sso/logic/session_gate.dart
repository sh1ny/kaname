import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../server/data/server_address.dart';
import '../../server/logic/server_status.dart';
import '../data/account_types.dart';
import 'account.dart';
import 'session_platform.dart';
import 'sign_in.dart';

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
  if (target is NoServer) return const GateOpen();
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
  // A native app has no viewer check: the health check decides.
  if (target is ConfiguredServer && status is Unreachable) {
    return const GateUnreachable();
  }
  return const GateSignIn();
});
