import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:kaname_client/kaname_client.dart';
import 'package:kaname_esi/kaname_esi.dart' show EsiRefusalReason;
import 'package:kaname_esi_sso/kaname_esi_sso.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../server/data/server_address.dart';
import '../../server/logic/server_status.dart';
import '../data/account_types.dart';
import '../data/character_access.dart';
import '../data/connected_account.dart';
import '../data/desktop_platform.dart';
import '../data/member_account_client.dart';
import '../data/native_installation.dart';
import '../data/native_records.dart';
import '../data/native_return.dart';
import '../data/phone_return.dart';
import '../data/session_credential.dart';
import '../data/web_session_platform.dart';
import 'native_installation.dart';
import 'session_platform.dart';

part 'native_attempt.dart';

/// A confirmed request's effects. On a lost reply only the local half is known.
typedef RemovalEffect = ({
  String name,
  bool local,
  bool server,
  bool independent,
  bool undo,
});

/// The confirmation never treats a lost reply as a refusal.
enum UnlinkOutcome { closed, removed, refused, localFailure, locallyRemoved }

/// An unlink check bound to one credential and membership view. Only the
/// older server's explicitly confirmed keep-only path lacks [details].
final class UnlinkReview {
  const UnlinkReview._(
    this._actor,
    this._membership,
    this._expectedMain,
    this.character,
    this.details,
    this._desktop,
    this.local,
  );
  final ConnectedSession _actor;
  final int _membership;
  final String? _expectedMain;
  final CharacterDesktop? _desktop;

  /// The checked target, never inferred from who signed in.
  final MemberCharacter character;

  /// Server authority and the exact assignment at preflight.
  final CharacterInfo? details;

  /// The original computer's evidence, never sent to the server.
  final LocalReading? local;

  /// The control which needs to settle before offering removal.
  bool get unresolved => switch (local?.phase) {
    LocalPhase.taking || LocalPhase.stopping || LocalPhase.stopped => true,
    _ => false,
  };

  /// Only a matching reservation can erase the original computer's grant.
  bool get here =>
      details?.phase == ReadingPhase.deviceReserved &&
      local?.assignment?.toString() == details?.generation &&
      switch (local?.phase) {
        LocalPhase.active || LocalPhase.blocked || LocalPhase.reserved => true,
        _ => false,
      };

  /// No choice is offered for an unfinished move on this computer.
  bool get canRemove =>
      !unresolved && (here ? local!.canRemove : details?.canRemove == true);
}

/// Sign-in and active action states. Secrets remain in the data boundary.
sealed class AccountState {
  const AccountState(this.connected);

  /// The current connected session for this configured server only.
  final ConnectedSession? connected;
}

/// Native startup status, independent of the public health endpoint.
enum NativeCheck {
  /// No restore is outstanding.
  ready,

  /// Reading the journal or confirming the viewer.
  checking,

  /// A saved credential exists but has not been confirmed.
  unreachable,

  /// Secure storage could not be read.
  locked,

  /// No safe way to exclude an existing saved sign-in.
  blocked,
}

/// Nothing running; contains the last fixed notice and optional skills result.
final class AccountIdle extends AccountState {
  /// Creates a displayable account state.
  const AccountIdle({
    ConnectedSession? connected,
    this.notice = AccountNotice.none,
    this.sessionEnded = false,
    this.check = NativeCheck.ready,
    this.localDeletionDenied = false,
    this.interruptedDeletion = false,
    this.loss,
    this.addition,
    this.unknownLink = false,
    this.rosterAction = false,
    this.removedSigner,
    this.removed,
    this.unconfirmedRemoval,
    this.skills,
    this.refusal,
    this.solo = false,
  }) : super(connected);

  /// A saved credential never appears in view state.
  final NativeCheck check;

  /// Session ended while the original computer was erasing its grant.
  final bool interruptedDeletion;

  /// In-process marker for this transition, never a credential or character.
  final Object? loss;

  /// Result of this app's identity approval, if any.
  final AccountAddition? addition;

  /// The app has to reload before describing an uncertain Add.
  final bool unknownLink;

  /// The last action came from Add or Make main, not a Settings control.
  final bool rosterAction;

  /// A confirmed self-removal, cleared as soon as the pilot signs in.
  final String? removedSigner;

  /// Confirmed unlink feedback for this same signed-in account.
  final RemovalEffect? removed;

  /// A lost reply after exact revocation, with no replacement session.
  final RemovalEffect? unconfirmedRemoval;

  /// Fixed action outcome.
  final AccountNotice notice;

  /// A previously shown session ended involuntarily. A successful self-unlink
  /// or explicit sign-out must not display this explanation.
  final bool sessionEnded;

  /// A confirmed local deletion followed by a definite unlink denial. No
  /// character or account identity is retained on the signed-out surface.
  final bool localDeletionDenied;

  /// Last skills result for the same viewer only.
  final SkillStats? skills;

  /// Last refusal for the same viewer and mode, if a scheduler declined.
  final SkillsRefusal? refusal;

  /// Whether that result came from the desktop holder.
  final bool solo;
}

/// An app action is running without concurrent credential changes.
final class AccountWorking extends AccountState {
  /// [native] allows the desktop browser attempt to be cancelled.
  const AccountWorking(
    super.connected, {
    this.native = false,
    this.soloSkills = false,
    this.membershipWrite = false,
  });

  /// A native PKCE attempt can be cancelled.
  final bool native;

  /// An admitted solo skills read, which cannot be cancelled.
  final bool soloSkills;

  /// Connected membership views stay suspended until this mutation settles.
  final bool membershipWrite;
}

/// The session an ambiguous unlink acted under, which only exact revocation
/// can settle. It is compared by identity.
final class _Revocation {
  _Revocation(ConnectedSession this.former, this.removal)
    : base = former.base,
      credential = former.credential;

  _Revocation.reloaded(this.base, this.credential)
    : removal = null,
      former = null;

  final RemovalEffect? removal;
  final Uri base;
  final SessionCredential credential;
  final ConnectedSession? former;

  Future<bool> revoke(http.Client client) => ConnectedAccount(
    base,
    client,
    native: credential is BearerCredential,
  ).revokeCredential(credential);
}

/// The previous unlink may have committed. Only exact revocation can leave
/// this state; [AccountState.connected] never exposes the former session.
final class AccountUnlinkRecovery extends AccountState {
  const AccountUnlinkRecovery._(
    this._target, {
    this.revoking = false,
    this._desktopAction,
  }) : super(null);

  final _Revocation _target;

  /// Not persisted alongside the reference, nor shown to a new viewer.
  RemovalEffect? get removal => _target.removal;

  /// Prevents concurrent revocation requests for the same session.
  final bool revoking;

  final AccountState? _desktopAction;

  /// Native actions remain independent of the connected revocation result.
  AccountState get desktopAction => _desktopAction ?? const AccountIdle();
}

/// The app has hidden the viewer and may only retry exact revocation.
final class AccountSignOutUnconfirmed extends AccountState {
  const AccountSignOutUnconfirmed._(this._credential, {this.sending = false})
    : super(null);
  final SessionCredential _credential;

  /// The browser's non-secret reference. Never expose a native token.
  String? get sessionRef => switch (_credential) {
    BrowserCookieCredential(:final sessionRef) => sessionRef,
    BearerCredential() => null,
  };

  /// Whether a request is in flight.
  final bool sending;
}

/// A web tab ended a session, and the viewer check that says which session
/// the browser holds now could not be answered.
///
/// It shows as unreachable, never as signed out, because the cookie may name
/// another session. Only a viewer check leaves it; the end is not sent again.
final class AccountViewerUnconfirmed extends AccountState {
  /// Creates the state.
  const AccountViewerUnconfirmed._([this._removal]) : super(null);
  final RemovalEffect? _removal;
}

