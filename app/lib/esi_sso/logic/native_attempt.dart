part of 'account.dart';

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
  unconfirmed,
  cancelled,
  refused,
  eveDown,
  confirmed,
  granted,
  reloaded,
  lostActor,
}

/// Only presentation data crosses into the widget tree.
final class NativeView {
  const NativeView._(
    this.step,
    this.action,
    this.name,
    this.phone, {
    this.reopened = false,
    this.obsolete = false,
  });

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
  _Wait(this.intent, this.native, this.transport, this.typed);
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
  bool uncertain = false;
}

/// Holds one revocable capability for all four native browser actions.
final class NativeFlow extends Notifier<NativeView?> {
  _Wait? _active;
  final _tails = <Uri, Future<void>>{};
  static const _window = Duration(minutes: 5);
  static const _call = Duration(seconds: 10);
  @override
  NativeView? build() {
    ref.listen(serverTargetProvider, (_, _) => _drop());
    ref.listen(membershipEpochProvider, (_, _) => _invalidate());
    ref.listen(
      accountProvider.select((s) => s.connected?.credential),
      (_, _) => _invalidate(),
    );
    if (ref.read(nativeInstallationProvider)?.phone ?? false) {
      final inbox = PhoneReturnInbox((answer) => unawaited(receive(answer)));
      unawaited(inbox.start());
      ref.onDispose(inbox.close);
    }
    ref.onDispose(() {
      _active?.expiry?.cancel();
      _active = null;
    });
    return null;
  }

  void _invalidate() {
    if (_active?.submitting == false ||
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
    final started = DateTime.now().toUtc();
    final deadline = started.add(_window);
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
    w.listener?.arm(attempt.id, receive);
    final store = w.native?.store;
    if (w.phone && store != null && base.scheme == 'https') {
      const key = SessionSlot.attempt;
      try {
        final actor = store.slot(SessionSlot.session);
        if (intent.actor == null || actor.state == SlotState.eligible) {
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
              target: intent.action == NativeAction.permission
                  ? intent.target
                  : null,
            ),
          );
          w.saved = store.slot(key);
          final saved = await saving.timeout(storageDeadline);
          if (saved != null) w.saved = saved;
        }
      } on Object {
        _retire(w);
      }
      await w.native?.changing;
      if (!_current(w)) return;
    }
    _show(w, w.typed ? NativeStep.enter : NativeStep.waiting);
    await _launch(w, again: false);
  }

  void _failed(_Wait w, NativeStep step) {
    if (!_owns(w)) return;
    w.expiry?.cancel();
    _show(w, step);
    if (state!.inline) {
      _active = null;
      unawaited(w.intent.settle?.call(null));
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
    final entry = w.saved;
    w.saved = null;
    if (entry != null) {
      w.native!.store!
          .retire(SessionSlot.attempt, entry, completedId: w.attempt?.id)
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
    final w = _active;
    if (w == null || !_current(w) || w.submitting) return;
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
    if (w == null ||
        !_current(w) ||
        w.typed ||
        w.uncertain ||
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
    final attempt = w.attempt!;
    if (w.intent.target != null) {
      final result = await w.intent.actor!.completeCharacter(attempt, code);
      if (!_owns(w)) return NativeReturnPage.ended;
      if (result.result == AccessResult.invalidCode ||
          w.typed && result.result == AccessResult.expired) {
        w.submitting = false;
        if (result.result == AccessResult.invalidCode && w.expiry!.isActive) {
          _show(w, w.typed ? NativeStep.incorrect : NativeStep.waiting);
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
      } else if (settled == AccessResult.reloaded) {
        _end(w, release: false);
        w.submitting = false;
        _show(w, NativeStep.reloaded);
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
    await ref
        .read(accountProvider.notifier)
        .complete(attempt, code: code, receipt: w.receipt);
    if (!_owns(w)) {
      _abandon(w);
      return NativeReturnPage.ended;
    }
    final account = ref.read(accountProvider);
    if (w.intent.action == NativeAction.signIn) {
      final result = w.receipt.decision;
      if (account.connected == null) {
        if (result == NativeDecision.invalid &&
            !w.uncertain &&
            w.expiry!.isActive) {
          w.submitting = false;
          _show(w, w.typed ? NativeStep.incorrect : NativeStep.waiting);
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
        final (step, page) = switch (result) {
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
          NativeDecision.busy => (
            NativeStep.busy,
            NativeDesktopResult.unavailable,
          ),
          _
              when account is AccountIdle &&
                  account.notice == AccountNotice.blocked =>
            (NativeStep.refused, NativeDesktopResult.refused),
          _ => (NativeStep.unconfirmed, NativeDesktopResult.uncertain),
        };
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
      if (account.notice == AccountNotice.pending && w.expiry!.isActive) {
        _show(w, w.typed ? NativeStep.incorrect : NativeStep.waiting);
      } else {
        _expire(w);
      }
      return NativeReturnPage.ended;
    }
    _drop();
    if (account case AccountIdle(:final addition, :final unknownLink)) {
      return switch (addition) {
        AddedCharacter(:final name) || RepeatAddition(:final name) =>
          NativeReturnPage.desktop(NativeDesktopResult.added, name: name),
        _ when unknownLink => NativeReturnPage.desktop(
          NativeDesktopResult.uncertainChange,
        ),
        _ when w.receipt.decision == NativeDecision.cancelled =>
          NativeReturnPage.desktop(NativeDesktopResult.cancelled),
        _ => NativeReturnPage.desktop(NativeDesktopResult.refused),
      };
    }
    return NativeReturnPage.ended;
  }
}
