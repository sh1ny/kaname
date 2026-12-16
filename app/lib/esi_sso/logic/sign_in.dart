import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../server/data/server_address.dart';
import '../../server/logic/server_target.dart';
import '../data/account_types.dart';
import '../data/character_access.dart';
import '../data/connected_account.dart';
import '../data/session_credential.dart';
import '../data/web_session_platform.dart';
import '../data/window_opener.dart';
import 'account.dart';
import 'call_log.dart';
import 'session_platform.dart';

/// Fixed words the sign-in page shows after an attempt that changed nothing,
/// or could not be confirmed (spec "Each sign-in outcome has its own words").
enum SignInWords {
  /// The pilot cancelled on EVE's page.
  cancelled,

  /// EVE approved but Kaname could not finish the sign-in.
  failed,

  /// CCP's sign-in did not answer.
  eveDown,

  /// The attempt expired or its browser value was overwritten.
  ended,

  /// The server recorded or lost the attempt and the tab cannot confirm a
  /// session.
  notConfirmed,

  /// The server was busy and started nothing.
  busy,

  /// The server could not be reached or refused to start an attempt.
  unavailable,
}

/// Fixed words about a permission or add-character outcome (design D12).
enum WriteWords {
  /// A character was added.
  added,

  /// The permission was granted.
  granted,

  /// The character was not added.
  notAdded,

  /// The permission was not granted.
  notGranted,

  /// The character is on another Kaname account and was not added.
  onAnotherAccount,

  /// The character changed EVE accounts, so it was not added.
  ownershipChangedAdd,

  /// The character changed EVE accounts, so nothing was granted.
  ownershipChangedGrant,

  /// The outcome is unknown; the views were reloaded.
  unconfirmed,

  /// The pilot cancelled on EVE's page.
  cancelled,

  /// EVE approved but Kaname could not finish.
  failed,

  /// CCP did not answer.
  eveDown,

  /// The attempt expired or was overwritten.
  ended,

  /// The server was busy and started nothing.
  busy,

  /// The server could not be reached or refused to start an attempt.
  unavailable,
}

/// A notice over the frame, naming something that just happened.
///
/// A notice belongs to the session it was made for, and a write's notice also
/// to the membership epoch it was made in. It goes when either changes,
/// whichever path changed it (design D12).
sealed class GateNotice {
  const GateNotice({this.sessionRef, this.epoch});

  /// The session reference the tab showed when the notice was made.
  final String? sessionRef;

  /// The membership epoch the notice is bound to, or null when only the
  /// session matters.
  final int? epoch;
}

/// The tab signed in as [name], as a guest when [guest].
final class SignedInNotice extends GateNotice {
  /// Creates the notice.
  const SignedInNotice(this.name, {this.guest = false, super.sessionRef});

  /// The character's name.
  final String name;

  /// Whether the account is a guest.
  final bool guest;
}

/// Another sign-in in this browser replaced the session the EVE tab issued.
final class ReplacedNotice extends GateNotice {
  /// Creates the notice.
  const ReplacedNotice({super.sessionRef});
}

/// A permission or add-character outcome, shown for the session that started
/// it.
final class WriteNotice extends GateNotice {
  /// Creates the notice.
  const WriteNotice(
    this.words, {
    super.sessionRef,
    super.epoch,
    this.addition,
    this.unknownLink = false,
  });

  /// Only the original viewer and epoch may use this link result.
  final AccountAddition? addition;

  /// Account data, not a repetition of the approval, can settle the display.
  final bool unknownLink;

  /// What happened.
  final WriteWords words;
}

/// What the first viewer check found, and whether it has finished.
enum SignInPhase {
  /// The first check has not answered.
  confirming,

  /// The tab knows what it shows.
  ready,

  /// The last check settled nothing.
  unreachable,
}

