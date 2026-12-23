import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../access_control/logic/access_visibility.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../server/data/server_address.dart';
import '../../server/logic/server_status.dart';
import '../../settings/settings_sections.dart';
import '../../shell/logic/area_visibility.dart';
import '../data/account_types.dart';
import '../data/connected_account.dart';
import '../data/desktop_platform.dart';
import '../data/native_records.dart';
import '../logic/account.dart';
import '../logic/native_installation.dart';
import '../logic/session_gate.dart';
import '../logic/session_platform.dart';
import '../logic/sign_in.dart';
import 'account_actions.dart';
import 'character_unlink_dialog.dart';
import 'native_panel.dart';
import 'native_status.dart';
import 'sign_in_keys.dart';

/// The widest the gate's column grows, in logical pixels.
const double _columnWidth = 440;

/// What the router shows for the shell: the frame when the gate is open, with
/// a notice over it when there is one, and the gate's page otherwise.
///
/// The frame is built only while the gate is open, so no area page exists
/// behind a sign-in page (spec "Signed out, every address shows the sign-in
/// page"). The frame sits under a stable key, so a notice appearing or going
/// does not rebuild it.
class GateHost extends ConsumerWidget {
  /// Creates the host for the address [location]; [frame] builds the frame.
  const GateHost({required this.location, required this.frame, super.key});

  /// The address the pilot opened.
  final Uri location;

  /// Builds the frame.
  final Widget Function() frame;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gate = ref.watch(gateProvider);
    if (gate is! GateOpen) return GatePage(gate: gate, location: location);
    final native = ref.watch(nativeFlowProvider);
    final confirmed = native?.step == NativeStep.confirmed;
    final pilot = confirmed
        ? ref.watch(accountProvider).connected?.pilot
        : null;
    final nativeNotice = switch (native?.step) {
      NativeStep.offline ||
      NativeStep.busy ||
      NativeStep.cancelled ||
      NativeStep.refused ||
      NativeStep.eveDown ||
      NativeStep.endedWait ||
      NativeStep.foreign ||
      NativeStep.lostActor => native,
      _ => null,
    };
    final notice = pilot == null
        ? ref.watch(signInProvider.select((state) => state.notice))
        : SignedInNotice(
            pilot.name,
            guest: pilot.standing == AccountStanding.guest,
          );
    return Column(
      children: [
        const _SaveNotice(),
        if (nativeNotice != null)
          GateNoticeBar.native(nativeNotice, key: SignInKeys.noticeBar)
        else if (notice != null &&
            ref.watch(sessionSaveProvider) == SessionSave.none &&
            !(notice is WriteNotice &&
                (notice.addition != null || notice.unknownLink)))
          GateNoticeBar(key: SignInKeys.noticeBar, notice: notice),
        Expanded(
          key: const ValueKey('gate.frame'),
          child: Stack(
            fit: StackFit.expand,
            children: [
              frame(),
              AccountNotices(location: location),
            ],
          ),
        ),
      ],
    );
  }
}

/// The notice over the frame, naming something that just happened.
class GateNoticeBar extends ConsumerWidget {
  /// Creates the bar for [notice].
  const GateNoticeBar({required GateNotice this.notice, super.key})
    : native = null;

  /// A phone result that cannot interrupt the current account.
  const GateNoticeBar.native(this.native, {super.key}) : notice = null;

  /// A native return that carries no new identity.
  final NativeView? native;