/// What a web tab's viewer check found.
sealed class ViewerCheck {
  const ViewerCheck();
}

/// The browser holds [session], now the tab's session.
final class ViewerCheckSession extends ViewerCheck {
  /// Carries the adopted session.
  const ViewerCheckSession(this.session);

  /// The session the tab now shows.
  final ConnectedSession session;
}

/// The server confirmed that the browser holds no session.
final class ViewerCheckNone extends ViewerCheck {
  /// Creates the result.
  const ViewerCheckNone();
}

/// The reply settled nothing.
final class ViewerCheckUnknown extends ViewerCheck {
  /// Creates the result.
  const ViewerCheckUnknown();
}

/// No check ran: the tab is busy, native, or the target changed.
final class ViewerCheckSkipped extends ViewerCheck {
  /// Creates the result.
  const ViewerCheckSkipped();
}

/// One in-memory session and sign-in flow per app instance.
final accountProvider = NotifierProvider<AccountNotifier, AccountState>(
  AccountNotifier.new,
);

/// Whether this platform can offer the local EVE controls.
final desktopHolderSupportedProvider = Provider<bool>(
  (ref) => hasDesktopHolder,
);

/// One credential runtime per desktop process, independent of server target.
final desktopAccountProvider = FutureProvider<DesktopAccount?>((ref) async {
  final desktop = await ref
      .watch(nativeInstallationProvider)
      ?.openHolder
      ?.call();
  if (!ref.mounted) {
    await desktop?.close();
    return null;
  }
  if (desktop != null) ref.onDispose(() => unawaited(desktop.close()));
  return desktop;
});

/// Localized Settings and scoped views use the same verified session instance.
final connectedAccountSessionProvider = Provider<ConnectedSession?>(
  (ref) => ref.watch(accountProvider.select((state) => state.connected)),
);

/// The credential and origin of the connected session, which a reload of the
/// same session's holder and permissions leaves equal.
final connectedAccountBindingProvider =
    Provider<({Uri base, SessionCredential credential})?>(
      (ref) => ref.watch(
        accountProvider.select(
          (state) => switch (state.connected) {
            final session? => (
              base: session.base,
              credential: session.credential,
            ),
            null => null,
          },
        ),
      ),
    );

/// A read fence shared by connected roster and history, not by solo views.
final membershipReadSuspendedProvider = Provider<bool>(
  (ref) => ref.watch(
    accountProvider.select(
      (state) =>
          state is AccountWorking && state.membershipWrite ||
          state is AccountUnlinkRecovery,
    ),
  ),
);

/// Changes after a confirmed membership result without changing the bearer.
final membershipEpochProvider = NotifierProvider<MembershipEpoch, int>(
  MembershipEpoch.new,
);

/// Issues an in-memory invalidation epoch, never holding any account data.
final class MembershipEpoch extends Notifier<int> {
  @override
  int build() => 0;

  /// Fences all in-flight roster and history replies from earlier epochs.
  void advance() => state++;
}

/// One generated client for the current connected viewer and configured origin.
final memberAccountClientProvider = Provider.autoDispose<MemberAccountClient?>((
  ref,
) {
  // Bound to the exact credential and its origin, not to the viewer object: a
  // reload that changed only the holder or permissions keeps the client and so
  // the roster's pages (design D12).
  final bound = ref.watch(connectedAccountBindingProvider);
  final target = ref.watch(serverTargetProvider);
  if (bound == null || target is! ConfiguredServer) return null;
  final (:base, :credential) = bound;
  if (base != target.uri) return null;
  final client = MemberAccountClient(
    target.uri,
    credential,
    factory: ref.watch(kanameClientFactoryProvider),
  );
  ref.onDispose(client.close);
  return client;
});

/// What the current installation can retain after the app closes.
enum SessionSave {
  /// No message for this viewer.
  none,

  /// Normal local-stack sessions are deliberately ephemeral.
  local,

  /// The app has a usable session but could not save it.
  temporary,

  /// A requested retry also failed.
  failed,

  /// Read-back succeeded after a manual retry.
  saved,
}

/// Save notices survive viewer refresh, but never a change of identity.
final sessionSaveProvider = NotifierProvider<SessionSaveNotice, SessionSave>(
  SessionSaveNotice.new,
);

/// The notice belongs to the confirmed credential, not to an individual page.
final class SessionSaveNotice extends Notifier<SessionSave> {
  Timer? _timer;
  @override
  SessionSave build() {
    ref.watch(serverTargetProvider);
    ref.onDispose(() => _timer?.cancel());
    return SessionSave.none;
  }

  /// Dismiss the whole result, including any guest wording.
  void dismiss() => state = SessionSave.none;

  void _report(SessionSave outcome) {
    _timer?.cancel();
    state = outcome;
    if (outcome == SessionSave.saved) {
      _timer = ref.read(accountTimersProvider)(
        const Duration(milliseconds: 2600),
        dismiss,
      );
    }
  }
}

/// Owns viewer epochs across sign-out, changing servers and delayed reads.
final class AccountNotifier extends Notifier<AccountState> {
  ConnectedAccount? _api;
  ServerTarget? _target;
  WebSessionPlatform? _web;
  int _epoch = 0;
  ({String origin, SessionCredential credential, Future<void> check})?
  _checking;
  Timer? _retryTimer;
  int _failures = 0;

  // Keep the unresolved operation for this exact API prefix, never for a
  // different installation on the same origin.
  final _pendingUnlinks = <Uri, AccountUnlinkRecovery>{};

  @override
  AccountState build() {
    _epoch++;
    _api = null;
    _erasure = null;
    _checking = null;
    _failures = 0;
    _retryTimer?.cancel();
    _retryTimer = null;
    ref.onDispose(() => _retryTimer?.cancel());
    final web = _web = ref.watch(webSessionPlatformProvider);
    final target = _target = ref.watch(serverTargetProvider);
    if (target case ConfiguredServer(:final uri)) {
      if (web == null || web.pageOrigin == uri.origin) {
        final client =
            web?.routeClient() ?? ref.watch(connectedTransportProvider)();
        ref.onDispose(client.close);
        _api = ConnectedAccount(uri, client, native: web == null);
      }
    }
    _sessionSlot = null;
    _saving = false;
    _retrying = false;
    final base = target is ConfiguredServer ? target.uri : null;
    if (web == null && ref.watch(nativeInstallationProvider) != null) {
      _pendingUnlinks.clear();
    }
    if (web == null && _pendingUnlinks[base] == null) {
      final native = ref.watch(nativeInstallationProvider);
      if (native != null) {
        final base = target is ConfiguredServer ? target.uri : null;
        try {
          native.prepare(base);
        } on Object {
          if (base != null && native.persists(base)) {
            return const AccountIdle(check: NativeCheck.blocked);
          }
        }
        if (base != null && native.persists(base)) {
          final epoch = _epoch;
          unawaited(Future.microtask(() => _restore(native, epoch)));
          return const AccountIdle(check: NativeCheck.checking);
        }
      }
    }
    var resume = false;
    if (web != null && _api != null && target is ConfiguredServer) {
      final subscriptions = [
        web.wakeups.focus.listen((_) => _wake()),
        web.wakeups.online.listen((_) => _wake()),
      ];
      ref.onDispose(() {
        for (final subscription in subscriptions) {
          unawaited(subscription.cancel());
        }
      });
      // A reload forgets sign-out state but not an unlink that may have been
      // sent: the marker in sessionStorage says to recover it first.
      if (!_pendingUnlinks.containsKey(target.uri)) {
        if (web.markers.read() case final reference?) {
          _pendingUnlinks[target.uri] = AccountUnlinkRecovery._(
            _Revocation.reloaded(
              target.uri,
              BrowserCookieCredential(reference),
            ),
          );
          resume = true;
        }
      }
    }
    if (resume) {
      unawaited(
        Future<void>.microtask(() async {
          if (ref.mounted) await recoverUnlink();
        }),
      );
    }
    return _pendingUnlinks[base] ?? const AccountIdle();
  }

