import 'package:kaname_esi/kaname_esi.dart';
import 'package:kaname_esi_scheduler/kaname_esi_scheduler.dart';
import 'package:serverpod/serverpod.dart';

import '../access_control/capability_gate.dart';
import '../privacy/catalogue.dart';
import '../privacy/privacy_scope.dart';
import 'esi_call_log_capabilities.dart';
import 'proof_admission.dart';
import 'sso_sessions.dart';

// Shared by appends and the admin release barrier. This is a different
// namespace from static-data locks; Postgres releases it with the transaction.
const _releaseLock = 682997614;

/// How long a request receipt is kept.
const esiCallLogRetention = Duration(days: 7);

const _aggregateGrace = Duration(minutes: 1);
const _aggregateRange = Duration(days: 5);

/// The account and exact session obtained from server authentication.
typedef EsiCallLogActor = ({int account, int session});

/// A stable denial without caller or character details (ADR 0006).
final class EsiCallLogDenied implements Exception {
  const EsiCallLogDenied._();
}

/// A log operation could not complete; raw database details are not exposed.
final class EsiCallLogUnavailable implements Exception {
  const EsiCallLogUnavailable._();
}

/// A position in the newest-first private history of the current viewer.
typedef EsiCallLogCursor = ({DateTime recordedAt, int id});

/// The current viewer's private history projection (ADR 0006).
typedef EsiCallLogItem = ({
  EsiCallLogCursor cursor,
  DateTime recordedAt,
  int character,
  String operation,
  String? bucket,
  EsiCallLogOutcome outcome,
  int? status,
  int? cost,
  Duration latency,
});

/// The viewer's own rows and the privacy scope they were read through.
///
/// The scope is the one made from the read's live-session lookup; a reply
/// built from [rows] goes out through `Delivery.scoped` with it.
typedef EsiCallLogOwnRows = ({PrivacyScope scope, List<EsiCallLogItem> rows});

/// A fixed-window admin projection with no member or character information.
typedef EsiCallLogRouteCount = ({String operation, int total, int errors});

/// Route totals for one sealed window, released only through
/// `Delivery.release`.
typedef EsiCallLogTotals = Sealed<List<AggregateRow<EsiCallLogRouteCount>>>;

/// Persists allowlisted receipts and enforces access before returning history.
final class EsiCallLogStore {
  /// Uses the database UTC clock for release and pruning. Tests can supply
  /// [now] and request an immediate non-queuing lock attempt. Set
  /// [boundReleaseLock] to false only to hold a test reader at a real lock
  /// barrier without a database timeout.
  ///
  /// The aggregate threshold is not a store setting: route totals are
  /// released through `Delivery.release` with the pod's `PrivacyThreshold`.
  EsiCallLogStore({
    this._now,
    this._waitForReleaseLock = true,
    this._boundReleaseLock = true,
  });

  final DateTime Function()? _now;
  final bool _waitForReleaseLock;
  final bool _boundReleaseLock;

  /// Appends exactly the receipt fields in a short, independent transaction.
  ///
  /// The receipt is written under the [ReceiptAttribution] fixed at dispatch
  /// admission, with no scope check now. Stale receipts fail instead of
  /// modifying an already released period.
  Future<void> append(Session session, EsiCallLogEntry receipt) async {
    final attribution = ReceiptAttribution.admitted(
      authenticated: receipt.route.requiresAuthentication,
      account: receipt.member,
      character: receipt.character,
      ownershipGeneration: receipt.ownershipGeneration,
      accountExcluded: receipt.accountExcluded,
    );
    try {
      await attribution.record(
        session,
        (open) => _insert(open, receipt, attribution),
      );
      return;
    } on Exception {
      // A receipt not stored, or a database or caller error: never send a
      // raw one to a diagnostic logger.
    }
    throw const EsiCallLogUnavailable._();
  }

