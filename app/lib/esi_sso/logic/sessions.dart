import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../server/data/server_address.dart';
import '../../server/logic/server_target.dart';
import '../data/connected_account.dart';
import 'account.dart';
import 'sign_in.dart';

part 'bulk_sign_out.dart';

/// The action available on one outstanding or failed row.
enum RowAction { sending, retry, check }

/// Only an eligible Settings view can hold rows.
sealed class SessionsState {
  const SessionsState();

  /// Current page and the continuations the pilot has requested.
  List<SessionEntry> get rows => const [];

  /// Individual operations by opaque entry, never by position.
  Map<String, RowAction> get actions => const {};
}

/// No session, or a membership operation has suspended reads.
final class SessionsHidden extends SessionsState {
  const SessionsHidden();
}

/// A new view has not received its first page yet.
final class SessionsLoading extends SessionsState {
  const SessionsLoading();
}

/// This server predates the list.
final class SessionsUnsupported extends SessionsState {
  const SessionsUnsupported();
}

/// No usable page. Keep controls in place during a retry.
final class SessionsUnavailable extends SessionsState {
  const SessionsUnavailable({this.reading = false});

  /// Whether a retry is pending.
  final bool reading;
}

/// Rows for the current membership generation only.
final class SessionsReady extends SessionsState {
  /// The list and the status of any continuation.
  const SessionsReady(
    this.rows,
    this.next, {
    this.actions = const {},
    this.reading = false,
    this.moreFailed = false,
  });
  @override
  final List<SessionEntry> rows;

  /// The keyset cursor from the last successful page.
  final String? next;
  @override
  final Map<String, RowAction> actions;

  /// Whether a page is in flight.
  final bool reading;

  /// Whether the last continuation failed without replacing the rows.
  final bool moreFailed;

  SessionsReady _update({
    List<SessionEntry>? rows,
    Map<String, RowAction>? actions,
    bool? reading,
    bool? moreFailed,
  }) => SessionsReady(
    rows ?? this.rows,
    next,
    actions: actions ?? this.actions,
    reading: reading ?? this.reading,
    moreFailed: moreFailed ?? this.moreFailed,
  );
}

/// Converts server deadlines to the device's calendar, including date changes.
final sessionLocalTimeProvider = Provider<DateTime Function(DateTime)>(
  (_) =>
      (instant) => instant.toLocal(),
);

/// Only the visible account page watches this list.
final sessionsProvider =
    NotifierProvider.autoDispose<SessionsNotifier, SessionsState>(
      SessionsNotifier.new,
    );

/// Independent read and row writes on one membership revision.
///
/// C9: Dispose session rows between visits, even when the next list might
/// be busy. A cached row could describe a revoked or replaced sign-in.
/// Only the outcome of an outstanding account-wide sign-out survives.
final class SessionsNotifier extends Notifier<SessionsState> {
  int _generation = 0;
  int _readId = 0;
  ConnectedSession? _session;
  Set<String>? _removedWhileReading;
  Completer<bool>? _rowBarrier;
  int _rowRevision = 0;
  bool _original = false;
  bool _checked = false;
  bool _returnNotice = false;

  /// Whether a failed check allows a new, separately confirmed write.
  bool get checked => _checked;

  /// The returning read found others after a lost reply. Explain it once.
  bool get returnNotice => _returnNotice;

  /// Marks a visible confirmed operation, distinct from a later visit.
  bool get original => _original;

  void _releaseRows({required bool restore}) {
    if (!restore) _rowRevision++;
    _rowBarrier?.complete(restore);
    _rowBarrier = null;
  }

