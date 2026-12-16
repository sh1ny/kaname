/// The shell's own search commands (design D7).
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../access_control/logic/access_visibility.dart';
import '../../esi_sso/logic/account.dart';
import '../../esi_sso/logic/sessions.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../server/data/server_address.dart';
import '../../server/logic/server_status.dart';
import '../../settings/data/theme_choice.dart';
import '../../settings/logic/theme_choice_notifier.dart';
import '../../settings/settings_sections.dart';
import 'area_registry.dart';
import 'session_actions.dart';

/// The shell's own search commands: the three theme choices, Sign in or
/// Sign out, and Check the server again.
final List<ShellCommand> shellCommands = [
  _theme('theme.dark', ThemeChoice.dark, (l10n) => l10n.commandThemeDark),
  _theme('theme.light', ThemeChoice.light, (l10n) => l10n.commandThemeLight),
  _theme('theme.system', ThemeChoice.system, (l10n) => l10n.commandThemeSystem),
  ShellCommand(
    id: 'account.sign-in',
    label: (l10n) => l10n.chipSignIn,
    synonyms: (l10n) => [l10n.commandSynonymsAccount],
    offer: (ref) =>
        ref.watch(connectedAccountSessionProvider) == null &&
            ref.watch(serverTargetProvider) is NoServer &&
            ref.watch(desktopHolderSupportedProvider)
        ? const OpenLocation(thisComputerPath)
        : null,
  ),
  ShellCommand(
    id: 'account.add',
    label: (l) => l.accountAdd,
    synonyms: (l) => [l.commandSynonymsAccount],
    offer: (ref) {
      final actor = ref.watch(connectedAccountSessionProvider);
      return actor == null || ref.watch(accountBusyProvider)
          ? null
          : AccountPrompt(actor);
    },
  ),
  ShellCommand(
    id: 'account.sign-out',
    label: (l10n) => l10n.chipSignOut,
    synonyms: (l10n) => [l10n.commandSynonymsAccount],
    offer: (ref) {
      final session = ref.watch(connectedAccountSessionProvider);
      if (session == null || ref.watch(signOutHereBusyProvider)) return null;
      final actions = ref.watch(sessionActionsProvider);
      // Bound to the session it is listed for (design D16).
      return RunNow(
        target: session,
        run: () async {
          if (ref.mounted) actions.signOutSession(session);
          return null;
        },
      );
    },
  ),
  ShellCommand(
    id: 'server.check',
    label: (l10n) => l10n.commandCheckServer,
    synonyms: (l10n) => [l10n.commandSynonymsServer],
    offer: (ref) => switch (ref.watch(serverStatusProvider)) {
      // No usable address: a check would do nothing.
      NotConfigured() || InvalidAddress() => null,
      Checking() || Connected() || Unreachable() => _check(ref),
    },
  ),
];

ShellCommand _theme(String id, ThemeChoice choice, ShellLabel label) =>
    ShellCommand(
      id: id,
      label: label,
      synonyms: (l10n) => [l10n.commandSynonymsTheme],
      offer: (ref) {
        final notifier = ref.watch(themeChoiceProvider.notifier);
        return RunNow(
          target: choice,
          // Applied either way; the person hears when it was not stored,
          // as Appearance tells them (design D12).
          run: () async => switch (await notifier.select(choice)) {
            ThemeSaveResult.saved => null,
            ThemeSaveResult.notSaved =>
              ref.mounted &&
                      ref.read(connectedAccessVisibilityProvider) !=
                          settingsPath
                  ? _themeNotSaved
                  : null,
          },
        );
      },
    );

String _themeNotSaved(AppLocalizations l10n) => l10n.themeNotSaved;

CommandAction _check(Ref ref) {
  final notifier = ref.watch(serverStatusProvider.notifier);
  return RunNow(
    target: ref.watch(serverTargetProvider),
    run: () async {
      unawaited(notifier.check());
      return null;
    },
  );
}
