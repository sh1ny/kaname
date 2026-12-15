import 'dart:async';

import 'package:kaname_client/kaname_client.dart';

import '../access_control/logic/access_visibility.dart';
import '../access_control/logic/connected_access.dart';
import '../shell/logic/area_registry.dart';
import 'admin_paths.dart';
import 'logic/install_access.dart';
import 'logic/install_health.dart';
import 'ui/install_health_page.dart';
import 'ui/install_policy_page.dart';

/// The install's observed health and read-only configuration.
final installAdminModule = ShellModule(
  id: 'install-admin',
  area: BuiltInArea.admin,
  pages: [
    ShellPage(
      id: 'install-health',
      path: installHealthPath,
      label: (l10n) => l10n.installHealthTitle,
      synonyms: (l10n) => [l10n.settingsConnection],
      capability: accessAdminPermission,
      headingInTopBar: true,
      builder: (_) => const InstallHealthPage(),
    ),
    ShellPage(
      id: 'organisation-tree',
      path: organisationTreePath,
      label: (l10n) => l10n.installTreeTitle,
      capability: accessAdminPermission,
      headingInTopBar: true,
      builder: (_) => const InstallPolicyPage(kind: InstallPolicyKind.tree),
    ),
    ShellPage(
      id: 'member-state-rules',
      path: memberStateRulesPath,
      label: (l10n) => l10n.installRulesTitle,
      capability: accessAdminPermission,
      headingInTopBar: true,
      builder: (_) => const InstallPolicyPage(kind: InstallPolicyKind.rules),
    ),
  ],
  commands: [
    ShellCommand(
      id: 'admin.health.check',
      label: (l10n) => l10n.installCheckNow,
      synonyms: (l10n) => [l10n.installHealthTitle],
      offer: (ref) {
        final access = ref.watch(installAccessProvider);
        if (access == null) return null;
        if (ref.watch(connectedAccessVisibilityProvider) != installHealthPath) {
          return OpenLocation(installHealthPath, target: access);
        }
        if (ref.watch(installHealthProvider).checking) return null;
        return RunNow(
          target: access,
          run: () async {
            if (ref.mounted && ref.read(installAccessProvider) == access) {
              unawaited(ref.read(installHealthProvider.notifier).check());
            }
            return null;
          },
        );
      },
    ),
  ],
);
