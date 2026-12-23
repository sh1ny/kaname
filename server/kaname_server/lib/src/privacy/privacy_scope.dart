/// The privacy scope, sealed values and the delivery exits (ADR 0027,
/// design D1, D2, D6 and D8).
///
/// A [PrivacyScope] says what one viewer may see. [PrivacyScopes] makes one
/// only from a live-session lookup the path already does, inside that path's
/// transaction. Data read without a scope comes back as a [Sealed] value that
/// only this module opens, and every exit to a person goes through
/// [Delivery]. [Aggregates] computes aggregates that only
/// [Delivery.release] opens, and [ReceiptAttribution] writes ESI call
/// receipts under the attribution fixed at dispatch admission.
/// [SessionActivity] samples a session's activity and [SessionEnd] ends one
/// exact session. [PrivacyScope.mutate] runs the caller's own writes and
/// seals their outcome for [Delivery.outcome].
library;

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:cryptography/cryptography.dart' hide Hmac;
import 'package:kaname_core/kaname_core.dart';
import 'package:kaname_esi/kaname_esi.dart'
    show EsiDecodeException, EsiInvalidArgument;
import 'package:kaname_esi_sso/kaname_esi_sso.dart' show CcpVerifiedIdentity;
import 'package:kaname_esi_vault/kaname_esi_vault.dart' show VaultResult;
import 'package:meta/meta.dart';
import 'package:serverpod/serverpod.dart';

import '../esi/sso_sessions.dart'
    show SessionKey, SsoSessions, SubjectsCurrentQuery;
import '../generated/protocol.dart'
    show
        AccessGroup,
        AccessMutation,
        AccessStatus,
        GroupAccount,
        GroupMatch,
        GroupPerson,
        GroupRole,
        GroupSessionRow,
        MemberState;
import 'catalogue.dart';
import 'fragments.dart';
import 'privacy_threshold.dart';
import 'settlement_gate.dart';

part 'aggregate.dart';
part 'assignment.dart';
part 'background.dart';
part 'character_read.dart';
part 'delivery.dart';
part 'issuance.dart';
part 'live_sessions.dart';
part 'public_delivery.dart';
part 'mutation.dart';
part 'own_read.dart';
part 'receipt_attribution.dart';
part 'sealed.dart';
part 'scoped_delivery.dart';
part 'scoped_wakes.dart';
part 'session_end.dart';

/// Marks a map that holds in-flight EVE sign-in attempts (design D2 rule 8,
/// owner item 523).
///
/// The named [attempt] type is the attempt's own class, declared in the map's
/// library; only the declaring class may write the map. Before EVE answers,
/// an attempt holds the caller's own session, account, signer and target
/// character numbers and the requested permissions, with the target's
/// identity row id, its ownership, authority, vault, linked and assignment
/// generations, assignment phase, explicit flag, policy fingerprint and EVE
/// owner hash read in the caller's own transaction. After EVE answers, it
/// also holds the proven character's verified identity and the EVE token
/// response. Attempts are keyed by the random attempt id and OAuth state, read
/// back only by the callback carrying that state or by cancel and complete
/// requests that prove the attempt's proof. Nothing in it is sent out except
/// outcomes, which may name the proven character. They are removed on
/// completion, cancellation, a failed start or expiry.
final class AttemptSlot {
  /// Marks a map whose values are of the type [attempt].
  const AttemptSlot(this.attempt);

  /// The attempt's own class.
  final Type attempt;
}

/// The parameter prefix only the scope may bind.
const _reserved = 'scope_';

/// The parameter prefix only [OwnKey.query] binds (design D14).
const _ownReserved = 'own_';

/// What one viewer may see: personal data of their own account, and org
/// records.
///
/// A scope is a value with a private constructor; only [PrivacyScopes] makes
/// one. A scoped read names a personal table only through [table] and runs
/// the SQL through [query], which binds the viewer's account itself, so a
/// query cannot keep a fragment and point it at another account.
final class PrivacyScope {
  PrivacyScope._(
    this.account,
    this.sessionId,
    Session this._session,
    Transaction this._transaction, {
    this._ownedTarget,
  });

