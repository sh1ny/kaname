import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaname_esi/kaname_esi.dart' show EsiRefusalReason;

import '../data/account_types.dart';
import '../data/character_access.dart';
import '../data/connected_account.dart';
import '../data/window_opener.dart';
import 'account.dart';
import 'call_log.dart';
import 'sign_in.dart';

/// The same clock supplies the accepted read time and retry eligibility.
final characterClockProvider = Provider<DateTime Function()>(
  (_) => DateTime.now,
);

/// The app keeps one character view and never writes it to storage.
final characterAccessProvider =
    NotifierProvider<CharacterAccessNotifier, CharacterAccessState>(
      CharacterAccessNotifier.new,
    );

/// Work on the selected character, independent of the signed-in pilot.
enum AccessWork {
  idle,
  loading,
  reading,
  removing,
  authorizing,
  waiting,
  moving,
  returning,
}

/// Presentation of one checked result; a retry deadline is not a read time.
typedef LastSkills = ({SkillStats stats, DateTime at});

/// Only [CharacterView] may carry private data.
sealed class CharacterAccessState {
  const CharacterAccessState({
    this.character,
    this.details,
    this.local,
    this.work = AccessWork.idle,
    this.result = AccessResult.none,
    this.approvedName,
    this.last,
    this.lastGoodAt,
    this.retryAt,
    this.refusal,
    this.attempt,
    this.returned = false,
  });

  /// Selected character, never used as proof.
  final String? character;

  /// Null while unavailable or unconfirmed.
  final CharacterInfo? details;

  /// Private facts from the original computer alone.
  final LocalReading? local;

  /// What the controller is awaiting.
  final AccessWork work;

  /// Outcome for this visit only.
  final AccessResult result;

  /// Name verified by a same-account lookup, not the callback.
  final String? approvedName;

  /// Last successful read for this authority.
  final LastSkills? last;

  /// On definite rejection only the time survives, never either Skills value.
  final DateTime? lastGoodAt;

  /// Earliest retry, if the scheduler supplied one.
  final DateTime? retryAt;

  /// Fixed reason for a read refusal.
  final SkillsRefusal? refusal;

  /// Native server code prompt, never a local PKCE attempt.
  final ConnectedAttempt? attempt;

  /// Control went back before a separate server approval.
  final bool returned;

  /// Local authority belongs to this confirmed assignment only.
  bool get localControl =>
      details?.phase == ReadingPhase.deviceReserved &&
      local?.assignment?.toString() == details?.generation &&
      const {
        LocalPhase.active,
        LocalPhase.reserved,
        LocalPhase.blocked,
      }.contains(local?.phase);

  /// Only a previously unassigned server may accept a standalone grant.
  bool get canJoin =>
      local?.phase == LocalPhase.standalone &&
      details?.phase == ReadingPhase.unassigned &&
      details?.canAllow == true;

  /// Local and server authority are never interchangeable.
  bool get canRead =>
      details != null &&
      !details!.blocked &&
      (localControl ? local!.phase == LocalPhase.active : details!.canRead);
}

/// Nothing selected or the original session has been replaced.
final class CharacterClosed extends CharacterAccessState {
  const CharacterClosed();
}

/// An open view, including first load and a failed reload with no details.
final class CharacterView extends CharacterAccessState {
  const CharacterView({
    required super.character,
    super.details,
    super.local,
    super.work,
    super.result,
    super.approvedName,
    super.last,
    super.lastGoodAt,
    super.retryAt,
    super.refusal,
    super.attempt,
    super.returned,
  });
}

typedef _Operation = ({
  ConnectedSession actor,
  String id,
  int visit,
  int sequence,
  int epoch,
});

/// The account notifier owns credentials. This notifier owns only one selected
/// target. A reply can reconcile the account after close but cannot reopen it.
final class CharacterAccessNotifier extends Notifier<CharacterAccessState> {
  int _visit = 0;
  int _sequence = 0;
  bool _advancing = false;
  CharacterDesktop? _desktop;
  @override
  CharacterAccessState build() {
    ref.watch(connectedAccountBindingProvider);
    _visit++;
    _desktop = null;
    ref.listen(membershipEpochProvider, (_, _) {
      final id = state.character;
      if (!_advancing && id != null) unawaited(open(id));
    });
    ref.listen(membershipReadSuspendedProvider, (_, suspended) {
      if (suspended) close();
    });
    return const CharacterClosed();
  }

