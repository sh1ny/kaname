import 'package:material_ui/material_ui.dart';

import '../access_control/logic/access_visibility.dart';
import '../access_control/logic/connected_access.dart';
import '../access_control/ui/access_management_page.dart';
import '../esi_sso/ui/account_page.dart';
import '../shell/logic/area_registry.dart';
import 'settings_sections.dart';
import 'ui/change_report_page.dart';
import 'ui/settings_screen.dart';

export 'settings_sections.dart' show settingsPath;

/// The path of the licences page under Settings.
const String licencesPath = '/settings/licences';

/// The address of the static data change report under Settings.
const String staticDataReportPath = '/settings/static-data/report';

/// The Settings module: the Settings page and the pages under it.
final settingsModule = ShellModule(
  id: 'settings',
  area: BuiltInArea.settings,
  pages: [
    ShellPage(
      id: 'settings',
      path: settingsPath,
      label: (l10n) => l10n.navSettings,
      builder: (_) => const SettingsScreen(),
    ),
    ShellPage(
      id: 'account',
      path: accountPath,
      label: (l) => l.accountTitle,
      builder: (_) => const AccountPage(),
      visibleWhen: (access) => access is! AccessDisconnected,
    ),
    ShellPage(
      id: 'licences',
      path: licencesPath,
      label: (l10n) => l10n.pageLicences,
      builder: (_) => const LicensePage(),
    ),
    ShellPage(
      id: 'static-data-report',
      path: staticDataReportPath,
      label: (l10n) => l10n.pageChangeReport,
      builder: (_) => const ChangeReportPage(),
    ),
    ShellPage(
      id: 'access-management',
      path: accessManagementPath,
      label: (l10n) => l10n.pageAccessManagement,
      builder: (_) => const AccessManagementPage(),
      // Listed as the Settings link to it is shown.
      visibleWhen: (access) => switch (access) {
        AccessReady(:final summary) => summary.managesGroups,
        _ => false,
      },
    ),
  ],
);
