import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../esi_sso/data/connected_account.dart';
import '../../esi_sso/logic/account.dart';

/// Whether an account change is finishing: an unlink being recovered or a
/// membership write in flight, while the account's sign-out does nothing.
final accountBusyProvider = Provider<bool>(
  (ref) => switch (ref.watch(accountProvider)) {
    AccountUnlinkRecovery() || AccountWorking(membershipWrite: true) => true,
    AccountIdle() ||
    AccountWorking() ||
    AccountBrowser() ||
    AccountSignOutUnconfirmed() ||
    AccountViewerUnconfirmed() => false,
  },
);

/// Ends the current session as the account section's sign-out does.
///
/// Its synchronous part, up to its first `await`, takes the current session
/// and clears local state.
final signOutActionProvider = Provider<Future<void> Function()>(
  (ref) => ref.read(accountProvider.notifier).signOut,
);

/// The frame's account actions.
final sessionActionsProvider = Provider<SessionActions>(SessionActions.new);

/// The frame's account actions, bound to the session they were offered for
/// (design D16).
final class SessionActions {
  /// Creates the actions over [_ref].
  SessionActions(this._ref);

  final Ref _ref;

  /// Signs [session] out, if it is still the current session.
  ///
  /// C17: signing out from the frame goes only through this method. It
  /// compares the offered [session] with the current one by identity
  /// (`identical`), never by character or account id, and calls the
  /// account's `signOut()` with no yield between the check and the call;
  /// `signOut()` takes the current session and clears local state before its
  /// first `await`, so no other session can become current in between. When
  /// [session] is no longer current it does nothing.
  void signOutSession(ConnectedSession session) {
    if (!identical(_ref.read(connectedAccountSessionProvider), session)) {
      return;
    }
    unawaited(_ref.read(signOutActionProvider)());
  }
}
