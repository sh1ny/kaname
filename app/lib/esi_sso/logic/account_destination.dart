import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaname_client/kaname_client.dart';

import 'account.dart';

/// The Settings registration field and the details sheet share the return target.
final registrationFocusProvider = Provider<FocusNode>((ref) {
  final node = FocusNode();
  ref.onDispose(node.dispose);
  return node;
});

/// Explains why the local EVE registration form was opened.
enum EveRegistrationEntry {
  /// A connected character's details linked to the missing registration.
  characterDetails,
}

/// A one-shot navigation request, not part of history or the route URL.
typedef AccountSelection = ({MemberCharacter character, bool renew});

/// Only the exact signed-in viewer can consume the pending selection.
final accountDestinationProvider =
    NotifierProvider<AccountDestination, AccountSelection?>(
      AccountDestination.new,
    );

/// A shell control can open details before the destination is built.
final class AccountDestination extends Notifier<AccountSelection?> {
  @override
  AccountSelection? build() {
    ref.watch(connectedAccountBindingProvider);
    ref.watch(membershipEpochProvider);
    ref.watch(membershipReadSuspendedProvider);
    return null;
  }

  /// Open a linked character, or request renewal for a rejected permission.
  void select(MemberCharacter character, {bool renew = false}) {
    if (ref.read(connectedAccountBindingProvider) != null &&
        !ref.read(membershipReadSuspendedProvider)) {
      state = (character: character, renew: renew);
    }
  }

  /// Clear before opening a dialog, not after an asynchronous result.
  AccountSelection? take() {
    final item = state;
    if (item != null) state = null;
    return item;
  }
}
