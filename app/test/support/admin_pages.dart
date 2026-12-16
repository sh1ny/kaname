import 'package:kaname_app/access_control/logic/connected_access.dart';
import 'package:kaname_app/shell/logic/area_registry.dart';
import 'package:material_ui/material_ui.dart';

/// Test pages distinguish the navigation label from their protected content.
final adminTestModule = ShellModule(
  id: 'test.admin',
  area: BuiltInArea.admin,
  pages: [
    ShellPage(
      id: 'admin.health',
      path: '/admin/health',
      label: (_) => 'Install health',
      builder: (_) => const Text('Database tile'),
      capability: accessAdminPermission,
    ),
    ShellPage(
      id: 'admin.organisation',
      path: '/admin/organisation',
      label: (_) => 'Organisation tree',
      builder: (_) => const Text('Installed policy rows'),
      capability: accessAdminPermission,
    ),
    ShellPage(
      id: 'admin.static-data',
      path: '/admin/static-data',
      label: (_) => 'Static data',
      builder: (_) => const Text('Build controls'),
      capability: staticDataAdminPermission,
    ),
  ],
);
