import 'dart:convert';

import 'package:kaname_core/kaname_core.dart';
import 'package:serverpod/serverpod.dart';

import '../privacy/privacy_scope.dart';

/// Public affiliation at the time of the last valid lookup, server-side only.
typedef AffiliationObservation = ({
  int corporationId,
  int? allianceId,
  DateTime observedAt,
});

/// Runs one store step in a short transaction of its own, with an [Opener].
///
/// A background run passes its [Opener.step]; a test passes a step of its own.
typedef AffiliationStep = Future<T> Function<T>(
  Future<T> Function(Opener open) body,
);

/// The PostgreSQL adapter for the verified registry and affiliation observations.
final class AffiliationStore implements AffiliationRegistry {
  /// Binds database work to an active server session.
  ///
  /// [step] is how each store step gets its transaction and [Opener]; the
  /// background run supplies its own.
  AffiliationStore(this._step);

  final AffiliationStep _step;

  /// Reads by CCP character ID. Null means unknown, not unaffiliated.
  Future<AffiliationObservation?> read(int characterId) =>
      _step((open) => _read(open, characterId));

  @override
  Future<int?> highWater() => _step(_highWater);

  @override
  Future<List<AffiliationIdentity>> pageAfter(
    int after,
    int through,
    int limit,
  ) => _step((open) => _pageAfter(open, after, through, limit));

  @override
  Future<AffiliationIdentity?> identity(int identityId) =>
      _step((open) => _identity(open, identityId));

  @override
  Future<int> allocateOrder() => _step(_allocateOrder);

  @override
  Future<bool> save(
    int order,
    DateTime observedAt,
    List<AffiliationWrite> rows,
  ) async {
    // Lock only the still-present identities for the duration of the write.
    // Sorted keys give overlapping batches the same upsert lock order.
    final records = jsonEncode([
      for (final row in rows)
        {'i': row.identityId, 'c': row.corporationId, 'a': row.allianceId},
    ]);
    // The rejection must leave the step's transaction before it is caught.
    try {
      return await _step((open) => _save(open, order, observedAt, records));
    } on DatabaseQueryException {
      return false;
    }
  }

  /// Bounds the step's statements and returns its transaction.
  static Future<Transaction> _limited(Opener open) async {
    await open.session.db.unsafeExecute(
      "SET LOCAL statement_timeout = '10s'",
      transaction: open.transaction,
    );
    return open.transaction;
  }

  static Future<AffiliationObservation?> _read(
    Opener open,
    int characterId,
  ) async {
    final rows = await open.session.db.unsafeQuery(
      '''
      SELECT a."corporationId", a."allianceId", a."observedAt"
      FROM esi_identity AS i
      JOIN character_affiliation AS a ON a."identityId" = i.id
      WHERE i."characterId" = @character::bigint
      ''',
      parameters: QueryParameters.named({'character': characterId}),
      transaction: await _limited(open),
    );
    if (rows.isEmpty) return null;
    final row = rows.single;
    return (
      corporationId: row[0] as int,
      allianceId: row[1] as int?,
      observedAt: (row[2] as DateTime).toUtc(),
    );
  }

  static Future<int?> _highWater(Opener open) async {
    final rows = await open.session.db.unsafeQuery(
      'SELECT max(id) FROM esi_identity',
      transaction: await _limited(open),
    );
    return rows.single[0] as int?;
  }

  static Future<List<AffiliationIdentity>> _pageAfter(
    Opener open,
    int after,
    int through,
    int limit,
  ) async {
    final rows = await open.session.db.unsafeQuery(
      '''
      SELECT id, "characterId" FROM esi_identity
      WHERE id > @after::bigint AND id <= @through::bigint
      ORDER BY id LIMIT @limit::int
      ''',
      parameters: QueryParameters.named({
        'after': after,
        'through': through,
        'limit': limit,
      }),
      transaction: await _limited(open),
    );
    return [
      for (final row in rows)
        (identityId: row[0] as int, characterId: row[1] as int),
    ];
  }

  static Future<AffiliationIdentity?> _identity(
    Opener open,
    int identityId,
  ) async {
    final rows = await open.session.db.unsafeQuery(
      '''
      SELECT "characterId" FROM esi_identity WHERE id = @id::bigint
      ''',
      parameters: QueryParameters.named({'id': identityId}),
      transaction: await _limited(open),
    );
    if (rows.isEmpty) return null;
    return (identityId: identityId, characterId: rows.single[0] as int);
  }

  static Future<int> _allocateOrder(Opener open) async {
    final rows = await open.session.db.unsafeQuery('''
      SELECT nextval(pg_get_serial_sequence('character_affiliation', 'id'))
      ''', transaction: await _limited(open));
    return rows.single[0] as int;
  }

  static Future<bool> _save(
    Opener open,
    int order,
    DateTime observedAt,
    String records,
  ) async {
    await open.session.db.unsafeExecute(
      '''
      INSERT INTO character_affiliation
        ("identityId", "corporationId", "allianceId", "observedAt", "lookupOrder")
      SELECT r.i, r.c, r.a, @at::timestamp, @lookup::bigint
      FROM jsonb_to_recordset(@rows::jsonb) AS r(i bigint, c bigint, a bigint)
      JOIN esi_identity AS i ON i.id = r.i
      ORDER BY r.i FOR KEY SHARE OF i
      ON CONFLICT ("identityId") DO UPDATE SET
        "corporationId" = EXCLUDED."corporationId",
        "allianceId" = EXCLUDED."allianceId",
        "observedAt" = EXCLUDED."observedAt",
        "lookupOrder" = EXCLUDED."lookupOrder"
      WHERE character_affiliation."lookupOrder" < EXCLUDED."lookupOrder"
      ''',
      parameters: QueryParameters.named({
        'rows': records,
        'at': observedAt.toUtc(),
        'lookup': order,
      }),
      transaction: await _limited(open),
    );
    return true;
  }
}