  /// Inserts [receipt] under [attribution] unless its period is sealed or it
  /// is older than the append window; returns whether it was stored.
  Future<bool> _insert(
    Opener open,
    EsiCallLogEntry receipt,
    ReceiptAttribution attribution,
  ) async {
    final (member, character, excluded, ownership) = switch (attribution) {
      AttributedReceipt(
        :final account,
        :final character,
        :final accountExcluded,
        :final ownershipGeneration,
      ) =>
        (account, character, accountExcluded, ownershipGeneration),
      PublicReceipt() || UnattributedReceipt() => (null, null, null, 0),
    };
    final session = open.session;
    final tx = open.transaction;
    await session.db.unsafeExecute(
      "SET LOCAL statement_timeout = '10s'",
      transaction: tx,
    );
    await session.db.unsafeQuery(
      'SELECT pg_advisory_xact_lock_shared($_releaseLock)',
      transaction: tx,
    );
    final written = await session.db.unsafeExecute(
      '''
          INSERT INTO esi_call_log_entry
            ("recordedAt", operation, outcome, status, cost, "latencyMicros",
             bucket, "memberId", "characterId", "accountExcluded", "ownershipGeneration")
          SELECT @recorded::timestamp, @operation::text, @outcome::text,
            @status::bigint, @cost::bigint, @latency::bigint, @bucket::text,
            @member::bigint, @character::bigint, @excluded::boolean, @ownership::bigint
          WHERE COALESCE(@clock::timestamp, clock_timestamp() AT TIME ZONE 'UTC')
                  < @recorded::timestamp + interval '10 seconds'
            AND NOT EXISTS (
              SELECT 1 FROM esi_call_log_seal
              WHERE id = 1 AND "windowEnd" > @recorded::timestamp
            )
        ''',
      parameters: QueryParameters.named({
        'recorded': receipt.recordedAt,
        'operation': receipt.route.operationId,
        'outcome': receipt.outcome.name,
        'status': receipt.status,
        'cost': receipt.cost,
        'latency': receipt.latency.inMicroseconds,
        'bucket': receipt.bucket,
        'member': member,
        'character': character,
        'excluded': excluded,
        'ownership': ownership,
        'clock': _now?.call().toUtc(),
      }),
      transaction: tx,
    );
    return written == 1;
  }

  /// Returns up to 100 visible calls for [viewer], newest first, with the
  /// privacy scope they were read through.
  ///
  /// The scope is made from the live-session lookup inside the read's own
  /// transaction, and the rows come only through its receipts fragment: the
  /// viewer's account, a character still linked to it and unblocked, and the
  /// same ownership generation. Repeat with the last row's cursor for older
  /// rows. A cursor is only a position among those rows; age is checked each
  /// time.
  Future<EsiCallLogOwnRows> ownReceipts(
    Session session,
    EsiCallLogActor? viewer, {
    EsiCallLogCursor? after,
  }) async {
    final authority = SsoSessions.forPod(session.serverpod);
    if (viewer == null || authority == null) throw const EsiCallLogDenied._();
    try {
      final read = await session.db.transaction(
        (tx) async {
          await session.db.unsafeExecute(
            "SET LOCAL statement_timeout = '10s'",
            transaction: tx,
          );
          final scope = await PrivacyScopes.resolve(
            session,
            tx,
            (open) => _live(open, authority, viewer),
          );
          if (scope == null) return null;
          final rows = await scope.query(
            session,
            '''
            SELECT r.id, r."recordedAt", r."characterId", r.operation, r.bucket,
                   r.outcome, r.status, r.cost, r."latencyMicros"
            FROM ${scope.table(PersonalTable.esiCallLogEntry)} AS r
            WHERE r."recordedAt" > (
              SELECT COALESCE(@clock::timestamp, clock_timestamp() AT TIME ZONE 'UTC')
                - make_interval(days => @retention::int)
            )
              ${after == null ? '' : 'AND (r."recordedAt", r.id) < (@at::timestamp, @id::bigint)'}
            ORDER BY r."recordedAt" DESC, r.id DESC
            LIMIT 100
            ''',
            parameters: {
              'clock': _now?.call().toUtc(),
              'retention': esiCallLogRetention.inDays,
              if (after != null) 'at': after.recordedAt,
              if (after != null) 'id': after.id,
            },
            transaction: tx,
          );
          return (scope: scope, rows: rows);
        },
        settings: const TransactionSettings(
          isolationLevel: IsolationLevel.repeatableRead,
        ),
      );
      if (read == null) throw const EsiCallLogDenied._();
      return (
        scope: read.scope,
        rows: [
          for (final row in read.rows)
            (
              cursor: (
                recordedAt: (row[1] as DateTime).toUtc(),
                id: row[0] as int,
              ),
              recordedAt: (row[1] as DateTime).toUtc(),
              character: row[2] as int,
              operation: row[3] as String,
              bucket: row[4] as String?,
              outcome: EsiCallLogOutcome.values.byName(row[5] as String),
              status: row[6] as int?,
              cost: row[7] as int?,
              latency: Duration(microseconds: row[8] as int),
            ),
        ],
      );
    } on EsiCallLogDenied {
      rethrow;
    } on Exception {
      throw const EsiCallLogUnavailable._();
    }
  }

