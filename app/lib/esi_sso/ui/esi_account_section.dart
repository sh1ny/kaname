import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/generated/app_localizations.dart';
import '../../settings/settings_sections.dart';
import '../../settings/ui/settings_section.dart';
import '../data/account_types.dart';
import '../data/desktop_platform.dart';
import '../logic/account.dart';
import '../logic/account_destination.dart';
import 'character_unlink_dialog.dart';
import 'skills_refusal_view.dart';

/// Connected and solo account actions, with separate dispatch buttons.
final class EsiAccountSection extends ConsumerStatefulWidget {
  /// Adds EVE sign-in and holder controls to Settings.
  const EsiAccountSection({super.key, this.now = DateTime.now, this.linkFocus});

  /// Return target when the account page is closed.
  final FocusNode? linkFocus;

  /// Supplies the current time when formatting a scheduler deadline.
  final DateTime Function() now;

  @override
  ConsumerState<EsiAccountSection> createState() => _EsiAccountSectionState();
}

final class _EsiAccountSectionState extends ConsumerState<EsiAccountSection> {
  final _clientId = TextEditingController();
  final _code = TextEditingController();

  @override
  void dispose() {
    _clientId.dispose();
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(accountProvider);
    final account = ref.read(accountProvider.notifier);
    final desktopState = hasDesktopHolder
        ? ref.watch(desktopAccountProvider)
        : null;
    final desktop = desktopState?.value;
    final connection = state.connected;
    final connected = connection?.pilot;
    final local = desktop?.pilot;
    final nativeReady = desktop?.clientId != null;
    final idle = state is AccountIdle;
    final action = state is AccountUnlinkRecovery ? state.desktopAction : state;
    final canUseDesktop = action is AccountIdle;
    final nativeHolder = switch (local?.holder) {
      'solo' => l10n.esiDeviceHolder,
      'taking' || 'returning' || 'joining' => l10n.esiHolderPending,
      'deviceReserved' => l10n.esiHolderReserved,
      _ => null,
    };
    final notice = switch (action) {
      AccountIdle(:final notice) => notice,
      AccountBrowser(:final notice) => notice,
      AccountWorking() ||
      AccountUnlinkRecovery() ||
      AccountSignOutUnconfirmed() ||
      AccountViewerUnconfirmed() => AccountNotice.none,
    };
    ref.listen(accountProvider, (before, after) {
      if (after is AccountIdle) _code.clear();
    });
    return SettingsSection(
      id: SettingsSectionId.account,
      title: l10n.esiAccountTitle,
      children: [
        if (connected != null)
          Semantics(
            link: true,
            child: Material(
              type: MaterialType.transparency,
              child: ListTile(
                focusNode: widget.linkFocus,
                onTap: () => context.go(accountPath),
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.accountTitle),
                subtitle: Text(l10n.accountLink),
                trailing: const Icon(Icons.chevron_right),
              ),
            ),
          ),
        if (state case AccountBrowser(:final attempt)
            when !attempt.linking) ...[
          Text(
            attempt.linking
                ? l10n.esiRosterLinkInstruction
                : l10n.esiBrowserInstruction,
          ),
          _buttons([
            FilledButton(
              onPressed: () => _open(attempt.url),
              child: Text(l10n.esiOpenBrowser),
            ),
            TextButton(onPressed: account.cancel, child: Text(l10n.esiCancel)),
          ]),
          if (!kIsWeb)
            TextField(
              controller: _code,
              obscureText: true,
              enableSuggestions: false,
              autocorrect: false,
              decoration: InputDecoration(labelText: l10n.esiCompletionCode),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.tonal(
              onPressed: () =>
                  account.complete(code: kIsWeb ? null : _code.text.trim()),
              child: Text(
                attempt.linking
                    ? l10n.esiRosterFinishLink
                    : attempt.scoped
                    ? l10n.esiFinishAuthorization
                    : l10n.esiFinishSignIn,
              ),
            ),
          ),
        ] else if (idle && connected == null) ...[
          if (account.canConnect)
            _buttons([
              FilledButton(
                onPressed: account.start,
                child: Text(l10n.esiSignIn),
              ),
            ])
          else
            Text(l10n.esiSecureConnection),
        ],
        if (state case AccountUnlinkRecovery(:final revoking)) ...[
          Semantics(liveRegion: true, child: Text(l10n.esiRosterRecovery)),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.tonal(
              onPressed: revoking ? null : account.recoverUnlink,
              child: Text(
                revoking ? l10n.esiRosterRevoking : l10n.esiRosterRevoke,
              ),
            ),
          ),
        ],
        if (state case AccountIdle(unconfirmedRemoval: final effect?))
          UnconfirmedRemoval(effect),
        if (action case AccountWorking(:final native)) ...[
          const LinearProgressIndicator(),
          if (native)
            _buttons([
              TextButton(
                onPressed: account.cancel,
                child: Text(l10n.esiCancel),
              ),
            ]),
        ],
        if (desktop != null) ...[
          if (local != null) ...[
            Text(l10n.esiNativePilot(local.name)),
            if (nativeHolder != null) Text(nativeHolder),
          ],
          TextField(
            controller: _clientId,
            focusNode: ref.watch(registrationFocusProvider),
            enabled: canUseDesktop,
            enableSuggestions: false,
            autocorrect: false,
            decoration: InputDecoration(
              labelText: l10n.esiNativeRegistration,
              hintText: desktop.clientId,
            ),
          ),
          _buttons([
            OutlinedButton(
              onPressed: canUseDesktop
                  ? () => account.configureDesktop(_clientId.text)
                  : null,
              child: Text(l10n.esiSaveRegistration),
            ),
            if (nativeReady)
              OutlinedButton(
                onPressed: canUseDesktop ? account.identifyDesktop : null,
                child: Text(l10n.esiNativeIdentify),
              ),
            if (nativeReady && local != null) ...[
              FilledButton.tonal(
                onPressed: canUseDesktop ? account.authorizeDesktop : null,
                child: Text(l10n.esiNativeAuthorize),
              ),
              OutlinedButton(
                onPressed: canUseDesktop && local.holder == 'solo'
                    ? () => account.readSkills(solo: true)
                    : null,
                child: Text(l10n.esiReadNativeSkills),
              ),
              if (local.holder == 'solo')
                TextButton(
                  onPressed: canUseDesktop
                      ? account.disableDesktopSkills
                      : null,
                  child: Text(l10n.esiNativeDisable),
                ),
            ],
          ]),
        ] else if (desktopState is AsyncData<DesktopAccount?>)
          Text(l10n.esiNativeUnavailable),
        if (notice != AccountNotice.none)
          Semantics(
            liveRegion: true,
            child: Text(switch (notice) {
              AccountNotice.none => '',
              AccountNotice.unavailable => l10n.esiUnavailable,
              AccountNotice.busy => l10n.esiSkillsBusy,
              AccountNotice.cancelled => l10n.esiCancelled,
              AccountNotice.pending =>
                state is AccountBrowser
                    ? l10n.esiBrowserInstruction
                    : l10n.esiHolderPending,
              AccountNotice.blocked => l10n.esiBlocked,
              AccountNotice.signedOut => l10n.esiSignedOut,
              AccountNotice.reauthorize => l10n.esiReauthorize,
              AccountNotice.takeNotAccepted => l10n.esiTakeNotAccepted,
              AccountNotice.takeUnconfirmed => l10n.esiTakeUnconfirmed,
              AccountNotice.memberLinked => l10n.esiRosterLinked,
              AccountNotice.memberMainRequired => l10n.esiRosterMainRequired,
              AccountNotice.memberRefused => l10n.esiRosterRefused,
            }),
          ),
        if (action case AccountIdle(refusal: final refusal?))
          SkillsRefusalView(refusal, now: widget.now()),
        if (action case AccountIdle(skills: (:final count, :final totalSp)))
          Semantics(
            liveRegion: true,
            child: Text(l10n.esiSkillsResult(count, totalSp)),
          ),
      ],
    );
  }

  Wrap _buttons(List<Widget> buttons) =>
      Wrap(spacing: 8, runSpacing: 8, children: buttons);

  Future<void> _open(Uri uri) async {
    var opened = false;
    try {
      opened = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
        webOnlyWindowName: '_blank',
      );
    } on Object {
      // Open a fixed notice rather than showing the authorization URL or error.
    }
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).esiUnavailable)),
      );
    }
  }
}