/// An attempt the tab started and has not read an outcome for.
final class TrackedAttempt {
  /// Creates a record.
  const TrackedAttempt(
    this.attempt, {
    this.shown = true,
    this.recordedRef,
    this.recordedEpoch = 0,
    this.onPermission,
    this.settled,
  });

  /// The server's attempt.
  final WebAttempt attempt;

  /// The settled outcome a sign-in has already read, kept while the viewer
  /// check that confirms it could not be reached, so the next check does not
  /// depend on the server repeating it.
  final WebOutcomeSettled? settled;

  /// This record with its outcome and visibility replaced.
  TrackedAttempt copyWith({bool? shown, WebOutcomeSettled? settled}) =>
      TrackedAttempt(
        attempt,
        shown: shown ?? this.shown,
        recordedRef: recordedRef,
        recordedEpoch: recordedEpoch,
        onPermission: onPermission,
        settled: settled ?? this.settled,
      );

  /// Whether the waiting note is shown. Cancel hides it and nothing else.
  final bool shown;

  /// The session reference the tab showed when it pressed, for a permission
  /// or a link.
  final String? recordedRef;

  /// Reconciles the initiating target even after the sheet has closed.
  final Future<void> Function(WebAttempt, WebOutcomeKind?, bool)? onPermission;

  /// The membership epoch when it pressed.
  final int recordedEpoch;
}

/// What the web sign-in flow shows.
final class SignInState {
  /// Creates a state.
  const SignInState({
    this.phase = SignInPhase.ready,
    this.starting = false,
    this.attempt,
    this.words,
    this.notice,
  });

  /// Whether the first check has answered.
  final SignInPhase phase;

  /// A press is waiting for the server to start its attempt.
  final bool starting;

  /// The attempt waiting for an outcome, if any.
  final TrackedAttempt? attempt;

  /// The sign-in attempt waiting for an outcome, if any.
  ///
  /// A permission or add-character attempt is not a sign-in: it never shows
  /// on the signed-out page and never blocks a press there.
  TrackedAttempt? get signInAttempt =>
      attempt?.attempt.kind == WebAttemptKind.signIn ? attempt : null;

  /// Words for the sign-in page.
  final SignInWords? words;

  /// A notice over the frame.
  final GateNotice? notice;
}

/// A replacement seen in the open list is distinct from a login callback.
final listReplacementProvider = NotifierProvider<SignInReplacement, bool>(
  SignInReplacement.new,
);

/// Keeps only the notice, not the previous sign-in or its rows.
final class SignInReplacement extends Notifier<bool> {
  /// Whether Settings was showing the session list before a credential change.
  bool showingList = false;
  String? _webOrigin;

  @override
  bool build() {
    final binding = ref.watch(connectedAccountBindingProvider);
    final before = _webOrigin;
    _webOrigin = binding?.credential is BrowserCookieCredential
        ? binding?.base.origin
        : null;
    final replaced = showingList && before != null && before == _webOrigin;
    showingList = false;
    return replaced;
  }

  /// Dismisses the explanation until the next visible replacement.
  void dismiss() => state = false;
}

/// Owns the web sign-in flow: attempts, the tab's checks and what it says.
final signInProvider = NotifierProvider<SignInNotifier, SignInState>(
  SignInNotifier.new,
);

/// The notifier behind [signInProvider].
///
/// A web tab checks, one at a time, when the callback page posts a message
/// or the window regains focus (design D5). A check asks the server for the
/// tracked attempt's outcome, or, with no attempt, which session the browser
/// holds, and acts only on that answer. A message or focus during a check
/// runs exactly one more check after it.
final class SignInNotifier extends Notifier<SignInState> {
  /// How long after a press the tab asks once more for an attempt's outcome:
  /// the server's five-minute attempt life and a second, so an attempt whose
  /// callback never reached it is read as ended (design D4).
  static const attemptExpiryCheck = Duration(minutes: 5, seconds: 1);