  /// What to say.
  final GateNotice? notice;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = EmberColors.of(context);
    final message = switch (native?.step) {
      NativeStep.lostActor ||
      NativeStep.endedWait ||
      NativeStep.foreign => _returnNotice(l10n, native!),
      _ => null,
    };
    final text = switch (notice) {
      SignedInNotice(:final name, guest: true) => l10n.gateSignedInAsGuest(
        name,
      ),
      SignedInNotice(:final name) => l10n.gateSignedInAs(name),
      ReplacedNotice() => l10n.gateReplaced,
      null => switch (native!.step) {
        NativeStep.offline => l10n.writeUnavailable,
        NativeStep.busy => l10n.writeBusy,
        NativeStep.cancelled => l10n.writeCancelled,
        NativeStep.refused => l10n.writeFailed,
        NativeStep.eveDown => l10n.writeEveDown,
        _ => message!.spoken,
      },
      WriteNotice(:final words) => _writeText(l10n, words),
    };
    return Material(
      color: colors.panel,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: EmberSpace.lg,
            vertical: EmberSpace.xs,
          ),
          child: Row(
            children: [
              Expanded(
                child: NativeStatus(
                  text,
                  alert: native != null,
                  child: message == null
                      ? Text(
                          text,
                          style: EmberType.body.copyWith(color: colors.ink),
                        )
                      : NativePanel(NativeTone.information, child: message),
                ),
              ),
              TextButton(
                key: SignInKeys.noticeDismiss,
                onPressed:
                    native != null ||
                        ref.watch(nativeFlowProvider)?.step ==
                            NativeStep.confirmed
                    ? ref.read(nativeFlowProvider.notifier).cancel
                    : ref.read(signInProvider.notifier).dismissNotice,
                child: Text(l10n.gateNoticeDismiss),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Widget _returnStatus(AppLocalizations l10n, NativeView native) {
  final message = switch (native.step) {
    NativeStep.unsupported => NativeMessage(
      l10n.nativeUpdate,
      l10n.nativeUpdateHelp,
    ),
    NativeStep.cancelled => NativeMessage(
      l10n.nativeCancelled,
      l10n.characterUnchanged,
    ),
    NativeStep.refused => NativeMessage(
      l10n.nativeFailed,
      l10n.nativeFailedDetail,
    ),
    NativeStep.eveDown => NativeMessage(
      l10n.nativeEveDown,
      l10n.nativeEveDownDetail,
    ),
    NativeStep.unconfirmed => NativeMessage(
      l10n.nativeUnconfirmed,
      l10n.nativeTryAgain,
    ),
    NativeStep.foreign ||
    NativeStep.endedWait ||
    NativeStep.lostActor => _returnNotice(l10n, native),
    NativeStep.busy => NativeMessage(l10n.nativeBusy, l10n.nativeBusyDetail),
    _ => NativeMessage(l10n.nativeOffline, l10n.nativeTryAgain),
  };
  return NativeStatus(
    message.spoken,
    alert:
        native.step != NativeStep.cancelled &&
        native.step != NativeStep.foreign,
    child: NativePanel(switch (native.step) {
      NativeStep.foreign ||
      NativeStep.endedWait ||
      NativeStep.cancelled ||
      NativeStep.unsupported => NativeTone.information,
      NativeStep.lostActor => NativeTone.warning,
      _ => NativeTone.error,
    }, child: message),
  );
}

NativeMessage _returnNotice(AppLocalizations l, NativeView view) =>
    switch (view.step) {
      NativeStep.foreign => NativeMessage(
        l.nativeForeign,
        l.nativeForeignDetail,
      ),
      NativeStep.endedWait => NativeMessage(
        l.nativeEndedWait,
        l.characterUnchanged,
      ),
      _ => NativeMessage(
        view.action == NativeAction.link ? l.nativeLostLink : l.nativeLostGrant,
        l.nativeSignInRetry,
      ),
    };

String _writeText(AppLocalizations l10n, WriteWords words) => switch (words) {
  WriteWords.added => l10n.writeAdded,
  WriteWords.granted => l10n.writeGranted,
  WriteWords.notAdded => l10n.writeNotAdded,
  WriteWords.notGranted => l10n.writeNotGranted,
  WriteWords.onAnotherAccount => l10n.writeOnAnotherAccount,
  WriteWords.ownershipChangedAdd => l10n.writeOwnershipChangedAdd,
  WriteWords.ownershipChangedGrant => l10n.writeOwnershipChangedGrant,
  WriteWords.unconfirmed => l10n.writeUnconfirmed,
  WriteWords.cancelled => l10n.writeCancelled,
  WriteWords.failed => l10n.writeFailed,
  WriteWords.eveDown => l10n.writeEveDown,
  WriteWords.ended => l10n.writeEnded,
  WriteWords.busy => l10n.writeBusy,
  WriteWords.unavailable => l10n.writeUnavailable,
};

String _signInText(AppLocalizations l10n, SignInWords words) => switch (words) {
  SignInWords.cancelled => l10n.gateWordsCancelled,
  SignInWords.failed => l10n.gateWordsFailed,
  SignInWords.eveDown => l10n.gateWordsEveDown,
  SignInWords.ended => l10n.gateWordsEnded,
  SignInWords.notConfirmed => l10n.gateWordsNotConfirmed,
  SignInWords.busy => l10n.gateWordsBusy,
  SignInWords.unavailable => l10n.gateWordsUnavailable,
};

/// The page that stands in for the frame while the gate is not open.
///
/// It has no rail, search, chip or bottom bar, and links to nothing.
class GatePage extends ConsumerWidget {
  /// Creates the page for [gate] at [location].
  const GatePage({required this.gate, required this.location, super.key});

  /// What to show.
  final GateState gate;

  /// The address the pilot opened.
  final Uri location;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final body = switch (gate) {
      GateOpen() => const SizedBox.shrink(),
      GateConfirming() => const _Confirming(),
      GateSignIn() || GateWaiting() => SignInPage(location: location),
      GateSignOutUnconfirmed(:final sending) => _SignOutUnconfirmed(
        sending: sending,
      ),
      GateRecovering(:final revoking) => _Recovering(revoking: revoking),
      GateNoAccess() => const _NoAccess(),
      GateUnreachable() => const _Unreachable(),
    };
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(EmberSpace.xl),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _columnWidth),
              child: body,
            ),
          ),
        ),
      ),
    );
  }
}

