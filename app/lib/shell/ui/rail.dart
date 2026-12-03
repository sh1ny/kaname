import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../logic/area_registry.dart';
import 'nav_item.dart';
import 'shell_keys.dart';

/// The labelled rail (design D2): [shellRailWidth] wide, each visible area
/// as its icon above its short label, the task areas from the top and the
/// foot areas (Admin, Settings) at its foot. When the areas need more height
/// than the window has, the rail scrolls, so every area stays reachable.
class ShellRail extends StatelessWidget {
  /// Creates the rail.
  const ShellRail({
    required this.destinations,
    required this.selected,
    required this.onSelected,
    super.key,
  });

  /// The visible areas, in rail order.
  final List<ShellDestination> destinations;

  /// The selected area, or null when none is selected.
  final RegisteredArea? selected;

  /// Called with the area's router branch when an item is activated.
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = EmberColors.of(context);
    Widget item(ShellDestination destination) => Padding(
      padding: const EdgeInsets.only(bottom: EmberSpace.xs),
      child: ShellNavItem(
        key: ShellKeys.rail(destination.area.id),
        icon: destination.area.icon,
        label: destination.area.label(l10n),
        selected: identical(selected, destination.area),
        onPressed: () => onSelected(destination.branch),
      ),
    );
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: l10n.primaryNavigation,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.canvas,
          border: Border(right: BorderSide(color: colors.hairline)),
        ),
        child: SizedBox(
          width: shellRailWidth,
          child: FocusTraversalGroup(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                EmberSpace.xs,
                EmberSpace.sm,
                EmberSpace.xs,
                0,
              ),
              // The foot areas fill the room left below the task areas,
              // ending at the foot; with more areas than the height holds,
              // the whole rail scrolls instead.
              child: CustomScrollView(
                // The page's scroll view keeps the primary controller.
                primary: false,
                slivers: [
                  // Built all at once, not lazily: a row scrolled far out
                  // of view stays in the focus order, so Tab enters the
                  // rail at its first area.
                  SliverToBoxAdapter(
                    child: Column(
                      // As wide as the rail, as a list's rows are.
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final destination in destinations)
                          if (!destination.area.foot) item(destination),
                      ],
                    ),
                  ),
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        for (final destination in destinations)
                          if (destination.area.foot) item(destination),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