  DateTime get _now => ref.read(characterClockProvider)();
  ConnectedSession? get _actor => ref.read(accountProvider).connected;
  int get _epoch => ref.read(membershipEpochProvider);
  bool _same(_Operation op) =>
      ref.mounted &&
      _actor?.origin == op.actor.origin &&
      _actor?.credential == op.actor.credential;
  bool _current(_Operation op) =>
      _same(op) &&
      op.visit == _visit &&
      op.sequence == _sequence &&
      op.epoch == _epoch &&
      op.id == state.character;
  _Operation? _begin(String id, AccessWork work, {bool clear = false}) {
    final actor = _actor;
    if (actor == null || ref.read(membershipReadSuspendedProvider)) return null;
    final op = (
      actor: actor,
      id: id,
      visit: _visit,
      sequence: ++_sequence,
      epoch: _epoch,
    );
    state = CharacterView(
      character: id,
      details: clear ? null : state.details,
      local: clear ? null : state.local,
      work: work,
      returned: state.returned,
      last: work == AccessWork.reading ? state.last : null,
    );
    return op;
  }

  /// Changes selection without changing the account's signing character.
  Future<void> open(String id) async {
    close();
    final op = _begin(id, AccessWork.loading);
    if (op != null) await _load(op);
  }

  /// Discard this view. The web attempt remains owned by the sign-in flow.
  void close() {
    _visit++;
    _desktop = null;
    state = const CharacterClosed();
  }

  /// Rechecks facts, never a failed or uncertain write.
  Future<void> refresh() async {
    final id = state.character;
    if (id == null) return;
    final pending = state.result == AccessResult.unknown;
    final op = _begin(id, AccessWork.loading, clear: true);
    if (op != null) {
      await _load(
        op,
        result: pending ? AccessResult.unknown : AccessResult.none,
      );
    }
  }

  Future<void> _load(
    _Operation op, {
    AccessResult result = AccessResult.none,
    String? name,
    bool? returned,
    ({CharacterInfo info, LocalReading? local, DateTime at})? earlier,
  }) async {
    final reply = await op.actor.details(op.id);
    if (!_current(op)) return;
    if (reply.failure == AccessResult.signedOut) {
      await ref.read(accountProvider.notifier).checkSession(op.actor);
    }
    if (!_current(op)) return;
    final info = reply.info;
    LocalReading? local;
    if (info != null) {
      final desktop = await ref.read(desktopAccountProvider.future);
      if (!_current(op)) return;
      if (desktop is CharacterDesktop) {
        _desktop = desktop;
        local = await desktop.localReading(op.actor.origin, op.id);
      }
    }
    if (!_current(op)) return;
    if (result == AccessResult.unknown && info != null) {
      result = AccessResult.reloaded;
    }
    final sameGrant =
        earlier != null &&
        info != null &&
        !info.blocked &&
        earlier.info.target == info.target &&
        earlier.info.generation == info.generation &&
        earlier.info.phase == info.phase &&
        (info.phase == ReadingPhase.deviceReserved
            ? local?.assignment == earlier.local?.assignment &&
                  local?.generation == earlier.local?.generation &&
                  local?.revision == earlier.local?.revision &&
                  local?.needsApproval == true
            : info.permission == ServerPermission.renew);
    state = CharacterView(
      character: op.id,
      lastGoodAt: sameGrant ? earlier.at : null,
      details: info,
      local: local,
      result: result == AccessResult.none ? reply.failure : result,
      approvedName: info == null ? null : name,
      returned: returned ?? state.returned,
    );
  }

  void _report(
    _Operation op,
    AccessResult result, {
    ConnectedAttempt? attempt,
    LocalReading? local,
    AccessWork work = AccessWork.idle,
  }) {
    if (!_current(op)) return;
    state = CharacterView(
      character: op.id,
      details: state.details,
      local: local ?? state.local,
      result: result,
      attempt: attempt,
      work: work,
      returned: state.returned,
    );
  }

