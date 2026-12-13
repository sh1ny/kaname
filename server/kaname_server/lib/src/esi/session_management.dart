part of 'sso_sessions.dart';

/// Validated, non-secret continuation for a session page. Unknown timestamps
/// sort after all known timestamps, with the random key breaking ties.
final class SessionCursor {
  const SessionCursor._(this.bucket, this.key);

  /// Start of a UTC five-minute interval, or unknown on pre-upgrade rows.
  final DateTime? bucket;

  /// The last random entry handle returned, never a session reference.
  final String key;

  /// Canonical UUIDv4 spelling used in cursors and single-target requests.
  static const keyPattern =
      r'[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}';
  static final _pattern = RegExp(
    '^(unknown|0|[1-9][0-9]{0,10}):($keyPattern)\$',
  );

  /// Returns null for a malformed cursor, overflow or a non-bucket minute.
  static SessionCursor? parse(String text) {
    final match = _pattern.firstMatch(text);
    if (match == null) return null;
    final minutes = match[1]!;
    if (minutes == 'unknown') return SessionCursor._(null, match[2]!);
    final value = int.parse(minutes);
    // Keep the wire date in the four-digit years supported by the client.
    if (value % 5 != 0 || value >= 4223371680) return null;
    return SessionCursor._(
      DateTime.fromMillisecondsSinceEpoch(
        value * Duration.millisecondsPerMinute,
        isUtc: true,
      ),
      match[2]!,
    );
  }

  @override
  String toString() {
    final time = bucket;
    final minutes = time == null
        ? 'unknown'
        : time.millisecondsSinceEpoch ~/ Duration.millisecondsPerMinute;
    return '$minutes:$key';
  }
}

/// Account-bound operations on the same live sessions used for sign-in.
extension SessionManagement on SsoSessions {
  static Future<void> _limits(Session session, Transaction tx) async {
    await session.db.unsafeExecute(
      "SET LOCAL lock_timeout = '1s'",
      transaction: tx,
    );
    await session.db.unsafeExecute(
      "SET LOCAL statement_timeout = '5s'",
      transaction: tx,
    );
  }

  /// Identifies the list reservation without trusting any client-supplied ID.
  /// The page repeats admission in its own snapshot after acquiring the slot.
  Future<int?> listAccount(Session session, SessionKey actor) =>
      session.db.transaction((tx) async {
        await _limits(session, tx);
        return (await viewerForKey(session, actor, transaction: tx))?.accountId;
      });

  static const _entryColumns =
      '''s."entryKey"::text, s.client, s.system, i."characterName", s."lastUsedAt"''';

  static Map<String, Object?> _entry(
    List<Object?> row, {
    bool current = false,
  }) => {
    'entry': row[0],
    'current': current,
    'client': row[1] ?? 'unknown',
    'system': row[2] ?? 'unknown',
    'characterName': row[3],
    'lastUsedAt': (row[4] as DateTime?)?.toUtc().toIso8601String(),
    if (current) 'expiresAt': (row[5]! as DateTime).toUtc().toIso8601String(),
  };

