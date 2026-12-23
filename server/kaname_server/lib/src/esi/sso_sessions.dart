import 'dart:convert';
import 'dart:io' show stderr;

import 'package:crypto/crypto.dart';
import 'package:kaname_esi_sso/kaname_esi_sso.dart';
import 'package:kaname_esi_vault/kaname_esi_vault.dart';
import 'package:serverpod/serverpod.dart';

import '../access_control/access_bootstrap.dart';
import '../generated/protocol.dart';
import '../privacy/catalogue.dart';
import '../privacy/privacy_scope.dart';
import 'esi_call_log_store.dart';
import 'proof_admission.dart';
import 'server_esi_vault.dart';
import 'session_client.dart';

part 'session_management.dart';

/// What the authentication lookup read: the live viewer and the activity
/// facts that decide whether a sample is due (design D8).
typedef LiveRow = ({SsoViewer viewer, DateTime? lastUsedAt, DateTime bucket});

/// What a transfer did: the identity it moved, or why it moved none.
typedef TransferEnd = ({SsoIdentityRow? moved, bool expired});

/// What a sign-in wrote: the reply to issue and the identity it inserted.
typedef _SignedIn = ({Map<String, Object?> reply, int? insertedIdentity});

/// Live account and exact signing character, distinct from the EVE target.
typedef SsoViewer = ({
  int accountId,
  bool? accountExcluded,
  SsoIdentityRow identity,
  int sessionId,
  LiveViewer live,
});

/// How a caller names the session it acts as: by the exact numbers
/// Serverpod authentication selected, or by the key of a held credential.
sealed class SessionRef {
  const SessionRef();
}

/// The exact session and account authentication selected, or a viewer an
/// earlier lookup found (design D14).
final class SessionById extends SessionRef {
  /// Names the session [credential] holds.
  const SessionById(this.credential);

  /// The request's authentication, or an earlier lookup's viewer.
  final SessionCredential credential;
}

/// The session a held credential's [key] names.
final class SessionByKey extends SessionRef {
  /// Names the session [key] signs.
  const SessionByKey(this.key);

  /// The credential's key.
  final SessionKey key;
}

/// The live actor and the character whose authority an operation uses.
typedef CharacterAccess = ({SsoViewer actor, SsoIdentityRow target, int main});

/// A projection the live-session lookup evaluates for the exact signing
/// session (design D8, `readExactProjection`).
///
/// It holds the SQL choice and its named parameters as fields, and decodes
/// the projected value into a typed result, so no function crosses the
/// admission entry point.
sealed class ExactProjectionQuery<T> {
  const ExactProjectionQuery(this.sql, this.parameters);

  /// The projection; it can use `live.account`.
  final String sql;

  /// The named parameters the projection binds.
  final Map<String, Object?> parameters;

  /// Turns the projected column into the typed result.
  T decode(Object? value);
}

/// The capability ids the live account holds.
final class GrantIdsQuery extends ExactProjectionQuery<List<String>> {
  /// Creates the query over [sql] and its [parameters].
  const GrantIdsQuery(super.sql, super.parameters);

  @override
  List<String> decode(Object? value) => (value as List<Object?>).cast<String>();
}

/// The live account's member-state rank (0, 1 or 2).
final class MemberRankQuery extends ExactProjectionQuery<int> {
  /// Creates the query over [sql] and its [parameters].
  const MemberRankQuery(super.sql, super.parameters);

  @override
  int decode(Object? value) => value as int;
}

/// Whether every subject of a scoped read is still on the live account, on
/// the same ownership generation and membership revision, and unblocked where
/// its read required it (design D4): the send-time check's column of the live-session statement.
final class SubjectsCurrentQuery extends ExactProjectionQuery<bool> {
  /// Checks each of [subjects] once.
  factory SubjectsCurrentQuery(List<ScopedSubject> subjects) {
    final distinct = subjects.toSet().toList();
    if (distinct.isEmpty) return const SubjectsCurrentQuery._('TRUE', {});
    final each = [
      for (final (index, subject) in distinct.indexed)
        '(i."characterId" = @sc$index::bigint '
            'AND i."ownershipGeneration" = @sg$index::bigint '
            'AND i."membershipRevision" = @sm$index::bigint'
            '${subject.requireUnblocked ? ' AND NOT i."blocked"' : ''})',
    ];
    return SubjectsCurrentQuery._(
      '(SELECT count(*) FROM esi_identity AS i '
      'WHERE i."accountId" = live.account AND (${each.join(' OR ')})) '
      '= @subjects::bigint',
      {
        'subjects': distinct.length,
        for (final (index, subject) in distinct.indexed) ...{
          'sc$index': subject.character,
          'sg$index': subject.generation,
          'sm$index': subject.membership,
        },
      },
    );
  }

  const SubjectsCurrentQuery._(super.sql, super.parameters);

  @override
  bool decode(Object? value) => value as bool;
}

/// Aborts a proof-authorized transaction that outlived the proof while writing.
final class SsoProofExpired implements Exception {
  /// The caller maps a rolled-back mutation to the usual proof refusal.
  const SsoProofExpired();
}

/// One admitted activity per character in the server main isolate (ADR 0017).
final class SsoCharacterGate {
  final _busy = <int, bool>{};
  final _paused = <int>{};

  /// Runs an identity or holder mutation; competing work gets no waiter.
  Future<T?> run<T>(int character, Future<T> Function() action) =>
      _run(character, false, action);

  /// Admits one complete scoped call through refresh and wire completion.
  Future<T?> runDispatch<T>(int character, Future<T> Function() action) =>
      _run(character, true, action);

  Future<T?> _run<T>(
    int character,
    bool dispatch,
    Future<T> Function() action,
  ) async {
    if (_paused.contains(character) || _busy.containsKey(character)) {
      return null;
    }
    _busy[character] = dispatch;
    try {
      return await action();
    } finally {
      _busy.remove(character);
    }
  }

  /// Stops new admission during the short durable intent write.
  void pause(int character) => _paused.add(character);

  /// Releases the in-memory stop. The assignment still fences dispatch.
  void resume(int character) => _paused.remove(character);