  /// Sends immediately, even while a row or list request is outstanding.
  Future<void> signOutOthers() async {
    final current = state;
    final actor = _session;
    if (actor == null ||
        current is SessionsHidden ||
        ref.read(membershipReadSuspendedProvider) ||
        ref.read(bulkSignOutProvider).outcome == BulkOutcome.pending) {
      return;
    }
    _original = true;
    _readId++;
    _removedWhileReading = null;
    _rowBarrier = Completer<bool>();
    if (current is SessionsReady) {
      state = current._update(reading: false);
    } else if (current is SessionsUnavailable || current is SessionsLoading) {
      // A returning refusal can offer confirmation before the first page
      // arrives. Its discarded read can no longer end the loading state.
      state = const SessionsUnavailable();
    }
    await ref.read(bulkSignOutProvider.notifier)._send(actor);
  }

  /// Back dismisses only the question. The credential still owns its result.
  void leaveDialog() {
    _original = false;
    if (ref.read(bulkSignOutProvider).outcome == BulkOutcome.pending) {
      _readId++;
      _releaseRows(restore: false);
      state = const SessionsLoading();
    }
  }

  void _settled(BulkOutcome outcome) {
    _releaseRows(restore: outcome == BulkOutcome.refused);
    if (!_original || outcome == BulkOutcome.committed) {
      state = const SessionsLoading();
      unawaited(_read(null, returning: !_original));
    } else if (outcome == BulkOutcome.unknown) {
      _checked = false;
      _returnNotice = false;
      if (state case final SessionsReady page) {
        state = page._update(
          actions: {
            for (final entry in page.actions.entries)
              if (entry.value != RowAction.sending) entry.key: entry.value,
          },
        );
      }
    }
  }

  @override
  SessionsState build() {
    final generation = ++_generation;
    _checked = false;
    _returnNotice = false;
    ref.onDispose(() {
      _generation++;
      _releaseRows(restore: false);
      _removedWhileReading = null;
    });
    final target = ref.watch(serverTargetProvider);
    final binding = ref.watch(connectedAccountBindingProvider);
    ref.watch(membershipEpochProvider);
    final suspended = ref.watch(membershipReadSuspendedProvider);
    _session = null;
    if (suspended ||
        binding == null ||
        target is! ConfiguredServer ||
        target.uri != binding.base) {
      _original = false;
      return const SessionsHidden();
    }
    _session = ref.read(connectedAccountSessionProvider)!;
    final bulk = ref.read(bulkSignOutProvider);
    if (bulk.outcome != BulkOutcome.pending) _original = false;
    ref.listen(bulkSignOutProvider, (prior, next) {
      if (prior?.outcome == BulkOutcome.pending &&
          next.outcome != BulkOutcome.idle) {
        _settled(next.outcome);
      }
    });
    if (bulk.outcome != BulkOutcome.pending || _original) {
      final readId = _readId;
      unawaited(
        Future<void>.microtask(() async {
          if (_active(generation) && readId == _readId) {
            await _read(null, returning: true);
          }
        }),
      );
    }
    return const SessionsLoading();
  }

  bool _active(int generation) {
    if (!ref.mounted || _generation != generation || _session == null) {
      return false;
    }
    // Resolve lazy invalidations before using the view after an await.
    return state is! SessionsHidden && _generation == generation;
  }

  /// Rechecks the list. A check never repeats the disputed write.
  Future<void> refresh() async {
    switch (state) {
      case SessionsReady(reading: false) || SessionsUnavailable(reading: false):
        await _read(null);
      default:
        break;
    }
  }

  /// Reads one continuation, leaving earlier rows interactive.
  Future<void> more() async {
    if (state case SessionsReady(next: final after?, reading: false)) {
      await _read(after);
    }
  }

