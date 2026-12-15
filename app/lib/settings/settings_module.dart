import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../access_control/logic/access_visibility.dart';
import '../access_control/logic/connected_access.dart';
import '../access_control/ui/access_management_page.dart';
import '../esi_sso/logic/account.dart';
import '../esi_sso/ui/account_page.dart';
import '../esi_sso/ui/call_log_panel.dart';
import '../esi_sso/ui/esi_account_section.dart';
import '../l10n/generated/app_localizations.dart';
import '../server/ui/server_section.dart';
import '../shell/logic/area_registry.dart';
import 'settings_sections.dart';
import 'ui/about_section.dart';
import 'ui/appearance_section.dart';
import 'ui/settings_row.dart';
import 'ui/settings_screen.dart';
import 'ui/settings_section.dart';
import 'ui/static_data_section.dart';

export 'settings_sections.dart' show settingsPath, licencesPath;

final _connected = Provider<bool>(
  (ref) => ref.watch(connectedAccountSessionProvider) != null,
);

/// The pilot's own Settings pages and the interim access management page.
final settingsModule = ShellModule(
  id: 'settings',
  area: BuiltInArea.settings,
  pages: [
    ShellPage(
      id: 'settings',
      path: settingsPath,
      label: (l) => l.settingsAppearance,
      headingInTopBar: true,
      synonyms: (l) => [l.navSettings, l.commandSynonymsTheme],
      builder: (context) => SettingsScreen(
        title: AppLocalizations.of(context).settingsAppearance,
        description: AppLocalizations.of(context).settingsAppearanceIntro,
        children: const [AppearanceSection()],
      ),
    ),
    ShellPage(
      id: 'keyboard',
      path: keyboardPath,
      label: (l) => l.settingsKeyboard,
      headingInTopBar: true,
      builder: (_) => const _KeyboardPage(),
    ),
    ShellPage(
      id: 'server-connection',
      path: serverSectionLocation,
      label: (l) => l.settingsConnection,
      headingInTopBar: true,
      synonyms: (l) => [
        l.commandSynonymsServer,
        l.settingsDeviceGameData,
        l.sdTitle,
      ],
      builder: (context) => SettingsScreen(
        title: AppLocalizations.of(context).settingsConnection,
        description: AppLocalizations.of(context).settingsConnectionIntro,
        children: const [ServerSection(), StaticDataSection()],
      ),
    ),
    ShellPage(
      id: 'about',
      path: aboutPath,
      label: (l) => l.settingsAbout,
      headingInTopBar: true,
      builder: (context) => SettingsScreen(
        title: AppLocalizations.of(context).settingsAbout,
        children: const [AboutSection()],
      ),
    ),
    ShellPage(
      id: 'account',
      path: accountPath,
      label: (l) => l.accountTitle,
      builder: (_) => const AccountPage(),
      listedWhen: _connected,
    ),
    ShellPage(
      id: 'eve-requests',
      path: ownRequestsPath,
      label: (l) => l.settingsOwnRequests,
      headingInTopBar: true,
      builder: (_) => const OwnRequestsPage(),
      listedWhen: _connected,
    ),
    ShellPage(
      id: 'this-computer',
      path: thisComputerPath,
      label: (l) => l.settingsThisComputer,
      headingInTopBar: true,
      builder: (_) => const _ThisComputerPage(),
      listedWhen: desktopHolderSupportedProvider,
    ),
    ShellPage(
      id: 'licences',
      path: licencesPath,
      label: (l) => l.pageLicences,
      builder: (_) => const _LicencesPage(),
      inSidebar: false,
    ),
    ShellPage(
      id: 'access-management',
      path: accessManagementPath,
      label: (l) => l.pageAccessManagement,
      synonyms: (l) => [l.accessTitle, l.accessManage, l.accessLegacySearch],
      builder: (context) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) context.go(settingsPath);
        },
        child: const AccessManagementPage(),
      ),
      visibleWhen: (access) => switch (access) {
        AccessReady(:final summary) => summary.managesGroups,
        _ => false,
      },
    ),
  ],
);

class _ThisComputerPage extends ConsumerWidget {
  const _ThisComputerPage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final desktop = ref.watch(desktopHolderSupportedProvider);
    final connected = ref.watch(_connected);
    return SettingsScreen(
      title: l.settingsThisComputer,
      description: desktop ? l.settingsDesktopIntro : l.settingsDesktopOnlyBody,
      children: [
        if (desktop)
          const EsiAccountSection()
        else ...[
          Text(l.settingsDesktopOnly, style: EmberType.uiHeading),
          if (connected)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: OutlinedButton(
                onPressed: () => context.go(accountPath),
                child: Text(l.accountOpenPage),
              ),
            ),
        ],
      ],
    );
  }
}

class _KeyboardPage extends StatelessWidget {
  const _KeyboardPage();

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return SettingsScreen(
      title: l.settingsKeyboard,
      description: l.settingsKeyboardIntro,
      children: [
        SettingsSection(
          title: l.settingsKeyboardAnywhere,
          children: [
            SettingsRow(
              label: l.settingsKeyboardOpen,
              value: defaultTargetPlatform == TargetPlatform.macOS
                  ? l.settingsKeyboardCmd
                  : l.settingsKeyboardCtrl,
            ),
            SettingsRow(
              label: l.settingsKeyboardClose,
              value: l.settingsKeyboardEsc,
            ),
          ],
        ),
        SettingsSection(
          title: l.settingsKeyboardSearch,
          children: [
            SettingsRow(
              label: l.settingsKeyboardMove,
              value: l.settingsKeyboardArrows,
            ),
            SettingsRow(
              label: l.settingsKeyboardRun,
              value: l.settingsKeyboardEnter,
            ),
            SettingsRow(
              label: l.settingsKeyboardClear,
              value: l.settingsKeyboardEsc,
            ),
          ],
        ),
      ],
    );
  }
}

class _LicencesPage extends StatelessWidget {
  const _LicencesPage();

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) context.go(aboutPath);
    },
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: BackButton(onPressed: () => context.go(aboutPath)),
        ),
        const Expanded(child: LicensePage()),
      ],
    ),
  );
}