  /// The call log's existing live-session lookup, run for the scope.
  static Future<LiveViewer?> _live(
    Opener open,
    SsoSessions authority,
    EsiCallLogActor viewer,
  ) async {
    final credential = SessionCredential.ofRequest(open.session);
    if (credential == null ||
        credential.account != viewer.account ||
        credential.session != viewer.session) {
      return null;
    }
    final live = await authority.viewerById(open, credential);
    return live?.live;
  }

  /// Returns the latest already committed seal without proposing a window.
  /// A standalone read takes a fresh snapshot under the statement budget.
  Future<DateTime?> currentSeal(
    Session session, {
    Transaction? transaction,
  }) async {
    if (transaction == null) {
      return _budgetedSealRead(
        session,
        (tx) => currentSeal(session, transaction: tx),
      );
    }
    final rows = await session.db.unsafeQuery(
      'SELECT "windowEnd" FROM esi_call_log_seal WHERE id = 1',
      transaction: transaction,
    );
    return rows.isEmpty ? null : (rows.single.single as DateTime).toUtc();
  }

  /// Returns a committed seal, first advancing it if another window is eligible.
  Future<DateTime> sealWindow(Session session) async {
    try {
      final preview = await _budgetedSealRead(
        session,
        (tx) => _clockAndSeal(session, transaction: tx),
      );
      final end = preview.end;
      if (end != null && !_eligibleEnd(preview.utc).isAfter(end)) return end;
      return await session.db.transaction((tx) async {
        await _lockRelease(session, tx);
        final sample = await _clockAndSeal(session, transaction: tx);
        final candidate = _eligibleEnd(sample.utc);
        final current = sample.end;
        if (current != null && !candidate.isAfter(current)) return current;
        await _writeSeal(session, tx, candidate);
        return candidate;
      });
    } on Exception {
      throw const EsiCallLogUnavailable._();
    }
  }

  /// Records a first exclusion inside the membership transaction. A retired
  /// account's evidence stays in this table; the caller holds its account lock
  /// or has just inserted it in this transaction.
  /// [admit] runs after the last lock and timestamp sample, even when an
  /// existing exclusion needs no write. If it returns false, nothing is
  /// written and the caller must decline the membership change.
  Future<bool> excludeAccount(
    Opener open,
    int account, {
    ProofAdmission? admit,
  }) async {
    final session = open.session;
    final tx = open.transaction;
    final existing = await session.db.unsafeQuery(
      'SELECT 1 FROM esi_call_log_exclusion WHERE id = @id::bigint',
      parameters: QueryParameters.named({'id': account}),
      transaction: tx,
    );
    if (existing.isNotEmpty) return admit?.call() ?? true;
    await session.db.unsafeExecute(
      "SET LOCAL lock_timeout = '1s'",
      transaction: tx,
    );
    await session.db.unsafeQuery(
      'SELECT pg_advisory_xact_lock_shared($_releaseLock)',
      transaction: tx,
    );
    final clock = _now?.call().toUtc();
    if (admit != null && !admit()) return false;
    await session.db.unsafeExecute(
      '''
      INSERT INTO esi_call_log_exclusion (id, "excludedAt")
      VALUES (@id::bigint, GREATEST(
        COALESCE(@clock::timestamp, clock_timestamp() AT TIME ZONE 'UTC'),
        (SELECT "windowEnd" + interval '1 minute' FROM esi_call_log_seal WHERE id = 1)
      )) ON CONFLICT (id) DO NOTHING
      ''',
      parameters: QueryParameters.named({'id': account, 'clock': clock}),
      transaction: tx,
    );
    return true;
  }