  SlotEntry? _sessionSlot;
  bool _saving = false;

  /// Retry this bearer only. A server or credential change cancels publication.
  Future<void> retrySave() async {
    final current = state.connected;
    if (current == null || _saving || state is! AccountIdle) return;
    final native = ref.read(nativeInstallationProvider);
    if (native == null ||
        native.changing != null ||
        !native.persists(current.base)) {
      return;
    }
    await _save(native, current, retry: true);
  }

  Future<void> _save(
    NativeInstallation native,
    ConnectedSession session, {
    bool retry = false,
  }) async {
    final active = ref;
    final target = _target;
    final credential = session.credential;
    if (credential is! BearerCredential) return;
    final notices = ref.read(sessionSaveProvider.notifier);
    if (!native.persists(session.base)) {
      notices._report(SessionSave.local);
      return;
    }
    var journal = native.store;
    var saved = false;
    _saving = true;
    try {
      if (retry) {
        if (journal == null) {
          journal = await native.reopen!().timeout(storageDeadline);
        } else {
          await journal.retryLease().timeout(storageDeadline);
        }
        await native.changing;
        if (!active.mounted ||
            target != _target ||
            state.connected?.credential != credential) {
          return;
        }
        if (native.store == null) {
          final slot = journal.slot(SessionSlot.session);
          if (slot.state != SlotState.empty) {
            throw StateError('Storage changed');
          }
          native.store = journal;
          _sessionSlot = slot;
        }
      }
      final expected = _sessionSlot;
      if (journal != null &&
          expected != null &&
          journal.slot(SessionSlot.session) == expected) {
        final pending = journal.save(
          expected,
          SavedSession(session.base, credential.token),
        );
        pending.ignore(); // The reservation read can itself fail.
        final reserved = _sessionSlot = journal.slot(SessionSlot.session);
        final verified = await pending.timeout(storageDeadline);
        await native.changing;
        if (active.mounted &&
            reserved == _sessionSlot &&
            verified != null &&
            journal.slot(SessionSlot.session) == verified) {
          _sessionSlot = verified;
          saved = true;
        }
      }
    } on Object {
      // A late keyring reply must not publish after the caller's deadline.
      final entry = _sessionSlot;
      if (active.mounted && journal != null && entry != null) {
        if (entry.state == SlotState.suspended) {
          _forgetSession();
        }
      }
    } finally {
      if (active.mounted) _saving = false;
    }
    if (!active.mounted ||
        target != _target ||
        state.connected?.credential != credential) {
      return;
    }
    notices._report(
      saved
          ? (retry ? SessionSave.saved : SessionSave.none)
          : (retry ? SessionSave.failed : SessionSave.temporary),
    );
  }

  Future<SlotFence?> _beforeReplacement(NativeInstallation native) async {
    final journal = native.store;
    if (journal == null) {
      if (await native.sessionAbsent?.call().timeout(storageDeadline) == true) {
        return null;
      }
      throw StateError('Cannot rule out a previous session');
    }
    const key = SessionSlot.session;
    final previous = journal.slot(key);
    if (_sessionSlot != null && _sessionSlot != previous) {
      throw StateError('Session changed');
    }
    _sessionSlot = previous;
    if (previous.state != SlotState.eligible) return null;
    final fence = await journal.fence(key, previous).timeout(storageDeadline);
    if (fence == null) throw StateError('Cannot suspend saved session');
    return fence;
  }

  bool _retrying = false;

  /// Retry storage or the viewer without starting another browser flow.
  Future<void> retryRestore() async {
    final native = ref.read(nativeInstallationProvider);
    if (native == null ||
        state is! AccountIdle ||
        state.connected != null ||
        native.changing != null) {
      return;
    }
    if (_retrying) return;
    _retrying = true;
    final active = ref;
    try {
      await _restore(native, ++_epoch, retry: true);
    } finally {
      if (active.mounted) _retrying = false;
    }
  }

  Future<void> _restore(
    NativeInstallation native,
    int epoch, {
    bool retry = false,
  }) async {
    if (!_current(epoch)) return;
    final api = _api!;
    final base = (_target! as ConfiguredServer).uri;
    const key = SessionSlot.session;
    try {
      var journal = native.store;
      if (journal == null) {
        try {
          journal = await native.reopen!().timeout(storageDeadline);
        } on Object {
          final absent = await native.sessionAbsent?.call().timeout(
            storageDeadline,
          );
          if (_current(epoch)) {
            state = AccountIdle(
              check: absent == true ? NativeCheck.ready : NativeCheck.blocked,
            );
          }
          return;
        }
        native.store = journal;
        if (!_current(epoch)) return;
        native.prepare(base);
      } else if (retry) {
        await journal.retryLease().timeout(storageDeadline);
        await native.changing;
        if (!_current(epoch)) return;
      }
      final original = _sessionSlot = journal.slot(key);
      final recovery = original.state == SlotState.revokeOnly;
      final record = await journal
          .restore(
            key,
            base,
            state: recovery ? SlotState.revokeOnly : SlotState.eligible,
          )
          .timeout(storageDeadline);
      await native.changing;
      if (!_current(epoch)) return;
      final entry = _sessionSlot = journal.slot(key);
      if (record is SavedSession && recovery && entry == original) {
        final pending = AccountUnlinkRecovery._(
          _Revocation.reloaded(base, BearerCredential(record.bearer)),
        );
        _pendingUnlinks[base] = pending;
        state = pending;
        await recoverUnlink();
        return;
      }
      if (record is! SavedSession ||
          entry.state != SlotState.eligible ||
          original != entry) {
        state = const AccountIdle();
        return;
      }
      final reply = await api.confirmBearer(record.bearer);
      await native.changing;
      if (!_current(epoch)) return;
      if (journal.slot(key) != _sessionSlot) {
        state = const AccountIdle();
        return;
      }
      switch (reply) {
        case ViewerRefreshUpdated(:final session):
          state = AccountIdle(connected: session);
        case ViewerRefreshInvalid():
          _forgetSession();
          state = const AccountIdle(sessionEnded: true);
        case ViewerRefreshUnavailable() || ViewerRefreshReplaced():
          state = const AccountIdle(check: NativeCheck.unreachable);
      }
    } on Object {
      if (_current(epoch)) {
        state = AccountIdle(
          check: _sessionSlot == null
              ? NativeCheck.blocked
              : NativeCheck.locked,
        );
      }
    }
  }

  /// Whether connected auth may send credentials to the configured origin.
  bool get canConnect => _api?.secure ?? false;

  /// Reserves on the captured server. Only the flow owner launches a browser.
  Future<(AccountNotice, ConnectedAttempt?)> reserve({
    required NativeDelivery delivery,
    int? port,
    bool link = false,
    PermissionTarget? target,
    void Function()? unsupported,
  }) async {
    final before = state;
    final actor = before.connected;
    final api = actor?.authority ?? _api;
    if (before is! AccountIdle ||
        before.check == NativeCheck.checking ||
        before.check == NativeCheck.unreachable ||
        before.check == NativeCheck.blocked ||
        ref.read(nativeInstallationProvider)?.changing != null ||
        api == null ||
        !api.secure ||
        (link || target != null) && actor == null) {
      return (AccountNotice.unavailable, null);
    }
    final epoch = _epoch;
    final (notice, attempt) = await api.start(
      delivery: delivery,
      port: port,
      link: link,
      session: link || target != null ? actor : null,
      target: target,
      unsupported: unsupported,
    );
    if (attempt == null &&
        _current(epoch) &&
        link &&
        actor != null &&
        _linkRefused(notice)) {
      final checked = await _checkViewerAfterRefusal(actor, notice);
      if (_current(epoch)) {
        final lost = checked == AccountNotice.signedOut;
        if (lost) _forgetSession();
        state = AccountIdle(
          connected: lost ? null : actor,
          rosterAction: true,
          sessionEnded: lost,
          notice: checked,
        );
      }
      return (checked, null);
    }
    return (notice, attempt);
  }

