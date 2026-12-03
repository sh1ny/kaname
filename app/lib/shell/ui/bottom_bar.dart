import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../logic/area_registry.dart';
import 'nav_item.dart';
import 'shell_keys.dart';

/// The most items the bottom bar shows, More included (design D4).
const int bottomBarSlots = 5;

/// The bottom navigation bar of narrow windows (design D4).
///
/// With [bottomBarSlots] visible areas or fewer it shows them all. With more
/// it shows the first four in rail order and a More item, whose sheet lists
/// the rest, Settings included. The current area's item is selected, or More
/// when the current area is behind it. When the areas change while More's
/// sheet is open, the sheet follows them; when More is no longer needed the
/// sheet closes and focus moves to a bottom-bar item.
class ShellBottomBar extends StatefulWidget {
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
  State<ShellBottomBar> createState() => _ShellBottomBarState();
}

class _ShellBottomBarState extends State<ShellBottomBar> {
  final List<FocusNode> _slots = [
    for (var i = 0; i < bottomBarSlots; i++)
      FocusNode(debugLabel: 'bottom bar slot $i'),
  ];
  late final ValueNotifier<_Overflow> _overflow = ValueNotifier(_current());
  ModalBottomSheetRoute<void>? _sheet;

  bool get _hasMore => widget.destinations.length > bottomBarSlots;

  List<ShellDestination> get _inBar => _hasMore
      ? widget.destinations.take(bottomBarSlots - 1).toList()
      : widget.destinations;

  _Overflow _current() => (
    areas: _hasMore
        ? widget.destinations.skip(bottomBarSlots - 1).toList()
        : const [],
    selected: widget.selected,
  );

  @override
  void didUpdateWidget(ShellBottomBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The open sheet is another route: it follows after this frame, never
    // during this build.
    final next = _current();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _overflow.value = next;
    });
    final sheet = _sheet;
    if (sheet != null && !_hasMore) {
      _sheet = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (sheet.isActive) sheet.navigator?.removeRoute(sheet);
        if (!mounted) return;
        final index = _inBar.indexWhere(
          (destination) => identical(destination.area, widget.selected),
        );
        _slots[index < 0 ? 0 : index].requestFocus();
      });
    }
  }

  @override
  void dispose() {
    final sheet = _sheet;
    if (sheet != null && sheet.isActive) sheet.navigator?.removeRoute(sheet);
    for (final node in _slots) {
      node.dispose();
    }
    _overflow.dispose();
    super.dispose();
  }

  void _openMore() {
    if (_sheet != null) return;
    final l10n = AppLocalizations.of(context);
    final sheet = ModalBottomSheetRoute<void>(
      isScrollControlled: true,
      // A sheet as tall as the window stays below the status bar or cutout.
      useSafeArea: true,
      backgroundColor: EmberColors.of(context).raised,
      builder: (context) => _MoreSheet(
        overflow: _overflow,
        label: l10n.navMoreAreas,
        onSelected: _pickFromSheet,
      ),
    );
    _sheet = sheet;
    Navigator.of(context).push(sheet).whenComplete(() {
      if (identical(_sheet, sheet)) _sheet = null;
    });
  }

  void _pickFromSheet(ShellDestination destination) {
    final sheet = _sheet;
    _sheet = null;
    if (sheet != null && sheet.isActive) sheet.navigator?.removeRoute(sheet);
    widget.onSelected(destination.branch);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = EmberColors.of(context);
    final inBar = _inBar;
    final moreSelected =
        _hasMore &&
        widget.selected != null &&
        !inBar.any(
          (destination) => identical(destination.area, widget.selected),
        );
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
                for (final (index, destination) in inBar.indexed)
                  Expanded(
                    child: ShellNavItem(
                      key: ShellKeys.bar(destination.area.id),
                      focusNode: _slots[index],
                      icon: destination.area.icon,
                      label: destination.area.label(l10n),
                      selected: identical(widget.selected, destination.area),
                      onPressed: () => widget.onSelected(destination.branch),
                    ),
                  ),
                if (_hasMore)
                  Expanded(
                    child: ShellNavItem(
                      key: ShellKeys.barMore,
                      focusNode: _slots[bottomBarSlots - 1],
                      icon: Icons.more_horiz,
                      label: l10n.navMore,
                      selected: moreSelected,
                      onPressed: _openMore,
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

/// The areas behind More and the current area.
typedef _Overflow = ({List<ShellDestination> areas, RegisteredArea? selected});

/// More's sheet: the areas that do not fit in the bar, one per row.
class _MoreSheet extends StatelessWidget {
  const _MoreSheet({
    required this.overflow,
    required this.label,
    required this.onSelected,
  });

  final ValueNotifier<_Overflow> overflow;
  final String label;
  final ValueChanged<ShellDestination> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Semantics(
      key: ShellKeys.moreSheet,
      container: true,
      explicitChildNodes: true,
      label: label,
      child: SafeArea(
        // Scrolls when the areas need more height than the window has, so
        // the last of them stays reachable.
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(EmberSpace.sm),
          child: ValueListenableBuilder<_Overflow>(
            valueListenable: overflow,
            builder: (context, value, _) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final destination in value.areas)
                  ShellNavItem(
                    key: ShellKeys.more(destination.area.id),
                    layout: NavItemLayout.row,
                    icon: destination.area.icon,
                    label: destination.area.label(l10n),
                    selected: identical(value.selected, destination.area),
                    onPressed: () => onSelected(destination),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