  /// Whether previously admitted work has not completed.
  bool isBusy(int character) => _busy.containsKey(character);

  /// Holder mutation must wait for another mutation, not overtake it.
  bool isMutating(int character) => _busy[character] == false;
}

/// Session and identity storage. Only a bearer digest reaches Postgres.
final class SsoSessions {
  /// [bootstrapCharacters] lists CCP signers eligible for the first admin claim.
  /// Without a test clock, live reads check expiry against the database clock.
  /// [afterCharacterLock] and [callLog] let integration tests advance proof
  /// time at the character or release lock without waiting for a deadline.
  /// [onActivityTransaction] observes the start of a sampling transaction.
  /// [afterFirstIdentity] queues public work after an identity commits.
  /// [reportFirstIdentity] reports an unconfirmed enqueue without using the
  /// auth session's disabled logging. [onLiveLookup] observes every
  /// live-session lookup, so tests can count them per path.
  SsoSessions({
    this._now,
    Set<int> bootstrapCharacters = const {},
    EsiCallLogStore? callLog,
    this._afterCharacterLock,
    this._onActivityTransaction,
    this._afterFirstIdentity,
    this._reportFirstIdentity,
    this._onLiveLookup,
  }) : _bootstrapCharacters = Set.unmodifiable(bootstrapCharacters),
       _callLog = callLog ?? _defaultCallLog;

  static final _bound = Expando<SsoSessions>();
  static final _unavailableAuthentication = Expando<bool>();
  static final _defaultCallLog = EsiCallLogStore();
  final EsiCallLogStore _callLog;
  final Future<void> Function(int character)? _afterCharacterLock;
  final void Function()? _onActivityTransaction;
  final Future<void> Function(int identityId)? _afterFirstIdentity;
  final void Function(String message)? _reportFirstIdentity;
  final void Function()? _onLiveLookup;
  static const _firstIdentityBudget = Duration(seconds: 1);

  static const _maxGeneration = 0x7fffffffffffffff;
  late final String _ownershipRuntime = newOAuthProof();
  var _lastBrowserAttempt = 0;

  /// Numbers an attempt before the browser can start CCP authorization.
  int registerBrowserAttempt() {
    if (_lastBrowserAttempt == _maxGeneration) {
      throw StateError('Browser attempt order exhausted.');
    }
    return ++_lastBrowserAttempt;
  }

  /// Called under the character write lock, before any proof-authorized write.
  bool browserProofIsCurrent(SsoIdentityRow identity, int attempt) =>
      switch (identity.transferAttempt) {
        final fence? when identity.transferRuntime == _ownershipRuntime =>
          attempt > fence,
        _ => true,
      };

  /// Associates generated RPCs with this install's exact session authority.
  void bind(Serverpod pod) => _bound[pod] = this;

  /// Returns the session authority installed for [pod], if sign-in is enabled.
  static SsoSessions? forPod(Serverpod pod) => _bound[pod];

  /// The main-isolate gate protects grants, holders and ESI dispatch.
  final gate = SsoCharacterGate();

  final DateTime Function()? _now;
  final Set<int> _bootstrapCharacters;

  DateTime _wallNow() => _now?.call().toUtc() ?? DateTime.now().toUtc();

  static const _databaseUtc =
      "COALESCE(@clock::timestamp, clock_timestamp() AT TIME ZONE 'UTC')";
  static const _liveSignerSource = '''
    FROM esi_session AS s JOIN esi_identity AS i ON i.id = s."identityId"
    WHERE NOT i.blocked AND i."accountId" = s."accountId"
    ''';
  static const _expired = 's."expiresAt" <= $_databaseUtc';
  static const _exactSession =
      's.id = @id::bigint AND s."accountId" = @account::bigint';

  static final _bearerShape = RegExp(r'^[A-Za-z0-9_-]{43}$');
  static final _digestShape = RegExp(r'^[0-9a-f]{64}$');

  /// Applies the same Postgres statement budget before and after roster auth.
  static const rosterStatementBudget = "SET LOCAL statement_timeout = '10s'";

  /// Whether this HTTP call's bearer lookup failed instead of denying access.
  static bool authenticationUnavailable(Session session) =>
      _unavailableAuthentication[session] ?? false;

  /// Authenticates a bearer to the exact account and session, with no grants.
  ///
  /// This is the request's privacy entry point: a method call that
  /// authenticates gets a request scope ([PrivacyScopes.ofRequest]).
  Future<AuthenticationInfo?> authenticate(
    Session session,
    String bearer,
  ) async {
    if (!_bearerShape.hasMatch(bearer)) return null;
    final digest = ssoDigest(bearer);
    try {
      final endpoint = switch (session) {
        MethodCallSession(:final endpoint) => endpoint,
        _ => null,
      };
      final current = await PrivacyScopes.authenticate(session, (open) async {
        final row = await _liveRow(open, SessionKey(digest), endpoint);
        if (row == null) return null;
        final (:viewer, :lastUsedAt, :bucket) = row;
        return (
          viewer: viewer.live,
          activityDue: lastUsedAt == null || lastUsedAt.isBefore(bucket),
        );
      });
      if (current == null) return null;
      // Concurrent calls may both see the old bucket. The UPDATE rechecks it.
      if (current.activityDue) await sampleActivity(session, digest);
      return AuthenticationInfo(
        current.viewer.account.toString(),
        {},
        authId: current.viewer.session.toString(),
      );
    } on Exception {
      if (session case MethodCallSession(
        endpoint: 'accessControl' || 'staticDataAdmin' || 'esiCallLog',
      )) {
        _markUnavailable(session);
      }
      return null;
    }
  }

  /// Records that this HTTP call's bearer lookup failed.
  ///
  /// It holds a flag keyed by the call, never scoped data, so the function
  /// that holds the scope writes nothing shared.
  static void _markUnavailable(Session session) =>
      _unavailableAuthentication[session] = true;