  /// A request scope: bound to one authenticated call, it reads nothing.
  PrivacyScope._request(this.account, this.sessionId)
    : _session = null,
      _transaction = null,
      _ownedTarget = null;

  /// The viewer's account.
  final int account;

  /// The exact session the scope was made for.
  final int sessionId;

  final Session? _session;
  final Transaction? _transaction;

  /// The character the scope's lookup found on the viewer's account, if
  /// the lookup projected one (design D8, target checks before locks).
  final int? _ownedTarget;

  /// A key that reads the viewer's own account through [OwnRead] (design
  /// D14). It needs the scope's transaction, so a request scope has none.
  OwnKey readKey() {
    if (_session == null || _transaction == null) {
      throw StateError('A request scope reads nothing.');
    }
    return OwnKey._(this);
  }

  /// A mutation target on the viewer's own account.
  ///
  /// Without [character] the target is the account itself, such as its
  /// sessions. With one, the target exists only when the scope's own
  /// lookup projected that character as owned
  /// ([PrivacyScopes.resolveTargeting]); otherwise this returns `null`, the
  /// same for a foreign and a missing character, and nothing was locked.
  MutationTarget? own([int? character]) => switch (character) {
    null => OwnAccount._(account),
    final character when character == _ownedTarget => OwnCharacter._(
      account,
      character,
    ),
    _ => null,
  };

  /// The right to read live EVE data of [character], or `null` when the
  /// scope's lookup did not find it on the viewer's account.
  ///
  /// The same refusal for a foreign and a missing character, with no EVE
  /// request made (design D8, `CharacterRead`).
  CharacterRead? ownCharacter(int character) =>
      character == _ownedTarget ? CharacterRead._(account, character) : null;

  /// Runs the viewer's own write [work] on [target] and seals its outcome
  /// for [Delivery.outcome] (design D8).
  ///
  /// The run is a savepoint in the scope's transaction: [abort] rolls back
  /// only the run's writes. A foreign-key violation, at a statement or when
  /// deferred constraints settle, becomes [onForeignKeyViolation] when given.
  /// Anything else that escapes is logged under [reason] and thrown as
  /// [InternalRunFailed]. [target] is checked to be this viewer's: a
  /// [ProvenCharacter] only when its attempt started from this scope's own
  /// account and session, never a sign-in key (design D14).
  Future<Sealed<T>> mutate<T>(
    String reason,
    MutationTarget target,
    Future<RunEnd<T>> Function(Opener open) work, {
    T? onForeignKeyViolation,
  }) {
    final session = _session;
    final transaction = _transaction;
    if (session == null || transaction == null) {
      throw StateError('A request scope runs no mutation.');
    }
    final owned = switch (target) {
      OwnAccount(account: final owner) ||
      OwnCharacter(account: final owner) => owner == account,
      ProvenCharacter(_source: (:final account, :final session)) =>
        account == this.account && session == sessionId,
      ProvenCharacter(_source: null) => false,
    };
    if (!owned) throw ArgumentError.value(target, 'target', 'not own');
    return _mutation(
      session,
      transaction,
      reason,
      work,
      onForeignKeyViolation: onForeignKeyViolation,
    );
  }

  /// Whether this viewer may see [dataClass] data of [owner].
  ///
  /// Without a sharing policy only the viewer's own account is allowed (C1).
  /// [DataClass.ownOnly] classes stay own-only whatever a later policy says.
  bool allows(DataClass dataClass, int owner) => owner == account;

  /// The owner-filtered subquery that reads [table] for this viewer.
  ///
  /// SQL that holds it runs only through [query]: the fragment binds
  /// `@scope_account`, which only [query] supplies.
  String table(PersonalTable table) => personalFragment(table);