class _SaveNotice extends ConsumerStatefulWidget {
  const _SaveNotice();
  @override
  ConsumerState<_SaveNotice> createState() => _SaveNoticeState();
}

class _SaveNoticeState extends ConsumerState<_SaveNotice> {
  final _retry = FocusNode();
  @override
  void dispose() {
    _retry.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(sessionSaveProvider);
    final pilot = ref.watch(accountProvider.select((a) => a.connected?.pilot));
    if (status == SessionSave.none || pilot == null) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context);
    final denied = pilot.standing == AccountStanding.noAccess;
    final local = status == SessionSave.local;
    final phone = ref.watch(nativeInstallationProvider)!.phone;
    final heading = switch (pilot.standing) {
      AccountStanding.noAccess => l10n.nativeTemporaryDenied,
      AccountStanding.guest => l10n.nativeTemporaryGuest(pilot.name),
      AccountStanding.member => l10n.nativeTemporary(pilot.name),
    };
    final body = local
        ? l10n.nativeTemporaryLocal
        : phone
        ? l10n.nativeTemporaryPhone
        : l10n.nativeTemporaryDesktop;
    final colors = EmberColors.of(context);
    final content = Padding(
      padding: EdgeInsets.symmetric(
        horizontal: denied ? 0 : EmberSpace.lg,
        vertical: EmberSpace.md,
      ),
      child: status == SessionSave.saved
          ? NativeStatus(
              l10n.nativeSaved,
              child: Row(
                children: [
                  Icon(Icons.check_circle_outline, color: colors.ok, size: 16),
                  const SizedBox(width: 8),
                  Flexible(child: Text(l10n.nativeSaved)),
                ],
              ),
            )
          : NativePanel(
              local ? NativeTone.information : NativeTone.warning,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ...[
                    NativeStatus(
                      status == SessionSave.failed
                          ? l10n.nativeStillLocked
                          : '$heading $body',
                      alert: true,
                      child: NativeMessage(heading, body),
                    ),
                    if (status == SessionSave.failed)
                      Text(l10n.nativeStillLocked),
                    Wrap(
                      spacing: EmberSpace.sm,
                      children: [
                        if (!local)
                          OutlinedButton(
                            focusNode: _retry,
                            onPressed: () {
                              _retry.requestFocus();
                              unawaited(
                                ref.read(accountProvider.notifier).retrySave(),
                              );
                            },
                            child: Text(l10n.nativeRetrySave),
                          ),
                        if (!denied)
                          OutlinedButton(
                            onPressed: ref
                                .read(sessionSaveProvider.notifier)
                                .dismiss,
                            child: Text(l10n.gateNoticeDismiss),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
    );
    if (denied) return content;
    return Material(
      color: colors.panel,
      child: SafeArea(
        bottom: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * .45,
          ),
          child: SingleChildScrollView(child: content),
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text, {this.widgetKey});

  final String text;
  final Key? widgetKey;

  @override
  Widget build(BuildContext context) {
    final colors = EmberColors.of(context);
    return Semantics(
      header: true,
      child: Text(
        text,
        key: widgetKey,
        style: EmberType.title.copyWith(color: colors.ink),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body(this.text, {this.widgetKey});

  final String text;
  final Key? widgetKey;

  @override
  Widget build(BuildContext context) {
    final colors = EmberColors.of(context);
    return Text(
      text,
      key: widgetKey,
      style: EmberType.body.copyWith(color: colors.inkSecondary),
    );
  }
}

class _Confirming extends StatelessWidget {
  const _Confirming();

  @override
  Widget build(BuildContext context) => NativeStatus(
    AppLocalizations.of(context).gateConfirming,
    delay: true,
    child: _Body(
      AppLocalizations.of(context).gateConfirming,
      widgetKey: SignInKeys.confirming,
    ),
  );
}

class _Unreachable extends ConsumerWidget {
  const _Unreachable();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final native = ref.watch(webSessionPlatformProvider) == null;
    final saved = switch (ref.watch(accountProvider)) {
      AccountIdle(check: NativeCheck.unreachable) => true,
      _ => false,
    };
    return Column(
      key: SignInKeys.unreachable,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Heading(l10n.gateUnreachableTitle),
        const SizedBox(height: EmberSpace.sm),
        _Body(saved ? l10n.nativeStillSaved : l10n.gateUnreachableBody),
        const SizedBox(height: EmberSpace.lg),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: FilledButton(
            key: SignInKeys.tryAgain,
            onPressed: () => saved
                ? unawaited(ref.read(accountProvider.notifier).retryRestore())
                : native
                ? unawaited(ref.read(serverStatusProvider.notifier).check())
                : unawaited(ref.read(signInProvider.notifier).tryAgain()),
            child: Text(l10n.gateTryAgain),
          ),
        ),
        if (native) ...[
          const SizedBox(height: EmberSpace.xl),
          const ServerBlock(),
        ],
      ],
    );
  }
}

class _NoAccess extends ConsumerStatefulWidget {
  const _NoAccess();
  @override
  ConsumerState<_NoAccess> createState() => _NoAccessState();
}

class _NoAccessState extends ConsumerState<_NoAccess> {
  final _heading = FocusNode(skipTraversal: true);
  @override
  void dispose() {
    _heading.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(sessionSaveProvider, (_, next) {
      if (next == SessionSave.saved && appHasFocus) _heading.requestFocus();
    });
    final l10n = AppLocalizations.of(context);
    final account = ref.read(accountProvider.notifier);
    final check = ref.watch(gateCheckProvider);
    final pending = check is AccessPending;
    final viewer = ref.watch(accountProvider);
    final desktop = hasDesktopHolder
        ? ref.watch(desktopAccountProvider).value
        : null;
    final mayReturn = desktopMayReturn(desktop, viewer.connected);
    // Only the replacement is said here: this tab's own sign-in notice is not
    // offered to an account that cannot open the frame.
    final notice = ref.watch(
      signInProvider.select(
        (state) => state.notice is ReplacedNotice ? state.notice : null,
      ),
    );
    return Column(
      key: SignInKeys.noAccess,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (notice != null) ...[
          GateNoticeBar(key: SignInKeys.noticeBar, notice: notice),
          const SizedBox(height: EmberSpace.md),
        ],
        Focus(
          autofocus: true,
          focusNode: _heading,
          child: _Heading(l10n.gateNoAccessTitle),
        ),
        const SizedBox(height: EmberSpace.sm),
        _Body(l10n.gateNoAccessBody(viewer.connected!.pilot.name)),
        if (check case AccessDenied(:final checkedAt?)) ...[
          const SizedBox(height: EmberSpace.sm),
          Semantics(
            liveRegion: true,
            child: _Body(
              l10n.gateChecked(
                DateFormat.Hm(l10n.localeName).format(checkedAt),
              ),
            ),
          ),
        ],
        if (check is AccessUnknown) ...[
          const SizedBox(height: EmberSpace.sm),
          Semantics(liveRegion: true, child: _Body(l10n.gateCheckFailed)),
        ],
        const SizedBox(height: EmberSpace.lg),
        Wrap(
          spacing: EmberSpace.sm,
          runSpacing: EmberSpace.sm,
          children: [
            Semantics(
              liveRegion: pending,
              enabled: !pending && viewer is AccountIdle,
              label: pending ? l10n.gateCheckingAccess : null,
              excludeSemantics: pending,
              child: FilledButton(
                onPressed: viewer is AccountIdle
                    ? () => unawaited(
                        ref.read(gateCheckProvider.notifier).check(),
                      )
                    : null,
                child: Text(
                  pending ? l10n.serverChecking : l10n.serverCheckAgain,
                ),
              ),
            ),
            TextButton(
              key: SignInKeys.noAccessSignOut,
              onPressed: () => unawaited(account.signOut()),
              child: Text(l10n.chipSignOut),
            ),
            if (mayReturn)
              OutlinedButton(
                key: SignInKeys.noAccessReturn,
                onPressed: () => unawaited(account.returnDesktop()),
                child: Text(l10n.esiReturnHolder),
              ),
          ],
        ),
        const _SaveNotice(),
      ],
    );
  }
}

class _SignOutUnconfirmed extends ConsumerWidget {
  const _SignOutUnconfirmed({required this.sending});

  final bool sending;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return Column(
      key: SignInKeys.signOutUnconfirmed,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Heading(l10n.gateSignOutUnconfirmedTitle),
        const SizedBox(height: EmberSpace.sm),
        _Body(l10n.gateSignOutUnconfirmedBody),
        const SizedBox(height: EmberSpace.lg),
        FilledButton(
          key: SignInKeys.signOutAgain,
          onPressed: sending
              ? null
              : () => unawaited(
                  ref.read(accountProvider.notifier).retrySignOut(),
                ),
          child: Text(sending ? l10n.gateSigningOut : l10n.gateSignOutAgain),
        ),
      ],
    );
  }
}

class _Recovering extends ConsumerWidget {
  const _Recovering({required this.revoking});

  final bool revoking;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return Column(
      key: SignInKeys.recovering,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Heading(l10n.gateRecoveringTitle),
        const SizedBox(height: EmberSpace.sm),
        Semantics(liveRegion: true, child: _Body(l10n.esiRosterRecovery)),
        const SizedBox(height: EmberSpace.lg),
        FilledButton(
          key: SignInKeys.recover,
          onPressed: revoking
              ? null
              : () => unawaited(
                  ref.read(accountProvider.notifier).recoverUnlink(),
                ),
          child: Text(revoking ? l10n.esiRosterRevoking : l10n.esiRosterRevoke),
        ),
      ],
    );
  }
}