  /// Samples a verified request only after its admission locks are released.
  /// Sampling has a separate transaction: it cannot undo a successful call.
  Future<void> sampleActivity(Session session, String digest) =>
      SessionActivity.sample(session, (open) async {
        _onActivityTransaction?.call();
        await open.session.db.unsafeExecute(
          "SET LOCAL statement_timeout = '100ms'",
          transaction: open.transaction,
        );
        await open.session.db.unsafeExecute(
          '''
          WITH sample AS MATERIALIZED (SELECT $_databaseUtc AS instant)
          UPDATE esi_session s
          SET "lastUsedAt" = date_bin('5 minutes', sample.instant, TIMESTAMP 'epoch')
          FROM sample, esi_identity i
          WHERE s.digest = @digest AND s."identityId" = i.id
            AND i."accountId" = s."accountId" AND NOT i.blocked
            AND s."expiresAt" > sample.instant
            AND (s."lastUsedAt" IS NULL OR
              s."lastUsedAt" < date_bin('5 minutes', sample.instant, TIMESTAMP 'epoch'))
          ''',
          parameters: QueryParameters.named({
            'digest': digest,
            'clock': _now?.call().toUtc(),
          }),
          transaction: open.transaction,
        );
      });

  /// The statement budget of a lookup made for [endpoint], or `null` for the
  /// default (design D8).
  ///
  /// The roster and access endpoints cap the database work their bearer
  /// lookup does; the stale-session middleware applies the same cap.
  static String? statementBudgetFor(String? endpoint) => switch (endpoint) {
    'memberRoster' => rosterStatementBudget,
    'accessControl' => "SET LOCAL statement_timeout = '5s'",
    _ => null,
  };

  Future<SsoViewer?> _liveWithin(
    Session session,
    SessionKey key,
    String? endpoint,
  ) => Admission.decide(session, null, (open) async {
    if (statementBudgetFor(endpoint) case final budget?) {
      await open.session.db.unsafeExecute(
        budget,
        transaction: open.transaction,
      );
    }
    return _live(open, SessionCredential.key(key));
  });

  /// The authentication lookup: the live session for [digest] with its
  /// activity facts, under the statement budget of [endpoint].
  Future<LiveRow?> _liveRow(
    Opener open,
    SessionKey key,
    String? endpoint,
  ) async {
    if (statementBudgetFor(endpoint) case final budget?) {
      await open.session.db.unsafeExecute(
        budget,
        transaction: open.transaction,
      );
    }
    final found = await _select(
      open,
      SessionCredential.key(key),
      activity: true,
    );
    if (found == null) return null;
    return (
      viewer: found.viewer,
      lastUsedAt: found.lastUsedAt,
      bucket: found.bucket!,
    );
  }

  /// Whether the session cookie value [bearer] still names a live session.
  ///
  /// An expired session is deleted. [endpoint] picks the statement budget
  /// (see [statementBudgetFor]). Lookup errors propagate, so the caller can
  /// let the call through to its own handling.
  Future<bool> cookieSessionLive(
    Session session,
    String bearer, {
    String? endpoint,
  }) async =>
      _bearerShape.hasMatch(bearer) &&
      await _liveWithin(session, SessionKey.of(bearer), endpoint) != null;

  /// Finds the live identity for the supplied bearer, never for a claimed ID.
  Future<SsoViewer?> viewer(Session session, String bearer) async {
    try {
      return await viewerForRefresh(session, bearer);
    } on Exception {
      return null;
    }
  }

  /// Captures account, signer and exclusion for an ESI dispatch in one read,
  /// and in the same statement whether [target] is on the viewer's account
  /// (design D6, Skills).
  ///
  /// The fact is a projected column, never a filter. Lookup errors
  /// propagate.
  Future<({SsoViewer viewer, bool targetOwned})?> dispatchTargeting(
    Opener open,
    String bearer,
    int target,
  ) async {
    if (!_bearerShape.hasMatch(bearer)) return null;
    final found = await _select(
      open,
      SessionCredential.bearer(bearer),
      includeExclusion: true,
      target: target,
    );
    if (found == null) return null;
    return (viewer: found.viewer, targetOwned: found.targetOwned!);
  }

  /// Resolves the bearer for the viewer route without hiding lookup errors.
  ///
  /// Returns `null` only if the bearer or session is invalid. Lookup errors
  /// propagate so the viewer route can report unavailability. Other consumers
  /// use [viewer] to keep their existing failure handling.
  /// A caller supplying [transaction] must commit an expiry deletion before
  /// confirming that this check denied the session.
  Future<SsoViewer?> viewerForRefresh(
    Session session,
    String bearer, {
    Transaction? transaction,
    int? browserAttempt,
  }) async {
    if (!_bearerShape.hasMatch(bearer)) return null;
    return viewerForKey(
      session,
      SessionKey.of(bearer),
      transaction: transaction,
      browserAttempt: browserAttempt,
    );
  }

  /// Like [viewerForRefresh], and in the same statement whether [character]
  /// is on the viewer's account (design D6, Skills).
  ///
  /// The fact is a projected column, never a filter, so the viewer comes
  /// back whatever [character] is. Without [character] the target is the
  /// signer itself, which is always owned. Lookup errors propagate.
  Future<({SsoViewer viewer, bool targetOwned})?> viewerTargeting(
    Session session,
    String bearer,
    int? character,
  ) async {
    if (!_bearerShape.hasMatch(bearer)) return null;
    return Admission.decide(
      session,
      null,
      (open) => viewerTargetingIn(open, bearer, character),
    );
  }

  /// The live session [actor] names and, in the same statement, whether
  /// [target] is on its account (design D8, target checks before locks).
  ///
  /// The fact is a projected column, never a filter, so the actor comes back
  /// whatever [target] is. An expired session is deleted in [tx], which the
  /// caller commits before reporting the denial. Lookup errors propagate.
  Future<
    ({
      SsoViewer viewer,
      bool targetOwned,
      bool targetUsable,
      int? targetRevision,
    })?
  >
  actorTargeting(Opener open, SessionRef actor, int target) async {
    final found = switch (actor) {
      SessionById(:final credential) => await _select(
        open,
        credential,
        target: target,
      ),
      SessionByKey(:final key) when _digestShape.hasMatch(key.digest) =>
        await _select(open, SessionCredential.key(key), target: target),
      SessionByKey() => null,
    };
    if (found == null) return null;
    return (
      viewer: found.viewer,
      targetOwned: found.targetOwned!,
      targetUsable: found.targetUsable ?? false,
      targetRevision: found.targetRevision,
    );
  }