  /// A transfer, uncertain write or refusal can affect roster and history.
  /// Preserve the signer when only the selected character left the account.
  Future<void> _settle(
    _Operation op,
    AccessResult result, {
    bool membership = false,
    String? name,
    bool? returned,
    bool hidden = false,
  }) async {
    if (!_same(op)) return;
    final account = ref.read(accountProvider.notifier);
    final confirmed = await account.reloadViewer();
    if (!_same(op)) return;
    final present = _current(op);
    // A proxy rejection or an expired grant says nothing about membership.
    // Invalidate receipts on a transfer, an uncertain write, or loss of the
    // selected target, not on every refused request.
    if (membership) {
      if (ref.read(callLogProvider.exists)) {
        ref.read(callLogProvider.notifier).restartOnNextEpoch();
      }
      _advancing = present;
      try {
        ref.read(membershipEpochProvider.notifier).advance();
      } finally {
        _advancing = false;
      }
      if (confirmed && ref.read(callLogProvider.exists)) {
        ref.read(callLogProvider.notifier).resumeRestart();
      }
    }
    if (!_same(op)) return;
    if (!present) {
      if (confirmed && !ref.read(membershipReadSuspendedProvider)) {
        final checked = await op.actor.details(op.id);
        if (_same(op) && checked.failure == AccessResult.signedOut) {
          await account.checkSession(op.actor);
        }
        if (_same(op) &&
            state.character == op.id &&
            state.work == AccessWork.idle) {
          await refresh();
        }
      }
      return;
    }
    if (!confirmed) {
      state = CharacterView(
        character: op.id,
        result: AccessResult.unknown,
        returned: returned ?? state.returned,
      );
      return;
    }
    final earlier =
        result == AccessResult.reauthorize &&
            state.last != null &&
            state.details != null
        ? (info: state.details!, local: state.local, at: state.last!.at)
        : null;
    final next = _begin(op.id, AccessWork.loading, clear: true);
    if (next != null) {
      await _load(
        next,
        result: hidden ? AccessResult.none : result,
        earlier: earlier,
        name: hidden ? null : name,
        returned: returned,
      );
      if (!membership &&
          _current(next) &&
          state.details == null &&
          (result == AccessResult.refused ||
              result == AccessResult.denied ||
              result == AccessResult.reauthorize)) {
        _advancing = true;
        try {
          ref.read(membershipEpochProvider.notifier).advance();
        } finally {
          _advancing = false;
        }
      }
    }
  }

  /// Keep an earlier successful read only across a temporary failure.
  Future<void> readSkills() async {
    final info = state.details;
    if (info == null ||
        !state.canRead ||
        state.work != AccessWork.idle ||
        (state.retryAt?.isAfter(_now) ?? false)) {
      return;
    }
    final local = state.localControl;
    final op = _begin(info.pilot.characterId, AccessWork.reading);
    if (op == null) return;
    final (notice, stats, refusal) = local
        ? await _desktop!.localSkills(op.actor.origin, op.id)
        : await op.actor.readCharacter(info.target);
    if (!_current(op)) return;
    if (refusal?.reason == EsiRefusalReason.invalidContext && !local) {
      await ref.read(accountProvider.notifier).checkSession(op.actor);
      if (!_current(op)) return;
    }
    if (notice == AccountNotice.blocked ||
        notice == AccountNotice.signedOut ||
        notice == AccountNotice.reauthorize) {
      await _settle(
        op,
        notice == AccountNotice.reauthorize
            ? AccessResult.reauthorize
            : AccessResult.denied,
      );
      return;
    }
    state = CharacterView(
      character: op.id,
      details: info,
      local: state.local,
      last: stats == null ? state.last : (stats: stats, at: _now),
      refusal: refusal,
      retryAt: refusal?.retryAt,
      result: stats != null
          ? AccessResult.none
          : notice == AccountNotice.busy
          ? AccessResult.busy
          : AccessResult.readFailed,
    );
  }

  /// Retires only the observed permission and never contacts EVE to revoke it.
  Future<void> remove() async {
    final info = state.details;
    final reading = state.local;
    if (info == null ||
        !(state.work == AccessWork.idle || state.work == AccessWork.reading)) {
      return;
    }
    final local = state.localControl;
    if (local ? reading?.canRemove != true : !info.canRemove) return;
    final op = _begin(info.pilot.characterId, AccessWork.removing);
    if (op == null) return;
    if (local) {
      final removed = await _desktop!.removeLocal(
        op.actor.origin,
        op.id,
        reading!,
      );
      if (_current(op)) {
        await _load(
          op,
          result: removed == AccountNotice.none
              ? AccessResult.localRemoved
              : AccessResult.localFailure,
        );
      }
      return;
    }
    final result = await op.actor.removePermission(info.target);
    await _settle(
      op,
      result,
      membership:
          result == AccessResult.denied || result == AccessResult.unknown,
    );
  }

