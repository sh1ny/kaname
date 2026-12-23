import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../access_control/logic/connected_access.dart';
import '../../app_modules.dart';
import 'area_registry.dart';
import 'shell_commands.dart';

/// The app's area registry, built once from [appModules]; tests override it
/// with their own modules. A clash fails here, before any screen is shown.
final areaRegistryProvider = Provider<AreaRegistry>(
  (ref) => AreaRegistry(modules: appModules, shellCommands: shellCommands),
);

/// The capabilities the frame may act on: the confirmed access's grants, or
/// null while access is not confirmed (signed out, loading or unavailable),
/// which counts as none (design D3, fail closed).
final shellCapabilitiesProvider = Provider<Set<String>?>(
  (ref) => switch (ref.watch(connectedAccessProvider)) {
    AccessReady(:final summary) => {...summary.capabilityIds},
    AccessDisconnected() || AccessLoading() || AccessUnavailable() => null,
  },
);

/// Admin labels may keep the same viewer's position during a fresh check.
/// Callers deciding whether to show data or actions use live capabilities.
final adminNavigationGrantsProvider = Provider<Set<String>?>((ref) {
  final confirmed = ref.watch(shellCapabilitiesProvider);
  if (confirmed != null) return confirmed;
  final access = ref.watch(connectedAccessProvider);
  return switch (access) {
    AccessLoading(:final previousCapabilityIds?) =>
      previousCapabilityIds.toSet(),
    _ => null,
  };
});

/// Navigation alone may keep its position during a same-viewer check.
final corpAdmissionProvider = Provider<({bool listed, bool confirmed})>((ref) {
  final listed = ref.watch(corpPagesProvider) != noCorpPages;
  return (
    listed: listed,
    confirmed: listed && ref.watch(connectedAccessProvider) is AccessReady,
  );
});

/// The first Corp page the viewer may open now; null is not authority.
final corpLandingPageProvider = Provider<ShellPage?>((ref) {
  if (!ref.watch(corpAdmissionProvider).confirmed) return null;
  return ref
      .watch(areaRegistryProvider)
      .areas
      .where((area) => area.id == BuiltInArea.corp.id)
      .firstOrNull
      ?.pages
      .where((page) => page.listedWhen == null || ref.watch(page.listedWhen!))
      .firstOrNull;
});

/// The areas the frame shows now, in rail order.
final visibleAreasProvider = Provider<List<RegisteredArea>>((ref) {
  final registry = ref.watch(areaRegistryProvider);
  return [
    for (final area in registry.areas)
      if (area.id == BuiltInArea.corp.id
          ? ref.watch(corpAdmissionProvider).listed
          : area.id == BuiltInArea.admin.id
          ? area.firstAllowed(ref.watch(adminNavigationGrantsProvider)) != null
          : area.capability == null ||
                area.firstAllowed(ref.watch(shellCapabilitiesProvider)) != null)
        area,
  ];
});

/// First Admin page with a currently confirmed grant; null is not authority.
final adminLandingPageProvider = Provider<ShellPage?>((ref) {
  final admin = ref
      .watch(areaRegistryProvider)
      .areas
      .where((area) => area.id == BuiltInArea.admin.id)
      .firstOrNull;
  return admin?.firstAllowed(ref.watch(shellCapabilitiesProvider));
});