  /// [viewerTargeting] inside [open]'s transaction, for a caller that makes
  /// its scope there.
  ///
  /// An expired session is deleted in that transaction, which the caller
  /// commits.
  Future<({SsoViewer viewer, bool targetOwned})?> viewerTargetingIn(
    Opener open,
    String bearer,
    int? character,
  ) async {
    if (!_bearerShape.hasMatch(bearer)) return null;
    final found = await _select(
      open,
      SessionCredential.bearer(bearer),
      target: character,
    );
    if (found == null) return null;
    return (viewer: found.viewer, targetOwned: found.targetOwned ?? true);
  }

  /// Finds the live identity for the session named by [key].
  ///
  /// The same lookup as [viewerForRefresh], for a caller that holds the
  /// digest and never the credential. Lookup errors propagate.
  Future<SsoViewer?> viewerForKey(
    Session session,
    SessionKey key, {
    Transaction? transaction,
    int? browserAttempt,
  }) async {
    if (!_digestShape.hasMatch(key.digest)) return null;
    return Admission.decide(
      session,
      transaction,
      (open) => viewerByKeyIn(open, key, browserAttempt: browserAttempt),
    );
  }

  /// The lookup of [viewerForKey] inside the transaction [open] holds.
  Future<SsoViewer?> viewerByKeyIn(
    Opener open,
    SessionKey key, {
    int? browserAttempt,
  }) async {
    if (!_digestShape.hasMatch(key.digest)) return null;
    return _live(
      open,
      SessionCredential.key(key),
      browserAttempt: browserAttempt,
    );
  }

  /// Like [viewerForKey], but a failed lookup denies, as [viewer] does.
  Future<SsoViewer?> viewerOf(Session session, SessionKey key) async {
    try {
      return await viewerForKey(session, key);
    } on Exception {
      return null;
    }
  }

  /// Rechecks the exact session [viewer] an earlier lookup found, or the
  /// one Serverpod authentication selected for the request.
  /// A caller-supplied transaction must commit before confirming expiry.
  Future<SsoViewer?> viewerById(Opener open, SessionCredential viewer) =>
      viewer is KeyCredential ? Future.value() : _live(open, viewer);

  /// Evaluates a module-owned [query] for the exact live signing session.
  ///
  /// The query's SQL can use `live.account` inside the same statement; only
  /// its parameters carry external values. The caller must commit before
  /// reporting a denial based on expiry. Lookup failures propagate. [open]
  /// is the admission entry point's capability (design D8): the lookup runs
  /// in its transaction.
  Future<({LiveViewer viewer, T value})?> readExactProjection<T>(
    Opener open,
    SessionCredential viewer, {
    required ExactProjectionQuery<T> query,
  }) async {
    final (sessionId, accountId) = switch (viewer) {
      RequestCredential(:final session, :final account) ||
      LiveViewer(:final session, :final account) => (session, account),
      KeyCredential() => (null, null),
    };
    if (sessionId == null || accountId == null) return null;
    final session = open.session;
    final transaction = open.transaction;
    _onLiveLookup?.call();
    final rows = await session.db.unsafeQuery(
      '''
      WITH live AS MATERIALIZED (
        SELECT s.id, s."accountId" AS account, $_expired AS expired
        $_liveSignerSource AND $_exactSession
      )
      SELECT id, expired, CASE WHEN NOT expired THEN (${query.sql}) END
      FROM live
      ''',
      parameters: QueryParameters.named({
        ...query.parameters,
        'id': sessionId,
        'account': accountId,
        'clock': _now?.call().toUtc(),
      }),
      transaction: transaction,
    );
    if (rows.isEmpty) return null;
    final row = rows.single;
    if (row[1] == true) {
      await _deleteExpired(open, sessionId);
      return null;
    }
    return (
      viewer: LiveSessions.found(
        open,
        viewer,
        account: accountId,
        session: sessionId,
      ),
      value: query.decode(row[2]),
    );
  }

  Future<SsoViewer?> _live(
    Opener open,
    SessionCredential credential, {
    bool includeExclusion = false,
    int? browserAttempt,
  }) async => (await _select(
    open,
    credential,
    includeExclusion: includeExclusion,
    browserAttempt: browserAttempt,
  ))?.viewer;