/// The sign-in page, and its waiting note and outcome words.
class SignInPage extends ConsumerStatefulWidget {
  /// Creates the page for the address [location].
  const SignInPage({required this.location, super.key});

  /// The address the pilot opened.
  final Uri location;

  @override
  ConsumerState<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends ConsumerState<SignInPage> {
  String? _pageName(AppLocalizations l10n) {
    final location = widget.location;
    final path = location.path;
    if (path == '/settings' && location.fragment.isEmpty) {
      return l10n.navSettings;
    }
    final canonical = canonicalSettingsLocation(location, standalone: false);
    final destination = canonical?.path ?? path;
    if (isCorpDestination(destination)) return l10n.areaCorp;
    if (destination == adminLandingPath || path == legacyStaticDataReportPath) {
      return l10n.areaAdmin;
    }
    final page = ref.read(areaRegistryProvider).pageAt(destination);
    if (page == null) return null;
    return destination.startsWith('$adminLandingPath/')
        ? l10n.areaAdmin
        : page.label(l10n);
  }

  String get _returnTo {
    final uri = widget.location;
    return Uri(
      path: uri.path,
      query: uri.hasQuery ? uri.query : null,
      fragment: uri.hasFragment ? uri.fragment : null,
    ).toString();
  }

  void _press(bool web) {
    if (web) {
      final window = ref.read(windowOpenerProvider).open();
      unawaited(ref.read(signInProvider.notifier).press(window, _returnTo));
    } else {
      unawaited(
        ref
            .read(nativeFlowProvider.notifier)
            .start(NativeAction.signIn, destination: _returnTo),
      );
    }
  }

  void _reopen(WebAttempt attempt) {
    ref.read(windowOpenerProvider).open()?.navigate(attempt.url);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final web = ref.watch(webSessionPlatformProvider) != null;
    final flow = ref.watch(signInProvider);
    final account = ref.watch(accountProvider);
    final target = ref.watch(serverTargetProvider);
    final notifier = ref.read(accountProvider.notifier);
    final name = _pageName(l10n);
    final colors = EmberColors.of(context);
    final usable = web || target is ConfiguredServer && notifier.canConnect;
    final working = account is AccountWorking;
    final waiting = flow.signInAttempt?.shown ?? false;
    final blocked =
        account is AccountIdle && account.check == NativeCheck.blocked;
    final enabled =
        usable && !blocked && !working && !waiting && !flow.starting;
    final lockedHelp = blocked ? l10n.nativeBlockedHelp : l10n.nativeLockedHelp;
    final native = web ? null : ref.watch(nativeFlowProvider);
    final words = flow.words;
    final ended =
        native?.step != NativeStep.lostActor &&
        account is AccountIdle &&
        (account.sessionEnded || account.removedSigner != null);
    final endedText = switch (account) {
      AccountIdle(interruptedDeletion: true) => l10n.accountDeletionInterrupted,
      AccountIdle(removedSigner: final signer?) => l10n.accountSelfRemoved(
        signer,
      ),
      _ => l10n.gateSessionEnded,
    };
    final heading = name == null
        ? _Heading(l10n.gateSignInGeneric, widgetKey: SignInKeys.headingGeneric)
        : Semantics(
            header: true,
            child: Wrap(
              key: SignInKeys.headingPage,
              spacing: EmberSpace.sm,
              children: [
                Text(
                  l10n.gateSignInToOpen,
                  style: EmberType.title.copyWith(color: colors.ink),
                ),
                Text(
                  name,
                  key: SignInKeys.pageName,
                  style: EmberType.title.copyWith(color: colors.ink),
                ),
              ],
            ),
          );
    return Column(
      key: SignInKeys.page,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (account case AccountIdle(unconfirmedRemoval: final effect?))
          UnconfirmedRemoval(effect),
        if (ended) ...[
          Focus(
            autofocus: true,
            skipTraversal: true,
            child: Semantics(
              header: true,
              liveRegion: true,
              excludeSemantics: true,
              label:
                  '$endedText ${name == null ? l10n.gateSignInGeneric : '${l10n.gateSignInToOpen} $name'}',
              child: heading,
            ),
          ),
          const SizedBox(height: EmberSpace.md),
          ExcludeSemantics(child: _Body(endedText)),
          if (account.localDeletionDenied) ...[
            const SizedBox(height: EmberSpace.sm),
            Semantics(
              liveRegion: true,
              child: _Body(l10n.gateLocalDeletionDenied),
            ),
          ],
          if (account.removedSigner == null &&
              !account.interruptedDeletion) ...[
            const SizedBox(height: EmberSpace.sm),
            _Body(l10n.gateSessionExpiry),
          ],
        ] else
          Focus(autofocus: true, skipTraversal: true, child: heading),
        if (account case AccountIdle(
          check: NativeCheck.locked || NativeCheck.blocked,
        )) ...[
          const SizedBox(height: EmberSpace.md),
          NativePanel(
            NativeTone.warning,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                NativeStatus(
                  '${ref.watch(nativeInstallationProvider)!.phone ? l10n.nativeLockedPhone : l10n.nativeLockedDesktop} $lockedHelp',
                  alert: true,
                  child: NativeMessage(
                    ref.watch(nativeInstallationProvider)!.phone
                        ? l10n.nativeLockedPhone
                        : l10n.nativeLockedDesktop,
                    lockedHelp,
                  ),
                ),
                OutlinedButton(
                  key: SignInKeys.tryAgain,
                  onPressed: () => unawaited(notifier.retryRestore()),
                  child: Text(l10n.gateTryAgain),
                ),
              ],
            ),
          ),
        ],
        if (native != null && native.inline)
          Padding(
            padding: const EdgeInsets.only(top: EmberSpace.md),
            child: _returnStatus(l10n, native),
          ),
        const SizedBox(height: EmberSpace.lg),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: FilledButton(
            key: SignInKeys.button,
            onPressed: enabled ? () => _press(web) : null,
            child: Text(l10n.gateSignInButton),
          ),
        ),
        if (words != null) ...[
          const SizedBox(height: EmberSpace.md),
          Semantics(
            liveRegion: true,
            child: _Body(_signInText(l10n, words), widgetKey: SignInKeys.words),
          ),
        ],
        if (web && waiting && flow.signInAttempt != null)
          WaitingNote(
            onOpen: () => _reopen(flow.signInAttempt!.attempt),
            onCancel: ref.read(signInProvider.notifier).cancel,
          ),
        if (!web) ...[
          if (native == null &&
              account is AccountIdle &&
              _nativeNotice(l10n, account) != null)
            Padding(
              padding: const EdgeInsets.only(top: EmberSpace.md),
              child: Semantics(
                liveRegion: true,
                child: _Body(_nativeNotice(l10n, account)!),
              ),
            ),
          const SizedBox(height: EmberSpace.xl),
          const ServerBlock(),
        ],
      ],
    );
  }

  String? _nativeNotice(AppLocalizations l10n, AccountIdle idle) =>
      switch (idle.notice) {
        AccountNotice.unavailable => l10n.esiUnavailable,
        AccountNotice.cancelled => l10n.esiCancelled,
        AccountNotice.busy => l10n.esiSkillsBusy,
        AccountNotice.blocked => l10n.esiBlocked,
        _ => null,
      };
}

