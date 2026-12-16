import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../data/native_records.dart';
import '../logic/account.dart';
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

class _NativeFlowHostState extends ConsumerState<NativeFlowHost> {
  FocusNode? _opener;
  final _scope = FocusScopeNode(
    traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop,
  );
  bool _covered = false;
  @override
  void dispose() {
    _scope.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final view = ref.watch(nativeFlowProvider);
    final visible =
        view != null && !view.inline && view.step != NativeStep.starting;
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
                    return current == null
                        ? const SizedBox.shrink()
                        : _Sheet(current, _scope);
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
  const _Sheet(this.view, this.scope);
  final FocusScopeNode scope;
  final NativeView view;
  @override
  ConsumerState<_Sheet> createState() => _SheetState();
}

class _SheetState extends ConsumerState<_Sheet> {
  final _heading = FocusNode(skipTraversal: true);
  final _primary = FocusNode();
  final _field = FocusNode();
  final _code = TextEditingController();
  NativeFlow get _owner => ref.read(nativeFlowProvider.notifier);
  void _focus() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !appHasFocus) return;
      switch (widget.view.step) {
        case NativeStep.retryConfirmation ||
            NativeStep.launchFailed ||
            NativeStep.timeout ||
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
    if (oldWidget.view.step != widget.view.step && widget.scope.hasFocus) {
      _focus();
    }
  }

  @override
  void dispose() {
    _heading.dispose();
    _primary.dispose();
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
    final body = <Widget>[];
    final actions = <Widget>[];
    void line(String text) => body.add(
      Text(text, style: EmberType.body.copyWith(color: c.inkSecondary)),
    );
    void button(
      String text,
      VoidCallback press, {
      bool primary = false,
      Key? key,
    }) {
      actions.add(
        primary
            ? FilledButton(
                key: key,
                focusNode: _primary,
                onPressed: press,
                child: Text(text),
              )
            : OutlinedButton(key: key, onPressed: press, child: Text(text)),
      );
    }

    void cancel() =>
        button(l.gateCancel, _owner.cancel, key: SignInKeys.cancel);
    void retry() => button(l.gateTryAgain, _owner.retry, primary: true);
    switch (view.step) {
      case NativeStep.reserving:
        cancel();
      case NativeStep.waiting:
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
        if (view.obsolete) line(l.nativeEarlier);
        if (view.reopened) line(l.nativeReopened);
        body.add(
          TextButton(onPressed: _owner.explain, child: Text(l.nativeHelp)),
        );
        cancel();
        button(
          signIn ? l.nativeReopen : l.gateOpenEve,
          _owner.retry,
          key: SignInKeys.openEve,
        );
      case NativeStep.bindFailed:
        title = l.nativeBind;
        line(l.nativeBindHelp);
        cancel();
        button(l.gateTryAgain, _owner.retry);
        button(l.nativeInstead, _owner.useCode, primary: true);
      case NativeStep.launchFailed:
        line(l.nativeLaunch);
        line(phone ? l.nativeDefaultPhone : l.nativeDefault);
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
        button(l.gateOpenEve, _owner.useCode, primary: true);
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
        button(l.gateOpenEve, _owner.retry);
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
      case NativeStep.retryConfirmation:
        title = l.nativeRetryFinish;
        line(l.nativeRetryHelp);
        cancel();
        retry();
      case NativeStep.checking:
        title = l.nativeChecking;
      case NativeStep.unsupported:
        final text = switch (view.action) {
          NativeAction.link => l.nativeUpdateLink,
          NativeAction.renew => l.nativeUpdateRenew,
          NativeAction.permission => l.nativeUpdateAllow,
          NativeAction.signIn => l.nativeUpdate,
        };
        line('$text ${l.nativeUpdateHelp}');
        button(l.unlinkClose, _owner.cancel, primary: true);
      case NativeStep.reloadFailed:
        title = l.nativeRetryRead;
        button(l.unlinkClose, _owner.cancel, primary: true);
      case NativeStep.reloaded:
        title = l.writeUnconfirmed;
        button(l.unlinkClose, _owner.cancel, primary: true);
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
    final spoken = switch (view.step) {
      NativeStep.waiting when view.obsolete => l.nativeEarlier,
      NativeStep.waiting when view.reopened => l.nativeReopened,
      NativeStep.waiting when signIn =>
        '$title. ${phone ? l.nativeExpectPhone : l.nativeExpect}',
      NativeStep.launchFailed => l.nativeLaunch,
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
      NativeStep.reloadFailed ||
      NativeStep.reloaded ||
      NativeStep.unsupported => true,
      _ => false,
    };
    final radius = narrow
        ? const BorderRadius.vertical(top: Radius.circular(16))
        : BorderRadius.circular(12);
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): _owner.back},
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
                  side: BorderSide(color: c.hairline),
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
                              child: Text(
                                title,
                                style: EmberType.title.copyWith(color: c.ink),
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