  Future<
    ({
      SsoViewer viewer,
      DateTime? lastUsedAt,
      DateTime? bucket,
      bool? targetOwned,
      bool? targetUsable,
      int? targetRevision,
    })?
  >
  _select(
    Opener open,
    SessionCredential credential, {
    bool includeExclusion = false,
    int? browserAttempt,
    bool activity = false,
    int? target,
  }) async {
    final (digest, sessionId, accountId) = switch (credential) {
      KeyCredential(:final key) => (key.digest, null, null),
      RequestCredential(:final session, :final account) ||
      LiveViewer(:final session, :final account) => (null, session, account),
    };
    _onLiveLookup?.call();
    final rows = await open.session.db.unsafeQuery(
      '''
      SELECT s.id, s."accountId", i.id, i."characterId", i.owner,
             i."characterName", i."wasDetached", $_expired,
             i."ownershipGeneration", i."authorityRevision"
             ${activity ? ''', s."lastUsedAt", date_bin('5 minutes', $_databaseUtc, TIMESTAMP 'epoch')''' : ''}
             ${includeExclusion ? ', EXISTS (SELECT 1 FROM esi_call_log_exclusion e WHERE e.id = s."accountId")' : ''}
             ${target == null ? '' : ''', EXISTS (SELECT 1 FROM esi_identity t WHERE t."characterId" = @target::bigint AND t."accountId" = s."accountId"),
             (SELECT NOT t.blocked AND NOT t."awaitingSignIn" FROM esi_identity t WHERE t."characterId" = @target::bigint AND t."accountId" = s."accountId"),
             (SELECT t."authorityRevision" FROM esi_identity t WHERE t."characterId" = @target::bigint AND t."accountId" = s."accountId")'''}
      $_liveSignerSource AND ${digest != null ? 's.digest = @digest' : _exactSession}
        ${browserAttempt == null ? '' : '''
        AND (i."transferRuntime" IS DISTINCT FROM @runtime::text
             OR i."transferAttempt" < @attempt::bigint)
        '''}
      ''',
      parameters: QueryParameters.named({
        'digest': ?digest,
        'id': ?sessionId,
        'account': ?accountId,
        'clock': _now?.call().toUtc(),
        if (browserAttempt != null) 'runtime': _ownershipRuntime,
        'attempt': ?browserAttempt,
        'target': ?target,
      }),
      transaction: open.transaction,
    );
    if (rows.isEmpty) return null;
    final row = rows.single;
    final exactId = row[0] as int;
    if (row[7] == true) {
      await _deleteExpired(open, exactId);
      return null;
    }
    final account = row[1] as int;
    final character = row[3] as int;
    final excluded = activity ? 12 : 10;
    final targetColumn = includeExclusion ? excluded + 1 : excluded;
    return (
      viewer: (
        accountId: account,
        identity: SsoIdentityRow(
          id: row[2] as int,
          characterId: character,
          owner: row[4] as String,
          characterName: row[5] as String,
          blocked: false,
          accountId: account,
          wasDetached: row[6] as bool,
          ownershipGeneration: row[8] as int,
          authorityRevision: row[9] as int,
        ),
        accountExcluded: includeExclusion ? row[excluded] as bool : null,
        sessionId: exactId,
        live: LiveSessions.found(
          open,
          credential,
          account: account,
          session: exactId,
        ),
      ),
      lastUsedAt: activity ? row[10] as DateTime? : null,
      bucket: activity ? row[11] as DateTime : null,
      targetOwned: target == null ? null : row[targetColumn] as bool,
      targetUsable: target == null ? null : row[targetColumn + 1] as bool?,
      targetRevision: target == null ? null : row[targetColumn + 2] as int?,
    );
  }

  static Future<void> _deleteExpired(Opener open, int id) async {
    await _boundIdentityWrite(open);
    // This ID has expired in an admission snapshot. Do not sample time
    // again: a backward step cannot cancel that observation.
    await open.session.db.unsafeExecute(
      'DELETE FROM esi_session WHERE id = @id::bigint',
      parameters: QueryParameters.named({'id': id}),
      transaction: open.transaction,
    );
  }

  /// The identity row of [character] on [key]'s account, or `null` for a
  /// foreign or missing character alike (design D14).
  static Future<SsoIdentityRow?> ownIdentity(OwnKey key, int character) async {
    final rows = await key.query(
      'SELECT * FROM ${key.table(PersonalTable.esiIdentity)} AS v '
      'WHERE v."characterId" = @character::bigint',
      parameters: {'character': character},
    );
    return switch (rows.singleOrNull) {
      final row? => SsoIdentityRow.fromJson(row.toColumnMap()),
      null => null,
    };
  }

  /// Locks the identity key even before its row exists. Multi-character writes
  /// acquire these locks in ascending CCP character ID order (ADR 0019).
  static Future<void> lockCharacter(Opener open, int character) async {
    await open.session.db.unsafeQuery(
      'SELECT pg_advisory_xact_lock(\$1::int,\$2::int)',
      parameters: QueryParameters.positional([
        character >>> 32,
        character.toSigned(32),
      ]),
      transaction: open.transaction,
    );
  }

  static Future<void> _boundIdentityWrite(Opener open) async {
    await open.session.db.unsafeExecute(
      "SET LOCAL lock_timeout = '1s'",
      transaction: open.transaction,
    );
    await open.session.db.unsafeExecute(
      "SET LOCAL statement_timeout = '10s'",
      transaction: open.transaction,
    );
  }

  /// Takes the bounded per-character write lock used by transfer and grants.
  Future<void> lockIdentityWrite(Opener open, int character) async {
    await _boundIdentityWrite(open);
    await lockCharacter(open, character);
    await _afterCharacterLock?.call(character);
  }

  /// Locks both identities in character order before an account or session.
  static Future<void> lockCharacters(
    Opener open,
    int a,
    int b, {
    bool bounded = false,
  }) async {
    if (!bounded) await _boundIdentityWrite(open);
    await lockCharacter(open, a <= b ? a : b);
    if (a != b) await lockCharacter(open, a > b ? a : b);
  }

  /// Rechecks the exact session and linked target after all lock waits.
  ///
  /// The caller decides whether a blocked target may be inspected or erased.
  /// [lockAccess] for the character [key] names, on [viewer]'s account
  /// (design D14): `null` when [key] belongs to another account.
  Future<CharacterAccess?> lockOwnAccess(
    Opener open,
    OwnCharacter key,
    SsoViewer viewer, {
    bool bounded = false,
  }) async => key.account != viewer.accountId
      ? null
      : lockAccess(open, viewer, key.character, bounded: bounded);

  Future<CharacterAccess?> lockAccess(
    Opener open,
    SsoViewer viewer,
    int character, {
    bool bounded = false,
  }) async {
    await lockCharacters(
      open,
      viewer.identity.characterId,
      character,
      bounded: bounded,
    );
    await _afterCharacterLock?.call(character);
    final account = viewer.accountId;
    final main = (await lockAccountMains(open, account)).actor;
    if (main == null || !await lockSession(open, viewer.sessionId)) {
      return null;
    }
    final target = await SsoIdentityRow.db.findFirstRow(
      open.session,
      where: (t) =>
          t.characterId.equals(character) & t.accountId.equals(account),
      transaction: open.transaction,
    );
    final actor = await viewerById(open, viewer.live);
    if (actor == null ||
        actor.identity.id != viewer.identity.id ||
        target == null ||
        target.awaitingSignIn) {
      return null;
    }
    return (actor: actor, target: target, main: main);
  }

  /// Invalidates pending approvals in the transaction changing the reader.
  /// PostgreSQL aborts that transaction on bigint overflow.
  static Future<void> advanceAuthority(Opener open, int character) async {
    await open.session.db.unsafeExecute(
      '''UPDATE esi_identity SET "authorityRevision" = "authorityRevision" + 1
         WHERE "characterId" = @character::bigint''',
      parameters: QueryParameters.named({'character': character}),
      transaction: open.transaction,
    );
  }