  /// Runs [sql] with [parameters] in [transaction], binding `scope_account`
  /// to this viewer's [account].
  ///
  /// Throws an [ArgumentError] when a parameter name starts with `scope_`,
  /// and a [StateError] when [transaction] is not the one the scope was made
  /// in, or the scope is a request scope (see [PrivacyScopes.ofRequest]).
  /// Neither runs the statement.
  Future<DatabaseResult> query(
    Session session,
    String sql, {
    Map<String, Object?> parameters = const {},
    required Transaction transaction,
  }) async {
    for (final name in parameters.keys) {
      if (name.startsWith(_reserved) || name.startsWith(_ownReserved)) {
        throw ArgumentError.value(name, 'parameters', 'reserved for the scope');
      }
    }
    if (_transaction == null || !identical(transaction, _transaction)) {
      throw StateError(
        'A privacy scope reads only in the transaction it was made in.',
      );
    }
    return session.db.unsafeQuery(
      sql,
      parameters: QueryParameters.named({
        ...parameters,
        '${_reserved}account': account,
      }),
      transaction: transaction,
    );
  }
}

/// What authentication's live lookup found: the viewer, and whether the
/// session's activity bucket is due for a sample.
typedef LiveAuthentication = ({LiveViewer viewer, bool activityDue});

/// Makes privacy scopes.
///
/// C2: A scope is made only from a lookup the path already does, inside its
/// transaction, and is never cached across reads.
///
/// Each path keeps its existing live-session lookup (design D6); this module
/// runs it with an [Opener] for the path's own transaction and opens the
/// result as the scope. No path gains a lookup, and nothing here keeps a
/// scope after the call returns.
///
/// A saved audience is not permission. The sharing policy stores who may see
/// each kind of data, but no scope reads it: every viewer sees only their own
/// account until `member-consent` adds the member's own yes (sharing-policies
/// design D7).
abstract final class PrivacyScopes {
  /// Runs [lookup] in [transaction] and makes the scope it found, or returns
  /// `null` when it found no live session.
  ///
  /// The [Opener] that [lookup] receives works only until [lookup] ends. The
  /// scope reads only in [transaction]. An error from [lookup] propagates to
  /// the caller, which keeps its existing mapping of it.
  static Future<PrivacyScope?> resolve(
    Session session,
    Transaction transaction,
    Future<LiveViewer?> Function(Opener open) lookup,
  ) async {
    final open = Opener._(session, transaction);
    try {
      return switch (LiveSessions._ofLookup(await lookup(open), transaction)) {
        LiveViewer(:final account, session: final id) => PrivacyScope._(
          account,
          id,
          session,
          transaction,
        ),
        null => null,
      };
    } finally {
      open._close();
    }
  }

  /// Like [resolve], for a route that writes to a character the caller
  /// names: [lookup] also projects whether [character] is on the viewer's
  /// account, as a column of the same live-session statement, never a
  /// filter (design D8, target checks before locks).
  ///
  /// The scope's [PrivacyScope.own] then gives the character as a target
  /// only when it was owned, so a foreign and a missing character get the
  /// same refusal before any character lock is taken.
  static Future<PrivacyScope?> resolveTargeting(
    Session session,
    Transaction transaction,
    int character,
    Future<({LiveViewer viewer, bool targetOwned})?> Function(Opener open)
    lookup,
  ) async => (await resolveWithFacts<Object?>(
    session,
    transaction,
    character,
    (open) async => switch (await lookup(open)) {
      (:final viewer, :final targetOwned) => (
        viewer: viewer,
        targetOwned: targetOwned,
        facts: null,
      ),
      null => null,
    },
  ))?.scope;