  bool _canAsk(CharacterInfo info) =>
      info.canAllow &&
      state.work == AccessWork.idle &&
      (_desktop?.permitsServerGrant(info.pilot.characterId) ?? true);

  /// Receives a synchronously opened tab. Cancelling never replays the write.
  Future<void> allowWeb(OpenedWindow? window) async {
    final info = state.details;
    final flow = ref.read(signInProvider);
    if (info == null ||
        !_canAsk(info) ||
        flow.starting ||
        flow.attempt != null) {
      window?.close();
      return;
    }
    final op = _begin(info.pilot.characterId, AccessWork.waiting);
    if (op == null) {
      window?.close();
      return;
    }
    await ref
        .read(signInProvider.notifier)
        .pressWrite(
          WebAttemptKind.permission,
          window,
          target: info.target,
          onRefusal: (reason) => _report(op, _notice(reason)),
          onPermission: (attempt, kind, shown) async {
            if (!_same(op)) return;
            final result = switch (kind) {
              WebOutcomeKind.granted => AccessResult.granted,
              WebOutcomeKind.notGranted => AccessResult.refused,
              WebOutcomeKind.ownershipChanged => AccessResult.transferred,
              WebOutcomeKind.wrongCharacter => AccessResult.wrongCharacter,
              WebOutcomeKind.missingSkills => AccessResult.missingSkills,
              WebOutcomeKind.cancelled => AccessResult.cancelled,
              WebOutcomeKind.ended => AccessResult.expired,
              WebOutcomeKind.eveDown => AccessResult.eveDown,
              WebOutcomeKind.failed => AccessResult.refused,
              _ => AccessResult.unknown,
            };
            final name =
                result == AccessResult.wrongCharacter && shown && _current(op)
                ? await op.actor.approvedName(op.id, web: attempt)
                : null;
            await _settle(
              op,
              result,
              name: name,
              hidden: !shown,
              membership:
                  result == AccessResult.transferred ||
                  result == AccessResult.unknown,
            );
          },
        );
  }

  /// Native approval for the server still needs the browser completion code.
  Future<void> allowNative() async {
    final info = state.details;
    if (info == null || !_canAsk(info)) return;
    final op = _begin(info.pilot.characterId, AccessWork.authorizing);
    if (op == null) return;
    final (notice, attempt) = await op.actor.allowCharacter(info.target);
    if (!_current(op)) return;
    if (attempt == null) {
      await _settle(op, _notice(notice));
      return;
    }
    _report(op, AccessResult.none, attempt: attempt, work: AccessWork.waiting);
  }

  /// The app never saves the pilot's typed proof.
  Future<void> complete(String code) async {
    final attempt = state.attempt;
    final id = state.character;
    if (attempt == null || id == null) return;
    final op = _begin(id, AccessWork.authorizing);
    if (op == null) return;
    final result = await op.actor.completeCharacter(attempt, code);
    if (result.result == AccessResult.invalidCode) {
      _report(
        op,
        AccessResult.invalidCode,
        attempt: attempt,
        work: AccessWork.waiting,
      );
      return;
    }
    await _settle(
      op,
      result.result,
      name: result.name,
      membership:
          result.result == AccessResult.transferred ||
          result.result == AccessResult.unknown,
    );
  }

  /// Stops waiting in this view. A web callback can still settle later.
  void dismissApproval() {
    if (state.work == AccessWork.authorizing) {
      if (state.localControl) _desktop?.cancel();
      // A late code error cannot reopen a dismissed prompt. A submitted
      // write still reaches _settle and rechecks the original credential.
      _sequence++;
    } else if (state.work == AccessWork.waiting) {
      if (state.attempt == null) ref.read(signInProvider.notifier).cancel();
    } else {
      return;
    }
    state = CharacterView(
      character: state.character,
      details: state.details,
      local: state.local,
      returned: state.returned,
      result: state.returned ? AccessResult.cancelled : AccessResult.none,
    );
  }