  /// How long the tab waits before asking again for an attempt that was still
  /// live at its expiry check, such as one whose write is still settling.
  static const expiryRetry = Duration(seconds: 5);

  WebSessionPlatform? _web;
  Timer? _expiryTimer;
  Future<void>? _running;
  bool _again = false;
  Landing? _landing;
  _PendingReload? _pendingReload;
  int _reloadGeneration = 0;

  /// Whether a sign-in attempt the server no longer knew was dropped and no
  /// viewer check has confirmed a session or its absence since. It outlives a
  /// check that could not be answered, so Try again still says "not
  /// confirmed" when it finds no session.
  bool _lostAttempt = false;

  /// Permission and add-character attempts a sign-in press displaced. Their
  /// outcomes are still read, but they no longer occupy the sign-in controls.
  final _parked = <TrackedAttempt>[];

  @override
  SignInState build() {
    _running = null;
    _again = false;
    _lostAttempt = false;
    _parked.clear();
    final web = _web = ref.watch(webSessionPlatformProvider);
    final target = ref.watch(serverTargetProvider);
    if (web == null ||
        target is! ConfiguredServer ||
        web.pageOrigin != target.uri.origin) {
      return const SignInState();
    }
    final channel = ref.watch(signInChannelProvider);
    final subscriptions = [
      web.wakeups.focus.listen((_) => unawaited(check())),
      ?channel?.messages.listen((message) {
        // Only the tab that holds this attempt answers; the page stays where
        // it is. A message for another notice is a prompt to check, nothing
        // more (design D5).
        if (state.attempt?.attempt.notice == message.notice) {
          channel.answer(message.notice);
        }
        unawaited(check());
      }),
    ];
    ref.onDispose(() {
      _expiryTimer?.cancel();
      _expiryTimer = null;
      for (final subscription in subscriptions) {
        unawaited(subscription.cancel());
      }
    });
    _pendingReload = null;
    _reloadGeneration++;
    // A notice is dropped when the session or epoch it was made for goes,
    // whichever path changed it; a refresh that found the account busy runs
    // when the account is idle again.
    ref.listen(accountProvider, (_, next) {
      _parkForeignWrite();
      _dropStaleNotice();
      if (next is AccountIdle) unawaited(_runPendingReload());
    });
    ref.listen(membershipEpochProvider, (_, _) => _dropStaleNotice());
    // The storage entry is read and deleted before the first viewer check;
    // the copy in memory stays until a viewer check confirms a session or
    // its absence, so a retry after an unavailable answer still has it.
    _landing = web.landing.take();
    unawaited(Future<void>.microtask(check));
    return const SignInState(phase: SignInPhase.confirming);
  }

  /// Asks once for [attempt]'s outcome when the server will have expired it.
  ///
  /// An attempt whose callback the server refused sends no message, so a tab
  /// that returns before expiry would otherwise wait with nothing scheduled.
  /// An attempt still live at the check is asked about again after
  /// [expiryRetry] (design D4, D5).
  void _armExpiry(WebAttempt attempt, Duration delay) {
    _expiryTimer?.cancel();
    _expiryTimer = ref.read(accountTimersProvider)(
      delay,
      () => unawaited(_expiryCheck(attempt)),
    );
  }

  Future<void> _expiryCheck(WebAttempt attempt) async {
    if (!ref.mounted) return;
    await check();
    if (!ref.mounted) return;
    final waiting =
        state.attempt?.attempt == attempt ||
        _parked.any((tracked) => tracked.attempt == attempt);
    if (waiting) _armExpiry(attempt, expiryRetry);
  }

  AccountNotifier get _account => ref.read(accountProvider.notifier);

  String? get _shownRef => _referenceOf(ref.read(accountProvider).connected);

  /// [notice] while it is still bound to the shown session and epoch.
  GateNotice? _bound(GateNotice? notice) {
    if (notice == null) return null;
    if (notice.sessionRef != _shownRef) return null;
    if (notice.epoch case final epoch? when epoch != _epoch) return null;
    return notice;
  }