  /// Advances an identity being updated under the character lock.
  static int nextRevision(SsoIdentityRow row) {
    if (row.authorityRevision == _maxGeneration) {
      throw StateError('Character authority revision exhausted.');
    }
    return row.authorityRevision + 1;
  }

  /// The membership revision of an identity whose account is changing.
  ///
  /// Every writer that sets or clears `accountId` passes this in the same
  /// update (ADR 0027, design D13); nothing else advances it.
  static int nextMembership(SsoIdentityRow row) {
    if (row.membershipRevision == _maxGeneration) {
      throw StateError('Character membership revision exhausted.');
    }
    return row.membershipRevision + 1;
  }

  /// Checks the deadline of a verified identity or a consumed browser attempt.
  bool proofIsFresh(DateTime deadline) => _wallNow().isBefore(deadline);

  /// An actual main change invalidates every earlier Undo, including ABA.
  /// PostgreSQL refuses the write on bigint overflow rather than wrapping.
  static Future<void> replaceMain(Opener open, int account, int? main) async {
    await open.session.db.unsafeExecute(
      '''
      UPDATE member_account SET "mainIdentityId"=@main::bigint,"mainGeneration"="mainGeneration"+1
      WHERE id=@account::bigint AND "mainIdentityId" IS DISTINCT FROM @main::bigint
    ''',
      transaction: open.transaction,
      parameters: QueryParameters.named({'account': account, 'main': main}),
    );
  }

  /// Creates a session only after the caller proves browser and app possession.
  /// A fresh owner change claims a new account; a stale proof cannot sign in.
  ///
  /// The reply carries the session credential and, as `expiresAt`, the UTC
  /// instant the session ends. The web callback turns the instant into the
  /// session cookie's `Max-Age`; a native reply leaves it out.
  ///
  /// New sessions have a fixed 30-day deadline. [client] supplies optional
  /// display hints only. Activity can affect eviction, never the deadline.
  Future<Map<String, Object?>?> signIn(
    Session session,
    CcpVerifiedIdentity claims,
    DateTime proofDeadline,
    int browserAttempt, {
    SessionClient? client,
  }) async {
    final issued = await Issuance.run(session, 'esi-sso: sign-in', (
      open,
    ) async {
      final end = await _signIn(
        open,
        claims,
        proofDeadline,
        browserAttempt,
        client,
      );
      if (end is! Committed<_SignedIn?>) return abort(null);
      final signedIn = end.value;
      if (signedIn == null) return commit(null);
      if (signedIn.insertedIdentity case final id?) {
        open.afterCommit(() => identityCommitted(id));
      }
      return commit(IssuedCredential(signedIn.reply));
    });
    return issued == null ? null : Delivery.issue(session, issued);
  }

  /// Waits briefly for the one-off enqueue without changing the auth result.
  ///
  /// A timeout leaves the insert unconfirmed, not cancelled. There is no retry:
  /// it may finish, and the next sweep covers identities not yet refreshed.
  Future<void> identityCommitted(int identityId) async {
    final enqueue = _afterFirstIdentity;
    if (enqueue == null) return;
    try {
      await enqueue(identityId).timeout(_firstIdentityBudget);
    } on Object {
      (_reportFirstIdentity ?? stderr.writeln)(
        'affiliation: could not confirm first-known enqueue',
      );
    }
  }

  Future<RunEnd<_SignedIn?>> _signIn(
    Opener open,
    CcpVerifiedIdentity claims,
    DateTime proofDeadline,
    int browserAttempt,
    SessionClient? client,
  ) async {
    final session = open.session;
    final transaction = open.transaction;
    final admit = admissionBy(proofDeadline);

    if (!admit()) return commit(null);
    await lockIdentityWrite(open, claims.characterId);
    if (!admit()) return commit(null);
    final stored = await SsoIdentityRow.db.findFirstRow(
      session,
      where: (t) => t.characterId.equals(claims.characterId),
      transaction: transaction,
    );
    if (stored != null && !browserProofIsCurrent(stored, browserAttempt)) {
      return commit(null);
    }
    final transferring = stored != null && stored.owner != claims.owner;
    final SsoIdentityRow identity;
    if (stored == null) {
      identity = await SsoIdentityRow.db.insertRow(
        session,
        SsoIdentityRow(
          characterId: claims.characterId,
          owner: claims.owner,
          characterName: claims.name,
          blocked: false,
        ),
        transaction: transaction,
      );
    } else if (transferring) {
      final mains = await lockAccountMains(open, stored.accountId);
      final transfer = await transferLocked(
        open,
        stored,
        claims,
        mains.actor,
        admit: admit,
      );
      final moved = transfer.moved;
      if (moved == null) return abort(null);
      identity = moved;
    } else if (stored.blocked) {
      return commit(null);
    } else if (stored.characterName != claims.name) {
      identity = await SsoIdentityRow.db.updateRow(
        session,
        stored.copyWith(characterName: claims.name),
        columns: (t) => [t.characterName],
        transaction: transaction,
      );
    } else {
      identity = stored;
    }
    final signer = identity.id!;
    final bootstrapEligible =
        identity.ownershipGeneration == 0 &&
        _bootstrapCharacters.contains(identity.characterId);
    var member = identity.accountId;
    if (member == null) {
      final account = await MemberAccountRow.db.insertRow(
        session,
        MemberAccountRow(mainIdentityId: signer),
        transaction: transaction,
      );
      member = account.id!;
      await SsoIdentityRow.db.updateRow(
        session,
        identity.copyWith(
          accountId: member,
          linkDigest: null,
          linkExpiresAt: null,
          awaitingSignIn: false,
          authorityRevision: nextRevision(identity),
          membershipRevision: nextMembership(identity),
        ),
        columns: (t) => [
          t.accountId,
          t.linkDigest,
          t.linkExpiresAt,
          t.awaitingSignIn,
          t.authorityRevision,
          t.membershipRevision,
        ],
        transaction: transaction,
      );
      if (identity.wasDetached &&
          !await _callLog.excludeAccount(open, member, admit: admit)) {
        return abort(null);
      }
    } else {
      // Serialize issuance with revocation before choosing a session to evict.
      await lockAccountMains(open, member);
    }
    final time = await session.db.unsafeQuery(
      'SELECT $_databaseUtc',
      parameters: QueryParameters.named({'clock': _now?.call().toUtc()}),
      transaction: transaction,
    );
    final now = (time.single.single as DateTime).toUtc();
    // Keep the seven most recently used sessions, newest first on a tie.
    final evicted = await session.db.unsafeExecute(
      '''
      DELETE FROM esi_session WHERE id IN (
        SELECT id FROM esi_session
        WHERE "identityId" = @signer AND "expiresAt" > @now
        ORDER BY "lastUsedAt" DESC NULLS LAST, id DESC OFFSET 7
      )
      ''',
      parameters: QueryParameters.named({'signer': signer, 'now': now}),
      transaction: transaction,
    );
    if (evicted > 0) open.sessionsEnded(member);
    if (!admit()) return abort(null);
    final bearer = newOAuthProof();
    final digest = ssoDigest(bearer);
    final expiresAt = now.add(const Duration(days: 30));
    await SsoSessionRow.db.insertRow(
      session,
      SsoSessionRow(
        digest: digest,
        ref: ssoSessionRef(digest),
        identityId: signer,
        accountId: member,
        expiresAt: expiresAt,
        client: client?.family,
        system: client?.system,
        lastUsedAt: DateTime.utc(
          now.year,
          now.month,
          now.day,
          now.hour,
          now.minute ~/ 5 * 5,
        ),
      ),
      transaction: transaction,
    );
    if (transferring &&
        !await recordTransferFence(open, signer, admit: admit)) {
      return abort(null);
    }
    if (!admit()) return abort(null);
    if (bootstrapEligible) {
      await claimInitialAdministrator(open, member, signer);
      if (!admit()) return abort(null);
    }
    return commit((
      reply: {
        'session': bearer,
        'expiresAt': expiresAt.toIso8601String(),
        'memberId': member.toString(),
        'characterId': identity.characterId.toString(),
        'characterName': identity.characterName,
        'admin': false, // Legacy clients require the field, never an authority.
      },
      insertedIdentity: stored == null ? signer : null,
    ));
  }

