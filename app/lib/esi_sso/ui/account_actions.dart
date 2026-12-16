import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../../settings/settings_sections.dart';
import '../data/account_types.dart';
import '../data/connected_account.dart';
import '../data/native_records.dart';
import '../logic/account.dart';
import '../logic/account_actions.dart';
import '../logic/member_roster.dart';
import '../logic/session_platform.dart';
import '../logic/sign_in.dart';
import 'native_status.dart';

/// Every entry uses the same explanation. Open the EVE tab on the press,
/// not after the dialog's exit animation (browsers block the latter).
Future<void> showAccountAdd(BuildContext context, WidgetRef ref) async {
  final actor = ref.read(connectedAccountBindingProvider);
  if (actor == null) return;
  final l = AppLocalizations.of(context);
  final location =
      GoRouter.maybeOf(context)?.routeInformationProvider.value.uri
          .toString() ??
      accountPath;
  await showDialog<void>(
    context: context,
    builder: (dialog) => Consumer(
      builder: (context, view, _) {
        if (view.watch(connectedAccountBindingProvider) != actor) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (dialog.mounted) {
              Navigator.of(dialog).removeRoute(ModalRoute.of(dialog)!);
            }
          });
          return const SizedBox.shrink();
        }
        final flow = view.watch(signInProvider);
        final idle =
            view.watch(accountProvider) is AccountIdle &&
            !flow.starting &&
            flow.attempt == null;
        return AlertDialog(
          scrollable: true,
          title: Focus(
            autofocus: true,
            skipTraversal: true,
            child: Text(l.accountAdd),
          ),
          content: Text('${l.accountAddHint}\n\n${l.accountAddPrivacy}'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: Text(l.characterLater),
            ),
            FilledButton(
              onPressed: !idle
                  ? null
                  : () {
                      if (view.read(connectedAccountBindingProvider) != actor) {
                        return;
                      }
                      if (view.read(webSessionPlatformProvider) != null) {
                        final window = view.read(windowOpenerProvider).open();
                        unawaited(
                          view
                              .read(signInProvider.notifier)
                              .pressWrite(WebAttemptKind.link, window),
                        );
                      } else {
                        unawaited(
                          view
                              .read(nativeFlowProvider.notifier)
                              .start(NativeAction.link, destination: location),
                        );
                      }
                      Navigator.pop(dialog);
                    },
              child: Text(l.gateSignInButton),
            ),
          ],
        );
      },
    ),
  );
}

/// The notice is above the frame so navigation doesn't reset its budget.
final class AccountNotices extends ConsumerWidget {
  const AccountNotices({required this.location, super.key});
  final Uri location;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final message = ref.watch(accountMessagesProvider);
    return message == null
        ? const SizedBox.shrink()
        : _Notice(
            key: ObjectKey(message),
            message: message,
            inside: location.path == accountPath,
          );
  }
}

final class _Notice extends ConsumerStatefulWidget {
  const _Notice({required this.message, required this.inside, super.key});
  final AccountMessage message;
  final bool inside;
  @override
  ConsumerState<_Notice> createState() => _NoticeState();
}

class _NoticeState extends ConsumerState<_Notice> with WidgetsBindingObserver {
  final _undo = FocusNode();
  Timer? _timer;
  Duration _budget = const Duration(seconds: 8);
  Duration? _start;
  bool _focus = false, _hover = false, _active = true;
  late final Duration Function() _elapsed;
  bool get _timed => _undoable || widget.message is GrantMessage;
  bool get _undoable => switch (widget.message) {
    LinkMessage(outcome: AddedCharacter()) => true,
    _ => false,
  };
  @override
  void initState() {
    super.initState();
    if (_timed) {
      if (!_undoable) _budget = const Duration(milliseconds: 2600);
      _elapsed = ref.read(activeTimeProvider);
      WidgetsBinding.instance.addObserver(this);
      if (_undoable) FocusManager.instance.addEarlyKeyEventHandler(_next);
      final phase = WidgetsBinding.instance.lifecycleState;
      _active = phase == null || phase == AppLifecycleState.resumed;
      _resume();
    } else if (widget.message
        case LinkMessage(outcome: LegacyAddition()) ||
            RemovedMessage() ||
            UndoMessage(result: UndoResult.undone || UndoResult.expired)) {
      _timer = Timer(const Duration(milliseconds: 2600), _close);
    }
  }

  @override
  void dispose() {
    if (_timed) {
      WidgetsBinding.instance.removeObserver(this);
      if (_undoable) FocusManager.instance.removeEarlyKeyEventHandler(_next);
    }
    _timer?.cancel();
    _undo.dispose();
    super.dispose();
  }

  KeyEventResult _next(KeyEvent event) {
    final keyboard = HardwareKeyboard.instance;
    if (event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.tab ||
        keyboard.isShiftPressed ||
        keyboard.isControlPressed ||
        keyboard.isMetaPressed ||
        keyboard.isAltPressed ||
        _focus ||
        !_active ||
        _undo.context == null ||
        ModalRoute.of(context)?.isCurrent == false) {
      return KeyEventResult.ignored;
    }
    _undo.requestFocus();
    return KeyEventResult.handled;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _active = state == AppLifecycleState.resumed;
    _resume();
  }

  void _resume() {
    if (!_timed || !mounted) return;
    final run = _active && !_focus && !_hover;
    if (run == (_start != null)) return;
    if (run) {
      _start = _elapsed();
      _timer = Timer(_budget, _close);
    } else {
      _timer?.cancel();
      _budget -= _elapsed() - _start!;
      _start = null;
    }
  }