  /// Like [resolveTargeting], and hands back the [F] the same statement
  /// read about the viewer's own live row, such as the signing character or
  /// the exclusion flag.
  ///
  /// The facts belong to the viewer's own session; they never describe
  /// another account. A lookup that names no [character] gives no target.
  static Future<({PrivacyScope scope, F facts})?> resolveWithFacts<F>(
    Session session,
    Transaction transaction,
    int? character,
    Future<({LiveViewer viewer, bool targetOwned, F facts})?> Function(
      Opener open,
    )
    lookup,
  ) async {
    final open = Opener._(session, transaction);
    try {
      final found = await lookup(open);
      LiveSessions._ofLookup(found?.viewer, transaction);
      return switch (found) {
        (
          viewer: LiveViewer(:final account, session: final id),
          :final targetOwned,
          :final facts,
        ) =>
          (
            scope: PrivacyScope._(
              account,
              id,
              session,
              transaction,
              ownedTarget: targetOwned ? character : null,
            ),
            facts: facts,
          ),
        null => null,
      };
    } finally {
      open._close();
    }
  }

  /// Runs a write on a [ProvenCharacter] in a transaction of its own and
  /// seals its outcome for [Delivery.outcome] (design D8, link outcomes
  /// after fresh proof).
  ///
  /// [work] gets [target] back as its only proven key (design D14). The
  /// caller's live session is checked inside [work] under today's locks. A foreign-key violation, at a statement or at commit, becomes
  /// [onForeignKeyViolation]; anything else that escapes is logged under
  /// [reason] and thrown as [InternalRunFailed].
  ///
  /// [source] is the live viewer this request's fresh lookup found for the
  /// session the proof's attempt started from. A sign-in key, a key whose
  /// attempt started from another session, or a viewer another request
  /// found throws an [ArgumentError] before any work.
  static Future<Sealed<T>> mutateProven<T>(
    Session session,
    String reason,
    ProvenCharacter target,
    LiveViewer source,
    Future<RunEnd<T>> Function(Opener open, ProvenCharacter proven) work, {
    T? onForeignKeyViolation,
  }) {
    final expected = target._source;
    if (expected == null ||
        source._request != null && !identical(source._request, session) ||
        source.account != expected.account ||
        source.session != expected.session) {
      throw ArgumentError.value(target, 'target', 'another attempt');
    }
    return _mutation(
      session,
      null,
      reason,
      (open) => work(open, target),
      onForeignKeyViolation: onForeignKeyViolation,
    );
  }

  /// Runs [body] in a transaction that publishes its mutations' wake-ups
  /// after it commits.
  ///
  /// For a path that makes its scope and runs [PrivacyScope.mutate] in one
  /// transaction. Each such mutation is a savepoint: its wake-ups count once
  /// the savepoint is released, and an [abort] or a fault drops them. [body]
  /// gets no [Opener], so it reads personal data only through a scope. A
  /// commit whose outcome is unknown publishes nothing and gates the affected
  /// streams. Errors propagate as from a plain transaction.
  static Future<T> transaction<T>(
    Session session,
    Future<T> Function(Transaction transaction) body,
  ) => _committed(session, (transaction, wakes) {
    _openWakes[transaction] = wakes;
    return body(transaction);
  });

  /// The right to refresh the token of [character] for the vault.
  ///
  /// Only inside a vault operation an admitted read opened for [character]
  /// ([CharacterRead.vault]); anywhere else it throws a [StateError]. The
  /// vault authorization pins the character and its generation, and the
  /// refresh checks both again.
  static CharacterRead refreshOf(int character) {
    return CharacterRead._refresh(
      character,
      CharacterRead._admitted(character),
    );
  }

  static final _requests = Expando<PrivacyScope>();

  /// Runs authentication's live [lookup] in its own transaction and binds
  /// the scope it found to [session].
  ///
  /// This is the request's privacy entry point (design D6, roster labels).
  /// The result is an admission about the caller's own standing: the
  /// account and session the call signed with, and whether activity is due.
  /// Only a [MethodCallSession] gets a request scope, which
  /// [ofRequest] returns without a database call; stream and web sessions
  /// get none. An error from [lookup] propagates.
  static Future<LiveAuthentication?> authenticate(
    Session session,
    Future<LiveAuthentication?> Function(Opener open) lookup,
  ) async {
    final found = await session.db.transaction((transaction) async {
      final open = Opener._(session, transaction);
      try {
        final found = await lookup(open);
        LiveSessions._ofLookup(found?.viewer, transaction);
        return found;
      } finally {
        open._close();
      }
    });
    if (found != null && session is MethodCallSession) {
      final LiveViewer(:account, session: id) = found.viewer;
      _requests[session] = PrivacyScope._request(account, id);
    }
    return found;
  }

