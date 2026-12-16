import 'dart:async';

import 'account_types.dart';
import 'native_records.dart';

/// The only connected credentials managed by this installation (ADR 0026).
enum SessionSlot {
  /// One connected Kaname bearer, independent of EVE vault material.
  session('kaname/connected/session-v1'),

  /// One interrupted phone approval, never the returned answer.
  attempt('kaname/connected/attempt-v1');

  const SessionSlot(this.key);

  /// Exact secure entry name. Never enumerate or clear the backend.
  final String key;
}

/// What a matching generation may be used for after process death.
enum SlotState {
  /// No secure entry can be used.
  empty,

  /// May be checked against the configured server.
  eligible,

  /// Only the operation which suspended the slot can roll it back.
  suspended,

  /// An interrupted removal permits revocation only.
  revokeOnly,

  /// A phone write may have committed. Reconcile without replay.
  submitted,
}

/// Non-secret metadata. The digest compares a target but cannot select one.
typedef SlotEntry = ({String generation, String? target, SlotState state});

/// The right to roll back one suspension, never recovered from disk.
final class SlotFence {
  /// Captures the exact staged transition.
  SlotFence(this.entry, this._rollback);

  /// The disposition to match when retiring the predecessor.
  final SlotEntry entry;
  bool Function()? _rollback;

  /// A later invalidation always wins, even on a delayed refusal.
  bool rollback() {
    final undo = _rollback;
    _rollback = null;
    return undo?.call() ?? false;
  }
}

/// Native-only OS operations behind the shared client logic.
abstract interface class SessionJournal {
  /// Reads the durable disposition, not a credential.
  SlotEntry slot(SessionSlot key);

  /// Whether this return was already consumed.
  bool alreadyHandled(String id);

  /// Disarms any slot belonging to a different configuration.
  void matchTarget(Uri? base);

  /// Retry a contended installation lock without changing slot generations.
  Future<void> retryLease();

  /// Opens only a matching, eligible entry.
  Future<SavedEntry?> restore(
    SessionSlot key,
    Uri base, {
    SlotState state = SlotState.eligible,
  });

  /// Publishes a new generation only after read-back.
  Future<SlotEntry?> save(SlotEntry expected, SavedEntry value);

  /// Disarms an entry before a potentially destructive operation.
  Future<SlotFence?> fence(
    SessionSlot key,
    SlotEntry current, {
    SlotState state = SlotState.suspended,
  });

  /// Disarms the matching generation before disposing of the bytes.
  Future<bool> retire(
    SessionSlot key,
    SlotEntry current, {
    String? completedId,
  });
}

/// The process owns the installation, independently of server changes.
final class NativeInstallation {
  /// [openHolder] borrows the same installation lease on desktop.
  NativeInstallation({
    required this.store,
    required this.phone,
    required this.localTest,
    this.openHolder,
    this.reopen,
    this.sessionAbsent,
  });

  /// No journal when the private directory is unavailable.
  SessionJournal? store;

  /// Phone builds never opt into HTTP storage.
  final bool phone;

  /// Explicit desktop-only local stack build.
  final bool localTest;

  /// Opens only the separate EVE vault.
  final Future<DesktopAccount?> Function()? openHolder;

  /// Verifies absence independently if the installation journal cannot open.
  /// A missing probe or an uncertain answer must block replacement.
  final Future<bool> Function()? sessionAbsent;

  /// Explicit user retry after a platform open failure.
  final Future<SessionJournal> Function()? reopen;

  /// HTTP credentials are ephemeral outside the opt-in desktop stack.
  bool persists(Uri base) =>
      base.scheme == 'https' ||
      !phone && localTest && base.origin == 'http://localhost';

  /// Retire mismatches even without a configured server or keyring access.
  void prepare(Uri? base) =>
      store?.matchTarget(base != null && persists(base) ? base : null);

  Completer<void>? _changing;

  /// Wait for a pending address write before accepting an asynchronous result.
  Future<void>? get changing => _changing?.future;

  /// A failed address write can only restore the slots it actually suspended.
  Future<void> change(Uri base, Future<void> Function() save) async {
    final done = _changing = Completer<void>();
    final staged = <SlotFence>[];
    try {
      final journal = store;
      if (journal != null) {
        for (final key in SessionSlot.values) {
          final current = journal.slot(key);
          if (current.state != SlotState.eligible) continue;
          final fence = await journal
              .fence(key, current)
              .timeout(storageDeadline);
          if (fence == null) throw StateError('Server changed');
          staged.add(fence);
        }
      }
      await save();
      staged.clear();
      prepare(base);
    } on Object {
      for (final undo in staged) {
        undo.rollback();
      }
      rethrow;
    } finally {
      _changing = null;
      done.complete();
    }
  }
}

/// Limits the caller's wait, never the lifetime of the installation lease.
const storageDeadline = Duration(seconds: 10);
