import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../../settings/settings_sections.dart';
import '../../settings/ui/settings_section.dart';
import '../data/account_types.dart';
import '../logic/account.dart';
import '../logic/account_destination.dart';
import 'account_actions.dart';
import 'skills_refusal_view.dart';

/// The desktop's own EVE registration and reading controls.
final class EsiAccountSection extends ConsumerStatefulWidget {
  /// Shows the desktop form, also reached from a character's details.
  const EsiAccountSection({super.key, this.now = DateTime.now});

  /// Supplies the current time when formatting a scheduler deadline.
  final DateTime Function() now;

  @override
  ConsumerState<EsiAccountSection> createState() => _EsiAccountSectionState();
}

final class _EsiAccountSectionState extends ConsumerState<EsiAccountSection> {
  final _clientId = TextEditingController();
  final _saveFocus = FocusNode();
  final _returnFocus = FocusNode();
  final _cancelFocus = FocusNode();
  final _readFocus = FocusNode(skipTraversal: true);
  DesktopRegistrationResult? _result;
  DesktopAccount? _runtime;
  bool _handoff = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final router = GoRouter.maybeOf(context);
    _handoff =
        router != null &&
        GoRouterState.of(context).extra ==
            EveRegistrationEntry.characterDetails;
  }

  @override
  void dispose() {
    _clientId.dispose();
    _saveFocus.dispose();
    _returnFocus.dispose();
    _cancelFocus.dispose();
    _readFocus.dispose();
    super.dispose();
  }

  void _focusAfterFrame(FocusNode focus) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || focus.context == null || !focus.canRequestFocus) return;
      focus.requestFocus();
      unawaited(Scrollable.ensureVisible(focus.context!));
    });
  }

  void _save() {
    final result = ref
        .read(accountProvider.notifier)
        .configureDesktop(_clientId.text);
    setState(() => _result = result);
    if (result == DesktopRegistrationResult.saved) {
      _clientId.text = _clientId.text.trim();
      _focusAfterFrame(_handoff ? _returnFocus : _saveFocus);
    } else {
      _clientId.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _clientId.text.length,
      );
      _focusAfterFrame(ref.read(registrationFocusProvider));
    }
  }

  Future<void> _act(Future<void> Function() run, {FocusNode? pending}) async {
    final previous = FocusManager.instance.primaryFocus;
    final work = run();
    if (pending != null) _focusAfterFrame(pending);
    await work;
    if (mounted && previous != null) _focusAfterFrame(previous);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(accountProvider);
    final stored = ref.watch(desktopAccountProvider);
    if (stored.isLoading) return const LinearProgressIndicator();
    final desktop = stored.value;
    if (desktop == null) return Text(l10n.esiNativeUnavailable);
    final savedId = desktop.clientId;
    if (!identical(desktop, _runtime)) {
      _runtime = desktop;
      _clientId.text = savedId ?? '';
      if (_handoff) _focusAfterFrame(ref.read(registrationFocusProvider));
    }
    final account = ref.read(accountProvider.notifier);
    final local = savedId == null ? null : desktop.pilot;
    final connected = state.connected != null;
    final action = state is AccountUnlinkRecovery ? state.desktopAction : state;
    final idle = action is AccountIdle;
    final skills = local?.desktopSkills ?? DesktopSkills.notAllowed;
    final error = switch (_result) {
      DesktopRegistrationResult.invalid => l10n.settingsRegistrationInvalid,
      DesktopRegistrationResult.inUse => l10n.settingsRegistrationInUse,
      DesktopRegistrationResult.unconfirmed =>
        l10n.settingsRegistrationUnconfirmed,
      DesktopRegistrationResult.saved || null => null,
    };
    final notice = switch (action) {
      AccountIdle(rosterAction: false, :final notice) => notice,
      _ => AccountNotice.none,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: EmberSpace.lg,
      children: [
        SettingsSection(
          title: l10n.settingsRegistration,
          children: [
            Text(l10n.settingsRegistrationExplain),
            if (_handoff) Text(l10n.settingsRegistrationHandoff),
            TextField(
              controller: _clientId,
              focusNode: ref.watch(registrationFocusProvider),
              enabled: idle,
              enableSuggestions: false,
              autocorrect: false,
              onChanged: (_) {
                if (_result != null) setState(() => _result = null);
              },
              onSubmitted: idle ? (_) => _save() : null,
              decoration: InputDecoration(
                labelText: l10n.esiNativeRegistration,
                errorText: error,
                errorMaxLines: 5,
              ),
            ),
            if (savedId != null &&
                error == null &&
                savedId == _clientId.text.trim())
              Semantics(
                liveRegion: true,
                child: Text(l10n.settingsRegistrationSaved),
              ),
            Wrap(
              spacing: EmberSpace.sm,
              runSpacing: EmberSpace.sm,
              children: [
                OutlinedButton(
                  focusNode: _saveFocus,
                  onPressed: idle ? _save : null,
                  child: Text(l10n.esiSaveRegistration),
                ),
                if (_handoff && savedId != null && error == null)
                  FilledButton(
                    focusNode: _returnFocus,
                    onPressed: idle ? () => context.go(accountPath) : null,
                    child: Text(l10n.accountOpenPage),
                  ),
              ],
            ),
          ],
        ),
        if (!connected || savedId != null)
          SettingsSection(
            title: l10n.settingsReadingHere,
            children: [
              if (!connected) Text(l10n.settingsReadingStandalone),
              if (savedId == null) Text(l10n.settingsReadingNeedsRegistration),
              if (savedId != null && local == null && connected)
                Text(l10n.settingsReadingNoPilot),
              if (local != null) ...[
                Text(local.name),
                if (skills == DesktopSkills.reauthorize)
                  AccountNoticeLine(AccountNotice.reauthorize, browser: false)
                else
                  Text(switch (local.holder) {
                    'solo' when skills == DesktopSkills.authorized =>
                      l10n.esiDeviceHolder,
                    'taking' ||
                    'returning' ||
                    'joining' => l10n.esiHolderPending,
                    'deviceReserved' => l10n.esiHolderReserved,
                    _ => l10n.settingsReadingNoSkills,
                  }),
              ],
              if (action case AccountWorking(
                :final native,
                :final soloSkills,
              )) ...[
                const LinearProgressIndicator(),
                if (native)
                  Semantics(
                    liveRegion: true,
                    child: Text(l10n.settingsReadingApproval),
                  ),
                if (soloSkills)
                  Focus(
                    focusNode: _readFocus,
                    child: Semantics(
                      liveRegion: true,
                      child: Text(l10n.settingsReadingSkills),
                    ),
                  ),
                if (native)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton(
                      focusNode: _cancelFocus,
                      onPressed: account.cancel,
                      child: Text(l10n.esiCancel),
                    ),
                  ),
              ],
              if (savedId != null)
                Wrap(
                  spacing: EmberSpace.sm,
                  runSpacing: EmberSpace.sm,
                  children: [
                    OutlinedButton(
                      onPressed: idle
                          ? () => _act(
                              account.identifyDesktop,
                              pending: _cancelFocus,
                            )
                          : null,
                      child: Text(l10n.esiNativeIdentify),
                    ),
                    if (local != null && skills != DesktopSkills.authorized)
                      FilledButton.tonal(
                        onPressed: idle
                            ? () => _act(
                                account.authorizeDesktop,
                                pending: _cancelFocus,
                              )
                            : null,
                        child: Text(l10n.esiNativeAuthorize),
                      ),
                    if (skills == DesktopSkills.authorized)
                      OutlinedButton(
                        onPressed: idle
                            ? () => _act(
                                () => account.readSkills(solo: true),
                                pending: _readFocus,
                              )
                            : null,
                        child: Text(l10n.esiReadNativeSkills),
                      ),
                    if (skills != DesktopSkills.notAllowed)
                      TextButton(
                        onPressed: idle
                            ? () => _act(account.disableDesktopSkills)
                            : null,
                        child: Text(l10n.esiNativeDisable),
                      ),
                  ],
                ),
              if (notice != AccountNotice.none &&
                  !(notice == AccountNotice.reauthorize &&
                      skills == DesktopSkills.reauthorize))
                AccountNoticeLine(notice, browser: false),
              if (action case AccountIdle(solo: true, refusal: final refusal?))
                SkillsRefusalView(refusal, now: widget.now()),
              if (action case AccountIdle(
                solo: true,
                skills: (:final count, :final totalSp),
              ))
                Semantics(
                  liveRegion: true,
                  child: Text(l10n.esiSkillsResult(count, totalSp)),
                ),
              if (savedId != null && connected && !_handoff)
                Semantics(
                  link: true,
                  child: Material(
                    type: MaterialType.transparency,
                    child: ListTile(
                      onTap: idle ? () => context.go(accountPath) : null,
                      contentPadding: EdgeInsets.zero,
                      title: Text(l10n.accountTitle),
                      subtitle: Text(l10n.settingsReadingAccount),
                      trailing: const Icon(Icons.chevron_right),
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}
