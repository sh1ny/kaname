part of 'account.dart';

/// UTC clock for validating the saved approval window after a process exit.
final nativeClockProvider = Provider<DateTime Function()>((_) => DateTime.now);

/// One listener per process. Retired browser tabs share its original deadline.
final desktopListenerProvider = Provider<DesktopListener?>((ref) {
  final listener = desktopListener();
  ref.onDispose(() => listener?.close().ignore());
  return listener;
});

/// Launch in the system browser, never in the app's web view.
final nativeLauncherProvider = Provider<Future<bool> Function(Uri)>(
  (_) =>
      (url) => launchUrl(url, mode: LaunchMode.externalApplication),
);

/// The connected native flow outlives the initiating route.
final nativeFlowProvider = NotifierProvider<NativeFlow, NativeView?>(
  NativeFlow.new,
);

/// Steps with distinct actions and keyboard rules.
enum NativeStep {
  starting,
  reserving,
  waiting,
  launchFailed,
  bindFailed,
  timeout,
  unsupported,
  busy,
  offline,
  checking,
  explain,
  enter,
  empty,
  incorrect,
  spent,
  retryConfirmation,
  storageRetry,
  unconfirmed,
  cancelled,
  refused,
  eveDown,
  confirmed,
  granted,
  reloaded,
  lostActor,
  foreign,
  endedWait,
  reloadFailed,
  recoveredRefusal,
}

(NativeStep, NativeDesktopResult)? _nativeRefusal(NativeDecision? decision) =>
    switch (decision) {
      NativeDecision.cancelled => (
        NativeStep.cancelled,
        NativeDesktopResult.cancelled,
      ),
      NativeDecision.refused => (
        NativeStep.refused,
        NativeDesktopResult.refused,
      ),
      NativeDecision.unavailable => (
        NativeStep.eveDown,
        NativeDesktopResult.unavailable,
      ),
      NativeDecision.busy => (NativeStep.busy, NativeDesktopResult.unavailable),
      _ => null,
    };

/// Only presentation data crosses into the widget tree.
final class NativeView {
  /// A fresh roster, not the response to a second write, settled an Add.
  const NativeView.reloadedLink()
    : this._(NativeStep.reloaded, NativeAction.link, null, false);
  const NativeView._(
    this.step,
    this.action,
    this.name,
    this.phone, {
    this.reopened = false,
    this.obsolete = false,
    this.destination,
    this.refusal,
  });

  /// Authenticated refusal when no initiating permission sheet survived.
  final ApprovalResult? refusal;

  /// A validated local route from a saved attempt. Never from a link.
  final String? destination;

  /// The current decision, not a credential or browser address.
  final NativeStep step;

  /// Identifies the action the pilot started.
  final NativeAction action;

  /// Character selected before leaving the app.
  final String? name;

  /// The operating system, independent of the current window size.
  final bool phone;

  /// The same URL opened a second time.
  final bool reopened;

  /// A stale phone link did not replace the current wait.
  final bool obsolete;

  /// Start errors leave the signed-out controls in place.
  bool get inline =>
      step == NativeStep.granted ||
      step == NativeStep.foreign ||
      step == NativeStep.endedWait ||
      step == NativeStep.lostActor ||
      step == NativeStep.confirmed ||
      step == NativeStep.cancelled ||
      step == NativeStep.refused ||
      step == NativeStep.eveDown ||
      step == NativeStep.unconfirmed ||
      step == NativeStep.busy ||
      step == NativeStep.offline ||
      step == NativeStep.unsupported && action == NativeAction.signIn;
}

typedef _Intent = ({
  NativeAction action,
  String? name,
  PermissionTarget? target,
  String destination,
  ConnectedSession? actor,
  int membership,
  Uri base,
  bool Function()? current,
  Future<AccessResult> Function(ApprovalResult?)? settle,
});

final class _Wait {
  _Wait(
    this.intent,
    this.native,
    this.transport,
    this.typed, {
    this.recovered = false,
  });
  final bool recovered;
  final bool typed;
  final _Intent intent;
  final NativeInstallation? native;
  final http.Client Function() transport;
  bool get phone => native?.phone ?? false;
  DesktopListener? listener;
  SlotEntry? saved;
  ConnectedAttempt? attempt;
  Timer? expiry;
  bool submitting = false;
  bool launching = false;
  bool released = false;
  final receipt = NativeReceipt();
  String? answer;
  late DateTime deadline;
  SlotFence? claim;
  bool uncertain = false;
}

