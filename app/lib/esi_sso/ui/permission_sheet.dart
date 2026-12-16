import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../data/account_types.dart';
import '../data/character_access.dart';
import '../logic/character_access.dart';
import '../logic/session_platform.dart';
import '../logic/sign_in.dart';
import 'character_monogram.dart';
import 'native_panel.dart';
import 'native_status.dart';

/// The action the pilot chose, never inferred from the session's signer.
enum PermissionAction { allow, remove, take, giveBack }

/// A sheet stays on the checked character. Recovery always checks facts or
/// resumes the same journal before a new approval can be started.
Future<void> showPermissionSheet(
  BuildContext context,
  PermissionAction action, {
  bool resume = false,
  bool renewal = false,
}) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final snapshot = container.read(characterAccessProvider);
  if (snapshot.details == null) return;
  final owner = container.read(characterAccessProvider.notifier);
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _Sheet(action, snapshot, resume, renewal),
  );
  if (!context.mounted) return;
  final state = container.read(characterAccessProvider);
  if (state.character != snapshot.character) return;
  if (state.work == AccessWork.waiting ||
      state.work == AccessWork.authorizing) {
    owner.dismissApproval();
  }
}

final class _Sheet extends ConsumerStatefulWidget {
  const _Sheet(this.action, this.snapshot, this.resume, this.renewal);
  final bool renewal;
  final PermissionAction action;
  final CharacterAccessState snapshot;
  final bool resume;
  @override
  ConsumerState<_Sheet> createState() => _SheetState();
}

enum _Stage { ask, transfer, ready, approve, remove, error, checking }

final class _SheetState extends ConsumerState<_Sheet> {
  final _heading = FocusNode(skipTraversal: true);
  final _cancel = FocusNode();
  final _retryApproval = FocusNode();
  final _error = FocusNode(skipTraversal: true);
  late final _owner = ref.read(characterAccessProvider.notifier);
  late _Stage _stage = widget.resume ? _Stage.transfer : _Stage.ask;
  bool _closed = false;
  bool _opened = false;
  bool _checkingRemoval = false;
  bool _local = false;
  bool _sent = false;
  CharacterAccessState get _state => ref.read(characterAccessProvider);
  bool get _take => widget.action == PermissionAction.take;
  bool get _return => widget.action == PermissionAction.giveBack;
  bool get _move => _take || _return;
  bool get _remove => widget.action == PermissionAction.remove;
  String get _name => widget.snapshot.details!.pilot.name;
  bool get _current =>
      mounted && !_closed && _state.character == widget.snapshot.character;