  static bool _linkRefused(AccountNotice notice) =>
      notice == AccountNotice.blocked || notice == AccountNotice.signedOut;

  static Future<AccountNotice> _checkViewerAfterRefusal(
    ConnectedSession session,
    AccountNotice outcome,
  ) async => switch (await session.refresh()) {
    ViewerRefreshInvalid() ||
    ViewerRefreshReplaced() => AccountNotice.signedOut,
    _ when outcome == AccountNotice.signedOut => AccountNotice.unavailable,
    _ => outcome,
  };

  /// Submits the matching proof; the waiting owner admits just one answer.
  Future<void> complete(
    ConnectedAttempt attempt, {
    required String code,
    NativeReceipt? receipt,
    bool Function()? canSubmit,
  }) async {
    final before = state;
    final api = before.connected?.authority ?? _api;
    if (before is! AccountIdle || api == null) return;
    final native = before.connected == null
        ? ref.read(nativeInstallationProvider)
        : null;
    if (native?.changing != null) return;
    if (native != null) {
      ref.read(sessionSaveProvider.notifier)._report(SessionSave.none);
    }
    final epoch = ++_epoch;
    state = AccountWorking(before.connected);
    SlotFence? predecessor;
    if (native != null && native.persists((_target! as ConfiguredServer).uri)) {
      try {
        predecessor = await _beforeReplacement(native);
        await native.changing;
        if (!_current(epoch)) return;
        if (predecessor != null) _sessionSlot = predecessor.entry;
      } on Object {
        if (_current(epoch)) {
          state = const AccountIdle(check: NativeCheck.blocked);
        }
        return;
      }
    }
    if (canSubmit?.call() == false) {
      if (predecessor != null) {
        try {
          if (predecessor.rollback()) {
            _sessionSlot = native!.store!.slot(SessionSlot.session);
          }
        } on Object {
          state = const AccountIdle(check: NativeCheck.blocked);
          return;
        }
      }
      state = before;
      return;
    }
    AccountAddition? addition;
    final (outcome, updated) = await api.complete(
      attempt,
      code: code,
      receipt: receipt,
      session: before.connected,
      onAddition: (answer) => addition = answer,
    );
    await native?.changing;
    if (!_current(epoch)) return;
    var restored = false;
    if (predecessor != null &&
        (outcome == AccountNotice.pending ||
            outcome == AccountNotice.blocked)) {
      try {
        if (predecessor.rollback()) {
          _sessionSlot = native!.store!.slot(SessionSlot.session);
          restored = true;
        }
      } on Object {
        // A failed rollback is not evidence that the old session is usable.
        state = const AccountIdle(check: NativeCheck.blocked);
        return;
      }
    }
    var notice = outcome;
    final session = before.connected;
    if (session != null && attempt.linking && _linkRefused(outcome)) {
      notice = await _checkViewerAfterRefusal(session, outcome);
      if (!_current(epoch)) return;
    }
    if (session != null && notice == AccountNotice.signedOut) _forgetSession();
    final unknownLink = attempt.linking && notice == AccountNotice.unavailable;
    if (notice == AccountNotice.memberLinked ||
        unknownLink ||
        addition is RefusedAddition &&
            (addition! as RefusedAddition).changedOwner) {
      ref.read(membershipEpochProvider.notifier).advance();
    }
    state = switch (notice) {
      AccountNotice.signedOut => AccountIdle(
        sessionEnded: before.connected != null,
        notice: AccountNotice.signedOut,
      ),
      _ => AccountIdle(
        connected: updated ?? before.connected,
        check: restored ? before.check : NativeCheck.ready,
        notice:
            attempt.linking &&
                notice == AccountNotice.blocked &&
                _nativeRefusal(receipt?.decision) != null
            ? AccountNotice.none
            : notice,
        addition: addition,
        unknownLink: unknownLink,
        rosterAction: attempt.linking,
      ),
    };
    if (updated != null) receipt?.takeIssued();
    if (native != null && updated != null) {
      await _save(native, updated);
    }
  }

  /// Changes the designated main without changing the connected bearer.
  Future<void> makeMain(String character) async {
    await _changeMember(character);
  }

  /// Submit only the main and target revision that the pilot inspected.
  Future<MemberAccountStatus?> chooseMain(
    PermissionTarget target,
    String expectedMain,
  ) => _changeMember(
    target.characterId,
    revision: target.revision,
    expectedMain: expectedMain,
  );

  /// Undo uses the same pre-dispatch write barrier as an ordinary unlink.
  Future<UndoResult> undo(AddedCharacter addition) async {
    var result = UndoResult.refused;
    await _changeMember(
      addition.characterId,
      undo: addition,
      onUndo: (answer) => result = answer,
      effect: (
        name: addition.name,
        server: false,
        local: false,
        independent: false,
        undo: true,
      ),
    );
    return result;
  }

  /// Checks access before opening a permission choice. A generic HTTP error
  /// or a failed viewer check never enables an old, keep-only write.
  Future<UnlinkReview?> checkUnlink(
    MemberCharacter character, {
    String? expectedMain,
  }) async {
    final session = state.connected;
    if (state is! AccountIdle || session == null) return null;
    final epoch = ref.read(membershipEpochProvider);
    bool current() =>
        ref.mounted &&
        state is AccountIdle &&
        _shown(session) &&
        epoch == ref.read(membershipEpochProvider);
    final reply = await session.details(character.characterId);
    if (!current()) return null;
    final info = reply.info;
    if (info == null) {
      if (reply.failure == AccessResult.signedOut) await checkSession(session);
      if (reply.failure != AccessResult.unsupported ||
          session.pilot.orderedAccount) {
        return null;
      }
      final viewer = await session.refresh();
      if (!current()) return null;
      if (viewer is! ViewerRefreshUpdated) {
        if (viewer is ViewerRefreshInvalid || viewer is ViewerRefreshReplaced) {
          await checkSession(session);
        }
        return null;
      }
      return UnlinkReview._(session, epoch, null, character, null, null, null);
    }
    if (session.pilot.orderedAccount &&
        (expectedMain == null || info.consequence == null)) {
      return null;
    }
    final desktop = await ref.read(desktopAccountProvider.future);
    if (!current()) return null;
    final computer = desktop is CharacterDesktop ? desktop : null;
    final local = await computer?.localReading(
      session.origin,
      character.characterId,
    );
    if (!current() || local?.phase == LocalPhase.inaccessible) return null;
    return UnlinkReview._(
      session,
      epoch,
      session.pilot.orderedAccount ? expectedMain : null,
      MemberCharacter(
        characterId: character.characterId,
        name: info.pilot.name,
        blocked: info.blocked,
      ),
      info,
      computer,
      local,
    );
  }