  Future<void> _read(String? after, {bool returning = false}) async {
    final report = ref.read(bulkSignOutProvider);
    final generation = _generation;
    final id = ++_readId;
    final session = _session!;
    final initial = state;
    if (initial is SessionsReady) {
      state = initial._update(reading: true);
    } else if (initial is SessionsUnavailable) {
      state = const SessionsUnavailable(reading: true);
    }
    _removedWhileReading = {};
    final result = await session.sessions(after: after);
    if (!_active(generation) || id != _readId) return;
    if (result == SessionsFailure.checkViewer) {
      await ref.read(accountProvider.notifier).checkSession(session);
      if (!_active(generation) || id != _readId) return;
    }
    final removed = _removedWhileReading!;
    _removedWhileReading = null;
    final current = state;
    if (result is SessionsPage) {
      final entries = [
        if (after != null) ...current.rows,
        for (final row in result.entries)
          if (!removed.contains(row.key)) row,
      ];
      if (entries.map((e) => e.key).toSet().length == entries.length) {
        final actions = {
          for (final item in current.actions.entries)
            if (after != null ||
                item.value == RowAction.sending ||
                initial.actions[item.key] != item.value)
              item.key: item.value,
        };
        if (after == null && report.outcome != BulkOutcome.pending) {
          _checked = false;
          _returnNotice =
              returning &&
              report.outcome == BulkOutcome.unknown &&
              entries.length > 1;
          ref.read(bulkSignOutProvider.notifier)._checked();
        }
        state = SessionsReady(entries, result.next, actions: actions);
        return;
      }
    }
    if (after == null && (report.uncertain || _returnNotice)) {
      _checked = true;
      if (_returnNotice) {
        _returnNotice = false;
        ref.read(bulkSignOutProvider.notifier)._missedCheck();
      }
    }
    state = after != null && current is SessionsReady
        ? current._update(reading: false, moreFailed: true)
        : result == SessionsFailure.unsupported && !_checked
        ? const SessionsUnsupported()
        : const SessionsUnavailable();
  }

  /// Sends one exact revocation, returning a result only to the same view.
  Future<SignOutResult?> remove(String key) async {
    final shown = state;
    if (shown is! SessionsReady ||
        !shown.rows.any((row) => row.key == key && !row.current) ||
        (shown.actions[key] != null && shown.actions[key] != RowAction.retry)) {
      return null;
    }
    final generation = _generation;
    final session = _session!;
    final rowRevision = _rowRevision;
    state = shown._update(actions: {...shown.actions, key: RowAction.sending});
    final result = await session.revokeEntry(key);
    if (!_active(generation)) return null;
    if (result == SignOutResult.checkViewer) {
      await ref.read(accountProvider.notifier).checkSession(session);
      if (!_active(generation)) return null;
    }
    while (_rowBarrier != null) {
      if (!await _rowBarrier!.future || !_active(generation)) return null;
    }
    if (rowRevision != _rowRevision) return null;
    final current = state;
    if (current is! SessionsReady ||
        current.actions[key] != RowAction.sending) {
      return null;
    }
    final actions = {...current.actions};
    switch (result) {
      case SignOutResult.confirmed || SignOutResult.absent:
        actions.remove(key);
        _removedWhileReading?.add(key);
        state = current._update(
          rows: [
            for (final row in current.rows)
              if (row.key != key) row,
          ],
          actions: actions,
        );
      case SignOutResult.unconfirmed ||
          SignOutResult.refused ||
          SignOutResult.checkViewer:
        actions[key] = result == SignOutResult.unconfirmed
            ? RowAction.check
            : RowAction.retry;
        state = current._update(actions: actions);
    }
    return result;
  }
}

/// Only a visible web approval blocks Sign out. Cancel keeps the write
/// tracked for the original session, but signing out ends its authority.
final signOutHereBusyProvider = Provider<bool>((ref) {
  final account = ref.watch(accountProvider);
  if (account is AccountUnlinkRecovery ||
      account is AccountWorking ||
      ref.watch(nativeFlowProvider.select((s) => s != null && !s.inline))) {
    return true;
  }
  if (account.connected == null) return false;
  return ref.watch(
    signInProvider.select(
      (flow) => flow.starting || flow.attempt?.shown == true,
    ),
  );
});