final class _StorageUnavailable implements Exception {
  const _StorageUnavailable();
}

SlotEntry _recoverySlot(SessionJournal store, SessionSlot key) {
  try {
    return store.slot(key);
  } on Object {
    throw const _StorageUnavailable();
  }
}

/// Holds one revocable capability for all four native browser actions.
final class NativeFlow extends Notifier<NativeView?> {
  _Wait? _active;
  final _tails = <Uri, Future<void>>{};
  PhoneReturnInbox? _pendingInbox;
  Future<void> Function()? _retryRead;
  SlotEntry? _reading;
  String? _handled;
  int _revision = 0;
  static const _window = Duration(minutes: 5);
  static const _call = Duration(seconds: 10);
  @override
  NativeView? build() {
    ref.listen(serverTargetProvider, (_, _) {
      _revision++;
      _drop();
    });
    ref.listen(membershipEpochProvider, (_, _) => _invalidate());
    ref.listen(
      accountProvider.select((s) => s.connected?.credential),
      (_, _) => _invalidate(),
    );
    final native = ref.read(nativeInstallationProvider);
    if (native != null && native.phone) {
      final inbox = PhoneReturnInbox((answer) => unawaited(receive(answer)));
      ref.onDispose(inbox.close);
      _pendingInbox = inbox;
      void ready(AccountState value) {
        if (_pendingInbox == null ||
            _retryRead != null ||
            value is! AccountIdle ||
            value.check == NativeCheck.checking ||
            value.check == NativeCheck.blocked ||
            value.check == NativeCheck.unreachable) {
          return;
        }
        if (value.check == NativeCheck.locked) {
          // Leave cold launches with the OS until Try again can recover the
          // proof. An empty slot has no proof, so foreign links can drain.
          try {
            if (native.store?.slot(SessionSlot.attempt).state !=
                SlotState.empty) {
              return;
            }
          } on Object {
            return;
          }
        }
        final version = _revision;
        final membership = ref.read(membershipEpochProvider);
        bool current() =>
            ref.mounted &&
            version == _revision &&
            membership == ref.read(membershipEpochProvider) &&
            ref.read(accountProvider).connected?.credential ==
                value.connected?.credential;
        Future<void> recover() async {
          _pendingInbox = null;
          _retryRead = null;
          if (!ref.mounted) return;
          try {
            if (current()) await _recoverPhone(native, value, version);
          } on _StorageUnavailable {
            if (current()) {
              _pendingInbox = inbox;
              _retryRead = recover;
              _phoneNotice(NativeStep.storageRetry);
              return;
            }
          }
          _reading = null;
          if (ref.mounted) await inbox.start();
        }

        _pendingInbox = null;
        unawaited(Future.microtask(recover));
      }

      ref.listen(accountProvider, (_, next) => ready(next));
      ready(ref.read(accountProvider));
    }
    ref.onDispose(() {
      _active?.expiry?.cancel();
      _active = null;
    });
    return null;
  }

  void _phoneNotice(
    NativeStep step, {
    NativeAction action = NativeAction.signIn,
  }) {
    state = NativeView._(step, action, null, true);
  }