  static DateTime _eligibleEnd(DateTime utc) {
    final releasedAt = utc.subtract(_aggregateGrace);
    return DateTime.utc(releasedAt.year, releasedAt.month, releasedAt.day);
  }

  Future<({DateTime utc, DateTime? end})> _clockAndSeal(
    Session session, {
    required Transaction transaction,
  }) async {
    final rows = await session.db.unsafeQuery(
      '''
      SELECT COALESCE(@clock::timestamp, clock_timestamp() AT TIME ZONE 'UTC'),
             (SELECT "windowEnd" FROM esi_call_log_seal WHERE id = 1)
      ''',
      parameters: QueryParameters.named({'clock': _now?.call().toUtc()}),
      transaction: transaction,
    );
    final row = rows.single;
    return (
      utc: (row[0] as DateTime).toUtc(),
      end: (row[1] as DateTime?)?.toUtc(),
    );
  }

  static Future<T> _budgetedSealRead<T>(
    Session session,
    Future<T> Function(Transaction) read,
  ) => session.db.transaction((tx) async {
    await session.db.unsafeExecute(
      "SET LOCAL statement_timeout = '10s'",
      transaction: tx,
    );
    return read(tx);
  });

  Future<void> _lockRelease(Session session, Transaction tx) async {
    if (_boundReleaseLock) {
      await session.db.unsafeExecute(
        "SET LOCAL statement_timeout = '10s'",
        transaction: tx,
      );
    }
    if (!_waitForReleaseLock) {
      final rows = await session.db.unsafeQuery(
        'SELECT pg_try_advisory_xact_lock($_releaseLock)',
        transaction: tx,
      );
      if (rows.single.single != true) throw const EsiCallLogUnavailable._();
      return;
    }
    if (_boundReleaseLock) {
      await session.db.unsafeExecute(
        "SET LOCAL lock_timeout = '1s'",
        transaction: tx,
      );
    }
    await session.db.unsafeQuery(
      'SELECT pg_advisory_xact_lock($_releaseLock)',
      transaction: tx,
    );
  }

  static Future<void> _writeSeal(
    Session session,
    Transaction tx,
    DateTime end,
  ) async {
    await session.db.unsafeExecute(
      '''
      INSERT INTO esi_call_log_seal (id, "windowEnd") VALUES (1, @end::timestamp)
      ON CONFLICT (id) DO UPDATE SET "windowEnd" = excluded."windowEnd"
      ''',
      parameters: QueryParameters.named({'end': end}),
      transaction: tx,
    );
  }

  /// Computes the selected window only if that seal is present in the same
  /// database snapshot as its inputs. The caller fences response admission.
  ///
  /// The totals come back sealed: each private route carries its count of
  /// eligible distinct accounts, and `Delivery.release` drops the routes
  /// below the threshold. A public route is released whatever its count.
  Future<EsiCallLogTotals> countsForSeal(
    Session session,
    CapabilityAdmission permit,
    DateTime end,
  ) async {
    permit.require(esiRouteTotalsCapability);
    final start = end.subtract(_aggregateRange);
    try {
      return await session.db.transaction(
        (tx) async {
          await session.db.unsafeExecute(
            "SET LOCAL statement_timeout = '10s'",
            transaction: tx,
          );
          if (await currentSeal(session, transaction: tx) != end) {
            throw const EsiCallLogUnavailable._();
          }
          return Aggregates.compute(
            session,
            tx,
            (open) => _routeTotals(open, start, end),
          );
        },
        settings: const TransactionSettings(
          isolationLevel: IsolationLevel.repeatableRead,
        ),
      );
    } on Exception {
      throw const EsiCallLogUnavailable._();
    }
  }

