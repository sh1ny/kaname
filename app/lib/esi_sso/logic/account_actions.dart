import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/connected_account.dart';
import 'account.dart';
import 'sign_in.dart';

/// Elapsed time is independent of changes to the pilot's wall clock.
final activeTimeProvider = Provider<Duration Function()>((ref) {
  final watch = Stopwatch()..start();
  return () => watch.elapsed;
});

/// Only one current account action gets the foreground notice.
sealed class AccountMessage {
  const AccountMessage();
}

/// A confirmed link or an exact refusal, never inferred from visible rows.
final class LinkMessage extends AccountMessage {
  const LinkMessage(this.outcome);
  final AccountAddition outcome;
}

/// A Skills approval verified against the selected character.
final class GrantMessage extends AccountMessage {
  const GrantMessage(this.name);
  final String name;
}

/// Refresh the account before describing an ambiguous Add.
final class LostLink extends AccountMessage {
  const LostLink();
}

/// Undo stays visible until this particular request settles.
final class UndoMessage extends AccountMessage {
  const UndoMessage(this.name, this.retired, this.result);
  final String name;
  final bool retired;
  final UndoResult? result;
}

/// Membership was removed. Local and server erasure are separate facts.
final class RemovedMessage extends AccountMessage {
  const RemovedMessage(this.effect);
  final RemovalEffect effect;
}

/// Owns the sole pending Undo, cleared on every change of viewer or origin.
final accountMessagesProvider =
    NotifierProvider<AccountMessages, AccountMessage?>(AccountMessages.new);

final class AccountMessages extends Notifier<AccountMessage?> {
  @override
  AccountMessage? build() {
    ref.watch(connectedAccountBindingProvider);
    ref.listen(membershipEpochProvider, (_, _) {
      if (state is! UndoMessage) state = null;
    });
    ref.listen(accountProvider, (_, next) {
      if (next case AccountIdle(
        connected: final actor?,
        :final addition,
        :final removed,
        :final unknownLink,
      )) {
        if (addition != null) state = LinkMessage(addition);
        if (unknownLink) state = const LostLink();
        if (removed != null && actor.pilot.orderedAccount) {
          state = RemovedMessage(removed);
        }
      }
    });
    ref.listen(nativeFlowProvider, (_, view) {
      if (view case NativeView(step: NativeStep.granted, name: final name?)) {
        state = GrantMessage(name);
      }
    });
    ref.listen(signInProvider.select((s) => s.notice), (_, value) {
      if (value case WriteNotice(:final addition, :final unknownLink)) {
        if (addition != null) state = LinkMessage(addition);
        if (unknownLink) state = const LostLink();
      }
    });
    return null;
  }

  /// A timer belonging to an older notice cannot clear the current one.
  void close(AccountMessage expected) {
    if (identical(state, expected)) state = null;
  }

  /// Take the proof before any asynchronous work. Admission rechecks its expiry.
  Future<void> undo(LinkMessage message, AddedCharacter link) async {
    if (!identical(state, message) || !identical(link, message.outcome)) return;
    final pending = UndoMessage(link.name, link.retired, null);
    state = pending;
    final result = await ref.read(accountProvider.notifier).undo(link);
    if (!ref.mounted || !identical(state, pending)) return;
    state = result == UndoResult.unknown || result == UndoResult.denied
        ? null
        : UndoMessage(link.name, link.retired, result);
  }
}