  Future<void> _recoverPhone(
    NativeInstallation native,
    AccountIdle initial,
    int revision,
  ) async {
    final server = ref.read(serverTargetProvider);
    final store = native.store;
    if (server is! ConfiguredServer ||
        server.uri.scheme != 'https' ||
        store == null) {
      return;
    }
    const key = SessionSlot.attempt;
    final base = server.uri;
    final actor = initial.connected;
    bool current() =>
        ref.mounted &&
        revision == _revision &&
        _active == null &&
        ref.read(accountProvider).connected?.credential == actor?.credential;
    final slot = _recoverySlot(store, key);
    if (slot.state == SlotState.empty ||
        (_reading != null && slot != _reading)) {
      return;
    }
    _reading = slot;
    final SavedEntry? value;
    try {
      value = await store
          .restore(
            key,
            base,
            state: slot.state == SlotState.submitted
                ? SlotState.submitted
                : SlotState.eligible,
          )
          .timeout(storageDeadline);
      await native.changing;
    } on FormatException {
      if (current()) {
        store.retire(key, slot).ignore();
        _phoneNotice(NativeStep.endedWait);
      }
      return;
    } on Object {
      throw const _StorageUnavailable();
    }
    if (!current()) return;
    if (value is! SavedApproval) {
      if (slot.state == SlotState.suspended) {
        _phoneNotice(NativeStep.unconfirmed);
      } else if (slot.state != SlotState.empty) {
        _phoneNotice(NativeStep.endedWait);
      }
      return;
    }
    if (_recoverySlot(store, key) != slot) return;
    final write = value.action != NativeAction.signIn;
    final submitted = slot.state == SlotState.submitted;
    final saved = value;
    void finish(NativeStep step) {
      _handled = saved.id;
      store.retire(key, slot, completedId: saved.id).ignore();
      _phoneNotice(step, action: saved.action);
    }

    if (write) {
      final session = _recoverySlot(store, SessionSlot.session);
      if (actor == null ||
          session.state != SlotState.eligible ||
          session.generation != value.sessionGeneration ||
          ref.read(accountProvider.notifier)._sessionSlot != session) {
        finish(NativeStep.lostActor);
        return;
      }
    } else if (actor != null) {
      finish(NativeStep.endedWait);
      return;
    }
    final now = ref.read(nativeClockProvider)().toUtc();
    if (!submitted &&
        (now.isBefore(value.started) || !now.isBefore(value.deadline))) {
      finish(NativeStep.endedWait);
      return;
    }
    final membership = ref.read(membershipEpochProvider);
    final character = value.character;
    final target = character == null
        ? null
        : (characterId: character, revision: value.revision!);
    String? name;
    if (target != null && !submitted) {
      final details = await actor!.details(target.characterId);
      await native.changing;
      if (!current() ||
          _recoverySlot(store, key) != slot ||
          ref.read(membershipEpochProvider) != membership) {
        return;
      }
      final info = details.info;
      if (info == null || info.target != target || !info.canAllow) {
        finish(NativeStep.endedWait);
        return;
      }
      name = info.pilot.name;
    }
    final intent = (
      action: value.action,
      name: name,
      target: target,
      destination: value.destination,
      actor: actor,
      membership: membership,
      base: base,
      current: null,
      settle: target == null
          ? null
          : (ApprovalResult? answer) =>
                _refreshRecovered(actor!, target, answer),
    );
    final w = _active = _Wait(
      intent,
      native,
      ref.read(connectedTransportProvider),
      value.typed,
      recovered: true,
    )..saved = slot;
    if (submitted) {
      w.submitting = true;
      _show(w, NativeStep.checking);
      final ok = await _reconcile(actor!, target);
      if (!_owns(w)) return;
      _active = null;
      finish(ok ? NativeStep.reloaded : NativeStep.reloadFailed);
      return;
    }
    final remaining = value.deadline.difference(
      ref.read(nativeClockProvider)().toUtc(),
    );
    if (remaining <= Duration.zero) {
      _active = null;
      finish(NativeStep.endedWait);
      return;
    }
    w.attempt = ConnectedAttempt.resume(value);
    w.deadline = value.deadline;
    w.expiry = Timer(remaining, () => _expire(w));
    state = NativeView._(
      value.typed ? NativeStep.enter : NativeStep.waiting,
      value.action,
      name,
      true,
      destination: value.destination,
    );
  }

  Future<AccessResult> _refreshRecovered(
    ConnectedSession actor,
    PermissionTarget target,
    ApprovalResult? answer,
  ) async {
    if (answer == null) return AccessResult.none;
    final ok = await _reconcile(actor, target);
    if (!ok &&
        (answer.result == AccessResult.granted ||
            answer.result == AccessResult.unknown)) {
      return AccessResult.unknown;
    }
    return answer.result == AccessResult.unknown
        ? AccessResult.reloaded
        : answer.result;
  }

