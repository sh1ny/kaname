import 'package:serverpod/serverpod.dart';

import '../access_control/capability_gate.dart';
import '../generated/protocol.dart';
import '../privacy/privacy_scope.dart';
import '../privacy/privacy_threshold.dart';
import 'esi_call_log_capabilities.dart';
import 'esi_call_log_store.dart'
    show EsiCallLogDenied, EsiCallLogStore, EsiCallLogTotals;
import 'sso_sessions.dart';

/// Viewer-only receipts and fixed-window totals. Callers cannot choose a viewer.
final class EsiCallLogEndpoint extends Endpoint {
  @override
  bool get logSessions => false;

  /// Returns the current viewer's bounded page after an optional keyset cursor.
  Future<EsiCallLogPage> ownRows(Session session, EsiCallLogCursor? after) =>
      EsiCallLogReads._forPod(session.serverpod).own(session, after);

  /// Returns released totals only with the live route-totals capability.
  Future<EsiRouteCountPage> routeCounts(Session session) =>
      EsiCallLogReads._forPod(session.serverpod).totals(session);
}

/// Per-server admission and one cached calculation for the current release
/// window.
///
/// Own rows go out through `Delivery.scoped` with the scope they were read
/// through. Route totals are calculated once per window for every authorised
/// reader and stay sealed; each response checks the seal again and is then
/// released through `Delivery.release` with the pod's `PrivacyThreshold`.
final class EsiCallLogReads {
  /// Uses the same durable release boundary for query and response admission.
  /// [readSeal] defaults to a fresh read from the store.
  /// [beforeAggregate] lets tests hold a calculation and observe a waiter
  /// joining it without a timing assumption.
  EsiCallLogReads(
    this._store, {
    Future<DateTime?> Function(Session)? readSeal,
    this._beforeAggregate,
  }) : _readSeal = readSeal ?? _store.currentSeal;

  static final _bound = Expando<EsiCallLogReads>();

  final EsiCallLogStore _store;
  final Future<DateTime?> Function(Session) _readSeal;
  final Future<void> Function({required bool joining})? _beforeAggregate;
  final _reading = <int>{};
  var _totalsReading = 0;
  ({DateTime window, EsiCallLogTotals totals})? _cached;
  ({DateTime window, Future<EsiCallLogTotals> totals})? _computing;
  static final _number = RegExp(r'^[1-9][0-9]{0,18}$');

  /// Associates [EsiCallLogEndpoint] reads on [pod] with this reader.
  void bind(Serverpod pod) => _bound[pod] = this;

  static EsiCallLogReads _forPod(Serverpod pod) =>
      _bound[pod] ??= EsiCallLogReads(EsiCallLogStore());

  static int? _id(String value) =>
      _number.hasMatch(value) ? int.tryParse(value, radix: 10) : null;

  /// Admits no more than one read per viewer and four per server.
  Future<EsiCallLogPage> own(Session session, EsiCallLogCursor? after) async {
    EsiCallLogPage failure(String status) =>
        Delivery.status(EsiCallLogPage(status: status, rows: []));
    final auth = session.authenticated;
    final member = auth == null ? null : _id(auth.userIdentifier);
    final id = auth == null ? null : _id(auth.authId);
    if (member == null || id == null) return failure('denied');
    final cursorId = after == null ? null : _id(after.id);
    if (after != null && cursorId == null) return failure('denied');
    if (_reading.length >= 4 || !_reading.add(member)) return failure('busy');
    try {
      return await _deliverOwn(
        session,
        member,
        id,
        after: after == null
            ? null
            : (recordedAt: after.recordedAt.toUtc(), id: cursorId!),
      );
    } on EsiCallLogDenied {
      return failure('denied');
    } on Object {
      return failure('unavailable');
    } finally {
      _reading.remove(member);
    }
  }

