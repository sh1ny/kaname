import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../logic/area_visibility.dart';
import 'not_found_screen.dart';

/// Shows [child], a page of the area [areaId], while the area is visible,
/// and the not-found state in its place while it is not (design D13).
///
/// The address is left as it is either way, so the page appears without
/// moving once access confirms the area, and turns into the not-found state
/// without moving when access is lost.
class AreaGate extends ConsumerWidget {
  /// Creates the gate.
  const AreaGate({required this.areaId, required this.child, super.key});

  /// The id of the area [child] belongs to.
  final String areaId;

  /// The page.
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final visible = ref.watch(
      visibleAreasProvider.select(
        (areas) => areas.any((area) => area.id == areaId),
      ),
    );
    return visible ? child : const NotFoundScreen();
  }
}
