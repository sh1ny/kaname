/// The settlement gate: no scoped stream opens on state a commit of unknown
/// outcome may still change (ADR 0027, design D4).
library;

import 'dart:async';

import 'package:kaname_core/kaname_core.dart';
import 'package:meta/meta.dart' show visibleForTesting;
import 'package:postgres/postgres.dart' as pg;

import '../realtime/server_clock.dart';
import '../static_data/admission_connection_attempt.dart';
import '../workers/worker_messages.dart';
import '../workers/worker_supervisor.dart';

/// An account and the class of its data: the unit the gate closes and
/// reopens.
typedef GatePair = (int account, DataClass dataClass);

/// Why the gate or the publisher ends scoped streams.
enum StreamLoss {
  /// A commit's outcome could not be confirmed.
  changeUnconfirmed('change unconfirmed'),

  /// A wake-up could not be published after its commit.
  wakeLost('wake-up lost');

  const StreamLoss(this.reason);

  /// The reason the server log names.
  final String reason;
}

/// An open scoped stream, as the gate sees it.
abstract interface class GatedStream {
  /// Ends the stream at once, with no further send. Must not await.
  void lose(StreamLoss loss);
}

/// The proof that a stream was registered with the gate.
final class GateRegistration {
  GateRegistration._(this._pair, this._stream);

  final GatePair _pair;
  final GatedStream _stream;
}

/// What the gate knows about one gated pair, or about the whole process.
final class _Entry {
  /// Unknown outcomes still waiting for a watermark.
  int pending = 0;

  /// The highest watermark received so far.
  BigInt? highest;
}

/// Closes scoped admission while a commit's outcome is unknown, and opens it
/// once every transaction older than a watermark has settled.
///
/// **Closed first, synchronously.** [changeUnconfirmed] marks the pairs gated
/// and closes their open streams before it awaits anything, and [admit]
/// checks the gate in the same synchronous step that adds a stream to the
/// registry. An admission that resolved its scope before the closure but
/// registers after it is refused.
///
/// **The watermark is a transaction the gate assigns itself.** On a new
/// connection the gate runs a transaction that calls `pg_current_xact_id()`
/// and commits; that id is the watermark W. Ids are assigned in increasing
/// order and the outstanding writer got its id at its first write, before the
/// failure was seen, so its id is below W. The gate reopens a pair when
/// `pg_snapshot_xmin(pg_current_snapshot()) > W`: every id below that xmin
/// has committed or rolled back, and W itself is complete, so the condition
/// needs no later write.
///
/// **Several outcomes.** Each pair keeps the number of unknown outcomes
/// still waiting for a watermark and the highest W received. It reopens only
/// when that count is zero and its highest W has passed.
///
/// **One recovery owner.** The gate runs one database attempt at a time:
/// assigning a watermark or polling. A failed attempt, including the first,
/// leaves the pairs gated and retries on the injected clock's schedule. A
/// connection whose close has not finished blocks the next attempt, as
/// [AdmissionConnectionAttempt] does.
///
/// **After a restart** the gate starts closed for every pair, with one
/// pending outcome for the whole process, and [start] assigns its boot
/// watermark. Nothing needs to survive: the next start gates everything.
final class SettlementGate {
  /// Creates a gate that is closed for every pair until its boot outcome
  /// settles; call [start] to begin settling it.
  ///
  /// [open] opens the dedicated connection of one attempt. [retryEvery] is
  /// the injected clock's delay between attempts after a failure or a poll
  /// that found a transaction still in flight.
  SettlementGate({
    required Future<pg.Connection> Function() open,
    required this.clock,
    required WorkerLogSink log,
    this.retryEvery = const Duration(seconds: 5),
    this.attemptEnded,
    Future<void> Function(pg.Connection)? close,
  }) : _log = log,
       _attempt = AdmissionConnectionAttempt(
         open: open,
         clock: clock,
         log: log,
         name: 'settlement gate',
         // Each watermark acquisition and poll (design, resource budget).
         workLimit: const Duration(seconds: 5),
         close: close,
       ) {
    _boot.pending = 1;
  }

  /// The time source of the retry schedule and the periodic log line.
  final ServerClock clock;

  /// The delay between attempts after a failure or an unsettled poll.
  final Duration retryEvery;

  /// Called when an attempt has ended and the gate has scheduled what comes
  /// next, so a test can wait for that instead of for a duration.
  final void Function()? attemptEnded;

  final WorkerLogSink _log;
  final AdmissionConnectionAttempt _attempt;
  final _Entry _boot = _Entry();
  final Map<GatePair, _Entry> _entries = {};
  final Map<GatePair, Set<GatedStream>> _streams = {};
  final List<(GatePair, Completer<void>)> _waiters = [];
  Timer? _timer;
  bool _attempting = false;
  bool _acquired = false;
  bool _started = false;
  bool _stopped = false;
  Duration? _lastWaitLog;
  int _watermarkAttempts = 0;
  int _polls = 0;
  bool _lastWatermark = false;

  /// How many attempts to assign a watermark have started.
  @visibleForTesting
  int get watermarkAttempts => _watermarkAttempts;

  /// How many polls of the snapshot's xmin have started.
  @visibleForTesting
  int get polls => _polls;

  /// Whether any attempt is running now.
  @visibleForTesting
  bool get attempting => _attempting;

  /// Whether the process, or [pair], is gated.
  bool isGated(GatePair pair) =>
      _boot.pending > 0 || _boot.highest != null || _entries.containsKey(pair);