  int get _epoch => ref.read(membershipEpochProvider);

  /// Parks a write attempt recorded for a session the tab no longer shows.
  ///
  /// Its outcome is still read and settled, but its controls are not offered
  /// and its pending state does not disable the buttons under the shown
  /// session. A signed-out tab keeps it where it is, as before.
  void _parkForeignWrite() {
    if (!ref.mounted) return;
    final tracked = state.attempt;
    final shown = _shownRef;
    if (tracked == null ||
        tracked.attempt.kind == WebAttemptKind.signIn ||
        shown == null ||
        tracked.recordedRef == shown) {
      return;
    }
    _parked.add(tracked);
    _drop(tracked);
  }

  void _dropStaleNotice() {
    if (!ref.mounted) return;
    // A refresh stays pending when its session or epoch went: the viewer
    // confirms the session to refresh, and only the notice is suppressed
    // (design D12).
    final notice = state.notice;
    if (notice != null && _bound(notice) == null) {
      state = SignInState(
        phase: state.phase,
        starting: state.starting,
        attempt: state.attempt,
        words: state.words,
      );
    }
  }

  /// Checks now, as a message or the window's focus does.
  Future<void> check() {
    if (_web == null || !ref.mounted) return Future.value();
    if (_running != null) {
      _again = true;
      return _running!;
    }
    return _running = _loop();
  }

  Future<void> _loop() async {
    do {
      _again = false;
      await _checkOnce();
    } while (_again && ref.mounted);
    _running = null;
  }

  Future<void> _checkOnce() async {
    if (!ref.mounted) return;
    await _readParked();
    if (!ref.mounted) return;
    if (state.attempt case final tracked?) {
      final settled = await _readOutcome(tracked);
      if (!ref.mounted) return;
      // A sign-in waits for its outcome alone; a permission or link also
      // asks which session the tab should show.
      if (settled || tracked.attempt.kind == WebAttemptKind.signIn) return;
    }
    if (_pendingReload != null && _shownRef == null) {
      await _runPendingReload();
      return;
    }
    await _viewerCheck(_landing);
    // A reload that could not finish runs again on the next check.
    if (ref.mounted && _pendingReload != null) await _runPendingReload();
  }

  /// Reads the outcome of each displaced write, and settles those that have
  /// one.
  Future<void> _readParked() async {
    for (final tracked in List.of(_parked)) {
      final outcome = await _account.readWebOutcome(tracked.attempt);
      if (!ref.mounted || !_parked.contains(tracked)) return;
      switch (outcome) {
        case WebOutcomePending() || WebOutcomeUnavailable():
          break;
        case WebOutcomeUnknown():
          _parked.remove(tracked);
          await _settleWrite(tracked, null);
        case WebOutcomeSettled(:final kind):
          _parked.remove(tracked);
          await _settleWrite(tracked, kind, name: outcome.name);
      }
      if (!ref.mounted) return;
    }
  }

  /// Returns whether the outcome settled the attempt.
  Future<bool> _readOutcome(TrackedAttempt tracked) async {
    final outcome =
        tracked.settled ?? await _account.readWebOutcome(tracked.attempt);
    if (!ref.mounted || !_tracks(tracked)) return true;
    // Cancel may have replaced the record since the read began; the outcome is
    // for the same attempt, so it settles the record the tab holds now.
    tracked = state.attempt!;
    switch (outcome) {
      case WebOutcomePending() || WebOutcomeUnavailable():
        return false;
      case WebOutcomeUnknown():
        await _settleUnknown(tracked);
      case WebOutcomeSettled():
        if (tracked.attempt.kind == WebAttemptKind.signIn) {
          await _settleSignIn(tracked, outcome);
        } else {
          await _settleWrite(tracked, outcome.kind, name: outcome.name);
        }
    }
    return true;
  }