  /// Removes a current session; an unknown token has no effect.
  Future<void> signOut(Session session, String bearer) async {
    if (!_bearerShape.hasMatch(bearer)) return;
    await SessionEnd.byBearer(session, ssoDigest(bearer));
  }

  /// Locks account rows in ID order, then reports their current mains.
  ///
  /// Take these locks before locking or deleting sessions in any transaction
  /// that also references their account, including new session insertion.
  static Future<({int? actor, int? previous})> lockAccountMains(
    Opener open,
    int? account, {
    int? previous,
  }) async {
    if (account == null && previous == null) {
      return (actor: null, previous: null);
    }
    final rows = await open.session.db.unsafeQuery(
      '''
      SELECT id, "mainIdentityId" FROM member_account
      WHERE id IN (@account::bigint, @previous::bigint) ORDER BY id FOR UPDATE
      ''',
      parameters: QueryParameters.named({
        'account': account,
        'previous': previous,
      }),
      transaction: open.transaction,
    );
    int? actorMain;
    int? previousMain;
    for (final row in rows) {
      if (row[0] == account) actorMain = row[1] as int?;
      if (row[0] == previous) previousMain = row[1] as int?;
    }
    return (actor: actorMain, previous: previousMain);
  }

  /// Locks the exact session before a membership write. Recheck it afterward.
  static Future<bool> lockSession(Opener open, int id) async {
    final rows = await open.session.db.unsafeQuery(
      'SELECT id FROM esi_session WHERE id = @id::bigint FOR UPDATE',
      parameters: QueryParameters.named({'id': id}),
      transaction: open.transaction,
    );
    return rows.isNotEmpty;
  }

  /// Applies a signed refresh mismatch only to its still-current generations.
  ///
  /// Ends with [abort] when the proof expired while the write ran, so
  /// nothing commits.
  Future<RunEnd<void>> transferRefresh(
    Opener open,
    SsoIdentityRow pinned,
    VaultAuthorization grant,
    CcpVerifiedIdentity claims,
  ) async {
    final admit = admissionBy(claims.expiresAt);
    if (!admit()) return commit(null);
    await lockIdentityWrite(open, pinned.characterId);
    final stored = await SsoIdentityRow.db.findById(
      open.session,
      pinned.id!,
      transaction: open.transaction,
    );
    if (stored == null ||
        stored.ownershipGeneration != pinned.ownershipGeneration ||
        stored.owner != pinned.owner ||
        !admit()) {
      return commit(null);
    }
    final mains = await lockAccountMains(open, stored.accountId);
    final transfer = await transferLocked(
      open,
      stored,
      claims,
      mains.actor,
      admit: admit,
      grant: grant,
    );
    if (transfer.expired) return abort(null);
    if (transfer.moved case final moved?) {
      if (!await recordTransferFence(open, moved.id!, admit: admit)) {
        return abort(null);
      }
    }
    return commit(null);
  }