  /// The scope authentication bound to this exact method call, or `null`
  /// when it bound none.
  ///
  /// The scope names the account and session only; it reads nothing, so a
  /// path that needs rows makes its own scope inside its transaction.
  static PrivacyScope? ofRequest(Session session) => _requests[session];
}

/// Admission decisions about the caller's own standing (design D8): the
/// capability gate and the session reservation.
abstract final class Admission {
  /// Runs [decision] in [transaction], or in a transaction of its own when
  /// [transaction] is `null`, with an [Opener], and returns what it decided.
  ///
  /// The decision is about the caller's own standing: a grant list, a member
  /// rank or whether the exact session is live. An error propagates, so the
  /// caller keeps its existing mapping of it. A transaction of its own
  /// commits when [decision] returns, so an expired session it deleted stays
  /// deleted before the caller reports the denial.
  static Future<T> decide<T>(
    Session session,
    Transaction? transaction,
    Future<T> Function(Opener open) decision, {
    TransactionSettings? settings,
  }) async {
    Future<T> within(Transaction tx) async {
      final open = Opener._(session, tx);
      try {
        return await decision(open);
      } finally {
        open._close();
      }
    }

    return transaction == null
        ? session.db.transaction(within, settings: settings)
        : within(transaction);
  }
}

/// Samples a session's activity, best effort (design D8, session activity).
abstract final class SessionActivity {
  /// Runs [update] in its own transaction.
  ///
  /// It returns nothing. A failure is logged with its exception type only
  /// and never changes authentication or the operation's result.
  static Future<void> sample(
    Session session,
    Future<void> Function(Opener open) update,
  ) async {
    try {
      await session.db.transaction((transaction) async {
        final open = Opener._(session, transaction);
        try {
          await update(open);
        } finally {
          open._close();
        }
      });
    } on Exception catch (error) {
      session.log(
        'esi-sso: session activity sample failed (${error.runtimeType})',
        level: LogLevel.warning,
      );
    }
  }
}

/// The capability a privacy entry point passes to its callback: the
/// session and transaction to read in, and the right to open [Sealed]
/// values.
///
/// An opener works only while its callback runs; afterwards every member
/// throws a [StateError]. It appears only as a parameter type: never store
/// one in a field, a variable or a return value (design D2 rule 7).
final class Opener {
  Opener._(this._session, Transaction this._transaction);

  /// The opener of a background run: it holds no transaction, and every
  /// store step opens its own through [step].
  Opener._background(this._session) : _transaction = null;

  /// An opener over [session] and [transaction] for a test that calls an
  /// internal that takes one.
  ///
  /// Production code never makes one: the bypass check fails every use of
  /// this constructor under `lib/` and `bin/`.
  @visibleForTesting
  Opener.forTest(this._session, Transaction this._transaction);

  final Session _session;
  final Transaction? _transaction;
  bool _closed = false;
  bool _wrote = false;
  List<Future<void> Function()>? _afterCommit;
  List<ScopedMessage>? _wakes;
  IssuedCredential? _issued;

  /// Issues [credential] to the request that started this run (design D11).
  ///
  /// It goes out only after the run's transaction commits, through
  /// [Delivery.issued] with the session of that request. A run that aborts or
  /// faults issues nothing. Throws a [StateError] when the run already issued
  /// one.
  void issue(IssuedCredential credential) {
    _check();
    if (_issued != null) throw StateError('A run issues one credential.');
    _issued = credential;
  }