  /// Reads the viewer's own page and delivers it with the scope it was read
  /// through. The busy slot is held by [own], which holds no scope.
  Future<EsiCallLogPage> _deliverOwn(
    Session session,
    int member,
    int id, {
    ({DateTime recordedAt, int id})? after,
  }) async {
    final (:scope, :rows) = await _store.ownReceipts(session, (
      account: member,
      session: id,
    ), after: after);
    final receipts = [
      for (final row in rows)
        EsiCallLogReceipt(
          cursor: EsiCallLogCursor(
            recordedAt: row.cursor.recordedAt,
            id: row.cursor.id.toString(),
          ),
          recordedAt: row.recordedAt,
          characterId: row.character.toString(),
          operation: row.operation,
          bucket: row.bucket,
          outcome: row.outcome.name,
          status: row.status,
          cost: row.cost,
          latencyMicros: row.latency.inMicroseconds,
        ),
    ];
    return Delivery.scoped<EsiCallLogPage>(
      scope,
      EsiCallLogPage(
        status: 'ok',
        rows: receipts,
        next: receipts.length == 100 ? receipts.last.cursor : null,
      ),
    );
  }

  /// Caps totals at three of the shared four slots, including authorization.
  Future<EsiRouteCountPage> totals(Session session) async {
    EsiRouteCountPage failure(String status) =>
        Delivery.status(EsiRouteCountPage(status: status, rows: []));
    final auth = session.authenticated;
    if (SsoSessions.authenticationUnavailable(session)) {
      return failure('unavailable');
    }
    if (auth == null) {
      return failure('denied');
    }
    final member = _id(auth.userIdentifier);
    final id = _id(auth.authId);
    if (member == null || id == null) {
      return failure('denied');
    }
    if (_totalsReading >= 3 || _reading.length >= 4 || !_reading.add(member)) {
      return failure('busy');
    }
    ++_totalsReading;
    try {
      final gate = CapabilityGate.forPod(session.serverpod);
      if (gate == null) return failure('unavailable');
      return switch (await gate.authorize(
        session,
        auth,
        esiRouteTotalsCapability,
        run: (permit) => _admittedTotals(session, permit),
      )) {
        CapabilityAllowed(:final value) => Delivery.public<EsiRouteCountPage>(
          value,
        ),
        CapabilityDenied() => failure('denied'),
        CapabilityUnavailable() => failure('unavailable'),
      };
    } on Object {
      return failure('unavailable');
    } finally {
      --_totalsReading;
      _reading.remove(member);
    }
  }

  Future<EsiRouteCountPage> _admittedTotals(
    Session session,
    CapabilityAdmission permit,
  ) async {
    permit.require(esiRouteTotalsCapability);
    final window = await _store.sealWindow(session);
    final totals = await _totalsForSeal(session, permit, window);
    if (await _readSeal(session) != window) {
      return Delivery.status<EsiRouteCountPage>(
        EsiRouteCountPage(status: 'unavailable', rows: []),
      );
    }
    return EsiRouteCountPage(
      status: 'ok',
      rows: [
        for (final row in Delivery.release(
          totals,
          PrivacyThreshold.forPod(session.serverpod),
        ))
          EsiRouteCount(
            operation: row.operation,
            total: row.total,
            errors: row.errors,
          ),
      ],
    );
  }

  Future<EsiCallLogTotals> _totalsForSeal(
    Session session,
    CapabilityAdmission permit,
    DateTime window,
  ) async {
    final cached = _cached;
    if (cached?.window == window) return cached!.totals;
    final active = _computing;
    if (active?.window == window) {
      final before = _beforeAggregate;
      if (before != null) await before(joining: true);
      return active!.totals;
    }
    final future = _compute(session, permit, window);
    if (active == null || active.window.isBefore(window)) {
      _computing = (window: window, totals: future);
    }
    try {
      return await future;
    } finally {
      if (identical(_computing?.totals, future)) _computing = null;
    }
  }

  Future<EsiCallLogTotals> _compute(
    Session session,
    CapabilityAdmission permit,
    DateTime window,
  ) async {
    final before = _beforeAggregate;
    if (before != null) await before(joining: false);
    final totals = await _store.countsForSeal(session, permit, window);
    final cached = _cached;
    if (cached == null || cached.window.isBefore(window)) {
      _cached = (window: window, totals: totals);
    }
    return totals;
  }
}