  @override
  void initState() {
    super.initState();
    if (widget.resume) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_current) unawaited(_transfer());
      });
    }
  }

  @override
  void dispose() {
    _heading.dispose();
    _cancel.dispose();
    _retryApproval.dispose();
    _error.dispose();
    super.dispose();
  }

  void _focus(FocusNode node) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_current || node.context == null || !appHasFocus) return;
      node.requestFocus();
      unawaited(Scrollable.ensureVisible(node.context!, alignment: 0.1));
    });
  }

  void _close() {
    if (!mounted || _closed) return;
    _closed = true;
    final route = ModalRoute.of(context);
    if (route == null || !route.isActive) return;
    if (route.isCurrent) {
      Navigator.of(context).pop();
    } else {
      Navigator.of(context).removeRoute(route);
    }
  }

  void _show(_Stage stage) {
    if (!_current) return;
    setState(() => _stage = stage);
    _focus(
      stage != _Stage.error
          ? _heading
          : _state.result == AccessResult.wrongCharacter &&
                _state.details != null
          ? _retryApproval
          : _error,
    );
  }

  CharacterAccessState? _pendingMove;
  bool _unchanged() {
    final info = _state.details;
    final snapshot = _pendingMove ?? widget.snapshot;
    final checked = snapshot.details!;
    if (info != null &&
        info.target == checked.target &&
        info.phase == checked.phase &&
        info.generation == checked.generation &&
        snapshot.local == _state.local) {
      return true;
    }
    _close();
    return false;
  }

  Future<void> _transfer() async {
    if (!_current || _sent || !_unchanged()) return;
    _sent = true;
    _show(_Stage.transfer);
    if (_take) {
      await _owner.take();
    } else {
      await _owner.giveBack();
    }
    if (!_current) return;
    _sent = false;
    if (_state.result == AccessResult.moved && _state.localControl ||
        _state.result == AccessResult.returned &&
            _state.details?.canAllow == true) {
      _show(_Stage.ready);
    } else if (_state.result == AccessResult.returned) {
      _close();
    } else {
      // Resume only the journal observed after the failed operation. A new
      // grant or unrelated assignment still requires a new confirmation.
      final phase = _state.local?.phase;
      if (_state.details != null &&
          (_take
              ? phase == LocalPhase.taking
              : phase == LocalPhase.stopped || phase == LocalPhase.stopping)) {
        _pendingMove = _state;
      }
      _show(_Stage.error);
    }
  }

  Future<void> _erase() async {
    if (_sent || !_unchanged()) return;
    _sent = true;
    _show(_Stage.remove);
    await _owner.remove();
    if (!_current) return;
    _sent = false;
    if (_state.result == AccessResult.removed ||
        _state.result == AccessResult.localRemoved) {
      _close();
    } else {
      _show(_Stage.error);
    }
  }

  Future<void> _check() async {
    if (_sent) return;
    _sent = true;
    _checkingRemoval = _remove;
    _show(_Stage.checking);
    await _owner.refresh();
    if (!_current) return;
    _sent = false;
    if (_remove && _state.details != null) {
      _close();
    } else {
      _show(_Stage.error);
    }
  }

  Future<void> _approve() async {
    if (_sent || !_current || !_move && _stage == _Stage.ask && !_unchanged()) {
      return;
    }
    final web = ref.read(webSessionPlatformProvider) != null;
    final flow = ref.read(signInProvider);
    if (web && (flow.starting || flow.attempt != null)) return;
    _local = _state.localControl;
    _sent = true;
    _opened = false;
    _show(_Stage.approve);
    if (web) {
      // Open on the press, before the first await. The waiting sheet also has
      // a link for browsers that refuse the first window.
      await _owner.allowWeb(ref.read(windowOpenerProvider).open());
      if (_current && _state.work == AccessWork.waiting) return;
    } else if (_local) {
      await _owner.allowLocal();
    } else {
      final location = GoRouter.maybeOf(context)
          ?.routeInformationProvider
          .value
          .uri;
      await _owner.allowNative(
        renewal: widget.renewal,
        destination: location?.toString() ?? '/',
      );
      return;
    }
    _approved();
  }

  Future<void> _openBrowser() async {
    if (_local) {
      await _owner.reopenLocal();
      return;
    }
    if (ref.read(signInProvider).attempt case final source?) {
      ref.read(windowOpenerProvider).open()?.navigate(source.attempt.url);
    }
  }

  void _approved() {
    if (!_current) return;
    _sent = false;
    if (_state.result == AccessResult.granted) {
      _close();
      return;
    }
    _show(_Stage.error);
  }

  Future<void> _retry() async {
    if (_remove) {
      await _erase();
      return;
    }
    if (_move && !_state.returned && !_state.localControl && _take ||
        _return && !_state.returned) {
      await _transfer();
      return;
    }
    await _approve();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(characterAccessProvider);
    if (state.character != widget.snapshot.character) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _close();
      });
      return const SizedBox.shrink();
    }
    final web = ref.watch(webSessionPlatformProvider) != null;
    final flow = ref.watch(signInProvider);
    if ((web || !_local) &&
        _stage == _Stage.approve &&
        state.work == AccessWork.idle &&
        _sent &&
        !_opened) {
      _opened = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!web &&
            (state.result == AccessResult.none ||
                state.result == AccessResult.reloaded)) {
          _close();
        } else {
          _approved();
        }
      });
    }
    final l = AppLocalizations.of(context);
    final c = EmberColors.of(context);
    final narrow = MediaQuery.sizeOf(context).width < 600;
    final busy =
        _stage == _Stage.transfer ||
        _stage == _Stage.remove ||
        _stage == _Stage.checking;
    final ask = _stage == _Stage.ask;
    final title = switch (widget.action) {
      PermissionAction.allow =>
        widget.renewal ? l.menuRenewAsk(_name) : l.characterApproval(_name),
      PermissionAction.remove => l.characterRemoveTitle(_name),
      PermissionAction.take =>
        ask ? l.characterTakeQuestion(_name) : l.characterTakeTitle(_name),
      PermissionAction.giveBack =>
        ask ? l.characterGiveQuestion(_name) : l.characterGiveTitle(_name),
    };
    final actions = <Widget>[];
    void button(
      String text,
      VoidCallback? press, {
      bool primary = false,
      bool cancel = false,
    }) {
      final label = Text(text, textAlign: TextAlign.center);
      actions.add(
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: primary
              ? FilledButton(
                  focusNode:
                      _stage == _Stage.error &&
                          state.result == AccessResult.wrongCharacter
                      ? _retryApproval
                      : null,
                  onPressed: press,
                  child: label,
                )
              : !web &&
                    _stage == _Stage.error &&
                    state.result == AccessResult.wrongCharacter
              ? OutlinedButton(onPressed: press, child: label)
              : TextButton(
                  focusNode: cancel ? _cancel : null,
                  autofocus: cancel,
                  onPressed: press,
                  child: label,
                ),
        ),
      );
    }

    final body = <Widget>[];
    void line(String text, {bool alert = false, bool live = false}) {
      final label = Text(text, style: EmberType.body.copyWith(color: c.ink));
      final child = web || _take || _remove || _stage == _Stage.transfer
          ? Semantics(liveRegion: alert || live, child: label)
          : alert || live
          ? NativeStatus(text, alert: alert, child: label)
          : label;
      body.add(alert ? Focus(focusNode: _error, child: child) : child);
    }

    final initial = widget.snapshot;
    final info = initial.details!;
    final joining = _return && initial.local?.joining == true;
    final independent = initial.local?.independent == true;
    if (_move && !ask && _stage != _Stage.error) {
      final steps = [
        _take ? l.characterTakeStart : l.characterGave,
        l.characterApproveAs(_name),
        _take ? l.characterTakeFinish : l.characterGiveFinish,
      ];
      for (final (i, step) in steps.indexed) {
        body.add(
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                i == 0 && _stage != _Stage.transfer
                    ? Icons.check_circle_outline
                    : Icons.radio_button_unchecked,
                size: 18,
                color: c.inkSecondary,
              ),
              const SizedBox(width: EmberSpace.sm),
              Expanded(child: Text(step)),
            ],
          ),
        );
      }
    }
    switch (_stage) {
      case _Stage.ask:
        switch (widget.action) {
          case PermissionAction.allow:
            final waiting = web && (flow.starting || flow.attempt != null);
            if (widget.renewal) {
              line(l.menuRenewExplain);
              line(l.characterRead);
            } else {
              line(l.characterExplain);
            }
            line(l.characterSwitch);
            if (waiting) {
              line(
                flow.attempt?.shown == false
                    ? l.accountCancelledApproval
                    : l.menuAddBusy,
                live: true,
              );
            }
            button(l.characterLater, _close);
            button(l.characterEve, waiting ? null : _approve, primary: true);
          case PermissionAction.remove:
            if (initial.localControl && info.blocked) {
              line(l.characterRemoveBlocked(_name));
            } else if (initial.localControl &&
                initial.local?.phase == LocalPhase.blocked) {
              line(l.characterRemoveLocal(_name));
            } else if (info.phase == ReadingPhase.toDevice) {
              line(l.characterRemoveParking);
            } else {
              if (!initial.localControl &&
                  info.policy == SkillsPolicy.required) {
                line(l.characterRemoveRequired(_name));
              }
              line(
                info.permission == ServerPermission.consent
                    ? l.characterRemoveConsent
                    : independent
                    ? l.characterRemoveIndependent
                    : l.characterRemoveInfo(_name),
              );
              line(l.characterStays(_name));
            }
            button(l.esiCancel, _close, cancel: true);
            button(l.characterRemoveAction, _erase, primary: true);
          case PermissionAction.take:
            line(l.characterTakeInfo(_name));
            line(l.characterTakeCaution(_name));
            button(l.esiCancel, _close, cancel: true);
            button(l.characterTake, _transfer, primary: true);
          case PermissionAction.giveBack:
            line(l.characterGiveInfo(_name));
            if (joining) line(l.characterSoloAfter(_name));
            button(l.esiCancel, _close, cancel: true);
            button(l.characterGiveAction, _transfer, primary: true);
        }
      case _Stage.remove:
        line(l.unlinkBusy, live: true);
      case _Stage.checking:
        line(l.characterLoading(_name), live: true);
      case _Stage.transfer:
        line(l.characterMoving, live: true);
      case _Stage.ready:
        if (_take) line(l.characterFinishMove(_name), live: true);
        line(l.characterSwitch);
        button(l.characterFinish, _close);
        button(l.characterEve, _approve, primary: true);
      case _Stage.approve:
        if (web || _local) {
          line(
            web ? l.characterWeb(_name) : l.characterLocalWait(_name),
            live: true,
          );
          if (_local) line(l.characterSwitch);
          button(_move ? l.characterFinish : l.esiCancel, _close);
          button(l.gateOpenEve, _openBrowser, primary: true);
        } else {
          line(l.esiBrowserInstruction, live: true);
        }
      case _Stage.error:
        final result = state.result;
        final unknown =
            result == AccessResult.unknown ||
            result == AccessResult.reloaded ||
            _checkingRemoval;
        final wrong = result == AccessResult.wrongCharacter;
        final lost =
            result == AccessResult.transferred ||
            result == AccessResult.refused ||
            result == AccessResult.denied ||
            result == AccessResult.stale;
        if (_remove) {
          line(
            unknown
                ? (info.phase == ReadingPhase.toDevice || independent
                      ? l.characterParkingUnknown
                      : l.characterRemoveUnknown(_name))
                : l.characterRemoveFailed,
            alert: true,
          );
          button(l.unlinkClose, _close);
          button(
            unknown || state.details == null
                ? l.characterCheck
                : l.gateTryAgain,
            unknown || state.details == null ? _check : _retry,
            primary: true,
          );
        } else if (joining &&
            !state.returned &&
            (result == AccessResult.refused ||
                result == AccessResult.busy ||
                result == AccessResult.unavailable)) {
          line(
            result == AccessResult.refused
                ? l.characterJoinRefusal(_name)
                : l.characterJoinOffline,
            alert: true,
          );
          line(l.characterJoinUnchanged);
          button(l.unlinkClose, _close);
          if (result != AccessResult.refused) {
            button(l.gateTryAgain, _retry, primary: true);
          }
        } else if (unknown) {
          line(l.characterUnknown, alert: true);
          line(
            state.details == null
                ? l.characterNotLoaded(_name)
                : l.characterReloaded(_name),
          );
          button(l.unlinkClose, _close);
          if (state.details == null) {
            button(l.characterCheck, _check, primary: true);
          }
        } else if (_move && (_take && !_local || _return && !state.returned)) {
          line(switch (result) {
            AccessResult.stopFailed =>
              '${l.characterStopUnknown(_name)} ${l.characterTryHere}',
            AccessResult.releaseUnknown when joining =>
              '${l.characterJoinUnknown} ${l.characterReturnUnknown(_name)} ${l.characterJoinRetry}',
            AccessResult.releaseUnknown =>
              '${l.characterGiveUnconfirmed} ${l.characterReturnUnknown(_name)} ${l.characterTryHere}',
            AccessResult.notAccepted => l.characterTakeFailed(_name),
            AccessResult.refused => l.characterTakeRefused(_name),
            _ => '${l.characterTakeUnknown(_name)} ${l.characterTakeCheck}',
          }, alert: true);
          button(l.unlinkClose, _close);
          if (!lost) button(l.gateTryAgain, _retry, primary: true);
        } else {
          if (wrong && !web) {
            final message = NativeMessage(
              l.nativeWrong(_name),
              '${l.nativeWrongDetail(state.approvedName ?? l.characterUnnamed)}${state.returned || _take ? '' : ' ${l.characterUnchanged}'}',
            );
            body.add(
              Focus(
                focusNode: _error,
                child: NativeStatus(
                  message.spoken,
                  alert: true,
                  child: NativePanel(NativeTone.warning, child: message),
                ),
              ),
            );
          } else {
            line(switch (result) {
              AccessResult.wrongCharacter => l.characterWrong(
                _name,
                state.approvedName ?? l.characterUnnamed,
              ),
              AccessResult.missingSkills => l.characterMissing,
              AccessResult.cancelled => l.characterCancelled,
              AccessResult.expired => l.characterExpired,
              AccessResult.transferred => l.characterTransferred(_name),
              AccessResult.refused ||
              AccessResult.denied ||
              AccessResult.stale => l.characterRefused(_name),
              _ => l.characterUnavailable,
            }, alert: true);
          }
          if (state.returned) {
            line(joining ? l.characterJoinPartial(_name) : l.characterPartial);
          } else if (result == AccessResult.transferred) {
            if (!_local) line(l.characterNewOwner);
          } else if (_take) {
            line(l.characterMovePending(_name));
          } else if (result == AccessResult.missingSkills) {
            line(l.characterIncomplete);
          } else if (wrong && web ||
              result == AccessResult.cancelled ||
              result == AccessResult.expired) {
            line(l.characterUnchanged);
          }
          if (wrong) line(l.characterHint(_name));
          button(_move || lost ? l.unlinkClose : l.characterLater, _close);
          if (!lost && state.details != null) {
            button(
              wrong ? l.characterRetryAs(_name) : l.gateTryAgain,
              _retry,
              primary: true,
            );
          }
        }
    }
    return PopScope(
      canPop: !busy,
      child: CallbackShortcuts(
        bindings: {
          if (!busy) const SingleActivator(LogicalKeyboardKey.escape): _close,
        },
        child: Dialog(
          backgroundColor: c.panel,
          alignment: narrow ? Alignment.bottomCenter : Alignment.center,
          insetPadding: narrow
              ? EdgeInsets.zero
              : const EdgeInsets.all(EmberSpace.lg),
          constraints: BoxConstraints(maxWidth: narrow ? double.infinity : 440),
          shape: RoundedRectangleBorder(
            side: BorderSide(color: c.hairlineStrong),
            borderRadius: narrow
                ? const BorderRadius.vertical(top: Radius.circular(16))
                : BorderRadius.circular(EmberRadius.l),
          ),
          child: SingleChildScrollView(
            padding: EdgeInsets.all(narrow ? 16 : 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: EmberSpace.md,
              children: [
                Focus(
                  focusNode: _heading,
                  autofocus: !ask || !_move && !_remove,
                  child: Semantics(
                    header: true,
                    child: Row(
                      children: [
                        CharacterMonogram(_name, size: 36),
                        const SizedBox(width: EmberSpace.md),
                        Expanded(child: Text(title, style: EmberType.title)),
                      ],
                    ),
                  ),
                ),
                ...body,
                if (actions.isNotEmpty)
                  narrow
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: EmberSpace.sm,
                          children: actions,
                        )
                      : Wrap(
                          alignment: WrapAlignment.end,
                          spacing: EmberSpace.sm,
                          runSpacing: EmberSpace.sm,
                          children: actions,
                        ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