/// The waiting note: what to do in the other tab, a link to EVE's page and
/// Cancel, which only hides the note.
class WaitingNote extends StatelessWidget {
  /// Creates the note.
  const WaitingNote({required this.onOpen, required this.onCancel, super.key});

  /// Opens EVE's page for the same attempt.
  final VoidCallback onOpen;

  /// Hides the note.
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: EmberSpace.md),
      child: Column(
        key: SignInKeys.waiting,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(liveRegion: true, child: _Body(l10n.gateWaitingNote)),
          const SizedBox(height: EmberSpace.sm),
          Wrap(
            spacing: EmberSpace.sm,
            children: [
              OutlinedButton(
                key: SignInKeys.openEve,
                onPressed: onOpen,
                child: Text(l10n.gateOpenEve),
              ),
              TextButton(
                key: SignInKeys.cancel,
                onPressed: onCancel,
                child: Text(l10n.gateCancel),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// A desktop or phone app's server: its address, what is wrong with it, and
/// Change (design D11).
class ServerBlock extends ConsumerStatefulWidget {
  /// Creates the block.
  const ServerBlock({super.key});

  @override
  ConsumerState<ServerBlock> createState() => _ServerBlockState();
}

class _ServerBlockState extends ConsumerState<ServerBlock> {
  final _field = TextEditingController();
  bool _changing = false;
  AddressRefusal? _refusal;

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    final change = await ref
        .read(serverTargetProvider.notifier)
        .change(_field.text);
    if (!mounted) return;
    setState(() {
      switch (change) {
        case AddressChanged():
          _changing = false;
          _refusal = null;
          _field.clear();
        case AddressRefused(:final reason):
          _refusal = reason;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = EmberColors.of(context);
    final target = ref.watch(serverTargetProvider);
    final canConnect = ref.read(accountProvider.notifier).canConnect;
    final line = switch (target) {
      InvalidServer() => (SignInKeys.addressInvalid, l10n.gateAddressInvalid),
      ConfiguredServer() when !canConnect => (
        SignInKeys.addressInsecure,
        l10n.gateAddressInsecure,
      ),
      _ => null,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (target case ConfiguredServer(:final uri))
          Row(
            children: [
              Text(
                l10n.gateServerLabel,
                style: EmberType.label.copyWith(color: colors.inkSecondary),
              ),
              const SizedBox(width: EmberSpace.sm),
              Flexible(
                child: Text(
                  uri.toString(),
                  key: SignInKeys.serverName,
                  style: EmberType.body.copyWith(color: colors.ink),
                ),
              ),
            ],
          ),
        if (line case (final key, final text)) ...[
          const SizedBox(height: EmberSpace.sm),
          Semantics(
            liveRegion: true,
            child: Text(
              text,
              key: key,
              style: EmberType.body.copyWith(color: colors.errInk),
            ),
          ),
        ],
        const SizedBox(height: EmberSpace.sm),
        if (!_changing)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              key: SignInKeys.change,
              onPressed: () => setState(() => _changing = true),
              child: Text(l10n.gateChange),
            ),
          )
        else ...[
          KeyedSubtree(
            key: SignInKeys.changeField,
            child: TextField(
              controller: _field,
              autofocus: true,
              keyboardType: TextInputType.url,
              enableSuggestions: false,
              autocorrect: false,
              decoration: InputDecoration(labelText: l10n.gateChangeField),
              onSubmitted: (_) => unawaited(_confirm()),
            ),
          ),
          if (target case ConfiguredServer(:final uri))
            if (ref.watch(accountProvider) case AccountIdle(
              check: NativeCheck.unreachable,
            ))
              _Body(
                ref.watch(nativeInstallationProvider)!.phone
                    ? l10n.nativeForgetPhone(uri.host)
                    : l10n.nativeForgetDesktop(uri.host),
              ),
          if (_refusal case final refusal?) ...[
            const SizedBox(height: EmberSpace.sm),
            Semantics(
              liveRegion: true,
              child: Text(
                switch (refusal) {
                  AddressRefusal.empty => l10n.gateChangeEmpty,
                  AddressRefusal.invalid => l10n.gateChangeInvalid,
                  AddressRefusal.unavailable => l10n.gateChangeUnavailable,
                  AddressRefusal.notSaved => l10n.gateChangeNotSaved,
                },
                key: SignInKeys.changeRefusal,
                style: EmberType.body.copyWith(color: colors.errInk),
              ),
            ),
          ],
          const SizedBox(height: EmberSpace.sm),
          Wrap(
            spacing: EmberSpace.sm,
            children: [
              FilledButton.tonal(
                key: SignInKeys.changeConfirm,
                onPressed: () => unawaited(_confirm()),
                child: Text(l10n.gateChangeConfirm),
              ),
              TextButton(
                onPressed: () => setState(() {
                  _changing = false;
                  _refusal = null;
                }),
                child: Text(l10n.gateCancel),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