  Future<bool> _reconcile(
    ConnectedSession actor,
    PermissionTarget? target,
  ) async {
    final confirmed = await ref.read(accountProvider.notifier).reloadViewer();
    if (!ref.mounted ||
        ref.read(accountProvider).connected?.credential != actor.credential) {
      return false;
    }
    ref.read(membershipEpochProvider.notifier).advance();
    if (!confirmed) return false;
    if (target == null) return true;
    final reply = await actor.details(target.characterId);
    return ref.mounted &&
        ref.read(accountProvider).connected?.credential == actor.credential &&
        reply.info != null;
  }

  void _invalidate() {
    if (_retryRead != null ||
        _active?.submitting == false ||
        state?.step == NativeStep.confirmed ||
        state?.step == NativeStep.granted) {
      _drop();
    }
  }

  bool _owns(_Wait w) => ref.mounted && identical(_active, w);
  bool _current(_Wait w) =>
      _owns(w) &&
      ref.read(accountProvider).connected?.credential ==
          w.intent.actor?.credential &&
      ref.read(membershipEpochProvider) == w.intent.membership;
  void _show(
    _Wait w,
    NativeStep step, {
    bool reopened = false,
    bool obsolete = false,
  }) {
    if (_owns(w)) {
      state = NativeView._(
        step,
        w.intent.action,
        w.intent.name,
        w.phone,
        reopened: reopened,
        obsolete: obsolete,
      );
    }
  }

  /// Capture the exact actor, target and return address before any asynchronous work.
  Future<void> start(
    NativeAction action, {
    String? name,
    PermissionTarget? target,
    String destination = '/',
    bool Function()? current,
    Future<AccessResult> Function(ApprovalResult?)? settle,
  }) async {
    if (_active != null) return;
    _revision++;
    final account = ref.read(accountProvider);
    final server = ref.read(serverTargetProvider);
    if (account is! AccountIdle ||
        server is! ConfiguredServer ||
        ref.read(webSessionPlatformProvider) != null ||
        ref.read(nativeInstallationProvider)?.changing != null) {
      return;
    }
    final actor = account.connected;
    if ((action == NativeAction.signIn) != (actor == null)) return;
    await _begin((
      action: action,
      name: name,
      target: target,
      destination: destination,
      actor: actor,
      membership: ref.read(membershipEpochProvider),
      base: server.uri,
      current: current,
      settle: settle,
    ));
  }

  Future<void> _begin(_Intent intent, {bool typed = false}) async {
    final w = _active = _Wait(
      intent,
      ref.read(nativeInstallationProvider),
      ref.read(connectedTransportProvider),
      typed,
    );
    _show(w, NativeStep.starting);
    final base = intent.base;
    final previous = _tails[base];
    if (previous != null) await previous;
    if (!_current(w)) return;
    final api =
        intent.actor?.authority ?? ref.read(accountProvider.notifier)._api;
    final support = await api?.support();
    if (!_current(w)) return;
    if (support != NativeSupport.ready) {
      _failed(w, switch (support) {
        NativeSupport.update => NativeStep.unsupported,
        NativeSupport.busy => NativeStep.busy,
        _ => NativeStep.offline,
      });
      return;
    }
    _show(w, NativeStep.reserving);
    int? port;
    if (!typed && !w.phone) {
      try {
        final listener = w.listener = ref.read(desktopListenerProvider)!;
        port = await listener.listen(DateTime.now().add(_window + _call));
      } on Object {
        _show(w, NativeStep.bindFailed);
        return;
      }
    }
    if (!_current(w)) return;
    final started = ref.read(nativeClockProvider)().toUtc();
    final deadline = started.add(_window);
    w.deadline = deadline;
    w.expiry = Timer(_window, () => _expire(w));
    final gate = Completer<void>();
    _track(base, gate.future);
    var unsupported = false;
    try {
      final (notice, attempt) = await ref
          .read(accountProvider.notifier)
          .reserve(
            delivery: typed
                ? NativeDelivery.code
                : w.phone
                ? NativeDelivery.phone
                : NativeDelivery.desktop,
            port: port,
            link: intent.action == NativeAction.link,
            target: intent.target,
            unsupported: () => unsupported = true,
          );
      w.attempt = attempt;
      await w.native?.changing;
      if (!_current(w)) {
        if (attempt != null) await _release(w, attempt);
        return;
      }
      if (attempt == null) {
        _failed(
          w,
          unsupported
              ? NativeStep.unsupported
              : notice == AccountNotice.busy
              ? NativeStep.busy
              : NativeStep.offline,
        );
        return;
      }
    } finally {
      gate.complete();
    }
    final attempt = w.attempt!;
    w.listener?.arm(
      attempt.id,
      receive,
      signingIn: w.intent.action == NativeAction.signIn,
    );
    final store = w.native?.store;
    if (w.phone && store != null && base.scheme == 'https') {
      const key = SessionSlot.attempt;
      try {
        final actor = store.slot(SessionSlot.session);
        if (intent.actor == null ||
            actor.state == SlotState.eligible &&
                actor == ref.read(accountProvider.notifier)._sessionSlot) {
          final saving = store.save(
            store.slot(key),
            attempt.save(
              base,
              intent.action,
              started: started,
              deadline: deadline,
              typed: typed,
              destination: intent.destination,
              generation: intent.actor == null ? null : actor.generation,
              target: intent.target,
            ),
          );
          w.saved = store.slot(key);
          final saved = await saving.timeout(storageDeadline);
          w.saved = saved;
        }
      } on Object {
        _retire(w);
      }
      await w.native?.changing;
      if (!_current(w)) return;
    }
    _show(w, w.typed ? NativeStep.enter : NativeStep.waiting);
    // A new wait supersedes a locked cold start. Its in-memory proof is ready.
    final inbox = _pendingInbox;
    if (inbox != null) {
      _pendingInbox = null;
      _retryRead = null;
      unawaited(inbox.start());
    }
    await _launch(w, again: false);
  }