  /// Registers [stream] for [pair], or returns `null` when the pair is
  /// gated.
  ///
  /// Synchronous: nothing can close the pair between the check and the
  /// registration.
  GateRegistration? admit(GatePair pair, GatedStream stream) {
    if (_stopped || isGated(pair)) return null;
    (_streams[pair] ??= {}).add(stream);
    return GateRegistration._(pair, stream);
  }

  /// Removes a stream from the registry; harmless a second time.
  void release(GateRegistration registration) {
    final streams = _streams[registration._pair];
    streams?.remove(registration._stream);
    if (streams != null && streams.isEmpty) _streams.remove(registration._pair);
  }

  /// Gates [pairs] and closes their open streams, because a commit that
  /// queued wake-ups for them has an unknown outcome.
  ///
  /// Everything up to the first await is synchronous, so a stream registering
  /// afterwards is refused. The gate then assigns a watermark.
  void changeUnconfirmed(Iterable<GatePair> pairs) {
    final unique = pairs.toSet();
    for (final pair in unique) {
      (_entries[pair] ??= _Entry()).pending++;
    }
    for (final pair in unique) {
      loseStreams(pair, StreamLoss.changeUnconfirmed);
    }
    _kick();
  }

  /// Ends the open streams of [pair] without gating it, because a wake-up
  /// could not be published.
  void loseStreams(GatePair pair, StreamLoss loss) {
    final open = _streams.remove(pair);
    if (open == null) return;
    for (final stream in open.toList()) {
      stream.lose(loss);
    }
  }

  /// Completes once [pair] is not gated; at once when it already is not.
  @visibleForTesting
  Future<void> untilOpen(GatePair pair) {
    if (!isGated(pair)) return Future.value();
    final waiter = Completer<void>();
    _waiters.add((pair, waiter));
    return waiter.future;
  }

  /// Starts assigning the boot watermark.
  void start() {
    if (_started || _stopped) return;
    _started = true;
    _kick();
  }

  /// Cancels the retry timer and abandons the attempt in flight.
  void stop() {
    _stopped = true;
    _timer?.cancel();
    _timer = null;
    _attempt.stop();
  }

  /// Starts an attempt unless one runs or a retry is already scheduled.
  void _kick({bool fromTimer = false}) {
    if (_stopped || !_started || _attempting) return;
    if (_timer != null && !fromTimer) return;
    _timer?.cancel();
    _timer = null;
    unawaited(_run());
  }

  Iterable<_Entry> get _all => [_boot, ..._entries.values];

  Future<void> _run() async {
    _attempting = true;
    var succeeded = false;
    _acquired = false;
    try {
      succeeded = await _once();
    } finally {
      _attempting = false;
    }
    if (_stopped) return;
    _settleReopened();
    if (_all.every(_isOpen)) {
      _lastWaitLog = null;
      attemptEnded?.call();
      return;
    }
    // A new watermark is polled at once; a poll that finds an older
    // transaction still in flight waits for the retry schedule.
    if (succeeded && (_acquired || _all.any((e) => e.pending > 0))) {
      if (!_acquired && _all.any((e) => e.highest != null)) _logWaiting();
      _kick();
      attemptEnded?.call();
      return;
    }
    _logWaiting();
    _timer = clock.once(retryEvery, () {
      _timer = null;
      _kick(fromTimer: true);
    });
    attemptEnded?.call();
  }

  bool _isOpen(_Entry entry) => entry.pending == 0 && entry.highest == null;

  /// One database attempt: a watermark for the pairs waiting for one, else a
  /// poll; a poll always follows a watermark, so new outcomes never starve
  /// it. Returns whether it reached the database and got an answer.
  Future<bool> _once() async {
    final waiting = <_Entry, int>{
      for (final entry in _all)
        if (entry.pending > 0) entry: entry.pending,
    };
    final pollFirst = _lastWatermark && _all.any((e) => e.highest != null);
    _lastWatermark = waiting.isNotEmpty && !pollFirst;
    if (_lastWatermark) {
      _watermarkAttempts++;
      final watermark = await _attempt.run<BigInt>(
        (connection) => connection.runTx((tx) async {
          final rows = await tx.execute('SELECT pg_current_xact_id()::text');
          return BigInt.parse(rows.single.single! as String);
        }),
      );
      if (watermark == null) return false;
      for (final MapEntry(key: entry, value: counted) in waiting.entries) {
        entry.pending -= counted;
        final highest = entry.highest;
        if (highest == null || watermark > highest) entry.highest = watermark;
      }
      _acquired = true;
      return true;
    }
    _polls++;
    final xmin = await _attempt.run<BigInt>((connection) async {
      final rows = await connection.execute(
        'SELECT pg_snapshot_xmin(pg_current_snapshot())::text',
      );
      return BigInt.parse(rows.single.single! as String);
    });
    if (xmin == null) return false;
    for (final entry in _all) {
      final highest = entry.highest;
      if (entry.pending == 0 && highest != null && xmin > highest) {
        entry.highest = null;
      }
    }
    return true;
  }

  void _settleReopened() {
    _entries.removeWhere((_, entry) => _isOpen(entry));
    _waiters.removeWhere((waiter) {
      final (pair, completer) = waiter;
      if (isGated(pair)) return false;
      completer.complete();
      return true;
    });
  }

  void _logWaiting() {
    final now = clock.elapsed();
    final last = _lastWaitLog;
    if (last != null && now - last < const Duration(minutes: 1)) return;
    _lastWaitLog = now;
    _log(WorkerLogLevel.warning, 'waiting for earlier transactions');
  }
}