  /// Whether the tab still holds the attempt [tracked] was made for,
  /// whether or not its waiting note is shown.
  bool _tracks(TrackedAttempt tracked) =>
      state.attempt?.attempt == tracked.attempt ||
      identical(state.attempt, tracked);

  void _drop(TrackedAttempt tracked) {
    if (_tracks(tracked)) {
      state = SignInState(
        phase: state.phase,
        starting: state.starting,
        words: state.words,
        notice: state.notice,
      );
    }
  }

  Future<void> _settleUnknown(TrackedAttempt tracked) async {
    if (tracked.attempt.kind != WebAttemptKind.signIn) {
      await _settleWrite(tracked, null);
      return;
    }
    // The server no longer knows the attempt: the viewer decides, and "nothing
    // changed" is never said.
    _drop(tracked);
    _lostAttempt = true;
    await _viewerCheck(null);
  }

  Future<void> _settleSignIn(
    TrackedAttempt tracked,
    WebOutcomeSettled outcome,
  ) async {
    switch (outcome.kind) {
      case WebOutcomeKind.signedIn ||
          WebOutcomeKind.guest ||
          WebOutcomeKind.noAccess:
        final check = await _account.checkViewer();
        if (!ref.mounted || !_tracks(tracked)) return;
        tracked = state.attempt!;
        switch (check) {
          case ViewerCheckSession(:final session):
            final shown = _referenceOf(session);
            final same = shown != null && shown == outcome.sessionRef;
            final standing = session.pilot.standing;
            _set(
              tracked,
              phase: SignInPhase.ready,
              notice: same && standing != AccountStanding.noAccess
                  ? SignedInNotice(
                      outcome.name ?? session.pilot.name,
                      guest: standing == AccountStanding.guest,
                      sessionRef: shown,
                    )
                  : null,
            );
          case ViewerCheckNone():
            _set(
              tracked,
              phase: SignInPhase.ready,
              words: SignInWords.notConfirmed,
            );
          case ViewerCheckUnknown():
            // The sign-in settled but the tab cannot confirm it: the attempt
            // and its issued session stay, and the page offers Try again.
            state = SignInState(
              phase: SignInPhase.unreachable,
              starting: state.starting,
              attempt: tracked.copyWith(settled: outcome),
              words: state.words,
              notice: state.notice,
            );
          case ViewerCheckSkipped():
            // Nothing settled; the attempt stays for the next check.
            break;
        }
      case WebOutcomeKind.cancelled:
        _set(tracked, words: SignInWords.cancelled);
      case WebOutcomeKind.failed:
        _set(tracked, words: SignInWords.failed);
      case WebOutcomeKind.eveDown:
        _set(tracked, words: SignInWords.eveDown);
      case WebOutcomeKind.ended:
        _set(tracked, words: SignInWords.ended);
      case WebOutcomeKind.granted ||
          WebOutcomeKind.notGranted ||
          WebOutcomeKind.wrongCharacter ||
          WebOutcomeKind.missingSkills ||
          WebOutcomeKind.linked ||
          WebOutcomeKind.notLinked ||
          WebOutcomeKind.onAnotherAccount ||
          WebOutcomeKind.ownershipChanged:
        _set(tracked, words: SignInWords.notConfirmed);
    }
  }

  /// Replaces the tracked attempt with the outcome's result.
  void _set(
    TrackedAttempt tracked, {
    SignInPhase? phase,
    SignInWords? words,
    GateNotice? notice,
  }) {
    if (!_tracks(tracked)) return;
    state = SignInState(
      phase: phase ?? state.phase,
      starting: state.starting,
      words: words,
      notice: notice,
    );
  }

