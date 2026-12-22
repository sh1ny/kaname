import 'dart:async';

import 'package:kaname_static_data/kaname_static_data.dart';
import 'package:serverpod/serverpod.dart' show Session;

import '../access_control/capability_gate.dart';
import '../generated/protocol.dart';
import '../privacy/privacy_scope.dart' show RequestCredential;
import '../realtime/server_clock.dart';
import '../workers/worker_messages.dart';
import '../workers/worker_supervisor.dart';
import 'admin_operation_settler.dart';
import 'admin_operation_store.dart';
import 'public_reason.dart';
import 'read_work_tokens.dart';
import 'static_data_capabilities.dart';
import 'static_data_lock.dart';
import 'static_data_runtime.dart';
import 'static_data_start_hook.dart' show WithSession;

/// Admits one durable admin operation on the main isolate (D4, D5, D19, D21).
/// Capability admission owns the request; settlement owns committed work.
final class AdminAdmission {
  /// Uses separate session owners, never the requesting RPC's session.
  AdminAdmission({
    required this.runtime,
    required this.withSession,
    required this.tokens,
    required this.clock,
  });

  /// Owns the admission gate, worker and settler.
  final StaticDataRuntime runtime;

  /// Makes a session for an admin lookup or write, including cleanup.
  final WithSession withSession;

  /// Bounds the number of admin database operations that can be pending.
  final ReadWorkTokens tokens;

  /// Sets the admission budget and action deadline.
  final ServerClock clock;

  _Reservation? _active;

  /// Restricts replies and the final insert to live static-data administration.
  ///
  /// Admission reads the exact signer and grants in a bounded Postgres
  /// snapshot. The reservation transaction releases its admission locks
  /// before any request is sent to the worker.
  ///
  /// The slot is provisional until the insert is dispatched under a fresh
  /// permit. A denied or unavailable check releases it; expiry during the
  /// insert uses the existing uncertain-insert settlement instead (ADR 0022).
  Future<AdminAnswer> request(
    String rawId, {
    required SdeAdminOperationKind kind,
    required RequestCredential caller,
    int? revision,
  }) async {
    final arrival = clock.now();
    final id = adminRequestId(rawId);
    if (id == null || (revision != null && revision < 0)) {
      return _answer(AdminAnswerOutcome.malformed);
    }
    final key = (id: id, kind: kind, revision: revision);
    final attempt = _AdmissionAttempt();
    final deadline = arrival.add(const Duration(seconds: 5));
    final admitted = await _until(
      _admit(key, attempt, deadline, caller),
      deadline,
      () => _expired(key, attempt),
    );
    switch (admitted) {
      case _Refused(:final answer):
        return answer;
      case _Ready(:final reservation, :final supervisor):
        return _send(key, reservation.settler, supervisor, arrival);
    }
  }