  /// Erases on the original computer first. A rejection cannot reinstall it.
  Future<UnlinkOutcome> unlink(
    UnlinkReview review, {
    required bool removePermissions,
  }) async {
    final generation = _epoch;
    final actor = review._actor;
    final id = review.character.characterId;
    bool eligible() =>
        _current(generation) &&
        state is AccountIdle &&
        _shown(actor) &&
        ref.read(membershipEpochProvider) == review._membership;
    if (!eligible() || removePermissions && !review.canRemove) {
      return UnlinkOutcome.closed;
    }
    final effect = (
      name: review.character.name,
      undo: false,
      local: removePermissions && review.here,
      server: removePermissions && !review.here,
      independent:
          review.local?.independent == true ||
          review.details?.phase == ReadingPhase.toDevice,
    );
    MemberAccountStatus? result;
    final marker = Object();
    Future<void> send() async {
      if (eligible()) {
        result = await _changeMember(id, review: review, effect: effect);
      } else if (effect.local &&
          ref.mounted &&
          state is AccountIdle &&
          identical(marker, (state as AccountIdle).loss)) {
        state = const AccountIdle(
          notice: AccountNotice.signedOut,
          sessionEnded: true,
          interruptedDeletion: true,
        );
      }
    }

    final local = review.local;
    if (local != null && (review.here || review.unresolved)) {
      if (_erasure != null) return UnlinkOutcome.closed;
      if (effect.local) _erasure = (actor: actor, marker: marker);
      final bool ok;
      try {
        ok = await review._desktop!.withUnlink(
          actor.origin,
          id,
          local,
          erase: effect.local,
          send: send,
        );
      } finally {
        if (identical(_erasure?.marker, marker)) _erasure = null;
      }
      if (!ok) {
        return effect.local
            ? UnlinkOutcome.localFailure
            : UnlinkOutcome.refused;
      }
    } else {
      await send();
    }
    if (!ref.mounted || !_shown(actor)) return UnlinkOutcome.closed;
    if (result == MemberAccountStatus.unlinked) return UnlinkOutcome.removed;
    if (effect.local) return UnlinkOutcome.locallyRemoved;
    return result == MemberAccountStatus.refused
        ? UnlinkOutcome.refused
        : UnlinkOutcome.closed;
  }

  Future<MemberAccountStatus?> _changeMember(
    String character, {
    UnlinkReview? review,
    String? expectedMain,
    String? revision,
    AddedCharacter? undo,
    void Function(UndoResult)? onUndo,
    RemovalEffect? effect,
  }) async {
    final unlink = review != null || undo != null;
    final before = state;
    final session = before.connected;
    final target = _target;
    if (before is! AccountIdle ||
        session == null ||
        target is! ConfiguredServer) {
      return null;
    }
    final credential = session.credentialFor(target.uri);
    if (credential == null) return null;
    final epoch = ++_epoch;
    SlotFence? protection;
    if (unlink) {
      _failures = 0;
      // The marker is the only thing a reload keeps of an unlink in flight, so
      // it is written first, and an unlink whose marker did not take is not
      // sent (design D9).
      if (credential is BrowserCookieCredential &&
          !(_web?.markers.write(credential.sessionRef) ?? false)) {
        state = AccountIdle(
          connected: session,
          notice: AccountNotice.unavailable,
        );
        return null;
      }
      if (credential is BearerCredential) {
        final native = ref.read(nativeInstallationProvider);
        if (native?.changing != null || _saving) return null;
        final entry = _sessionSlot;
        if (entry != null && entry.state == SlotState.eligible) {
          state = AccountWorking(session, membershipWrite: true);
          try {
            protection = await native!.store!
                .fence(SessionSlot.session, entry, state: SlotState.revokeOnly)
                .timeout(storageDeadline);
            await native.changing;
            if (!_current(epoch)) return null;
            if (protection == null) throw StateError('Session changed');
            _sessionSlot = protection.entry;
          } on Object {
            if (_current(epoch)) {
              state = AccountIdle(
                connected: session,
                notice: AccountNotice.unavailable,
              );
            }
            return null;
          }
        }
      }
      _pendingUnlinks[session.base] = AccountUnlinkRecovery._(
        _Revocation(session, effect!),
      );
    }
    state = AccountWorking(session, membershipWrite: revision == null);
    MemberAccountStatus? result;
    if (undo != null) {
      final response = await session.undo(undo);
      onUndo!(response);
      result = switch (response) {
        UndoResult.undone => MemberAccountStatus.unlinked,
        UndoResult.refused || UndoResult.expired => MemberAccountStatus.refused,
        UndoResult.denied => null,
        UndoResult.unknown => MemberAccountStatus.unavailable,
      };
    } else {
      final source = MemberAccountClient(
        target.uri,
        credential,
        factory: ref.read(kanameClientFactoryProvider),
      );
      try {
        result = await (review != null
            ? source.unlink(
                character,
                checked: review.details,
                removePermissions: effect!.server,
                expectedMain: review._expectedMain,
              )
            : source.makeMain(
                character,
                revision: revision,
                expectedMain: expectedMain,
              ));
      } finally {
        source.close();
      }
    }
    if (!_current(epoch)) return null;
    ConnectedSession? replacement;
    if (result == null) {
      final check = await session.refresh();
      if (!_current(epoch)) return null;
      replacement = check is ViewerRefreshReplaced ? check.session : null;
      result = check is ViewerRefreshInvalid || replacement != null
          ? MemberAccountStatus.denied
          : MemberAccountStatus.unavailable;
    }
    if (unlink && result != MemberAccountStatus.unavailable) {
      _pendingUnlinks.remove(session.base);
      _web?.markers.clear();
      if (result == MemberAccountStatus.selfUnlinked ||
          result == MemberAccountStatus.denied) {
        _forgetSession();
      } else if (protection != null) {
        final journal = ref.read(nativeInstallationProvider)!.store!;
        try {
          if (protection.rollback()) {
            _sessionSlot = journal.slot(SessionSlot.session);
          }
        } on Object {
          // The session remains disarmed. Do not retry the membership write.
          _forgetSession();
        }
      }
    }
    ref.read(membershipEpochProvider.notifier).advance();
    if (replacement != null) {
      state = AccountIdle(connected: replacement);
      return null;
    }
    state = switch (result) {
      MemberAccountStatus.mainChanged ||
      MemberAccountStatus.unlinked => AccountIdle(
        connected: session,
        removed: undo == null ? effect : null,
        rosterAction: !unlink,
      ),
      MemberAccountStatus.selfUnlinked => AccountIdle(
        removedSigner: effect?.name,
        notice: AccountNotice.signedOut,
      ),
      MemberAccountStatus.denied when effect?.local == true =>
        const AccountIdle(
          notice: AccountNotice.signedOut,
          sessionEnded: true,
          localDeletionDenied: true,
        ),
      MemberAccountStatus.denied => _confirmedLoss(),
      MemberAccountStatus.mainRequired => AccountIdle(
        connected: session,
        notice: AccountNotice.memberMainRequired,
      ),
      MemberAccountStatus.refused => AccountIdle(
        connected: session,
        rosterAction: !unlink,
        notice: unlink || revision != null
            ? AccountNotice.none
            : AccountNotice.memberRefused,
      ),
      MemberAccountStatus.unavailable when unlink =>
        _pendingUnlinks[session.base]!,
      MemberAccountStatus.unavailable => AccountIdle(
        connected: session,
        rosterAction: true,
        notice: revision == null
            ? AccountNotice.unavailable
            : AccountNotice.none,
      ),
    };
    // A web tab ends the old session by its reference as soon as the unlink
    // is ambiguous, with no press, focus or reload; a failed attempt arms the
    // backoff (design D9).
    if (unlink &&
        credential is BrowserCookieCredential &&
        state is AccountUnlinkRecovery) {
      unawaited(recoverUnlink());
    }
    return result;
  }

