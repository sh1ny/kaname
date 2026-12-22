part of 'privacy_scope.dart';

/// The scoped topic the tests publish on.
///
/// No endpoint serves it: this change adds no client stream on a scoped topic
/// (design S5, C10). It exists so the delivery, the post-commit publishing
/// and the settlement gate run against the real bus and database.
const scopedTestTopic = Topic<ScopedMessage>(
  name: 'privacy.scoped_test',
  version: 1,
  visibility: TopicVisibility.scoped,
);

/// A character a scoped result contains, with the ownership generation and
/// the membership revision the read saw.
///
/// [membership] changes whenever the character joins or leaves an account, so
/// a character that left and came back is not the one the read saw.
/// [requireUnblocked] records whether the read needed the character to be
/// unblocked, as the call-log read does. The roster and saved-access reads
/// list blocked linked characters on purpose, so they leave it `false`; the
/// send-time check applies only the recorded rule. A result lists a
/// character once.
typedef ScopedSubject = ({
  int character,
  int generation,
  int membership,
  bool requireUnblocked,
});

/// What a scoped read returns: the [value] to send and the [subjects] it
/// contains.
final class ScopedRead<T> {
  /// Creates the result of one read.
  const ScopedRead(this.value, this.subjects);

  /// The value the stream sends if the send-time check passes.
  final T value;

  /// Every character [value] holds personal data of.
  final List<ScopedSubject> subjects;
}

/// Reads for one delivery, through the [scope] made for it in [transaction].
typedef ScopedReader<T> = Future<ScopedRead<T>> Function(
  PrivacyScope scope,
  Session session,
  Transaction transaction,
);

/// Whether a scoped stream was admitted.
sealed class ScopedAdmission<T> {
  const ScopedAdmission();
}

/// The stream is open; its first delivery starts when it is listened to.
final class ScopedAdmitted<T> extends ScopedAdmission<T> {
  /// Creates the outcome.
  const ScopedAdmitted(this.stream);

  /// The values the viewer may see, one per delivery that passed its checks.
  final Stream<T> stream;
}

/// The stream was refused and nothing was subscribed.
final class ScopedRefused<T> extends ScopedAdmission<T> {
  /// Creates the outcome with [reason].
  const ScopedRefused(this.reason);

  /// Why, for the server log.
  final String reason;
}

/// Event barriers for tests: each runs at one point of a delivery, and the
/// delivery waits for it.
@visibleForTesting
final class ScopedDeliveryHooks {
  /// Creates the hooks; each defaults to none.
  ScopedDeliveryHooks({
    this.afterRead,
    this.afterLocks,
    this.afterChecked,
    this.afterSent,
    this.wakeProcessed,
    this.runEnded,
    this.checkBudget,
  });

  /// Replaces the send-time check's 10 s statement budget, such as
  /// `'50ms'`; the read keeps its own.
  final String? checkBudget;

  /// Runs when a read has finished and no wake-up is pending, before the
  /// send-time check starts.
  Future<void> Function()? afterRead;

  /// Runs while the send-time check holds the account and session locks,
  /// before it reads anything.
  Future<void> Function(Transaction transaction)? afterLocks;

  /// Runs while the send-time check holds both locks and has found the
  /// session live and every subject current, before the hand-off.
  Future<void> Function(Transaction transaction)? afterChecked;

  /// Runs after the hand-off, while the send-time check still holds both
  /// locks and has not committed.
  Future<void> Function(Transaction transaction)? afterSent;

  /// Runs once the stream has processed an allowed wake-up (its pending bit
  /// is set), not merely after the publish call returned.
  void Function(ScopedMessage message)? wakeProcessed;

  /// Runs when the stream has no delivery in flight and none pending, or
  /// has closed.
  void Function()? runEnded;
}

enum _Verdict { sent, stale, superseded, gone }