  /// What a write outcome does to the views, by kind (design D12).
  Future<void> _settleWrite(
    TrackedAttempt tracked,
    WebOutcomeKind? kind, {
    String? name,
  }) async {
    if (tracked.onPermission case final settle?) {
      _drop(tracked);
      await settle(tracked.attempt, kind, tracked.shown);
      // A detached character callback cannot adopt another tab's session.
      // This focus still owes the signed-out tab its normal viewer check.
      if (ref.mounted && tracked.recordedRef != _shownRef) {
        await _account.checkViewer();
      }
      return;
    }
    final link = tracked.attempt.kind == WebAttemptKind.link;
    final wasTracked = _tracks(tracked);
    AccountAddition? addition;
    if (link &&
        tracked.recordedRef == _shownRef &&
        tracked.recordedEpoch == _epoch) {
      final actor = ref.read(accountProvider).connected;
      if (kind == WebOutcomeKind.linked && actor != null) {
        addition = await actor.collectLink(tracked.attempt);
        if (!ref.mounted) return;
        if (wasTracked && !_tracks(tracked) && !_parked.contains(tracked)) {
          return;
        }
        _parked.remove(tracked);
        if (addition == null || addition is RefusedAddition) {
          addition = null;
          kind = null;
        }
      } else if (name != null &&
          name.isNotEmpty &&
          (kind == WebOutcomeKind.ownershipChanged ||
              kind == WebOutcomeKind.onAnotherAccount)) {
        addition = RefusedAddition(
          changedOwner: kind == WebOutcomeKind.ownershipChanged,
          name: name,
        );
      }
    }
    final (WriteWords words, bool advance, bool reload) = switch (kind) {
      WebOutcomeKind.linked when link => (WriteWords.added, true, true),
      WebOutcomeKind.granted when !link => (WriteWords.granted, false, true),
      WebOutcomeKind.ownershipChanged => (
        link
            ? WriteWords.ownershipChangedAdd
            : WriteWords.ownershipChangedGrant,
        true,
        true,
      ),
      WebOutcomeKind.notLinked when link => (WriteWords.notAdded, false, false),
      WebOutcomeKind.notGranted when !link => (
        WriteWords.notGranted,
        false,
        false,
      ),
      WebOutcomeKind.onAnotherAccount when link => (
        WriteWords.onAnotherAccount,
        false,
        false,
      ),
      WebOutcomeKind.cancelled => (WriteWords.cancelled, false, false),
      WebOutcomeKind.failed => (WriteWords.failed, false, false),
      WebOutcomeKind.eveDown => (WriteWords.eveDown, false, false),
      WebOutcomeKind.ended => (WriteWords.ended, false, false),
      _ => (WriteWords.unconfirmed, true, true),
    };
    _drop(tracked);
    final epochs = ref.read(membershipEpochProvider.notifier);
    if (advance) {
      // An open own history starts again at its first page.
      if (ref.read(callLogProvider.exists)) {
        ref.read(callLogProvider.notifier).restartOnNextEpoch();
      }
      epochs.advance();
    }
    final pending = _PendingReload(
      words,
      tracked.recordedRef,
      tracked.recordedEpoch + (advance ? 1 : 0),
      addition: addition,
      unknownLink: link && words == WriteWords.unconfirmed,
    );
    if (!reload) {
      _announce(pending);
      // A refused link or permission also rechecks the viewer: the callback
      // says the same when the source session had ended, and the tab must then
      // leave it. A viewer that confirms the same session keeps the words
      // (design D12).
      if (!_isShown(pending) ||
          kind == WebOutcomeKind.notLinked && link ||
          kind == WebOutcomeKind.notGranted && !link) {
        await _account.checkViewer();
      }
      return;
    }
    // A reload the account was too busy to run stays pending and is not
    // announced; it runs when the account is idle again (design D12).
    _reloadGeneration++;
    _pendingReload = pending;
    await _runPendingReload();
  }

  bool _isShown(_PendingReload pending) =>
      _shownRef == pending.sessionRef && _epoch == pending.epoch;