  Future<_AdmissionResult> _admit(
    AdminOperationKey key,
    _AdmissionAttempt attempt,
    DateTime deadline,
    RequestCredential caller,
  ) async {
    try {
      final first = await _lookupAuthorized(key, caller, deadline);
      if (!_before(deadline)) return _expired(key, attempt);
      if (first != null) return _Refused(first);

      WorkerSupervisor? supervisor;
      AdminAnswer? claimSlot() {
        if (!_before(deadline)) return null;
        final refusal = _slotRefusal();
        if (refusal != null) return _answer(refusal);
        final settler = runtime.settler!;
        supervisor = runtime.supervisor!;
        if (!settler.reserve(
          operationId: key.id,
          kind: key.kind,
          expectedRevision: key.revision,
        )) {
          throw StateError('admin slot changed within one synchronous turn');
        }
        _active = attempt.reservation = _Reservation(key, settler);
        return null;
      }

      // When the slot is occupied, the first miss may be stale. Recheck
      // storage, authority and the current phase before deciding the reply.
      final refusal = _slotRefusal() == null
          ? claimSlot()
          : await _lookupAuthorized(key, caller, deadline, onMiss: claimSlot);
      if (!_before(deadline)) return _expired(key, attempt);
      if (refusal != null) return _Refused(refusal);
      final reservation = attempt.reservation!;
      final stored = await _withAdminSession((session) async {
        final gate = CapabilityGate.forPod(session.serverpod);
        if (gate == null || !_before(deadline)) return null;
        return session.db.transaction((tx) async {
          await session.db.unsafeQuery(
            'SELECT pg_advisory_xact_lock_shared($staticDataAdmissionLockKey)',
            transaction: tx,
          );
          if (!_before(deadline)) return null;
          return gate.authorizeRequest<bool?>(
            session,
            caller,
            staticDataAdminCapability,
            transaction: tx,
            run: (permit) {
              if (!_before(deadline) ||
                  !identical(attempt.reservation, reservation)) {
                return null;
              }
              attempt.storeStarted = true;
              reservation.phase = _SlotPhase.inserting;
              return insertAdmittedAdminOperation(session, tx, key, permit);
            },
          );
        });
      });
      if (!_before(deadline)) return _expired(key, attempt);
      switch (stored) {
        case CapabilityAllowed(value: true):
          reservation.phase = _SlotPhase.stored;
          return _Ready(reservation, supervisor!);
        case CapabilityAllowed(value: false):
          // A known conflict inserted nothing; the earlier job remains owner.
          _discard(attempt);
          final found = await _lookupAuthorized(
            key,
            caller,
            deadline,
            onMiss: () => _waiting(key),
          );
          if (!_before(deadline)) return _expired(key, attempt);
          return _Refused(found!);
        case CapabilityDenied():
          _discard(attempt);
          return _Refused(_answer(AdminAnswerOutcome.notAuthorized));
        case _:
          return _expired(key, attempt);
      }
    } on _AdminWorkBusy {
      _discard(attempt);
      return _Refused(_answer(AdminAnswerOutcome.adminBusy));
    } on Object {
      return _expired(key, attempt);
    }
  }

  _Reservation? get _currentSlot {
    final reservation = _active;
    return reservation != null &&
            identical(reservation.settler, runtime.settler) &&
            reservation.settler.activeOperationId == reservation.key.id
        ? reservation
        : null;
  }

  (_Reservation?, _SlotPhase?) _sampleSlot() {
    final reservation = _currentSlot;
    return (reservation, reservation?.phase);
  }

  AdminAnswerOutcome? _slotRefusal() {
    final settler = runtime.settler;
    final activeId = settler?.activeOperationId;
    if (activeId != null) {
      return _currentSlot?.phase == _SlotPhase.provisional
          ? AdminAnswerOutcome.adminBusy
          : AdminAnswerOutcome.importRunning;
    }
    return runtime.supervisor?.isRunning != true ||
            settler == null ||
            settler.hasUnansweredRequest
        ? AdminAnswerOutcome.workerNotRunning
        : null;
  }

  _Refused _expired(AdminOperationKey key, _AdmissionAttempt attempt) {
    if (attempt.storeStarted) {
      if (attempt.reservation case final reservation?) {
        attempt.reservation = null;
        unawaited(reservation.settler.insertUnconfirmed(key.id));
      }
      return _Refused(_waiting(key));
    }
    _discard(attempt);
    return _Refused(_failure(key, PublicReason.postgresUnreachable));
  }

  void _discard(_AdmissionAttempt attempt) {
    if (attempt.reservation case final reservation?) {
      attempt.reservation = null;
      reservation.settler.discard(reservation.key.id);
      if (identical(_active, reservation)) _active = null;
    }
  }

