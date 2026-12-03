import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../logic/area_registry.dart';
import 'nav_item.dart';
import 'shell_keys.dart';

/// The bottom navigation bar of narrow windows: every registry destination,
/// Settings last, each with an icon and its label.
///
/// C9: the bar is sized for the M0 slots (four items across a phone's width).
/// What it does past about five slots (scroll, an overflow item, or a "more"
/// destination) is a deliberate gap for the first change that registers a
/// fifth module; until then the items simply share the width.
class ShellBottomBar extends StatelessWidget {
  /// Creates the bottom bar.
  const ShellBottomBar({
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
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: l10n.primaryNavigation,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.canvas,
          border: Border(top: BorderSide(color: colors.hairline)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(EmberSpace.xs),
          child: FocusTraversalGroup(
            child: Row(
              children: [
                for (final destination in destinations)
                  Expanded(
                    child: ShellNavItem(
                      key: ShellKeys.bar(destination.area.id),
                      icon: destination.area.icon,
                      label: destination.area.label(l10n),
                      selected: identical(selected, destination.area),
                      showLabel: true,
                      onPressed: () => onSelected(destination.branch),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