  /// Reuses the in-flight PKCE attempt on this computer only.
  Future<bool> reopenLocal() async =>
      state.work == AccessWork.authorizing &&
      state.localControl &&
      await _desktop!.reopenLocal();

  /// Takes or reconciles one source. Fresh approval is a separate step.
  Future<void> take() async {
    final info = state.details;
    final desktop = _desktop;
    if (info == null ||
        desktop == null ||
        info.blocked ||
        state.work != AccessWork.idle ||
        (state.local?.phase != LocalPhase.taking &&
            (!info.canRead || state.local?.phase != LocalPhase.absent))) {
      return;
    }
    final op = _begin(info.pilot.characterId, AccessWork.moving);
    if (op == null) return;
    final notice = await desktop.take(
      op.actor.moveFor(info.pilot, info.revision),
    );
    await _settle(
      op,
      notice == AccountNotice.none ? AccessResult.moved : _notice(notice),
    );
  }

  /// Authorizes the reserved computer with one local scoped EVE request.
  Future<void> allowLocal() async {
    final info = state.details;
    final desktop = _desktop;
    if (info == null ||
        desktop == null ||
        info.blocked ||
        !state.localControl ||
        state.local?.phase == LocalPhase.blocked ||
        state.work != AccessWork.idle) {
      return;
    }
    final op = _begin(info.pilot.characterId, AccessWork.authorizing);
    if (op == null) return;
    final reply = await desktop.allowLocal((
      remote: op.actor.moveFor(info.pilot, info.revision),
      isCurrent: () => _current(op),
    ));
    if (!_current(op)) return;
    final wrong = reply.wrongCharacter;
    final name = wrong == null
        ? null
        : await op.actor.approvedName(op.id, local: wrong);
    final result = wrong != null
        ? AccessResult.wrongCharacter
        : reply.missingSkills
        ? AccessResult.missingSkills
        : reply.notice == AccountNotice.none
        ? AccessResult.granted
        : _notice(reply.notice);
    await _settle(op, result, name: name);
  }

  /// Returns the original proof. A failed subsequent approval cannot roll this back.
  Future<void> giveBack() async {
    final info = state.details;
    final desktop = _desktop;
    if (info == null ||
        desktop == null ||
        info.blocked ||
        !(state.localControl ||
            state.canJoin ||
            state.local?.phase == LocalPhase.stopping ||
            state.local?.phase == LocalPhase.stopped) ||
        state.work != AccessWork.idle) {
      return;
    }
    final op = _begin(info.pilot.characterId, AccessWork.returning);
    if (op == null) return;
    final notice = await desktop.returnTo(
      op.actor.moveFor(
        info.pilot,
        info.revision,
        isCurrent: () => _current(op),
      ),
    );
    if (notice == AccountNotice.none) {
      await _settle(op, AccessResult.returned, returned: true);
      return;
    }
    final local = await desktop.localReading(op.actor.origin, op.id);
    if (local.phase == LocalPhase.standalone) {
      // The eligibility read cannot change authority. An offline retry needs
      // the original snapshot, not another request to the same server.
      if (notice == AccountNotice.blocked ||
          notice == AccountNotice.signedOut) {
        await _settle(op, _notice(notice));
      } else {
        _report(op, _notice(notice));
      }
      return;
    }
    if (local.joining && notice != AccountNotice.signedOut) {
      // A lost join reply cannot be settled by a fresh roster read. Keep
      // the original journal available even if the server is still down.
      _report(
        op,
        local.phase == LocalPhase.stopped
            ? AccessResult.releaseUnknown
            : AccessResult.stopFailed,
        local: local,
      );
      return;
    }
    await _settle(
      op,
      local.phase == LocalPhase.stopped
          ? AccessResult.releaseUnknown
          : AccessResult.stopFailed,
    );
  }

  static AccessResult _notice(AccountNotice notice) => switch (notice) {
    AccountNotice.busy => AccessResult.busy,
    AccountNotice.blocked => AccessResult.refused,
    AccountNotice.signedOut => AccessResult.signedOut,
    AccountNotice.cancelled => AccessResult.cancelled,
    AccountNotice.pending ||
    AccountNotice.takeUnconfirmed => AccessResult.movePending,
    AccountNotice.takeNotAccepted => AccessResult.notAccepted,
    _ => AccessResult.unavailable,
  };
}