  void _failed(_Wait w, NativeStep step) {
    if (!_owns(w)) return;
    w.expiry?.cancel();
    _show(w, step);
    if (state!.inline) {
      _active = null;
      if (!w.submitting) {
        unawaited(w.intent.settle?.call(null));
      }
    }
  }

  void _track(Uri base, Future<void> tail) {
    _tails[base] = tail;
    unawaited(
      tail.whenComplete(() {
        if (identical(_tails[base], tail)) _tails.remove(base);
      }),
    );
  }

  Future<void> _release(_Wait w, ConnectedAttempt attempt) async {
    if (w.released) return;
    w.released = true;
    final client = w.transport();
    try {
      await ConnectedAccount(
        w.intent.base,
        client,
        native: true,
      ).release(attempt).timeout(_call);
    } on Object {
      return;
    } finally {
      client.close();
    }
  }

  void _retire(_Wait w) {
    final entry = w.claim?.entry ?? w.saved;
    w.claim = null;
    final completed = w.submitting ? w.attempt?.id : null;
    if (completed != null && w.phone) _handled = completed;
    w.saved = null;
    if (entry != null) {
      w.native!.store!
          .retire(SessionSlot.attempt, entry, completedId: completed)
          .ignore();
    }
  }

  void _abandon(_Wait w) {
    final issued = w.receipt.takeIssued();
    if (issued == null ||
        ref.mounted &&
            ref.read(accountProvider).connected?.credential ==
                issued.credential) {
      return;
    }
    final client = w.transport();
    issued
        .revoke(client: client)
        .timeout(_call)
        .whenComplete(client.close)
        .ignore();
  }

  void _end(_Wait w, {required bool release}) {
    _abandon(w);
    w.answer = null;
    w.expiry?.cancel();
    _retire(w);
    final attempt = w.attempt;
    w.attempt = null;
    if (attempt == null) return;
    w.listener?.retire(attempt.id);
    if (release && !w.uncertain) _track(w.intent.base, _release(w, attempt));
  }

  void _drop() {
    if (_retryRead != null) {
      _retryRead = null;
      final slot = _reading;
      _reading = null;
      if (slot != null) {
        ref
            .read(nativeInstallationProvider)
            ?.store
            ?.retire(SessionSlot.attempt, slot)
            .ignore();
      }
    }
    final w = _active;
    _active = null;
    if (w != null) _end(w, release: !w.submitting);
    state = null;
  }

  /// Dismiss locally before a best-effort release on the old transport.
  void cancel() {
    if (_active?.submitting != true) {
      final w = _active;
      _drop();
      unawaited(w?.intent.settle?.call(null));
    }
  }