/// One scoped client stream of one viewer and data class (design D4).
///
/// C9: A scoped stream runs one delivery at a time with one pending bit, and
/// only while it has a listener that is not paused: wake-ups meanwhile only
/// set the bit, so the stream reads once on listen or resume. It
/// discards a read that a later message interrupted, reads again after every
/// committed change, is woken only by messages published after commit, sends
/// nothing after it closed, and removes its bus listener on close or cancel.
/// Before every send it takes the viewer's account row `FOR SHARE`, then the
/// exact session row `FOR UPDATE`, in that order, and in a fresh
/// read-committed statement after both are granted checks the session and
/// re-verifies every subject in the result; it sends nothing the viewer lost
/// the right to after the read began. An expired session found there is
/// deleted and committed before the stream closes. A failed publication or an
/// unconfirmed commit closes the affected streams, and an unconfirmed commit
/// gates new streams for that account and class until every transaction older
/// than its watermark has settled; the gate closes synchronously before any
/// database work, and its watermark is a transaction id the gate assigns
/// itself. After a restart, all scoped admission is gated until the
/// transactions in flight at boot have settled. An older read may go out just
/// before a newer one when a wake-up arrives late (D12, the owner's
/// qualification of ADR 0014).
///
/// This is the only code that subscribes to a scoped topic. A message names
/// a class and an account and never carries data; every message that passes
/// the viewer's delivery scope sets the pending bit and causes a fresh read,
/// never a resend of a held value.
final class ScopedDelivery<T> implements GatedStream {
  ScopedDelivery._({
    required this.dataClass,
    required this._viewer,
    required this._session,
    required this._sessions,
    required this._reader,
    required this._log,
    required this._hooks,
  });

  /// Admits a stream of [dataClass] data for [viewer], whose live session the
  /// caller's own authentication found.
  ///
  /// The stream subscribes to [topic] on [bus] before its first read, so no
  /// message falls between the two. It is refused, and subscribes to
  /// nothing, when [gate] has the account's class gated (an unconfirmed
  /// commit, or boot settlement) or the topic resolves no delivery scope.
  /// [reader] reads for each delivery through a scope made again for it.
  /// Reasons for closing, such as "no longer allowed", go to [log].
  static ScopedAdmission<T> admit<T>({
    required Session session,
    required SsoSessions sessions,
    required RealtimeBus bus,
    required Topic<ScopedMessage> topic,
    required SettlementGate gate,
    required DataClass dataClass,
    required LiveViewer viewer,
    required ScopedReader<T> reader,
    required void Function(String message) log,
    @visibleForTesting ScopedDeliveryHooks? hooks,
  }) {
    final delivery = ScopedDelivery<T>._(
      dataClass: dataClass,
      viewer: viewer,
      session: session,
      sessions: sessions,
      reader: reader,
      log: log,
      hooks: hooks,
    );
    final resolved = resolveDeliveryScope(
      topic,
      privacy: _WakeScope(
        PrivacyScope._request(viewer.account, viewer.session),
        dataClass,
      ),
    );
    final DeliveryScope<ScopedMessage> wakeScope;
    switch (resolved) {
      case DeliveryScopeRefused(:final reason):
        return ScopedRefused(reason);
      case DeliveryScopeAccepted(:final scope):
        wakeScope = scope;
    }
    // Registration and subscription share one synchronous step, so a gate
    // closing in between cannot be missed.
    final registration = gate.admit((viewer.account, dataClass), delivery);
    if (registration == null) {
      return const ScopedRefused('scoped streams are settling');
    }
    delivery
      .._gate = gate
      .._registration = registration
      .._wakeScope = wakeScope
      .._subscription = bus.subscribe(topic).listen(delivery._onMessage);
    delivery._controller = StreamController<T>(
      sync: true,
      onListen: delivery._resume,
      onResume: delivery._resume,
      onCancel: () => delivery._close('cancelled', log: false),
    );
    delivery._pending = true;
    return ScopedAdmitted(delivery._controller.stream);
  }

  /// The class of data the stream reads.
  final DataClass dataClass;

  final LiveViewer _viewer;
  final Session _session;
  final SsoSessions _sessions;
  final ScopedReader<T> _reader;
  final void Function(String) _log;
  final ScopedDeliveryHooks? _hooks;

  late final SettlementGate _gate;
  late final GateRegistration _registration;
  late final DeliveryScope<ScopedMessage> _wakeScope;
  late final StreamSubscription<ScopedMessage> _subscription;
  late final StreamController<T> _controller;
  bool _open = true;
  bool _pending = false;
  bool _inFlight = false;

  /// Whether the stream is still open.
  bool get isOpen => _open;

  @override
  void lose(StreamLoss loss) => _close(loss.reason);

  /// Whether a listener wants values now.
  bool get _demand => _controller.hasListener && !_controller.isPaused;

  /// Whether the delivery in flight must stop before it sends. Without
  /// demand the read is dropped and the pending bit makes the next listen or
  /// resume read again, so nothing is buffered.
  bool get _superseded {
    if (!_demand) _pending = true;
    return !_open || _pending;
  }

  void _resume() {
    if (_open && _pending && !_inFlight) unawaited(_run());
  }

