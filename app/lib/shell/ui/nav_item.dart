import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../logic/area_registry.dart';

/// The shell's rail width: an icon above a one-line label (design D2).
///
/// C12: the kit's `rail` token ([EmberSize.rail]) stays the reference 52px;
/// the labelled rail is the shell's own 68px, recorded in DESIGN.md's "What
/// Kaname changes".
const double shellRailWidth = 68;

/// How a [ShellNavItem] lays out its icon and label.
enum NavItemLayout {
  /// The icon above the label, centred: the rail and the bottom bar.
  stacked,

  /// The icon beside the label, from the start edge: More's sheet.
  row,
}

/// One destination in the rail, the bottom bar or More's sheet.
///
/// It shows its icon and its one-line [label], cut with an ellipsis when it
/// does not fit; the full label stays the semantic label and the tooltip.
/// The selected item takes the Ember Glow fill and Ember text; a focused item
/// takes the Ember focus ring. It reports itself to assistive technology as a
/// button with [label] and a selected state.
class ShellNavItem extends StatefulWidget {
  /// Creates a destination item.
  const ShellNavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onPressed,
    this.layout = NavItemLayout.stacked,
    this.focusNode,
    super.key,
  });

  /// The destination's icon.
  final IconData icon;

  /// The destination's name: the visible text, the tooltip and the semantic
  /// label.
  final String label;

  /// Whether this is the current destination.
  final bool selected;

  /// Called when the item is activated by pointer or keyboard.
  final VoidCallback onPressed;

  /// How the icon and the label are arranged.
  final NavItemLayout layout;

  /// The item's focus node, when its owner moves focus to it.
  final FocusNode? focusNode;

  @override
  State<ShellNavItem> createState() => _ShellNavItemState();
}

class _ShellNavItemState extends State<ShellNavItem> {
  bool _focused = false;
  bool _hovered = false;

  /// Scrolls a focused item into view, by as little as it takes: Tab
  /// traversal into a scrolled rail or list does not always do it.
  void _reveal() {
    for (final policy in [
      ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      ScrollPositionAlignmentPolicy.keepVisibleAtStart,
    ]) {
      Scrollable.ensureVisible(context, alignmentPolicy: policy);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = EmberColors.of(context);
    final fill = widget.selected
        ? colors.accentSoft
        : _hovered
        ? colors.hover
        : null;
    final foreground = widget.selected
        ? colors.accentText
        : _hovered
        ? colors.ink
        : colors.inkSecondary;
    final icon = Icon(widget.icon, size: EmberSize.icon, color: foreground);
    final text = Text(
      widget.label,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: EmberType.label.copyWith(color: foreground),
    );
    final content = switch (widget.layout) {
      NavItemLayout.stacked => Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: EmberSpace.xs,
          vertical: EmberSpace.xs,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            icon,
            const SizedBox(height: EmberSpace.xs),
            text,
          ],
        ),
      ),
      NavItemLayout.row => Padding(
        padding: const EdgeInsets.symmetric(horizontal: EmberSpace.md),
        child: Row(
          children: [
            icon,
            const SizedBox(width: EmberSpace.md),
            Expanded(child: text),
          ],
        ),
      ),
    };
    final box = DecoratedBox(
      decoration: ShapeDecoration(
        color: fill,
        shape: EmberFocusBorder(
          radius: EmberRadius.m,
          focus: colors.focus,
          ring: _focused ? 1 : 0,
        ),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Align(
          alignment: switch (widget.layout) {
            NavItemLayout.stacked => Alignment.center,
            NavItemLayout.row => AlignmentDirectional.centerStart,
          },
          heightFactor: 1,
          child: ExcludeSemantics(child: content),
        ),
      ),
    );
    return Semantics(
      container: true,
      button: true,
      selected: widget.selected,
      label: widget.label,
      child: FocusableActionDetector(
        focusNode: widget.focusNode,
        mouseCursor: SystemMouseCursors.click,
        onShowFocusHighlight: (value) => setState(() => _focused = value),
        onFocusChange: (focused) {
          if (focused) _reveal();
        },
        onShowHoverHighlight: (value) => setState(() => _hovered = value),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              widget.onPressed();
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onPressed,
          child: Tooltip(
            message: widget.label,
            excludeFromSemantics: true,
            child: box,
          ),
        ),
      ),
    );
  }
}

/// A visible area as the rail and the bottom bar show it: the area and the
/// router branch that holds it.
final class ShellDestination {
  /// Pairs [area] with its router [branch].
  const ShellDestination({required this.area, required this.branch});

  /// The area.
  final RegisteredArea area;

  /// The index of the area's router branch.
  final int branch;
}
