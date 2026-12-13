part of 'sessions.dart';

/// The result waiting for this credential, independently of any Settings view.
enum BulkOutcome { idle, pending, committed, refused, unknown }

/// No row, key, character or other account data survives leaving Settings.
final class BulkSignOutState {
  const BulkSignOutState(
    this.outcome, {
    this.uncertain = false,
    this.seen = false,
  });

  /// Most recent operation on this credential.
  final BulkOutcome outcome;

  /// A later refusal cannot settle a previously lost result.
  final bool uncertain;

  /// Whether Settings has already presented this refusal.
  final bool seen;
}

/// One outcome per origin and credential, kept only in the running app.
final bulkSignOutProvider = NotifierProvider<BulkSignOut, BulkSignOutState>(
  BulkSignOut.new,
);

/// Owns the request even when its confirmation route has gone away.
final class BulkSignOut extends Notifier<BulkSignOutState> {
  int _revision = 0;
  @override
  BulkSignOutState build() {
    ref.watch(connectedAccountBindingProvider);
    ref.watch(serverTargetProvider);
    _revision++;
    return const BulkSignOutState(BulkOutcome.idle);
  }

  Future<void> _send(ConnectedSession actor) async {
    final revision = ++_revision;
    final uncertain = state.uncertain;
    state = BulkSignOutState(BulkOutcome.pending, uncertain: uncertain);
    final reply = await actor.revokeOthers();
    if (!_same(revision, actor)) return;
    if (reply == SignOutResult.checkViewer) {
      await ref.read(accountProvider.notifier).checkSession(actor);
      if (!_same(revision, actor)) return;
    }
    state = switch (reply) {
      SignOutResult.confirmed => const BulkSignOutState(BulkOutcome.committed),
      SignOutResult.checkViewer || SignOutResult.refused => BulkSignOutState(
        BulkOutcome.refused,
        uncertain: uncertain,
      ),
      SignOutResult.unconfirmed || SignOutResult.absent =>
        const BulkSignOutState(BulkOutcome.unknown, uncertain: true),
    };
  }

  bool _same(int revision, ConnectedSession actor) =>
      ref.mounted &&
      state.outcome == BulkOutcome.pending &&
      revision == _revision &&
      ref.read(connectedAccountBindingProvider) ==
          (origin: actor.origin, credential: actor.credential);

  /// Consumes a visible report, without forgetting uncertainty hidden by a refusal.
  void acknowledge(BulkSignOutState reported) {
    if (!identical(reported, state)) return;
    if (reported.outcome == BulkOutcome.refused) {
      state = BulkSignOutState(
        BulkOutcome.refused,
        uncertain: reported.uncertain,
        seen: true,
      );
    } else if (reported.outcome == BulkOutcome.committed) {
      state = const BulkSignOutState(BulkOutcome.idle);
    }
  }

  void _missedCheck() {
    state = const BulkSignOutState(BulkOutcome.unknown, uncertain: true);
  }

  /// A fresh first page answers the check, not whether a write happened.
  void _checked() {
    if (!state.uncertain) return;
    state = state.outcome == BulkOutcome.refused
        ? BulkSignOutState(BulkOutcome.refused, seen: state.seen)
        : const BulkSignOutState(BulkOutcome.idle);
  }

  /// Returns to the earlier uncertainty if a refusal had hidden it.
  void dismissRefusal() {
    if (state.outcome != BulkOutcome.refused) return;
    state = state.uncertain
        ? const BulkSignOutState(BulkOutcome.unknown, uncertain: true)
        : const BulkSignOutState(BulkOutcome.idle);
  }
}