  /// Detaches a verified mismatch under the caller's character and account locks.
  ///
  /// A pinned refresh can return no moved identity if its grant is no longer
  /// current. The caller must record the attempt fence before committing a
  /// successful move, and roll back when [TransferEnd.expired].
  static Future<TransferEnd> transferLocked(
    Opener open,
    SsoIdentityRow identity,
    CcpVerifiedIdentity claims,
    int? oldMain, {
    required ProofAdmission admit,
    VaultAuthorization? grant,
  }) async {
    final session = open.session;
    final tx = open.transaction;
    if (!admit()) return (moved: null, expired: true);
    _checkOwnershipGeneration(identity);
    if (!await ServerEsiVault.retireForTransfer(
      open,
      identity.characterId,
      grant: grant,
    )) {
      return (moved: null, expired: false);
    }
    if (!admit()) return (moved: null, expired: true);
    final id = identity.id!;
    final moved = await SsoIdentityRow.db.updateRow(
      session,
      identity.copyWith(
        owner: claims.owner,
        characterName: claims.name,
        blocked: false,
        accountId: null,
        linkDigest: null,
        linkExpiresAt: null,
        wasDetached: true,
        awaitingSignIn: true,
        ownershipGeneration: identity.ownershipGeneration + 1,
        authorityRevision: nextRevision(identity),
        // Design D13: only a change of account advances the membership
        // revision; a character already detached keeps it.
        membershipRevision: identity.accountId == null
            ? identity.membershipRevision
            : nextMembership(identity),
      ),
      columns: (t) => [
        t.owner,
        t.characterName,
        t.blocked,
        t.accountId,
        t.linkDigest,
        t.linkExpiresAt,
        t.wasDetached,
        t.awaitingSignIn,
        t.ownershipGeneration,
        t.authorityRevision,
        t.membershipRevision,
      ],
      transaction: tx,
    );
    if (identity.accountId case final account? when id == oldMain) {
      Future<int?> firstRemaining({required bool unblocked}) async {
        final rows = await session.db.unsafeQuery(
          '''
          SELECT id FROM esi_identity WHERE "accountId" = @account::bigint
            ${unblocked ? 'AND NOT blocked' : ''}
          ORDER BY "characterId" LIMIT 1
          ''',
          parameters: QueryParameters.named({'account': account}),
          transaction: tx,
        );
        return rows.isEmpty ? null : rows.single.single as int;
      }

      final main =
          await firstRemaining(unblocked: true) ??
          await firstRemaining(unblocked: false);
      await replaceMain(open, account, main);
    }
    final ended = await SsoSessionRow.db.deleteWhere(
      session,
      where: (t) => t.identityId.equals(id),
      transaction: tx,
    );
    for (final account in {for (final row in ended) row.accountId}) {
      open.sessionsEnded(account);
    }
    await SsoOptInRow.db.deleteWhere(
      session,
      where: (t) => t.identityId.equals(id),
      transaction: tx,
    );
    if (!admit()) return (moved: null, expired: true);
    return (moved: moved, expired: false);
  }

  static void _checkOwnershipGeneration(SsoIdentityRow identity) {
    if (identity.ownershipGeneration == _maxGeneration) {
      throw StateError('Character ownership generation exhausted.');
    }
  }

  /// Records the runtime's high-water mark as the final transfer admission.
  ///
  /// Returns `false` without or after writing when the proof expired, and
  /// the caller rolls back.
  Future<bool> recordTransferFence(
    Opener open,
    int identity, {
    required ProofAdmission admit,
  }) async {
    if (!admit()) return false;
    await open.session.db.unsafeExecute(
      '''
      UPDATE esi_identity SET "transferRuntime" = @runtime, "transferAttempt" = @attempt
      WHERE id = @identity
      ''',
      parameters: QueryParameters.named({
        'runtime': _ownershipRuntime,
        'attempt': _lastBrowserAttempt,
        'identity': identity,
      }),
      transaction: open.transaction,
    );
    return admit();
  }

  /// Samples this pod's session clock after a caller has acquired its locks.
  Future<DateTime> admissionTime(Opener open) async {
    final time = await open.session.db.unsafeQuery(
      'SELECT $_databaseUtc',
      parameters: QueryParameters.named({'clock': _now?.call().toUtc()}),
      transaction: open.transaction,
    );
    return (time.single.single as DateTime).toUtc();
  }

  /// Reads [deadline] against this pod's session clock.
  ProofAdmission admissionBy(DateTime deadline) =>
      ProofAdmission(deadline, _wallNow);

  /// Removes a bounded batch of expired session verifiers.
  Future<void> prune(Session session) =>
      _prune(BackgroundWork.start(BackgroundJob.sessionPrune), session);

  Future<void> _prune(BackgroundWork work, Session session) async {
    await Internal.run<PrunedBatch>(work, session, 'esi-sso: prune', (
      open,
    ) async {
      await open.step(_pruneStep);
      return const PrunedBatch(0);
    });
  }

  Future<void> _pruneStep(Opener open) async {
    final session = open.session;
    final tx = open.transaction;
    await _boundIdentityWrite(open);
    await session.db.unsafeExecute(
      '''
      DELETE FROM access_group_search_window WHERE id IN (
        SELECT id FROM access_group_search_window
        WHERE "lastSearch" <= (SELECT $_databaseUtc) - interval '60 seconds'
        ORDER BY "lastSearch",id LIMIT 128 FOR UPDATE SKIP LOCKED
      )
      ''',
      parameters: QueryParameters.named({'clock': _now?.call().toUtc()}),
      transaction: tx,
    );
    await session.db.unsafeExecute(
      '''
      DELETE FROM esi_session WHERE id IN (
        SELECT id FROM esi_session
        WHERE "expiresAt" <= (SELECT $_databaseUtc)
        ORDER BY "expiresAt", id LIMIT 128 FOR UPDATE SKIP LOCKED
      )
      ''',
      parameters: QueryParameters.named({'clock': _now?.call().toUtc()}),
      transaction: tx,
    );
  }
}

/// The stored digest of a session credential.
///
/// A write that runs without the request that began it (a web callback)
/// acts as the session this names, so it never holds the credential.
extension type const SessionKey(String digest) {
  /// The key of the session whose credential is [bearer].
  SessionKey.of(String bearer) : this(ssoDigest(bearer));
}

/// Digests a high-entropy proof or bearer without retaining the input.
String ssoDigest(String secret) =>
    sha256.convert(utf8.encode(secret)).toString();

/// Compares fixed-length digests without early exit on a matching prefix.
bool ssoDigestMatches(String actual, String expected) {
  if (actual.length != expected.length) return false;
  var different = 0;
  for (var i = 0; i < expected.length; i++) {
    different |= actual.codeUnitAt(i) ^ expected.codeUnitAt(i);
  }
  return different == 0;
}

/// Names a session without being able to act as it: the first 32 hex
/// characters of SHA-256 over a fixed label and the stored session [digest].
String ssoSessionRef(String digest) => sha256
    .convert(utf8.encode('kaname-session-ref-v1\n$digest'))
    .toString()
    .substring(0, 32);