  /// Shows [pending]'s words only while the tab shows the session and epoch
  /// the write was recorded for.
  void _announce(_PendingReload pending) {
    if (!ref.mounted) return;
    state = SignInState(
      phase: state.phase,
      starting: state.starting,
      attempt: state.attempt,
      words: state.words,
      notice: _isShown(pending)
          ? WriteNotice(
              pending.words,
              addition: pending.addition,
              unknownLink: pending.unknownLink,
              sessionRef: pending.sessionRef,
              epoch: pending.epoch,
            )
          : _bound(state.notice),
    );
  }

  /// Take the reload before a viewer update notifies idle listeners. Restore
  /// it only if no newer reload has replaced it, even if that one finished.
  Future<void> _runPendingReload() async {
    final pending = _pendingReload;
    if (pending == null || !ref.mounted) return;
    final generation = _reloadGeneration;
    _pendingReload = null;
    final ran = _shownRef == null
        ? await _viewerCheck(_landing)
        : await _account.reloadViewer();
    if (!ref.mounted || generation != _reloadGeneration) return;
    if (!ran) {
      _pendingReload ??= pending;
      return;
    }
    // The viewer is confirmed: an open history may start again at page one.
    if (ref.read(callLogProvider.exists)) {
      ref.read(callLogProvider.notifier).resumeRestart();
    }
    _announce(pending);
  }

  Future<bool> _viewerCheck(Landing? landing) async {
    final check = await _account.checkViewer();
    if (!ref.mounted) return false;
    switch (check) {
      case ViewerCheckSession(:final session):
        _lostAttempt = false;
        GateNotice? notice;
        final shown = _referenceOf(session);
        if (landing != null) {
          _landing = null;
          notice = shown == landing.sessionRef
              ? SignedInNotice(
                  landing.name,
                  guest: session.pilot.standing == AccountStanding.guest,
                  sessionRef: shown,
                )
              : ReplacedNotice(sessionRef: shown);
        }
        state = SignInState(
          starting: state.starting,
          attempt: state.attempt,
          notice: notice ?? _bound(state.notice),
        );
      case ViewerCheckNone():
        if (landing != null) _landing = null;
        final lost = _lostAttempt;
        _lostAttempt = false;
        state = SignInState(
          starting: state.starting,
          attempt: state.attempt,
          words: landing != null || lost
              ? SignInWords.notConfirmed
              : state.words,
        );
      case ViewerCheckUnknown():
        if (ref.read(accountProvider).connected == null) {
          state = SignInState(
            phase: SignInPhase.unreachable,
            starting: state.starting,
            attempt: state.attempt,
            words: state.words,
          );
        }
      case ViewerCheckSkipped():
        if (state.phase == SignInPhase.confirming) {
          state = SignInState(
            starting: state.starting,
            attempt: state.attempt,
            words: state.words,
          );
        }
    }
    return check is ViewerCheckSession || check is ViewerCheckNone;
  }

  static String? _referenceOf(ConnectedSession? session) =>
      switch (session?.credential) {
        BrowserCookieCredential(:final sessionRef) => sessionRef,
        _ => null,
      };

  /// Presses "Sign in with EVE Online" with the tab [window] the press opened.
  Future<void> press(OpenedWindow? window, String returnTo) async {
    if (state.starting || state.signInAttempt != null) {
      window?.close();
      return;
    }
    // A write the tab left behind keeps being read, off the sign-in controls.
    if (state.attempt case final write?) _parked.add(write);
    state = SignInState(phase: state.phase, starting: true);
    final begin = await _account.beginWeb(WebAttemptKind.signIn, returnTo);
    if (!ref.mounted) return;
    switch (begin) {
      case WebBeginStarted(:final attempt):
        window?.navigate(attempt.url);
        state = SignInState(
          phase: SignInPhase.ready,
          attempt: TrackedAttempt(attempt),
        );
        _armExpiry(attempt, attemptExpiryCheck);
      case WebBeginRefused(:final reason):
        window?.close();
        state = SignInState(
          phase: SignInPhase.ready,
          words: reason == AccountNotice.busy
              ? SignInWords.busy
              : SignInWords.unavailable,
        );
    }
  }

