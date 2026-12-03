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

/// The areas the frame shows now, in rail order (design D3).
///
/// An area with no capability is always visible; a gated one only while
/// [shellCapabilitiesProvider] holds its capability, so a gated area fails
/// closed. The capabilities are only read when some area is gated.
///
/// C4: capabilities outside Settings are unconfirmed until
/// `settings-admin-split` keeps the access read loaded; gated areas fail
/// closed until then, so a gated area's address outside Settings shows
/// not-found even for a person who holds the capability, and recovery in
/// place arrives with that change.
final visibleAreasProvider = Provider<List<RegisteredArea>>((ref) {
  final registry = ref.watch(areaRegistryProvider);
  final gated = registry.areas.any((area) => area.capability != null);
  final capabilities = gated ? ref.watch(shellCapabilitiesProvider) : null;
  bool allowed(RegisteredArea area) => switch (area.capability) {
    null => true,
    final capability => capabilities?.contains(capability) ?? false,
  };
  return [...registry.areas.where(allowed)];
});
