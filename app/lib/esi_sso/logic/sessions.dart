import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../server/data/server_address.dart';
import '../../server/logic/server_target.dart';
import '../data/connected_account.dart';
import 'account.dart';
import 'sign_in.dart';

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

/// The scoped list. Settings stops watching this when another route covers it.
final sessionsProvider =
    NotifierProvider.autoDispose<SessionsNotifier, SessionsState>(
      SessionsNotifier.new,
    );

/// Independent read and row writes on one membership revision.
final class SessionsNotifier extends Notifier<SessionsState> {
  int _generation = 0;
  int _readId = 0;
  ConnectedSession? _session;
  Set<String>? _removedWhileReading;

  @override
  SessionsState build() {
    final generation = ++_generation;
    ref.onDispose(() {
      _generation++;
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
        target.uri.origin != binding.origin) {
      return const SessionsHidden();
    }
    _session = ref.read(connectedAccountSessionProvider)!;
    unawaited(
      Future<void>.microtask(() async {
        if (_active(generation)) await _read(null);
      }),
    );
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

  Future<void> _read(String? after) async {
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
        state = SessionsReady(entries, result.next, actions: actions);
        return;
      }
    }
    state = after != null && current is SessionsReady
        ? current._update(reading: false, moreFailed: true)
        : result == SessionsFailure.unsupported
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
    state = shown._update(actions: {...shown.actions, key: RowAction.sending});
    final result = await session.revokeEntry(key);
    if (!_active(generation)) return null;
    if (result == SignOutResult.checkViewer) {
      await ref.read(accountProvider.notifier).checkSession(session);
      if (!_active(generation)) return null;
    }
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

/// The local action waits for a pending EVE approval; remote actions need not.
final signOutHereBusyProvider = Provider<bool>((ref) {
  final account = ref.watch(accountProvider);
  final flow = ref.watch(signInProvider);
  return account is AccountWorking ||
      account is AccountBrowser ||
      flow.starting ||
      flow.attempt != null;
});