  void _expire(_Wait w) {
    if (!_owns(w) || w.submitting) return;
    _end(w, release: false);
    if (w.uncertain) {
      _failed(w, NativeStep.unconfirmed);
      return;
    }
    _show(w, w.typed ? NativeStep.spent : NativeStep.timeout);
  }

  /// Retry launch with the original URL. A timeout instead needs a new attempt.
  Future<void> retry() async {
    final recover = _retryRead;
    if (recover != null) {
      state = null;
      await recover();
      return;
    }
    final w = _active;
    if (w == null || !_current(w) || w.submitting) return;
    if (state?.step == NativeStep.storageRetry) {
      final code = w.answer!;
      w.answer = null;
      await _submit(w, code);
      return;
    }
    if (state?.step == NativeStep.retryConfirmation) {
      await _submit(w, w.answer ?? '');
      return;
    }
    if (w.attempt != null) {
      await _launch(w, again: state?.step == NativeStep.waiting);
      return;
    }
    if (state?.step == NativeStep.starting ||
        state?.step == NativeStep.reserving) {
      return;
    }
    _drop();
    await _begin(w.intent);
  }

  Future<void> _launch(_Wait w, {required bool again}) async {
    if (w.launching) return;
    w.launching = true;
    var opened = false;
    try {
      opened = await ref.read(nativeLauncherProvider)(w.attempt!.url);
    } on Object {
      opened = false;
    } finally {
      w.launching = false;
    }
    if (!_current(w) || w.attempt == null || w.submitting || w.uncertain) {
      return;
    }
    if (state?.step == NativeStep.explain) return;
    _show(
      w,
      opened
          ? (w.typed ? NativeStep.enter : NativeStep.waiting)
          : NativeStep.launchFailed,
      reopened: opened && again,
    );
  }

  /// Ignore duplicate, expired and foreign returns. No authority comes from the URL.
  Future<NativeReturnPage> receive(NativeAnswer answer) async {
    final w = _active;
    final native = ref.read(nativeInstallationProvider);
    if (native != null && native.phone && w?.attempt?.id != answer.id) {
      if (_handled == answer.id) return NativeReturnPage.ended;
      try {
        if (native.store?.alreadyHandled(answer.id) ?? false) {
          return NativeReturnPage.ended;
        }
      } on Object {
        return NativeReturnPage.ended;
      }
      if (w == null) {
        if (state?.step != NativeStep.endedWait &&
            state?.step != NativeStep.lostActor &&
            state?.step != NativeStep.unconfirmed) {
          _phoneNotice(NativeStep.foreign);
        }
        return NativeReturnPage.ended;
      }
    }
    if (w == null ||
        !_current(w) ||
        w.typed ||
        w.uncertain ||
        w.answer != null ||
        w.submitting ||
        w.attempt == null) {
      return NativeReturnPage.ended;
    }
    if (answer.id != w.attempt!.id) {
      if (w.phone) _show(w, NativeStep.waiting, obsolete: true);
      return NativeReturnPage.ended;
    }
    return _submit(w, answer.code);
  }

  /// Show help without consuming or renewing the automatic wait.
  void explain() {
    final w = _active;
    if (w != null && state?.step == NativeStep.waiting) {
      _show(w, NativeStep.explain);
    }
  }

  /// Escape from help leaves the original attempt alive.
  void back() {
    final w = _active;
    if (w != null && state?.step == NativeStep.explain) {
      _show(w, NativeStep.waiting);
    } else {
      cancel();
    }
  }

  /// The switch is irrevocable, even if release fails.
  Future<void> useCode() async {
    final w = _active;
    if (w == null ||
        !_current(w) ||
        w.submitting ||
        !(state?.step == NativeStep.explain ||
            state?.step == NativeStep.bindFailed ||
            state?.step == NativeStep.spent)) {
      return;
    }
    _drop();
    await _begin(w.intent, typed: true);
  }

  /// Never retain the typed value beyond its current submission.
  Future<void> submit(String entry) async {
    final w = _active;
    if (w == null ||
        w.uncertain ||
        !w.typed ||
        !_current(w) ||
        w.submitting ||
        w.attempt == null) {
      return;
    }
    final code = entry.trim();
    if (code.isEmpty) {
      _show(w, NativeStep.empty);
      return;
    }
    await _submit(w, code);
  }

