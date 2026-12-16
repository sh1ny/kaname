import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../data/character_access.dart';
import '../data/native_records.dart';
import '../logic/account.dart';
import '../logic/account_actions.dart';
import '../logic/member_roster.dart';
import '../logic/session_platform.dart';
import 'character_monogram.dart';
import 'native_panel.dart';
import 'native_status.dart';
import 'sign_in_keys.dart';

/// The waiting sheet covers the router without navigating to a return URL.
class NativeFlowHost extends ConsumerStatefulWidget {
  /// Keeps the underlying page mounted and inaccessible during approval.
  const NativeFlowHost({required this.child, super.key});

  /// The existing signed-out gate or application frame.
  final Widget child;
  @override
  ConsumerState<NativeFlowHost> createState() => _NativeFlowHostState();
}

LostLink? _reloadedAdd(WidgetRef ref) {
  if (ref.watch(webSessionPlatformProvider) != null) return null;
  final message = ref.watch(accountMessagesProvider);
  return message is LostLink &&
          ref.watch(memberRosterProvider) is MemberRosterReady
      ? message
      : null;
}

class _NativeFlowHostState extends ConsumerState<NativeFlowHost>
    with WidgetsBindingObserver {
  FocusNode? _opener;
  final _scope = FocusScopeNode(
    traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop,
  );
  bool _covered = false;

  @override
  void initState() {
    super.initState();
    // Register before the child Router installs its back dispatcher.
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  Future<bool> didPopRoute() async {
    if (!_covered) return false;
    if (ref.read(nativeFlowProvider) != null) {
      ref.read(nativeFlowProvider.notifier).back();
    } else if (ref.read(accountMessagesProvider) case final LostLink pending) {
      ref.read(accountMessagesProvider.notifier).close(pending);
    }
    return true;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scope.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final view = ref.watch(nativeFlowProvider);
    final visible = view == null
        ? _reloadedAdd(ref) != null
        : !view.inline && view.step != NativeStep.starting;
    if (visible != _covered) {
      _covered = visible;
      if (visible) {
        _opener = appHasFocus ? FocusManager.instance.primaryFocus : null;
      } else {
        final opener = _opener;
        _opener = null;
        if (opener != null && appHasFocus && _scope.hasFocus) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted &&
                !_covered &&
                appHasFocus &&
                opener.context?.mounted == true &&
                opener.canRequestFocus) {
              opener.requestFocus();
            }
          });
        }
      }
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        ExcludeFocus(
          excluding: visible,
          child: ExcludeSemantics(excluding: visible, child: widget.child),
        ),
        if (visible) ...[
          const ModalBarrier(dismissible: false, color: Color(0x70000000)),
          Overlay(
            initialEntries: [
              OverlayEntry(
                builder: (_) => Consumer(
                  builder: (_, ref, _) {
                    final current = ref.watch(nativeFlowProvider);
                    if (current != null) return _Sheet(current, _scope);
                    final add = _reloadedAdd(ref);
                    if (add == null) return const SizedBox.shrink();
                    return _Sheet(
                      const NativeView.reloadedLink(),
                      _scope,
                      close: () =>
                          ref.read(accountMessagesProvider.notifier).close(add),
                    );
                  },
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _Sheet extends ConsumerStatefulWidget {
  const _Sheet(this.view, this.scope, {this.close});
  final VoidCallback? close;
  final FocusScopeNode scope;
  final NativeView view;
  @override
  ConsumerState<_Sheet> createState() => _SheetState();
}

class _SheetState extends ConsumerState<_Sheet> {
  final _heading = FocusNode(skipTraversal: true);
  final _primary = FocusNode();
  final _reopen = FocusNode();
  final _field = FocusNode();
  final _code = TextEditingController();
  NativeFlow get _owner => ref.read(nativeFlowProvider.notifier);
  void _focus() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !appHasFocus) return;
      switch (widget.view.step) {
        case NativeStep.retryConfirmation ||
            NativeStep.storageRetry ||
            NativeStep.launchFailed ||
            NativeStep.timeout ||
            NativeStep.recoveredRefusal ||
            NativeStep.reloadFailed ||
            NativeStep.reloaded ||
            NativeStep.unsupported:
          _primary.requestFocus();
        case NativeStep.enter || NativeStep.empty || NativeStep.incorrect:
          _field.requestFocus();
          _code.selection = TextSelection(
            baseOffset: 0,
            extentOffset: _code.text.length,
          );
        default:
          _heading.requestFocus();
      }
    });
  }

  @override
  void initState() {
    super.initState();
    _focus();
  }

  @override
  void didUpdateWidget(_Sheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.view.obsolete &&
        !oldWidget.view.obsolete &&
        widget.scope.hasFocus &&
        appHasFocus) {
      _reopen.requestFocus();
    }
    if (oldWidget.view.step != widget.view.step && widget.scope.hasFocus) {
      _focus();
    }
  }

  @override
  void dispose() {
    _heading.dispose();
    _primary.dispose();
    _reopen.dispose();
    _field.dispose();
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final view = widget.view;
    final l = AppLocalizations.of(context);
    final c = EmberColors.of(context);
    final narrow = MediaQuery.sizeOf(context).width < 540;
    final signIn = view.action == NativeAction.signIn;
    final phone = view.phone;
    final name = view.name ?? '';
    var title = switch (view.action) {
      NativeAction.signIn => l.nativeWait,
      NativeAction.link => l.accountAdd,
      NativeAction.renew => l.menuRenewAsk(name),
      NativeAction.permission => l.characterApproval(name),
    };
    NativeMessage? message;
    final body = <Widget>[];
    final actions = <Widget>[];
    void line(String text) =>
        body.add(Text(text, style: EmberType.body.copyWith(color: c.ink)));
    void button(
      String text,
      VoidCallback press, {
      bool primary = false,
      Key? key,
      bool external = false,
      bool close = false,
    }) {
      final label = external
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.open_in_new, size: 14),
                const SizedBox(width: 8),
                Flexible(child: Text(text, textAlign: TextAlign.center)),
              ],
            )
          : Text(text, textAlign: TextAlign.center);
      final style = narrow
          ? const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(0, 44)))
          : null;
      actions.add(
        primary
            ? FilledButton(
                key: key,
                style: style,
                focusNode: _primary,
                onPressed: press,
                child: label,
              )
            : OutlinedButton(
                key: key,
                style: style,
                focusNode: close
                    ? _primary
                    : key == SignInKeys.openEve
                    ? _reopen
                    : null,
                onPressed: press,
                child: label,
              ),
      );
    }

    void cancel() =>
        button(l.gateCancel, _owner.cancel, key: SignInKeys.cancel);
    void retry() => button(l.gateTryAgain, _owner.retry, primary: true);
    switch (view.step) {
      case NativeStep.reserving:
        cancel();
      case NativeStep.waiting:
        if (view.obsolete) {
          body.add(
            NativePanel(
              NativeTone.information,
              child: message = NativeMessage(
                l.nativeEarlier,
                l.nativeEarlierDetail,
              ),
            ),
          );
        }
        if (view.reopened) line(l.nativeReopened);
        if (signIn) {
          line(phone ? l.nativeExpectPhone : l.nativeExpect);
        } else {
          line(phone ? l.nativeFinishPhone : l.nativeFinish);
          line(
            view.action == NativeAction.link
                ? l.accountAddHint
                : l.nativeAs(name),
          );
        }
        body.add(
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: c.accentText,
              padding: EdgeInsets.zero,
              alignment: AlignmentDirectional.centerStart,
            ),
            onPressed: _owner.explain,
            child: Text(l.nativeHelp),
          ),
        );
        cancel();
        button(
          signIn ? l.nativeReopen : l.gateOpenEve,
          _owner.retry,
          key: SignInKeys.openEve,
          external: true,
        );
      case NativeStep.bindFailed:
        title = l.nativeBind;
        line(l.nativeBindHelp);
        cancel();
        button(l.gateTryAgain, _owner.retry);
        button(l.nativeInstead, _owner.useCode, primary: true);
      case NativeStep.launchFailed:
        message = NativeMessage(
          l.nativeLaunch,
          phone ? l.nativeDefaultPhone : l.nativeDefault,
        );
        body.add(NativePanel(NativeTone.error, child: message));
        cancel();
        retry();
      case NativeStep.timeout:
        title = l.nativeTimeout;
        line(phone ? l.nativeApprovePhone : l.nativeApproveHere);
        button(l.unlinkClose, _owner.cancel);
        retry();
      case NativeStep.explain:
        title = l.nativeInstead;
        if (phone) line(l.nativeExplainPhone);
        line(l.nativeExplain);
        button(l.nativeBack, _owner.back);
        button(l.gateOpenEve, _owner.useCode, primary: true, external: true);
      case NativeStep.enter || NativeStep.empty || NativeStep.incorrect:
        title = l.nativeInstead;
        line(l.nativeEnter);
        body.add(
          TextField(
            key: SignInKeys.code,
            controller: _code,
            focusNode: _field,
            obscureText: true,
            enableSuggestions: false,
            autocorrect: false,
            onSubmitted: _owner.submit,
            decoration: InputDecoration(
              labelText: l.esiCompletionCode,
              errorMaxLines: 4,
              errorText: switch (view.step) {
                NativeStep.empty => l.nativeEmpty,
                NativeStep.incorrect => l.nativeMismatch,
                _ => null,
              },
            ),
          ),
        );
        cancel();
        button(l.gateOpenEve, _owner.retry, external: true);
        button(
          l.esiFinishSignIn,
          () => unawaited(_owner.submit(_code.text)),
          primary: true,
          key: SignInKeys.finish,
        );
      case NativeStep.spent:
        title = l.nativeEnded;
        line(l.nativeValidity);
        button(l.unlinkClose, _owner.cancel);
        button(l.nativeFresh, _owner.useCode, primary: true);
      case NativeStep.storageRetry:
        title = l.nativeLockedPhone;
        cancel();
        retry();
      case NativeStep.retryConfirmation:
        title = l.nativeRetryFinish;
        line(l.nativeRetryHelp);
        cancel();
        retry();
      case NativeStep.checking:
        title = l.nativeChecking;
        body.add(
          ExcludeSemantics(
            child: MediaQuery.disableAnimationsOf(context)
                ? SizedBox(
                    height: 4,
                    width: double.infinity,
                    child: ColoredBox(
                      color: c.hairlineStrong,
                      child: FractionallySizedBox(
                        widthFactor: .35,
                        child: ColoredBox(color: c.accent),
                      ),
                    ),
                  )
                : LinearProgressIndicator(
                    color: c.accent,
                    backgroundColor: c.hairlineStrong,
                    minHeight: 4,
                  ),
          ),
        );
      case NativeStep.unsupported:
        final text = switch (view.action) {
          NativeAction.link => l.nativeUpdateLink,
          NativeAction.renew => l.nativeUpdateRenew,
          NativeAction.permission => l.nativeUpdateAllow,
          NativeAction.signIn => l.nativeUpdate,
        };
        body.add(
          NativePanel(
            NativeTone.information,
            child: message = NativeMessage(text, l.nativeUpdateAccountHelp),
          ),
        );
        button(l.unlinkClose, _owner.cancel, close: true);
      case NativeStep.recoveredRefusal:
        final refusal = view.refusal!;
        final text = switch (refusal.result) {
          AccessResult.wrongCharacter => NativeMessage(
            l.characterWrong(name, refusal.name ?? l.characterUnnamed),
            l.characterUnchanged,
          ),
          AccessResult.missingSkills => NativeMessage(
            l.characterMissing,
            l.characterIncomplete,
          ),
          AccessResult.transferred => NativeMessage.single(
            l.characterTransferred(name),
          ),
          AccessResult.cancelled => NativeMessage.single(l.writeCancelled),
          AccessResult.busy => NativeMessage.single(l.writeBusy),
          AccessResult.eveDown => NativeMessage.single(l.writeEveDown),
          AccessResult.expired => NativeMessage.single(l.characterExpired),
          _ => NativeMessage.single(l.characterRefused(name)),
        };
        body.add(NativePanel(NativeTone.warning, child: message = text));
        button(l.unlinkClose, _owner.cancel, close: true);
      case NativeStep.reloadFailed:
        title = l.nativeRetryRead;
        button(l.unlinkClose, _owner.cancel, primary: true);
      case NativeStep.reloaded:
        if (name.isEmpty && view.action != NativeAction.link) {
          title = l.writeUnconfirmed;
        } else {
          body.add(
            NativePanel(
              NativeTone.warning,
              child: message = NativeMessage(
                l.nativeReloaded,
                l.nativeReloadedDetail,
              ),
            ),
          );
        }
        button(l.unlinkClose, widget.close ?? _owner.cancel, close: true);
      case NativeStep.foreign ||
          NativeStep.endedWait ||
          NativeStep.granted ||
          NativeStep.lostActor ||
          NativeStep.confirmed ||
          NativeStep.cancelled ||
          NativeStep.refused ||
          NativeStep.eveDown ||
          NativeStep.unconfirmed ||
          NativeStep.starting ||
          NativeStep.offline ||
          NativeStep.busy:
        return const SizedBox.shrink();
    }
    final spoken =
        message?.spoken ??
        switch (view.step) {
          NativeStep.waiting when view.reopened => l.nativeReopened,
          NativeStep.waiting when signIn =>
            '$title. ${phone ? l.nativeExpectPhone : l.nativeExpect}',
          NativeStep.empty => l.nativeEmpty,
          NativeStep.incorrect => l.nativeMismatch,
          _ => title,
        };
    final alert = switch (view.step) {
      NativeStep.launchFailed ||
      NativeStep.bindFailed ||
      NativeStep.timeout ||
      NativeStep.empty ||
      NativeStep.incorrect ||
      NativeStep.spent ||
      NativeStep.retryConfirmation ||
      NativeStep.storageRetry ||
      NativeStep.recoveredRefusal ||
      NativeStep.reloadFailed ||
      NativeStep.reloaded ||
      NativeStep.unsupported => true,
      _ => false,
    };
    final radius = narrow
        ? const BorderRadius.vertical(top: Radius.circular(16))
        : BorderRadius.circular(12);
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape):
            widget.close ?? _owner.back,
      },
      child: FocusScope(
        node: widget.scope,
        child: Padding(
          padding: MediaQuery.viewInsetsOf(context),
          child: Align(
            alignment: narrow ? Alignment.bottomCenter : Alignment.center,
            child: Semantics(
              scopesRoute: true,
              explicitChildNodes: true,
              child: Material(
                color: c.panel,
                elevation: 12,
                shape: RoundedRectangleBorder(
                  side: BorderSide(color: c.hairlineStrong),
                  borderRadius: radius,
                ),
                child: SizedBox(
                  width: narrow ? double.infinity : 440,
                  child: SafeArea(
                    top: false,
                    child: SingleChildScrollView(
                      padding: EdgeInsets.all(narrow ? 16 : 18),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 14,
                        children: [
                          Focus(
                            focusNode: _heading,
                            child: NativeStatus(
                              spoken,
                              header: true,
                              alert: alert,
                              delay: view.step == NativeStep.checking,
                              child: Row(
                                children: [
                                  if (name.isNotEmpty &&
                                      view.step != NativeStep.checking &&
                                      view.step != NativeStep.enter &&
                                      view.step != NativeStep.empty &&
                                      view.step != NativeStep.incorrect) ...[
                                    CharacterMonogram(name, size: 36),
                                    const SizedBox(width: 12),
                                  ],
                                  Expanded(
                                    child: Text(
                                      title,
                                      style: EmberType.title.copyWith(
                                        color: c.ink,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          ...body,
                          if (actions.isNotEmpty)
                            SizedBox(
                              width: double.infinity,
                              child: narrow
                                  ? Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      spacing: 8,
                                      children: actions,
                                    )
                                  : Wrap(
                                      alignment: WrapAlignment.end,
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: actions,
                                    ),
                            ),
                        ],
                      ),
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