  /// Ends the session an ambiguous unlink acted under, and nothing else.
  ///
  /// It never reads the roster or history and never resends the unlink. A
  /// native app uses the original bearer. A web tab ends the session by its
  /// reference, whatever the cookie holds, and retries until the server
  /// confirms: a 401, a 409 or a missing cookie proves nothing while the
  /// unlink may be pending (design D9).
  Future<void> recoverUnlink() async {
    final before = state;
    if (before is! AccountUnlinkRecovery || before.revoking) return;
    final target = before._target;
    final pending = _pendingUnlinks[target.base];
    if (pending == null ||
        pending.revoking ||
        !identical(pending._target, target)) {
      return;
    }
    _retryTimer?.cancel();
    _epoch++;
    final revoking = AccountUnlinkRecovery._(target, revoking: true);
    _pendingUnlinks[target.base] = revoking;
    state = AccountUnlinkRecovery._(
      target,
      revoking: true,
      desktopAction: before._desktopAction,
    );
    final active = ref;
    final client =
        _web?.routeClient() ?? ref.read(connectedTransportProvider)();
    final bool revoked;
    try {
      revoked = await target.revoke(client);
    } finally {
      client.close();
    }
    if (!active.mounted && target.credential is BearerCredential) return;
    if (!ref.mounted || _pendingUnlinks[target.base]?._target != target) return;
    if (revoked) {
      _pendingUnlinks.remove(target.base);
      if (target.credential is BrowserCookieCredential) {
        _web?.markers.clear();
      } else {
        _forgetSession();
      }
    } else {
      _pendingUnlinks[target.base] = pending;
    }
    if (ref.read(serverTargetProvider) case ConfiguredServer(:final uri)
        when uri == target.base) {
      if (state case final AccountUnlinkRecovery current
          when identical(current._target, target)) {
        if (!revoked) {
          state = AccountUnlinkRecovery._(
            target,
            desktopAction: current._desktopAction,
          );
          if (target.credential is BrowserCookieCredential) {
            _armRetry(recoverUnlink);
          }
        } else if (target.credential is BrowserCookieCredential) {
          _failures = 0;
          await _settleOnViewer(
            () =>
                state is AccountUnlinkRecovery &&
                identical((state as AccountUnlinkRecovery)._target, target),
            signedOut: AccountNotice.signedOut,
            removal: target.removal,
          );
        } else {
          state =
              current._desktopAction ??
              AccountIdle(
                notice: AccountNotice.signedOut,
                unconfirmedRemoval: target.removal,
              );
        }
      }
    }
  }

  /// Stops local PKCE. Connected attempts belong to [NativeFlow].
  void cancel() {
    if (_nativeState case AccountWorking(native: true)) {
      ref.read(desktopAccountProvider).value?.cancel();
    }
  }

  /// Drops authority immediately, then attempts to revoke the old server session.
  ///
  /// A web tab ends exactly the session it showed, by its reference. Pressed
  /// again while that is unconfirmed, it retries.
  Future<void> signOut() async {
    switch (state) {
      case AccountUnlinkRecovery() || AccountWorking(membershipWrite: true):
        return;
      case AccountSignOutUnconfirmed():
        return retrySignOut();
      default:
        break;
    }
    _epoch++;
    final former = state.connected;
    ref.read(desktopAccountProvider).value?.cancel();
    if (former == null) {
      state = const AccountIdle();
      return;
    }
    _failures = 0;
    await _endSession(former.credential);
  }

  /// Asks the original server to end only the named credential.
  Future<void> retrySignOut() {
    if (state case AccountSignOutUnconfirmed(
      :final _credential,
      sending: false,
    )) {
      return _endSession(_credential);
    }
    return Future.value();
  }

  // retire disarms synchronously, then queues exact cleanup. Keep the matching
  // entry for a retry if neither store is writable. Never wait for OS cleanup
  // before requesting revocation from the original server.
  void _forgetSession() {
    final current = _sessionSlot;
    if (current == null || current.state == SlotState.empty) return;
    final journal = ref.read(nativeInstallationProvider)?.store;
    if (journal == null) return;
    // Retirement already compares the exact generation. A failed local read
    // must not prevent revocation on the server or adopt a successor's token.
    journal.retire(SessionSlot.session, current).ignore();
    try {
      final next = journal.slot(SessionSlot.session);
      if (next.state == SlotState.empty) _sessionSlot = next;
    } on Object {
      // Keep the original generation for a retry if revocation also fails.
    }
  }

  Future<void> _endSession(SessionCredential credential) async {
    final api = _api;
    _retryTimer?.cancel();
    state = AccountSignOutUnconfirmed._(credential, sending: true);
    if (credential is BearerCredential) _forgetSession();
    final ended = api != null && await api.revokeCredential(credential);
    bool waiting() =>
        ref.mounted &&
        identical(api, _api) &&
        switch (state) {
          AccountSignOutUnconfirmed(_credential: final named) =>
            named == credential,
          _ => false,
        };
    if (!waiting()) return;
    if (!ended) {
      state = AccountSignOutUnconfirmed._(credential);
      if (credential is BrowserCookieCredential) _armRetry(retrySignOut);
      return;
    }
    _failures = 0;
    if (credential is BearerCredential) {
      _sessionSlot = null;
      state = const AccountIdle();
    } else {
      await _settleOnViewer(waiting, signedOut: AccountNotice.none);
    }
  }

  /// After the server confirmed a session ended, a fresh viewer check decides
  /// what the tab shows: the session the browser now holds, or the sign-in
  /// page. [stillWaiting] says the tab is still in the state that asked.
  Future<void> _settleOnViewer(
    bool Function() stillWaiting, {
    required AccountNotice signedOut,
    RemovalEffect? removal,
  }) async {
    final api = _api;
    if (api == null) return;
    final viewer = await api.cookieViewer();
    if (!ref.mounted || !identical(api, _api) || !stillWaiting()) return;
    _epoch++;
    ref.read(membershipEpochProvider.notifier).advance();
    state = switch (viewer) {
      WebViewerSession(:final session) => AccountIdle(connected: session),
      WebViewerNone() => AccountIdle(
        notice: signedOut,
        unconfirmedRemoval: removal,
      ),
      WebViewerUnknown() => AccountViewerUnconfirmed._(removal),
    };
  }

  ({ConnectedSession actor, Object marker})? _erasure;
  AccountIdle _confirmedLoss() {
    _forgetSession();
    return AccountIdle(
      loss: switch (_erasure) {
        (:final actor, :final marker) when _shown(actor) => marker,
        _ => null,
      },
      notice: AccountNotice.signedOut,
      sessionEnded: true,
    );
  }

  bool _shown(ConnectedSession captured) {
    final shown = state.connected;
    return shown != null &&
        shown.base == captured.base &&
        shown.credential == captured.credential;
  }

  /// Removes only the session that actually failed, not a newer viewer.
  void rejectConnected(ConnectedSession captured) {
    if (_shown(captured)) {
      _epoch++;
      state = _pendingUnlinks[captured.base] ?? _confirmedLoss();
    }
  }

  /// Checks which session the browser holds after a 401 or 409 (design D8).
  ///
  /// Adopts what the viewer reports: another session replaces [captured], no
  /// session signs the tab out, and an unavailable or unchanged reply changes
  /// nothing. It does nothing when [captured] is no longer the current
  /// session, so a late refusal cannot undo a newer session, and it never runs
  /// while a sign-out or recovery is unconfirmed.
  ///
  /// Compare origin and credential before and after the wait, not viewer
  /// identity. Only the completing check may clear its own slot.
  Future<void> checkSession(ConnectedSession captured) {
    if (!ref.mounted || !_shown(captured) || _unlinkInFlight) {
      return Future.value();
    }
    final pending = _checking;
    if (pending != null &&
        pending.origin == captured.origin &&
        pending.credential == captured.credential) {
      return pending.check;
    }
    late final Future<void> check;
    check = _check(captured).whenComplete(() {
      if (identical(_checking?.check, check)) _checking = null;
    });
    _checking = (
      origin: captured.origin,
      credential: captured.credential,
      check: check,
    );
    return check;
  }

