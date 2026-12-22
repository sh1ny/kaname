import 'dart:async';

import 'package:kaname_core/kaname_core.dart';
import 'package:kaname_esi_sso/kaname_esi_sso.dart' show newOAuthProof;
import 'package:serverpod/protocol.dart' show FutureCallEntry;
import 'package:serverpod/serverpod.dart';

import '../generated/future_calls.dart';
import '../generated/protocol.dart';
import '../privacy/privacy_scope.dart';
import 'affiliation_store.dart';
import 'sweep_registrar.dart';

/// Whether this server should register and execute affiliation work.
enum AffiliationAvailability {
  /// This role, run mode or future-call configuration does not run the job.
  inactive,

  /// The job is eligible, but the shared scheduler cannot be configured.
  missingScheduler,

  /// The job can use the existing monolith scheduler and queue.
  enabled,
}

/// Checks the resolved settings without opening a scheduler or a database.
AffiliationAvailability affiliationAvailability(
  ServerpodConfig config,
  String runMode,
  String? serviceSecret,
) {
  if (runMode == 'test' ||
      config.role.name != 'monolith' ||
      !config.futureCall.enabled ||
      !config.futureCallExecutionEnabled) {
    return AffiliationAvailability.inactive;
  }
  return config.redis?.enabled == true && serviceSecret?.isNotEmpty == true
      ? AffiliationAvailability.enabled
      : AffiliationAvailability.missingScheduler;
}

/// The result of dispatching a queued affiliation job in this process.
enum AffiliationDispatch {
  /// The runtime is missing or shutting down; nothing was sent.
  inactive,

  /// The sweep was for a previous boot or has already been accepted.
  stale,

  /// The current full sweep already covers this tick.
  coalesced,

  /// The job ran. Individual batches may still have been refused or failed.
  completed,

  /// Shutdown cut traversal short; a batch already sent may have been saved.
  stopped,

  /// The job could not finish its database work; the next sweep starts over.
  failed,
}

/// The latest admitted full sweep, without identities or change counts.
typedef AffiliationSweepSnapshot = ({
  AffiliationSweepPhase phase,
  DateTime? startedAt,
  DateTime? finishedAt,
});

/// Binds the per-boot registrar and both dispatch paths to one shared ESI client.
final class AffiliationRuntime {
  AffiliationRuntime._(
    this._pod,
    this._lookup,
    this._report,
    this._now,
    this._clock,
    this._registrar,
  );

  static final _bound = Expando<AffiliationRuntime>();

  /// Binds an enabled runtime before the server listens.
  ///
  /// [lookup] must submit through the shared scheduler with no character token.
  /// The registrar owns the timer; the caller owns and closes the scheduler.
  static AffiliationRuntime bind(
    Serverpod pod, {
    required Future<AffiliationLookupResult> Function(List<int>) lookup,
    required void Function(String) report,
    String? boot,
    Duration Function()? elapsed,
    SweepTimer? arm,
    DateTime Function()? now,
  }) {
    final clock = Stopwatch();
    final registrar = SweepRegistrar(
      boot: boot ?? newOAuthProof(),
      elapsed: elapsed ?? () => clock.elapsed,
      arm: arm ?? _wallTimer,
      exists: (slot) => _queued(pod, _identifier(slot)),
      enqueue: (slot) => pod.futureCalls
          .callWithDelay(Duration.zero, identifier: _identifier(slot))
          .affiliationCall
          .sweep(AffiliationSweepArgs(boot: slot.boot, slot: slot.slot)),
      onFailure: (_) => report('affiliation: could not register sweep'),
    );
    return _bound[pod] = AffiliationRuntime._(
      pod,
      lookup,
      report,
      now ?? DateTime.now,
      clock,
      registrar,
    );
  }

  /// Returns the runtime bound to the given pod, if any.
  static AffiliationRuntime? of(Serverpod pod) => _bound[pod];

  /// Reports a skip even when old queued work has no runtime in this process.
  static Future<AffiliationDispatch> dispatchSweep(
    Session session,
    SweepSlot slot,
  ) async =>
      await of(session.serverpod)?.sweep(session, slot) ??
      AffiliationDispatch.inactive;

  /// Shares the same runtime check without applying the per-boot sweep guard.
  static Future<AffiliationDispatch> dispatchFirstKnown(
    Session session,
    int identityId,
  ) async =>
      await of(session.serverpod)?.firstKnown(session, identityId) ??
      AffiliationDispatch.inactive;

  final Serverpod _pod;
  final Future<AffiliationLookupResult> Function(List<int>) _lookup;
  final void Function(String) _report;
  final DateTime Function() _now;
  final Stopwatch _clock;
  final SweepRegistrar _registrar;
  bool _stopping = false;
  bool _sweeping = false;
  AffiliationSweepSnapshot _latestSweep = (
    phase: AffiliationSweepPhase.notYetRun,
    startedAt: null,
    finishedAt: null,
  );

  /// This boot's current full sweep, not the result of a first-known lookup.
  AffiliationSweepSnapshot get latestSweep => _latestSweep;
  Future<void>? _startupRegistration;