  /// Presses a permission or add-character button.
  Future<void> pressWrite(
    WebAttemptKind kind,
    OpenedWindow? window, {
    PermissionTarget? target,
    Future<void> Function(WebAttempt, WebOutcomeKind?, bool)? onPermission,
    void Function(AccountNotice)? onRefusal,
  }) async {
    final shown = ref.read(accountProvider).connected;
    if (state.starting || state.attempt != null || shown == null) {
      window?.close();
      return;
    }
    final recordedRef = _referenceOf(shown);
    final recordedEpoch = ref.read(membershipEpochProvider);
    state = SignInState(phase: state.phase, starting: true);
    final begin = await _account.beginWeb(kind, '/', target: target);
    if (!ref.mounted) {
      window?.close();
      return;
    }
    if (target != null &&
        (recordedRef != _shownRef || recordedEpoch != _epoch)) {
      window?.close();
      state = SignInState(phase: state.phase);
      onRefusal?.call(AccountNotice.cancelled);
      return;
    }
    switch (begin) {
      case WebBeginStarted(:final attempt):
        window?.navigate(attempt.url);
        final tracked = TrackedAttempt(
          attempt,
          recordedRef: recordedRef,
          onPermission: onPermission,
          recordedEpoch: recordedEpoch,
        );
        state = SignInState(phase: state.phase, attempt: tracked);
        _parkForeignWrite();
        _armExpiry(attempt, attemptExpiryCheck);
      case WebBeginRefused(:final reason):
        window?.close();
        state = SignInState(phase: state.phase);
        if (onRefusal != null) {
          onRefusal(reason);
          if (reason == AccountNotice.signedOut) unawaited(check());
          return;
        }
        // A refusal for a live session is shown and never touches it.
        _announce(
          _PendingReload(
            switch (reason) {
              AccountNotice.busy => WriteWords.busy,
              AccountNotice.blocked when kind == WebAttemptKind.link =>
                WriteWords.notAdded,
              AccountNotice.blocked => WriteWords.notGranted,
              _ => WriteWords.unavailable,
            },
            recordedRef,
            recordedEpoch,
          ),
        );
        if (reason == AccountNotice.signedOut) unawaited(check());
    }
  }

  /// Hides the waiting note.
  ///
  /// A sign-in attempt's record ends with it, since the viewer check finds a
  /// sign-in; a permission or link keeps its record until an outcome is read
  /// (design D10).
  void cancel() {
    final tracked = state.attempt;
    if (tracked == null) return;
    state = SignInState(
      phase: state.phase,
      starting: state.starting,
      attempt: tracked.attempt.kind == WebAttemptKind.signIn
          ? null
          : tracked.copyWith(shown: false),
      words: state.words,
      notice: state.notice,
    );
  }

  /// Checks again after the server could not be reached.
  Future<void> tryAgain() {
    state = SignInState(
      phase: SignInPhase.confirming,
      starting: state.starting,
      attempt: state.attempt,
      words: state.words,
      notice: state.notice,
    );
    return check();
  }

  /// Removes the notice over the frame.
  void dismissNotice() {
    if (state.notice == null) return;
    state = SignInState(
      phase: state.phase,
      starting: state.starting,
      attempt: state.attempt,
      words: state.words,
    );
  }
}

/// A write outcome whose words wait for the views to reload.
final class _PendingReload {
  const _PendingReload(
    this.words,
    this.sessionRef,
    this.epoch, {
    this.addition,
    this.unknownLink = false,
  });
  final AccountAddition? addition;
  final bool unknownLink;

  final WriteWords words;

  /// The session the write was recorded for.
  final String? sessionRef;

  /// The membership epoch the words belong to.
  final int epoch;
}