  Future<void> _check(ConnectedSession captured) async {
    final target = _target;
    final result = await captured.refresh();
    if (!ref.mounted ||
        !_shown(captured) ||
        !identical(target, ref.read(serverTargetProvider)) ||
        _unlinkInFlight) {
      return;
    }
    switch (result) {
      case ViewerRefreshInvalid():
        _epoch++;
        state = _pendingUnlinks[captured.base] ?? _confirmedLoss();
      case ViewerRefreshReplaced(:final session):
        _epoch++;
        state = AccountIdle(connected: session);
      case ViewerRefreshUpdated(:final session)
          when state is AccountIdle &&
              identical(state.connected, captured) &&
              captured.pilot.orderedAccount != session.pilot.orderedAccount:
        _epoch++;
        state = AccountIdle(connected: session);
      case ViewerRefreshUpdated() || ViewerRefreshUnavailable():
        break;
    }
  }

  /// Whether an unlink holds the session. Its marker is stored and its reply
  /// may still come, so its own reply, or recovery after it, decides what the
  /// tab shows next: a check made for another call never adopts a replacement
  /// meanwhile (design D9). Making a main is not held back: it leaves no
  /// marker, and a refusal of its own settles it.
  bool get _unlinkInFlight => switch (state) {
    AccountWorking(:final connected?, membershipWrite: true) =>
      _pendingUnlinks.containsKey(connected.base),
    _ => false,
  };

  /// Asks the server which session the browser's cookie names and adopts it.
  ///
  /// Only an idle web tab adopts: while a sign-out or recovery is unconfirmed
  /// the tab must not take that session back (design D9). A session the tab
  /// already shows keeps its identity, so menus offered for it stay valid.
  Future<ViewerCheck> checkViewer() async {
    final api = _api;
    bool canCheck() =>
        state is AccountIdle || state is AccountViewerUnconfirmed;
    if (api == null || _web == null || !canCheck()) {
      return const ViewerCheckSkipped();
    }
    final epoch = _epoch;
    final viewer = await api.cookieViewer();
    if (!_current(epoch) || !identical(api, _api) || !canCheck()) {
      return const ViewerCheckSkipped();
    }
    switch (viewer) {
      case WebViewerSession(:final session):
        final shown = state.connected;
        if (shown == null ||
            shown.credential != session.credential ||
            shown.pilot.orderedAccount != session.pilot.orderedAccount ||
            shown.pilot.standing != session.pilot.standing) {
          _epoch++;
          state = AccountIdle(connected: session);
        }
        return ViewerCheckSession(state.connected!);
      case WebViewerNone():
        _epoch++;
        state = switch (state) {
          AccountIdle(sessionEnded: true) ||
          AccountIdle(removedSigner: != null) => state,
          AccountIdle(connected: != null) => _confirmedLoss(),
          AccountViewerUnconfirmed(_removal: final effect?) ||
          AccountIdle(unconfirmedRemoval: final effect?) => AccountIdle(
            notice: AccountNotice.signedOut,
            unconfirmedRemoval: effect,
          ),
          _ => const AccountIdle(),
        };
        return const ViewerCheckNone();
      case WebViewerUnknown():
        return const ViewerCheckUnknown();
    }
  }

  /// Reloads the shown session's viewer, holder and permissions.
  ///
  /// Another session in the cookie replaces the shown one and no session
  /// signs the tab out, as a session check does; the same session takes its
  /// fresh viewer. Used after a write outcome, where a reload is harmless
  /// (design D12). Returns false when the reload did not complete, because the
  /// account was busy or the server could not be reached, so the caller can
  /// try again.
  ///
  /// [checkingAccess] bounds a manual check even when transport cancellation
  /// is delayed. Only an in-time reply may update the captured account.
  Future<bool> reloadViewer({bool checkingAccess = false}) async {
    final captured = state.connected;
    final current = state;
    if (captured == null) return true;
    if (current is! AccountIdle) return false;
    final target = _target;
    final epoch = _epoch;
    final ViewerRefresh result;
    try {
      final read = captured.refresh();
      result = await (checkingAccess
          ? read.timeout(const Duration(seconds: 10))
          : read);
    } on TimeoutException {
      return false;
    }
    if (!ref.mounted ||
        (checkingAccess && (epoch != _epoch || !identical(current, state))) ||
        !identical(state.connected, captured) ||
        !identical(target, ref.read(serverTargetProvider))) {
      return true;
    }
    if (_unlinkInFlight) return false;
    switch (result) {
      case ViewerRefreshInvalid():
        _epoch++;
        state = _pendingUnlinks[captured.base] ?? _confirmedLoss();
      case ViewerRefreshReplaced(:final session):
        _epoch++;
        state = AccountIdle(connected: session);
      case ViewerRefreshUpdated(:final session):
        if (state case final AccountIdle idle) {
          state = AccountIdle(
            connected: session,
            notice: idle.notice,
            skills: idle.skills,
            refusal: idle.refusal,
            solo: idle.solo,
          );
        } else {
          return false;
        }
      case ViewerRefreshUnavailable():
        // The holder and permissions are still stale: not done.
        return false;
    }
    return true;
  }

  /// Starts a web attempt of [kind] for this tab, acting for the shown
  /// session when it is a permission or a link.
  Future<WebBegin> beginWeb(
    WebAttemptKind kind,
    String returnTo, {
    PermissionTarget? target,
  }) async {
    final api = _api;
    if (api == null || !api.secure) {
      return const WebBeginRefused(AccountNotice.unavailable);
    }
    return api.beginWeb(
      kind: kind,
      returnTo: returnTo,
      target: target,
      session: kind == WebAttemptKind.signIn ? null : state.connected,
    );
  }

  /// Asks the server how [attempt] settled.
  Future<WebOutcome> readWebOutcome(WebAttempt attempt) async {
    final api = _api;
    if (api == null) return const WebOutcomeUnavailable();
    return api.readOutcome(attempt);
  }

  /// After a route call answered 401 or 409 for a web tab: checks the viewer,
  /// then settles the working state if the check changed nothing.
  Future<void> _refusedBySession(ConnectedSession session, int epoch) async {
    await checkSession(session);
    if (_current(epoch) &&
        state is AccountWorking &&
        identical(state.connected, session)) {
      state = AccountIdle(
        connected: session,
        notice: AccountNotice.unavailable,
      );
    }
  }

  void _wake() {
    switch (state) {
      case AccountSignOutUnconfirmed(sending: false):
        unawaited(retrySignOut());
      case AccountUnlinkRecovery(revoking: false):
        unawaited(recoverUnlink());
      default:
        break;
    }
  }

  void _armRetry(Future<void> Function() retry) {
    _retryTimer?.cancel();
    final delay = _backoff(_failures++);
    _retryTimer = ref.read(accountTimersProvider)(
      delay,
      () => unawaited(retry()),
    );
  }

  /// 2, 4, 8, 16 and 32 seconds, then every 60 (design D9).
  static Duration _backoff(int failures) => failures < 5
      ? Duration(seconds: 2 << failures)
      : const Duration(seconds: 60);