  void _close() {
    if (mounted) {
      ref.read(accountMessagesProvider.notifier).close(widget.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final message = widget.message;
    final buttons = <Widget>[];
    void action(String label, VoidCallback press, {FocusNode? focus}) =>
        buttons.add(
          TextButton(focusNode: focus, onPressed: press, child: Text(label)),
        );
    String? spoken;
    var alert = false;
    final String text;
    switch (message) {
      case GrantMessage(:final name):
        text = l.characterApproved(name);
      case RemovedMessage(:final effect):
        text = (effect.server || effect.local) && !effect.independent
            ? l.unlinkDoneWithAccess(effect.name)
            : l.unlinkDone(effect.name);
      case LinkMessage(outcome: LegacyAddition()):
        text = l.writeAdded;
      case LinkMessage(outcome: final AddedCharacter link):
        text = link.retired
            ? l.accountAbsorbed(link.name)
            : l.accountAdded(link.name);
        spoken = '${link.retired ? text : '$text.'} ${l.accountUndoSpoken}';
        action(
          l.accountUndo,
          () => unawaited(
            ref.read(accountMessagesProvider.notifier).undo(message, link),
          ),
          focus: _undo,
        );
      case UndoMessage(:final name, :final retired, :final result):
        text = switch (result) {
          null => l.accountUndoing(name),
          UndoResult.undone =>
            retired ? l.accountRetired(name) : l.accountUndone(name),
          UndoResult.expired => l.accountTooLate(name),
          _ => l.accountUndoRefused,
        };
        if (result == UndoResult.expired || result == UndoResult.refused) {
          if (!widget.inside) {
            action(
              result == UndoResult.expired ? l.accountOpen : l.accountOpenPage,
              () {
                _close();
                context.go(accountPath);
              },
            );
          }
          if (result == UndoResult.refused) {
            alert = true;
            action(l.gateNoticeDismiss, _close);
          }
        }
      case LostLink():
        final roster = ref.watch(memberRosterProvider);
        if (roster is MemberRosterLoading || roster is MemberRosterHidden) {
          return const SizedBox.shrink();
        }
        final ok = roster is MemberRosterReady;
        if (ok && ref.watch(webSessionPlatformProvider) == null) {
          return const SizedBox.shrink();
        }
        alert = true;
        text = ok
            ? '${l.accountAddUnknown} ${l.accountBeforeRetry}'
            : l.accountAddLost;
        action(l.unlinkClose, _close);
        if (!ok) {
          action(
            l.characterCheck,
            () => ref.read(memberRosterProvider.notifier).refresh(),
          );
        }
      case LinkMessage(:final outcome):
        alert = true;
        text = switch (outcome) {
          RepeatAddition(:final name) =>
            '${l.accountAlready(name)} ${l.accountSwitch}',
          RefusedAddition(:final name, :final changedOwner) =>
            changedOwner
                ? '${l.accountOwnership(name)} ${l.accountOwnershipHint(name)}'
                : l.accountElsewhere(name),
          _ => throw StateError('Expected a refused or repeated approval'),
        };
        action(l.unlinkClose, _close);
        if (outcome is RepeatAddition ||
            outcome is RefusedAddition && !outcome.changedOwner) {
          action(l.gateTryAgain, () {
            _close();
            unawaited(showAccountAdd(context, ref));
          });
        }
    }
    final colors = EmberColors.of(context);
    return SafeArea(
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Padding(
          padding: const EdgeInsets.all(EmberSpace.lg),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 580),
            child: Material(
              elevation: 8,
              color: colors.panel,
              child: MouseRegion(
                onEnter: (_) {
                  _hover = true;
                  _resume();
                },
                onExit: (_) {
                  _hover = false;
                  _resume();
                },
                child: Focus(
                  autofocus: alert && appHasFocus,
                  skipTraversal: true,
                  onFocusChange: (value) {
                    _focus = value;
                    _resume();
                  },
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(EmberSpace.md),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        NativeStatus(
                          spoken ?? text,
                          alert: alert,
                          child: Text(
                            text,
                            style: EmberType.body.copyWith(color: colors.ink),
                          ),
                        ),
                        if (buttons.isNotEmpty) Wrap(children: buttons),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Fixed notices shared by Settings and the account action that produced them.
final class AccountNoticeLine extends StatelessWidget {
  const AccountNoticeLine(this.notice, {required this.browser, super.key});
  final AccountNotice notice;
  final bool browser;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Semantics(
      liveRegion: true,
      child: Text(switch (notice) {
        AccountNotice.none => '',
        AccountNotice.unavailable => l10n.esiUnavailable,
        AccountNotice.busy => l10n.esiSkillsBusy,
        AccountNotice.cancelled => l10n.esiCancelled,
        AccountNotice.pending =>
          browser ? l10n.esiBrowserInstruction : l10n.esiHolderPending,
        AccountNotice.blocked => l10n.esiBlocked,
        AccountNotice.signedOut => l10n.esiSignedOut,
        AccountNotice.reauthorize => l10n.esiReauthorize,
        AccountNotice.takeNotAccepted => l10n.esiTakeNotAccepted,
        AccountNotice.takeUnconfirmed => l10n.esiTakeUnconfirmed,
        AccountNotice.memberLinked => l10n.esiRosterLinked,
        AccountNotice.memberMainRequired => l10n.esiRosterMainRequired,
        AccountNotice.memberRefused => l10n.esiRosterRefused,
      }),
    );
  }
}