  /// Queues [message] to be published only after the run's transaction
  /// commits (design D2 rule 9).
  ///
  /// It is never published for a run that aborts or fails, and never for a
  /// commit whose outcome is unknown. Only a run with a commit to follow can
  /// queue one: [PrivacyScopes.mutateProven], [Issuance.run],
  /// [CharacterRead.write], [SessionEnd], and a [PrivacyScope.mutate] inside
  /// [PrivacyScopes.transaction]. It also needs a [ScopedWakes] installed for
  /// the server; elsewhere this throws a [StateError].
  void wakeAfterCommit(ScopedMessage message) {
    _check();
    final wakes = _wakes;
    if (wakes == null) {
      throw StateError('This run has no commit of its own to follow.');
    }
    if (ScopedWakes.of(_session) == null) {
      throw StateError('No scoped wake-up publisher is installed.');
    }
    wakes.add(message);
  }

  /// Wakes every scoped stream of [account], because this run deleted at
  /// least one of its live sessions (sharing-policies design D8).
  ///
  /// C4: Every path that deletes a live session calls this in the same run.
  ///
  /// It queues one wake-up for each [DataClass], as [wakeAfterCommit] does,
  /// and each stream then checks its own session, so only the ended ones
  /// close. A server without a [ScopedWakes] serves no scoped stream, so this
  /// does nothing there. A run with no commit to follow throws a
  /// [StateError].
  void sessionsEnded(int account) {
    _check();
    if (ScopedWakes.of(_session) == null) return;
    for (final dataClass in DataClass.values) {
      wakeAfterCommit(ScopedMessage(dataClass, account));
    }
  }

  /// Registers a private action that runs only after the run's transaction
  /// commits (design D8, work after commit).
  ///
  /// It never runs on an abort or a fault, and its failure is logged and
  /// changes nothing the run decided. Only a run that owns its transaction
  /// ([PrivacyScopes.mutateProven]) can register one; elsewhere this throws a
  /// [StateError].
  void afterCommit(Future<void> Function() action) {
    _check();
    final actions = _afterCommit;
    if (actions == null) {
      throw StateError('This run has no commit of its own to follow.');
    }
    actions.add(action);
  }

  /// Marks that the run begins writing.
  ///
  /// A fault after this mark is [InternalRunFailed.afterWrite], so the path
  /// answers "not confirmed" rather than "unavailable".
  void beginWrite() {
    _check();
    _wrote = true;
  }

  /// The session the entry point runs in.
  Session get session {
    _check();
    return _session;
  }

  /// The transaction the entry point runs in.
  ///
  /// A background run holds none: it throws a [StateError], and each store
  /// step opens its own through [step].
  Transaction get transaction {
    _check();
    return _transaction ??
        (throw StateError('A background run holds no transaction.'));
  }

  /// Runs [body] in a short transaction of its own, with an opener for it.
  ///
  /// Only a background run ([Internal.run]) steps; an opener that holds a
  /// transaction throws a [StateError]. The inner opener works only until
  /// [body] ends, and [body] makes no EVE call a caller would wait on while
  /// the transaction is open.
  Future<T> step<T>(Future<T> Function(Opener step) body) async {
    _check();
    if (_transaction != null) {
      throw StateError('This opener already holds a transaction.');
    }
    return _session.db.transaction((transaction) async {
      final inner = Opener._(_session, transaction);
      try {
        return await body(inner);
      } finally {
        _wrote = _wrote || inner._wrote;
        inner._close();
      }
    });
  }

  /// Opens [sealed] inside this callback.
  ///
  /// An [OwnRead] result opens only in the request whose session ran the
  /// read (design D14); any other throws a [StateError].
  T call<T>(Sealed<T> sealed) {
    _check();
    if (sealed._ownRead && !identical(sealed._recipient, _session)) {
      throw StateError('An own-account read opens only for its request.');
    }
    return sealed._value;
  }

  void _check() {
    if (_closed) throw StateError('An opener works only inside its callback.');
  }

  void _close() => _closed = true;
}