  /// Route totals for the window from [start] to [end], each private route
  /// with its eligible distinct accounts.
  ///
  /// Eligible accounts are attributed, share no character with another
  /// attributed account in the window, and were not excluded before the
  /// window's release. A qualifying private route releases all its
  /// attributed receipts; a public route releases all its receipts.
  static Future<List<AggregateRow<EsiCallLogRouteCount>>> _routeTotals(
    Opener open,
    DateTime start,
    DateTime end,
  ) async {
    final rows = await open.session.db.unsafeQuery(
      '''
      WITH receipts AS MATERIALIZED (
        SELECT operation, outcome, "memberId", "characterId"
        FROM esi_call_log_entry
        WHERE "recordedAt" >= @start::timestamp AND "recordedAt" < @end::timestamp
      ), shared_characters AS (
        SELECT "characterId" FROM receipts
        WHERE "characterId" IS NOT NULL AND "memberId" IS NOT NULL
        GROUP BY "characterId" HAVING count(DISTINCT "memberId") > 1
      ), overlapping_accounts AS (
        SELECT DISTINCT "memberId" FROM receipts
        WHERE "memberId" IS NOT NULL
          AND "characterId" IN (SELECT "characterId" FROM shared_characters)
      )
      SELECT r.operation, count(*), count(*) FILTER (WHERE r.outcome = 'error'),
        count(DISTINCT r."memberId") FILTER (WHERE x."memberId" IS NULL AND e.id IS NULL),
        count(r."memberId"), count(r."memberId") FILTER (WHERE r.outcome = 'error')
      FROM receipts AS r
      LEFT JOIN overlapping_accounts AS x ON x."memberId" = r."memberId"
      LEFT JOIN esi_call_log_exclusion AS e ON e.id = r."memberId"
        AND e."excludedAt" < @cutoff::timestamp
      GROUP BY r.operation ORDER BY r.operation
      ''',
      parameters: QueryParameters.named({
        'start': start,
        'end': end,
        'cutoff': end.add(_aggregateGrace),
      }),
      transaction: open.transaction,
    );
    return [
      for (final row in rows)
        if (esiCatalogue[row[0]! as String] case final route?)
          route.requiresAuthentication
              ? AccountsAggregate((
                  operation: route.operationId,
                  total: row[4]! as int,
                  errors: row[5]! as int,
                ), eligibleAccounts: row[3]! as int)
              : PublicAggregate((
                  operation: route.operationId,
                  total: row[1]! as int,
                  errors: row[2]! as int,
                )),
    ];
  }

  /// Deletes a bounded batch at the seven-day UTC cutoff, inclusive.
  Future<int> prune(Session session) =>
      _prune(BackgroundWork.start(BackgroundJob.callLogPrune), session);

  Future<int> _prune(BackgroundWork work, Session session) async {
    try {
      final batch = await Internal.run<PrunedBatch>(
        work,
        session,
        'esi-call-log: prune',
        (open) async {
          final removed = await open.step(_pruneStep);
          return removed == null
              ? const PrunedBatch.unavailable()
              : PrunedBatch(removed);
        },
      );
      return work.end(batch).removed ?? (throw const EsiCallLogUnavailable._());
    } on Exception {
      throw const EsiCallLogUnavailable._();
    }
  }

  /// Deletes one batch, or returns `null` when the seal state is unusable.
  Future<int?> _pruneStep(Opener open) async {
    final session = open.session;
    final tx = open.transaction;
    await _lockRelease(session, tx);
    final sample = await _clockAndSeal(session, transaction: tx);
    final cutoff = sample.utc.subtract(esiCallLogRetention);
    final end = sample.end;
    if (end != null && !cutoff.isBefore(end.subtract(_aggregateRange))) {
      final candidate = _eligibleEnd(sample.utc);
      if (!candidate.isAfter(end)) return null;
      await _writeSeal(session, tx, candidate);
    }
    final removed = await session.db.unsafeExecute(
      '''
      DELETE FROM esi_call_log_entry WHERE id IN (
        SELECT id FROM esi_call_log_entry
        WHERE "recordedAt" <= @cutoff::timestamp
        ORDER BY "recordedAt", id LIMIT 1000 FOR UPDATE SKIP LOCKED
      )
    ''',
      parameters: QueryParameters.named({'cutoff': cutoff}),
      transaction: tx,
    );
    // The first non-empty prune also establishes a floor: a later clock
    // step must not release an unsealed window whose inputs we just removed.
    if (end == null && removed != 0) {
      await _writeSeal(session, tx, _eligibleEnd(sample.utc));
    }
    return removed;
  }
}