  Future<AdminAnswer?> _lookupAuthorized(
    AdminOperationKey key,
    RequestCredential caller,
    DateTime deadline, {
    AdminAnswer? Function()? onMiss,
  }) => _withAdminSession((session) async {
    final gate = CapabilityGate.forPod(session.serverpod);
    if (gate == null) return _failure(key, PublicReason.postgresUnreachable);
    while (_before(deadline)) {
      final slot = onMiss == null ? null : _sampleSlot();
      final row = await readAdminOperation(session, key.id);
      if (!_before(deadline)) return null;
      var stale = false;
      final answer = switch (await gate.authorizeRequest(
        session,
        caller,
        staticDataAdminCapability,
        run: (permit) {
          // A miss sampled under one reservation cannot justify answering
          // from a different one. Retry within this checkout and deadline.
          stale = row == null && slot != null && slot != _sampleSlot();
          return _answerAfterLookup(permit, key, row, stale ? null : onMiss);
        },
      )) {
        CapabilityAllowed(:final value) => value,
        CapabilityDenied() => _answer(AdminAnswerOutcome.notAuthorized),
        CapabilityUnavailable() => _failure(
          key,
          PublicReason.postgresUnreachable,
        ),
      };
      if (!stale || answer != null) return answer;
    }
    return null;
  });

  AdminAnswer? _answerAfterLookup(
    CapabilityAdmission permit,
    AdminOperationKey key,
    SdeAdminOperation? row,
    AdminAnswer? Function()? onMiss,
  ) {
    permit.require(staticDataAdminCapability);
    if (!(runtime.recovery?.admissionOpen ?? false)) {
      return _answer(AdminAnswerOutcome.workerNotRunning);
    }
    if (row != null) return _fromRow(key, row);
    // A first miss can precede a commit or job completion during the gate.
    // Resolve the bounded relookup before answering from the active slot.
    if (onMiss == null) return null;
    if (_currentSlot case final active?
        when active.phase != _SlotPhase.provisional &&
            active.key.id == key.id) {
      return _remembered(key, active.key);
    }
    return onMiss();
  }

  Future<T> _withAdminSession<T>(Future<T> Function(Session) work) async =>
      await (tokens.tryRun<T>(ReadWorkKind.admin, (_) => withSession(work)) ??
          (throw const _AdminWorkBusy()));

  Future<AdminAnswer> _send(
    AdminOperationKey key,
    AdminOperationSettler settler,
    WorkerSupervisor supervisor,
    DateTime arrival,
  ) async {
    late int requestId;
    void identify(int value) => requestId = value;
    BackendIdentity? backend() => supervisor.backendForRequest(requestId);
    if (key.kind == SdeAdminOperationKind.updateNow) {
      final job = supervisor.runUpdateNow(
        const CcpLatestSource(),
        operationId: key.id,
        onRequestId: identify,
      );
      unawaited(settler.dispatched(key.id, job.finished, backend: backend));
      unawaited(
        job.finished.then((reply) async {
          if (reply is BuildCheckFinished) {
            await runtime.announcer?.workerReplied(reply);
          }
        }),
      );
      final interim = await _until<WorkerReply?>(
        job.started,
        arrival.add(const Duration(seconds: 10)),
        () => null,
      );
      return switch (interim) {
        BuildCheckStarted() => _answer(AdminAnswerOutcome.started),
        NotDispatched() => _answer(AdminAnswerOutcome.workerNotRunning),
        BuildCheckFinished(
          result: BuildCheckFailed(reason: 'import already running'),
        ) =>
          _answer(AdminAnswerOutcome.importRunning),
        BuildCheckFinished(result: BuildCheckFailed(:final reason)) => _failure(
          key,
          publicReasonOf(reason)!,
        ),
        _ => _waiting(key),
      };
    }

    final reply = supervisor.runRollback(
      operationId: key.id,
      expectedRevision: key.revision!,
      onRequestId: identify,
    );
    final settled = settler.dispatched(key.id, reply, backend: backend);
    final row = await _until(
      settled,
      arrival.add(const Duration(seconds: 30)),
      () => null,
    );
    if (row == null) return _waiting(key);
    return switch (row.outcome) {
      SdeAdminOperationOutcome.rolledBack => AdminAnswer(
        outcome: AdminAnswerOutcome.rolledBack,
        activeBuild: row.activeBuild,
      ),
      SdeAdminOperationOutcome.buildsChanged => _answer(
        AdminAnswerOutcome.buildsChanged,
      ),
      SdeAdminOperationOutcome.noPrevious => _answer(
        AdminAnswerOutcome.noPrevious,
      ),
      SdeAdminOperationOutcome.importRunning => _answer(
        AdminAnswerOutcome.importRunning,
      ),
      _ when row.failureReason == 'worker not running' => _answer(
        AdminAnswerOutcome.workerNotRunning,
      ),
      _ => _failure(
        key,
        publicReasonOf(row.failureReason) ?? PublicReason.other,
      ),
    };
  }