  /// Starts boot-relative registration after the listener starts.
  ///
  /// Repeated calls wait for the same first registration attempt.
  Future<void> start() {
    if (_startupRegistration case final pending?) return pending;
    if (!_stopping) _clock.start();
    return _startupRegistration = _registrar.start();
  }

  /// Prevents new registrations and batch submissions before Serverpod drains.
  void stop() {
    _stopping = true;
    _registrar.stop();
    _clock.stop();
  }

  /// Registers one job after the identity commit. This does not wait for ESI.
  Future<void> enqueueFirstKnown(int identityId) async {
    if (_stopping) return;
    await _pod.futureCalls
        .callWithDelay(Duration.zero)
        .affiliationCall
        .firstKnown(AffiliationFirstKnownArgs(identityId: identityId));
  }

  /// Accepts each logical slot once and permits at most one active full scan.
  Future<AffiliationDispatch> sweep(Session session, SweepSlot slot) async {
    if (_stopping) return AffiliationDispatch.inactive;
    if (!_registrar.accept(slot)) return AffiliationDispatch.stale;
    if (_sweeping) {
      _report('affiliation: sweep coalesced');
      return AffiliationDispatch.coalesced;
    }
    _sweeping = true;
    final startedAt = _now();
    _latestSweep = (
      phase: AffiliationSweepPhase.running,
      startedAt: startedAt,
      finishedAt: null,
    );
    // The report's phase comes from the opened end state (design D8).
    SweepEnd? ended;
    var result = AffiliationDispatch.failed;
    try {
      return result = await _run(
        BackgroundWork.start(BackgroundJob.affiliationSweep),
        session,
        onEnd: (end) => ended = end,
      );
    } finally {
      _latestSweep = (
        phase: switch (ended) {
          SweepEnd.completed => AffiliationSweepPhase.completed,
          SweepEnd.completedWithIssues =>
            AffiliationSweepPhase.completedWithIssues,
          SweepEnd.interrupted => AffiliationSweepPhase.interrupted,
          null when result == AffiliationDispatch.inactive =>
            AffiliationSweepPhase.interrupted,
          null => AffiliationSweepPhase.failed,
        },
        startedAt: startedAt,
        finishedAt: _now(),
      );
      _sweeping = false;
    }
  }

  /// Runs first-known work without taking the full-sweep guard.
  Future<AffiliationDispatch> firstKnown(Session session, int identityId) =>
      _run(
        BackgroundWork.start(BackgroundJob.affiliationSweep),
        session,
        identityId: identityId,
      );

  Future<AffiliationDispatch> _run(
    BackgroundWork work,
    Session session, {
    int? identityId,
    void Function(SweepEnd ended)? onEnd,
  }) async {
    if (_stopping) return AffiliationDispatch.inactive;
    try {
      final sealed = await Internal.run<SweepEnd>(
        work,
        session,
        'affiliation: sweep',
        (open) async {
          var hadIssues = false;
          final result = await AffiliationJob(
            registry: AffiliationStore(open.step),
            lookup: _lookup,
            now: _now,
            isStopping: () => _stopping,
            identityId: identityId,
            onIssue: (issue, count) {
              hadIssues = true;
              _report(switch (issue) {
                AffiliationIssue.unavailable =>
                  'affiliation: batch unavailable ($count)',
                AffiliationIssue.malformed =>
                  'affiliation: invalid batch reply ($count requested)',
                AffiliationIssue.omitted =>
                  'affiliation: reply omitted $count characters',
                AffiliationIssue.writeFailed =>
                  'affiliation: could not write observations ($count)',
              });
            },
          ).run();
          return switch (result) {
            AffiliationJobResult.stopped => SweepEnd.interrupted,
            AffiliationJobResult.completed =>
              hadIssues ? SweepEnd.completedWithIssues : SweepEnd.completed,
          };
        },
      );
      final ended = work.end(sealed);
      onEnd?.call(ended);
      return switch (ended) {
        SweepEnd.interrupted => AffiliationDispatch.stopped,
        SweepEnd.completed ||
        SweepEnd.completedWithIssues => AffiliationDispatch.completed,
      };
    } on Exception {
      _report('affiliation: job could not finish');
      return AffiliationDispatch.failed;
    }
  }

  static String _identifier(SweepSlot slot) =>
      'kaname-affiliation:${slot.boot}:${slot.slot}';

  static void Function() _wallTimer(
    Duration delay,
    Future<void> Function() attempt,
  ) => Timer(delay, () => unawaited(attempt())).cancel;

  static Future<bool> _queued(Serverpod pod, String identifier) =>
      pod.withSession(
        (s) => s.db.transaction((tx) async {
          await s.db.unsafeExecute(
            "SET LOCAL statement_timeout = '10s'",
            transaction: tx,
          );
          return await FutureCallEntry.db.findFirstRow(
                s,
                where: (entry) => entry.identifier.equals(identifier),
                transaction: tx,
              ) !=
              null;
        }),
        enableLogging: false,
      );
}