  Future<NativeReturnPage> _submit(_Wait w, String code) async {
    if (w.intent.current?.call() == false) {
      cancel();
      return NativeReturnPage.ended;
    }
    w.submitting = true;
    _show(w, NativeStep.checking);
    bool canSubmit() =>
        _current(w) &&
        w.intent.current?.call() != false &&
        w.expiry?.isActive == true &&
        ref.read(nativeClockProvider)().toUtc().isBefore(w.deadline);
    NativeReturnPage stopped({bool retry = false}) {
      if (!_owns(w)) return NativeReturnPage.ended;
      w.submitting = false;
      if (retry && w.phone && !w.typed && canSubmit()) {
        // No request left the phone. Keep only the original in-memory answer.
        w.answer = code;
        _show(w, NativeStep.storageRetry);
      } else {
        _end(w, release: true);
        _failed(w, NativeStep.endedWait);
      }
      return NativeReturnPage.ended;
    }

    // Claim once, even when the predecessor check needs a second try. A
    // different generation always ends the wait, never adopts its answer.
    final entry = w.saved;
    if (entry != null && !w.uncertain) {
      final store = w.native!.store!;
      try {
        w.claim ??= await store
            .fence(
              SessionSlot.attempt,
              entry,
              state: w.intent.actor == null
                  ? SlotState.suspended
                  : SlotState.submitted,
            )
            .timeout(storageDeadline);
        await w.native!.changing;
        if (!_owns(w)) return NativeReturnPage.ended;
        if (w.claim == null ||
            store.slot(SessionSlot.attempt) != w.claim!.entry ||
            (w.intent.actor != null &&
                store.slot(SessionSlot.session) !=
                    ref.read(accountProvider.notifier)._sessionSlot)) {
          return stopped();
        }
      } on Object {
        return stopped(retry: true);
      }
    }
    if (!canSubmit()) return stopped();
    void incorrect() {
      final fence = w.claim;
      if (fence != null) {
        try {
          if (fence.rollback()) {
            w.claim = null;
          } else {
            _retire(w);
          }
        } on Object {
          _retire(w);
        }
      }
      _show(w, w.typed ? NativeStep.incorrect : NativeStep.waiting);
    }

    final attempt = w.attempt!;
    if (w.intent.target != null) {
      final result = await w.intent.actor!.completeCharacter(attempt, code);
      if (!_owns(w)) return NativeReturnPage.ended;
      if (result.result == AccessResult.invalidCode ||
          w.typed && result.result == AccessResult.expired) {
        w.submitting = false;
        if (result.result == AccessResult.invalidCode && w.expiry!.isActive) {
          incorrect();
        } else {
          _expire(w);
        }
        return NativeReturnPage.ended;
      }
      final settled = await w.intent.settle?.call(result);
      if (!_owns(w)) return NativeReturnPage.ended;
      final actor = ref.read(accountProvider).connected;
      if (actor == null) {
        _end(w, release: false);
        _failed(w, NativeStep.lostActor);
        return NativeReturnPage.ended;
      }
      if (actor.credential != w.intent.actor!.credential ||
          settled == AccessResult.stale) {
        _drop();
        return NativeReturnPage.ended;
      }
      if (settled == AccessResult.granted) {
        _end(w, release: false);
        _failed(w, NativeStep.granted);
      } else if (settled == AccessResult.reloaded || w.recovered) {
        _end(w, release: false);
        w.submitting = false;
        if (settled == AccessResult.reloaded ||
            settled == AccessResult.unknown) {
          _show(
            w,
            settled == AccessResult.reloaded
                ? NativeStep.reloaded
                : NativeStep.reloadFailed,
          );
        } else {
          state = NativeView._(
            NativeStep.recoveredRefusal,
            w.intent.action,
            w.intent.name,
            true,
            refusal: result,
          );
        }
      } else {
        _drop();
      }
      final outcome = switch (result.result) {
        AccessResult.granted => NativeDesktopResult.granted,
        AccessResult.wrongCharacter => NativeDesktopResult.wrongCharacter,
        AccessResult.cancelled => NativeDesktopResult.cancelled,
        AccessResult.eveDown ||
        AccessResult.busy => NativeDesktopResult.unavailable,
        AccessResult.missingSkills => NativeDesktopResult.missingSkills,
        AccessResult.unknown => NativeDesktopResult.uncertainChange,
        _ => NativeDesktopResult.refused,
      };
      return NativeReturnPage.desktop(
        outcome,
        name: outcome.named ? w.intent.name : null,
      );
    }
    var admitted = false;
    await ref
        .read(accountProvider.notifier)
        .complete(
          attempt,
          code: code,
          receipt: w.receipt,
          canSubmit: () => admitted = canSubmit(),
        );
    if (!_owns(w)) {
      _abandon(w);
      return NativeReturnPage.ended;
    }
    final account = ref.read(accountProvider);
    if (w.intent.action == NativeAction.signIn) {
      final result = w.receipt.decision;
      if (account.connected == null) {
        if (account case AccountIdle(check: NativeCheck.blocked)) {
          if (!admitted && w.phone && !w.typed) return stopped(retry: true);
          _end(w, release: true);
          _drop();
          return NativeReturnPage.ended;
        }
        if (result == NativeDecision.invalid &&
            !w.uncertain &&
            w.expiry!.isActive) {
          w.submitting = false;
          incorrect();
          return NativeReturnPage.ended;
        }
        if (result == NativeDecision.uncertain &&
            account is AccountIdle &&
            account.notice == AccountNotice.unavailable &&
            w.expiry!.isActive) {
          w.submitting = false;
          w.uncertain = true;
          w.answer = w.receipt.issued ? null : code;
          _show(w, NativeStep.retryConfirmation);
          return NativeReturnPage.desktop(NativeDesktopResult.uncertain);
        }
        if (!w.uncertain &&
            w.typed &&
            (result == NativeDecision.ended ||
                result == NativeDecision.invalid)) {
          w.submitting = false;
          _expire(w);
          return NativeReturnPage.ended;
        }
        final (step, page) =
            _nativeRefusal(result) ??
            (account is AccountIdle && account.notice == AccountNotice.blocked
                ? (NativeStep.refused, NativeDesktopResult.refused)
                : (NativeStep.unconfirmed, NativeDesktopResult.uncertain));
        _end(w, release: false);
        _failed(w, step);
        return NativeReturnPage.desktop(page);
      }
      if (ref.read(sessionSaveProvider) == SessionSave.none &&
          account.connected!.pilot.standing != AccountStanding.noAccess) {
        _end(w, release: false);
        _failed(w, NativeStep.confirmed);
      } else {
        _drop();
      }
      final pilot = account.connected!.pilot;
      return NativeReturnPage.desktop(switch (pilot.standing) {
        AccountStanding.member => NativeDesktopResult.signedIn,
        AccountStanding.guest => NativeDesktopResult.guest,
        AccountStanding.noAccess => NativeDesktopResult.noAccess,
      }, name: pilot.name);
    }
    if (account.connected == null) {
      _end(w, release: false);
      _failed(w, NativeStep.lostActor);
      return NativeReturnPage.ended;
    }
    if (account.connected?.credential != w.intent.actor?.credential) {
      _drop();
      return NativeReturnPage.ended;
    }
    if (account is AccountIdle &&
        (account.notice == AccountNotice.pending ||
            w.typed && w.receipt.decision == NativeDecision.ended)) {
      w.submitting = false;
      if (w.receipt.decision == NativeDecision.invalid && w.expiry!.isActive) {
        incorrect();
      } else {
        _expire(w);
      }
      return NativeReturnPage.ended;
    }
    final failure = _nativeRefusal(w.receipt.decision);
    if (failure != null) {
      _end(w, release: false);
      _failed(w, failure.$1);
      return NativeReturnPage.desktop(failure.$2);
    }
    _drop();
    if (account case AccountIdle(:final addition, :final unknownLink)) {
      return switch (addition) {
        AddedCharacter(:final name) || RepeatAddition(:final name) =>
          NativeReturnPage.desktop(NativeDesktopResult.added, name: name),
        _ when unknownLink => NativeReturnPage.desktop(
          NativeDesktopResult.uncertainChange,
        ),
        _ => NativeReturnPage.desktop(NativeDesktopResult.refused),
      };
    }
    return NativeReturnPage.ended;
  }
}