  bool _before(DateTime deadline) => clock.now().isBefore(deadline);

  Future<T> _until<T>(Future<T> work, DateTime deadline, T Function() expired) {
    final result = Completer<T>();
    void timeout() {
      if (!result.isCompleted) result.complete(expired());
    }

    final timer = clock.once(deadline.difference(clock.now()), timeout);
    unawaited(
      work.then<void>(
        (value) {
          if (result.isCompleted) return;
          if (_before(deadline)) {
            result.complete(value);
          } else {
            timeout();
          }
        },
        onError: (Object error, StackTrace stack) {
          if (!result.isCompleted) result.completeError(error, stack);
        },
      ),
    );
    return result.future.whenComplete(timer.cancel);
  }

  static AdminAnswer _fromRow(AdminOperationKey key, SdeAdminOperation row) {
    if (key.kind != row.kind || key.revision != row.expectedRevision) {
      return _answer(AdminAnswerOutcome.malformed);
    }
    return switch (row.state) {
      SdeAdminOperationState.waiting => _waiting(key),
      SdeAdminOperationState.running =>
        key.kind == SdeAdminOperationKind.updateNow
            ? _answer(AdminAnswerOutcome.started)
            : _waiting(key),
      SdeAdminOperationState.ended => AdminAnswer(
        outcome: AdminAnswerOutcome.ended,
        operation: adminOperationView(row),
      ),
    };
  }

  static AdminAnswer _remembered(
    AdminOperationKey key,
    AdminOperationKey held,
  ) => key == held ? _waiting(key) : _answer(AdminAnswerOutcome.malformed);

  static AdminAnswer _waiting(AdminOperationKey key) => _answer(
    key.kind == SdeAdminOperationKind.updateNow
        ? AdminAnswerOutcome.noAnswerYet
        : AdminAnswerOutcome.outcomeUnknown,
  );

  static AdminAnswer _failure(AdminOperationKey key, PublicReason reason) =>
      AdminAnswer(
        outcome: key.kind == SdeAdminOperationKind.updateNow
            ? AdminAnswerOutcome.updateFailed
            : AdminAnswerOutcome.rollbackFailed,
        reason: reason,
      );

  static AdminAnswer _answer(AdminAnswerOutcome outcome) =>
      AdminAnswer(outcome: outcome);
}

final class _AdminWorkBusy implements Exception {
  const _AdminWorkBusy();
}

final class _AdmissionAttempt {
  bool storeStarted = false;
  _Reservation? reservation;
}

enum _SlotPhase { provisional, inserting, stored }

final class _Reservation {
  _Reservation(this.key, this.settler);
  final AdminOperationKey key;
  final AdminOperationSettler settler;
  _SlotPhase phase = _SlotPhase.provisional;
}

sealed class _AdmissionResult {}

final class _Refused extends _AdmissionResult {
  _Refused(this.answer);
  final AdminAnswer answer;
}

final class _Ready extends _AdmissionResult {
  _Ready(this.reservation, this.supervisor);
  final _Reservation reservation;
  final WorkerSupervisor supervisor;
}