  void _onMessage(ScopedMessage message) {
    if (!_open || !_wakeScope.passes(message)) return;
    _pending = true;
    _hooks?.wakeProcessed?.call(message);
    if (!_inFlight && _demand) unawaited(_run());
  }

  void _close(String reason, {bool log = true}) {
    if (!_open) return;
    _open = false;
    unawaited(_subscription.cancel());
    _gate.release(_registration);
    if (log) _log('scoped stream closed: $reason');
    unawaited(_controller.close());
  }

  Future<void> _run() async {
    _inFlight = true;
    try {
      while (_open && _pending && _demand) {
        _pending = false;
        await _deliver();
      }
    } finally {
      _inFlight = false;
      _hooks?.runEnded?.call();
    }
  }

  /// One delivery: scope, read, send-time check, send.
  Future<void> _deliver() async {
    final ScopedRead<T>? read;
    try {
      read = await _session.db.transaction((transaction) async {
        await _budget(transaction);
        final scope = await PrivacyScopes.resolve(_session, transaction, (
          open,
        ) async {
          final live = await _sessions.viewerById(open, _viewer);
          return live?.live;
        });
        if (scope == null) return null;
        return _reader(scope, _session, transaction);
      });
    } on Object catch (error) {
      _fail('read', error);
      return;
    }
    if (!_open) return;
    if (read == null) {
      // The lookup's transaction committed, so an expiry deletion it made is
      // durable before the stream reports the loss.
      _close('no longer allowed');
      return;
    }
    if (_superseded) return;
    await _hooks?.afterRead?.call();
    if (_superseded) return;
    final _Verdict verdict;
    try {
      verdict = await _session.db.transaction((transaction) async {
        await _budget(transaction, check: true);
        return _checkAndSend(read!, transaction);
      });
    } on Object catch (error) {
      _fail('send-time check', error);
      return;
    }
    switch (verdict) {
      case _Verdict.sent || _Verdict.superseded:
        break;
      case _Verdict.stale:
        _pending = true;
      case _Verdict.gone:
        _close('no longer allowed');
    }
  }

  /// The stream's statement budget (design, performance budget), set before
  /// each of its transactions' first query, lock waits included.
  Future<void> _budget(Transaction transaction, {bool check = false}) {
    final budget = (check ? _hooks?.checkBudget : null) ?? '10s';
    return _session.db.unsafeExecute(
      "SET LOCAL statement_timeout = '$budget'",
      transaction: transaction,
    );
  }

  Future<_Verdict> _checkAndSend(
    ScopedRead<T> read,
    Transaction transaction,
  ) async {
    final account = _viewer.account;
    final accounts = await _session.db.unsafeQuery(
      'SELECT "id" FROM ${PersonalTable.memberAccount.sqlName} '
      'WHERE "id" = @account::bigint FOR SHARE',
      parameters: QueryParameters.named({'account': account}),
      transaction: transaction,
    );
    if (accounts.isEmpty) return _Verdict.gone;
    final open = Opener._(_session, transaction);
    try {
      return await _checkLocked(read, transaction, open);
    } finally {
      open._close();
    }
  }

  Future<_Verdict> _checkLocked(
    ScopedRead<T> read,
    Transaction transaction,
    Opener open,
  ) async {
    if (!await SsoSessions.lockSession(open, _viewer.session)) {
      return _Verdict.gone;
    }
    await _hooks?.afterLocks?.call(transaction);
    // A new statement after both locks, at read committed: it sees every
    // change a writer it waited for committed. An expired session is deleted
    // here and the delete commits with this transaction.
    // One statement checks the live session and every subject, so the
    // session can't expire between the two checks.
    final checked = await _sessions.readExactProjection(
      open,
      _viewer,
      query: SubjectsCurrentQuery(read.subjects),
    );
    if (checked == null) return _Verdict.gone;
    if (!checked.value) return _Verdict.stale;
    await _hooks?.afterChecked?.call(transaction);
    if (_superseded) return _Verdict.superseded;
    _controller.add(read.value);
    await _hooks?.afterSent?.call(transaction);
    return _Verdict.sent;
  }

  void _fail(String step, Object error) {
    _log('scoped stream $step failed (${error.runtimeType})');
    _close('unavailable');
  }
}

/// The delivery scope of one viewer's wake-ups: the viewer's own account and
/// the stream's class only.
final class _WakeScope implements DeliveryScope<ScopedMessage> {
  const _WakeScope(this._scope, this._dataClass);

  final PrivacyScope _scope;
  final DataClass _dataClass;

  @override
  bool passes(ScopedMessage message) =>
      message.dataClass == _dataClass &&
      _scope.allows(message.dataClass, message.account);
}