  /// Records explicit optional consent for this verified connected viewer.
  Future<void> optIn(bool enabled) async {
    final session = state.connected;
    if (session == null || state is! AccountIdle) return;
    final epoch = ++_epoch;
    state = AccountWorking(session);
    final notice = await session.optIn(enabled);
    if (!_current(epoch)) return;
    if (_isWeb(session) && notice == AccountNotice.signedOut) {
      return _refusedBySession(session, epoch);
    }
    if (notice == AccountNotice.signedOut) _forgetSession();
    state = AccountIdle(
      connected: notice == AccountNotice.signedOut ? null : session,
      sessionEnded: notice == AccountNotice.signedOut,
      notice: notice,
    );
  }

  /// Reads skills from the mode the user explicitly selected.
  Future<void> readSkills({required bool solo}) async {
    if (solo) {
      return _runNative(
        (desktop, connected) async => _skillsState(
          connected,
          await desktop?.skills() ?? (AccountNotice.unavailable, null, null),
          solo: true,
        ),
        soloSkills: true,
      );
    }
    if (state is! AccountIdle) return;
    final connected = state.connected;
    final epoch = ++_epoch;
    state = AccountWorking(connected);
    var result =
        await connected?.skills() ?? (AccountNotice.signedOut, null, null);
    if (!_current(epoch)) return;
    if (connected != null &&
        _isWeb(connected) &&
        result.$1 == AccountNotice.signedOut) {
      return _refusedBySession(connected, epoch);
    }
    if (connected != null &&
        !_isWeb(connected) &&
        (result.$1 == AccountNotice.blocked ||
            result.$1 == AccountNotice.reauthorize ||
            result.$1 == AccountNotice.signedOut ||
            result.$3?.reason == EsiRefusalReason.invalidContext)) {
      final notice = await _checkViewerAfterRefusal(connected, result.$1);
      if (!_current(epoch)) return;
      if (notice != result.$1) result = (notice, null, null);
    }
    if (result.$1 == AccountNotice.signedOut) _forgetSession();
    state = _skillsState(connected, result, solo: false);
  }

  static AccountIdle _skillsState(
    ConnectedSession? connected,
    SkillsRead result, {
    required bool solo,
  }) {
    final (notice, stats, refusal) = result;
    return AccountIdle(
      connected: notice == AccountNotice.signedOut ? null : connected,
      sessionEnded: connected != null && notice == AccountNotice.signedOut,
      notice: stats == null && refusal == null && notice == AccountNotice.none
          ? AccountNotice.unavailable
          : notice,
      skills: stats,
      refusal: refusal,
      solo: solo,
    );
  }

  /// Configures the public desktop client without contacting a server.
  DesktopRegistrationResult configureDesktop(String value) {
    if (_nativeState is! AccountIdle) {
      return DesktopRegistrationResult.unconfirmed;
    }
    final desktop = ref.read(desktopAccountProvider).value;
    final result =
        desktop?.configure(value.trim()) ??
        DesktopRegistrationResult.unconfirmed;
    _showNative(AccountIdle(connected: state.connected));
    return result;
  }

  /// Identifies a desktop character without requesting skills scope.
  Future<void> identifyDesktop() =>
      _localAction((account) => account.identify(), opensBrowser: true);

  /// Records native consent, then runs a separate PKCE authorization.
  Future<void> authorizeDesktop() {
    final current = state;
    final connected = current.connected;
    final target = _target;
    // Preserve the holder conflict check without passing the old bearer to
    // any native operation or returning it to the connected view.
    final binding = current is AccountUnlinkRecovery
        ? current._target.former
        : current.connected;
    final signing = binding?.pilot;
    final origin = binding?.origin;
    return _localAction((account) async {
      final local = account.pilot;
      if (local != null &&
          signing != null &&
          origin != null &&
          signing.characterId == local.characterId &&
          signing.holder != null &&
          !account.ownsReservationFor(origin, local.characterId)) {
        return AccountNotice.blocked;
      }
      return account.authorizeSkills(
        source: connected == null
            ? null
            : (
                remote: connected,
                isCurrent: () =>
                    ref.mounted &&
                    identical(state.connected, connected) &&
                    identical(target, ref.read(serverTargetProvider)),
              ),
      );
    }, opensBrowser: true);
  }

  /// Revokes local scope without handing a linked character to another holder.
  Future<void> disableDesktopSkills() =>
      _localAction((account) => account.disableSkills());

  /// Reserves the current connected viewer to the original desktop.
  Future<void> takeDesktop() =>
      _handoff((account, session) => account.take(session));

  /// Parks the desktop and requests a return to the current connected server.
  Future<void> returnDesktop() => _handoff((account, session) async {
    if (!desktopMayReturn(account, session)) return AccountNotice.blocked;
    return account.returnTo(session);
  });

  AccountState get _nativeState {
    final current = state;
    return current is AccountUnlinkRecovery ? current.desktopAction : current;
  }

  void _showNative(AccountState action) {
    final current = state;
    state = current is AccountUnlinkRecovery
        ? AccountUnlinkRecovery._(
            current._target,
            revoking: current.revoking,
            desktopAction: action,
          )
        : action;
  }

  Future<void> _localAction(
    Future<AccountNotice> Function(DesktopAccount) action, {
    bool opensBrowser = false,
  }) => _runNative(
    (desktop, connected) async => AccountIdle(
      connected: connected,
      notice: desktop == null
          ? AccountNotice.unavailable
          : await action(desktop),
    ),
    cancellable: opensBrowser,
  );

  Future<void> _runNative(
    Future<AccountIdle> Function(DesktopAccount?, ConnectedSession?) action, {
    bool cancellable = false,
    bool soloSkills = false,
  }) async {
    final before = _nativeState;
    if (before is! AccountIdle) return;
    final target = _target;
    final running = AccountWorking(
      before.connected,
      native: cancellable,
      soloSkills: soloSkills,
    );
    _showNative(running);
    final answer = await action(
      ref.read(desktopAccountProvider).value,
      before.connected,
    );
    if (ref.mounted &&
        identical(target, ref.read(serverTargetProvider)) &&
        identical(_nativeState, running)) {
      _showNative(answer);
    }
  }

  Future<void> _handoff(
    Future<AccountNotice> Function(DesktopAccount, ConnectedSession) action,
  ) async {
    if (state is! AccountIdle) return;
    final connected = state.connected;
    if (connected == null) return;
    final desktop = ref.read(desktopAccountProvider).value;
    if (desktop == null) {
      state = AccountIdle(
        connected: connected,
        notice: AccountNotice.unavailable,
      );
      return;
    }
    final epoch = ++_epoch;
    state = AccountWorking(connected, native: true);
    final notice = await action(desktop, connected);
    if (!_current(epoch)) return;
    final updated = await connected.refresh();
    if (!_current(epoch)) return;
    final handoffNotice = notice == AccountNotice.signedOut
        ? AccountNotice.unavailable
        : notice;
    state = switch (updated) {
      ViewerRefreshUpdated(:final session) => AccountIdle(
        connected: session,
        notice: handoffNotice,
      ),
      ViewerRefreshReplaced(:final session) => AccountIdle(
        connected: session,
        notice: handoffNotice,
      ),
      ViewerRefreshInvalid() => _confirmedLoss(),
      ViewerRefreshUnavailable() => AccountIdle(
        connected: connected,
        notice: handoffNotice,
      ),
    };
  }

  static bool _isWeb(ConnectedSession session) =>
      session.credential is BrowserCookieCredential;

  bool _current(int epoch) =>
      ref.mounted &&
      epoch == _epoch &&
      identical(_target, ref.read(serverTargetProvider));
}

/// The no-access page recovers only the signer's move on this server.
bool desktopMayReturn(DesktopAccount? desktop, ConnectedSession? connection) =>
    desktop != null &&
    connection != null &&
    desktop.canReturnTo(connection.origin, connection.pilot.characterId);