  /// Reads the actor and other live sessions at one instant and snapshot.
  /// Null denies the actor only after any expiry deletion has committed.
  Future<Map<String, Object?>?> sessionPage(
    Session session,
    SessionKey actor,
    SessionCursor? after,
    int reservedAccount,
  ) => session.db.transaction(
    (tx) async {
      await _limits(session, tx);
      final current = await session.db.unsafeQuery(
        '''
      SELECT $_entryColumns, s."expiresAt", s.id, s."accountId", ${SsoSessions._databaseUtc}
      ${SsoSessions._liveSignerSource} AND s.digest = @digest
      ''',
        parameters: QueryParameters.named({
          'digest': actor.digest,
          'clock': _now?.call().toUtc(),
        }),
        transaction: tx,
      );
      if (current.isEmpty || current.single[7] != reservedAccount) return null;
      final self = current.single;
      final id = self[6]! as int;
      final now = self[8]! as DateTime;
      if (!(self[5]! as DateTime).isAfter(now)) {
        await SsoSessions._deleteExpired(session, id, tx);
        return null;
      }
      final entries = <Map<String, Object?>>[
        if (after == null) _entry(self, current: true),
      ];
      final limit = 6 - entries.length;
      final continuation = switch (after) {
        null => '',
        SessionCursor(bucket: null) =>
          'AND s."lastUsedAt" IS NULL AND s."entryKey" < @key::uuid',
        _ =>
          '''AND (s."lastUsedAt" IS NULL OR
          (s."lastUsedAt", s."entryKey") < (@bucket::timestamp, @key::uuid))''',
      };
      final rows = await session.db.unsafeQuery(
        '''
      SELECT $_entryColumns ${SsoSessions._liveSignerSource}
        AND s."accountId" = @account AND s.id <> @actor AND s."expiresAt" > @now
        $continuation
      ORDER BY s."lastUsedAt" DESC NULLS LAST, s."entryKey" DESC LIMIT @limit
      ''',
        parameters: QueryParameters.named({
          'account': self[7],
          'actor': id,
          'now': now,
          'limit': limit + 1,
          'key': ?after?.key,
          'bucket': ?after?.bucket,
        }),
        transaction: tx,
      );
      entries.addAll(rows.take(limit).map(_entry));
      final last = rows.length > limit ? rows[limit - 1] : null;
      return {
        'status': 'ok',
        'entries': entries,
        'next': last == null
            ? null
            : SessionCursor._(
                (last[4] as DateTime?)?.toUtc(),
                last[0]! as String,
              ).toString(),
      };
    },
    settings: const TransactionSettings(
      isolationLevel: IsolationLevel.repeatableRead,
    ),
  );

  /// Revokes one distinct live session. Missing and ineligible targets are
  /// indistinguishable. Null means the caller lost access before admission.
  Future<String?> revokeSession(
    Session session,
    SessionKey actor,
    String entry,
  ) => _revoke(session, actor, entry);

  /// Keeps only the caller's exact session at the account-lock cutoff. A
  /// sign-in admitted later survives, even if its EVE proof began earlier.
  Future<String?> revokeOthers(Session session, SessionKey actor) =>
      _revoke(session, actor, null);

  Future<String?> _revoke(Session session, SessionKey actor, String? entry) =>
      session.db.transaction((tx) async {
        await _limits(session, tx);
        final source = await session.db.unsafeQuery(
          '''SELECT id,"accountId","identityId" FROM esi_session WHERE digest=@digest''',
          parameters: QueryParameters.named({'digest': actor.digest}),
          transaction: tx,
        );
        if (source.isEmpty) return null;
        final [id, account, signer] = source.single.toList();
        await SsoSessions.lockAccountMains(session, tx, account! as int);
        await session.db.unsafeQuery(
          '''
      SELECT id FROM esi_session WHERE "accountId"=@account
        AND (id=@actor OR "entryKey"=@entry::uuid) ORDER BY id FOR UPDATE
      ''',
          parameters: QueryParameters.named({
            'account': account,
            'actor': id,
            'entry': entry,
          }),
          transaction: tx,
        );
        final live = await viewerForKey(session, actor, transaction: tx);
        if (live == null ||
            live.accountId != account ||
            live.sessionId != id ||
            live.identity.id != signer) {
          return null;
        }
        if (entry == null) {
          // The account lock serializes issuance. Use a fresh read-committed
          // statement after any wait, not the snapshot that located the actor.
          await session.db.unsafeExecute(
            'DELETE FROM esi_session WHERE "accountId"=@account AND id<>@actor',
            parameters: QueryParameters.named({
              'account': account,
              'actor': id,
            }),
            transaction: tx,
          );
          return 'revokedOthers';
        }
        final removed = await session.db.unsafeQuery(
          '''
      DELETE FROM esi_session s USING esi_identity i
      WHERE s."accountId"=@account AND s.id<>@actor AND s."entryKey"=@entry::uuid
        AND i.id=s."identityId" AND i."accountId"=s."accountId" AND NOT i.blocked
        AND s."expiresAt">${SsoSessions._databaseUtc} RETURNING s.id
      ''',
          parameters: QueryParameters.named({
            'account': account,
            'actor': id,
            'entry': entry,
            'clock': _now?.call().toUtc(),
          }),
          transaction: tx,
        );
        return removed.isEmpty ? 'absent' : 'revoked';
      });
}
