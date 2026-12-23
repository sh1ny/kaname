import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'access_control/logic/access_visibility.dart';
import 'access_control/logic/connected_access.dart';
import 'access_control/ui/corp_page.dart';
import 'admin/admin_paths.dart';
import 'admin/install_admin_module.dart';
import 'esi_sso/ui/call_log_panel.dart';
import 'settings/settings_module.dart';
import 'settings/settings_sections.dart';
import 'settings/ui/change_report_page.dart';
import 'settings/ui/static_data_section.dart';
import 'access_control/ui/sharing_policy_screen.dart';
import 'shell/logic/area_registry.dart';

/// Every module the app ships, in registration order.
final List<ShellModule> appModules = [
  settingsModule,
  _corpModule,
  installAdminModule,
  _adminStaticDataModule,
  _routeTotalsModule,
];

final _corpModule = ShellModule(
  id: 'corp',
  area: BuiltInArea.corp,
  pages: [
    ShellPage(
      id: 'access-management',
      path: corpPath,
      label: (l) => l.pageAccessManagement,
      synonyms: (l) => [
        l.areaCorp,
        l.accessTitle,
        l.accessManage,
        l.accessLegacySearch,
      ],
      headingInTopBar: true,
      listedWhen: groupsPageListedProvider,
      section: (l) => l.corpPeople,
      builder: (context) {
        final location = GoRouterState.of(context).uri;
        return PopScope(
          canPop: corpGroup(location) == null,
          onPopInvokedWithResult: (popped, _) {
            if (!popped && corpGroup(location) != null) context.go(corpPath);
          },
          child: CorpPage(location: location),
        );
      },
    ),
    ShellPage(
      id: 'sharing-policy',
      path: sharingPolicyPath,
      label: (l) => l.pageSharingPolicy,
      synonyms: (l) => [l.areaCorp],
      headingInTopBar: true,
      listedWhen: policyPageListedProvider,
      section: (l) => l.corpRules,
      builder: (_) => const SharingPolicyScreen(),
    ),
  ],
);

final _routeTotalsModule = ShellModule(
  id: 'admin-eve-requests',
  area: BuiltInArea.admin,
  pages: [
    ShellPage(
      id: 'admin-eve-requests',
      path: routeTotalsPath,
      label: (l10n) => l10n.requestTotalsTitle,
      capability: esiRouteTotalsPermission,
      headingInTopBar: true,
      builder: (_) => const RouteTotalsPage(),
    ),
  ],
);

final _adminStaticDataModule = ShellModule(
  id: 'admin-static-data',
  area: BuiltInArea.admin,
  pages: [
    ShellPage(
      id: 'admin-static-data',
      path: adminStaticDataPath,
      label: (l) => l.sdTitle,
      capability: staticDataAdminPermission,
      headingInTopBar: true,
      builder: (context) => const StaticDataAdminSection(),
    ),
    ShellPage(
      id: 'static-data-report',
      path: adminStaticDataReportPath,
      label: (l) => l.sdReportTitle,
      synonyms: (l) => [l.pageChangeReport],
      capability: staticDataAdminPermission,
      headingInTopBar: true,
      inSidebar: false,
      builder: (_) => const ChangeReportPage(),
    ),
  ],
);
