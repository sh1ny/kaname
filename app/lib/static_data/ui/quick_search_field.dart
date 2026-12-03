import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../../shell/logic/palette.dart';
import '../logic/quick_search.dart';
import 'quick_search_keys.dart';
import 'quick_search_panel.dart';

/// The quick search field and the panel that floats under it.
///
/// Used inline in the top bar on wide windows and, on narrow ones, as the
/// full-width search that [onClose] dismisses (design D22). The panel is
/// anchored to [anchor], the layer the caller's target wraps, and is
/// [panelWidth] wide.
///
/// The panel lists the matching pages and commands (Pages, then Commands)
/// at once, above the game-data results, which wait for the debounce.
/// Choosing a page or command, by Enter or a tap, hands it to [onChoose];
/// game-data rows only show.
///
/// Keyboard: the arrow keys move one highlight through every group while
/// focus stays in the field; Escape clears the query, and with [onClose] also
/// closes the search. The panel shows while the query is not blank and,
/// inline, while the field has focus.
///
/// C16: the highlight on a page or command follows that row's identity, not
/// its position. When the row leaves the list, or its command would now act
/// on something else (Sign out for another session), nothing is highlighted
/// and Enter does nothing until the person moves the highlight again, so a
/// row that slides into its place is never chosen by a stale Enter. Enter
/// and a tap check the row against what the offer lists at that moment, not
/// as last built, so a row that stopped applying before the next frame is
/// not chosen either. A chosen command acts only on the target it was listed
/// with: its identity carries that target, and [onChoose] receives the row
/// that holds it. Game-data rows never act, so C16 leaves them out: their
/// highlight keeps its index, shown on the last row when shorter results
/// replace the list.
class QuickSearchField extends ConsumerStatefulWidget {
  /// Creates the field.
  const QuickSearchField({
    required this.anchor,
    required this.panelWidth,
    this.anchorKey,
    this.onClose,
    this.onChoose,
    this.focusNode,
    this.autofocus = false,
    super.key,
  });

  /// The layer the panel is placed under.
  final LayerLink anchor;

  /// The widget that [anchor] follows, whose bottom edge the panel's room
  /// is measured from; without it the panel allows for a top bar.
  final GlobalKey? anchorKey;

  /// The panel's width in logical pixels.
  final double panelWidth;

  /// Called when Escape asks to close the search; null for the inline field.
  final VoidCallback? onClose;

  /// Called with the page or command the person chose; the inline field
  /// clears its query afterwards.
  final ValueChanged<PaletteItem>? onChoose;

  /// The field's focus node, when the caller moves focus to it (Ctrl K).
  final FocusNode? focusNode;

  /// Whether the field takes focus when it appears.
  final bool autofocus;

  @override
  ConsumerState<QuickSearchField> createState() => _QuickSearchFieldState();
}

class _QuickSearchFieldState extends ConsumerState<QuickSearchField> {
  final _controller = TextEditingController();
  FocusNode? _ownFocus;
  FocusNode get _focus =>
      widget.focusNode ??
      (_ownFocus ??= FocusNode(debugLabel: 'quick search field'));
  final _overlay = OverlayPortalController(debugLabel: 'quick search panel');

  /// What is highlighted.
  _Highlight _highlight = const _NoHighlight();

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocusChanged);
    // The overlay is always on; its child is empty while there is no panel.
    _overlay.show();
    if (widget.autofocus) {
      // Autofocus would lose to the button that opened the search.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focus.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _focus.removeListener(_onFocusChanged);
    _ownFocus?.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _onFocusChanged() => setState(() {});

  /// The places the arrow keys stop at: every result and, after a
  /// truncated list's last one, its more-matches notice, which highlights
  /// no row but scrolls the notice into view however short the panel is
  /// (pre-ship round 49).
  int _count(QuickSearchState state) => switch (state) {
    SearchFound(:final results) => results.hits.length + (results.more ? 1 : 0),
    SearchBlank() || SearchNotLoaded() => 0,
  };

  /// The on-screen keyboard's Search key: chooses the highlighted page or
  /// command, as hardware Enter does; game-data rows only show.
  void _submit() {
    final items = _liveItems();
    final (item, _) = _shown(items, _count(ref.read(quickSearchProvider)));
    if (item >= 0) _choose(items[item]);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final items = _liveItems();
    final hits = _count(ref.read(quickSearchProvider));
    final count = items.length + hits;
    final key = event.logicalKey;
    // Move from the row shown highlighted: results that replaced a longer
    // list can leave a game-data index past their end (see [_shownActive]).
    final (item, hit) = _shown(items, hits);
    final shown = item >= 0 ? item : (hit >= 0 ? items.length + hit : -1);
    if (key == LogicalKeyboardKey.arrowDown && count > 0) {
      _moveTo((shown + 1).clamp(0, count - 1), items);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowUp && count > 0) {
      _moveTo((shown - 1).clamp(-1, count - 1), items);
      return KeyEventResult.handled;
    }
    if ((key == LogicalKeyboardKey.enter ||
            key == LogicalKeyboardKey.numpadEnter) &&
        item >= 0) {
      _choose(items[item]);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape) {
      if (widget.onClose case final close?) {
        close();
        return KeyEventResult.handled;
      }
      if (_controller.text.isNotEmpty) {
        _controller.clear();
        _changed('');
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }

  /// The highlighted game-data stop among [count]: the last one when the
  /// index is past their end, as it is when shorter results replaced the
  /// list it was moved over.
  int _shownActive(int index, int count) => index < count ? index : count - 1;

  /// The highlighted row: its index in [items] and its game-data index
  /// among [hits] stops, at most one of them not -1. A highlighted page or
  /// command that [items] no longer lists, with the same identity, is
  /// dropped for good.
  (int, int) _shown(List<PaletteItem> items, int hits) {
    switch (_highlight) {
      case _NoHighlight():
        return (-1, -1);
      case _ItemHighlight(:final identity):
        final index = items.indexWhere((item) => item.identity == identity);
        if (index < 0) _highlight = const _NoHighlight();
        return (index, -1);
      case _HitHighlight(:final index):
        return (-1, _shownActive(index, hits));
    }
  }

  /// Highlights the stop at [index] across [items] and the game data.
  void _moveTo(int index, List<PaletteItem> items) => setState(() {
    _highlight = switch (index) {
      < 0 => const _NoHighlight(),
      final i when i < items.length => _ItemHighlight(items[i].identity),
      final i => _HitHighlight(i - items.length),
    };
  });

  void _changed(String text) {
    setState(() => _highlight = const _NoHighlight());
    ref.read(quickSearchProvider.notifier).setQuery(text);
  }

  /// What the offer lists now, not as last built: a row that stopped
  /// applying since that build (Sign in once someone signed in) is not
  /// there, so neither Enter nor a tap can choose it.
  List<PaletteItem> _liveItems() => ref
      .read(paletteOfferProvider)
      .match(_controller.text, AppLocalizations.of(context));

  /// Hands [item] on, if the offer still lists it; the inline field then
  /// clears its query, as Escape does.
  void _choose(PaletteItem item) {
    if (!_liveItems().any((live) => live.identity == item.identity)) {
      setState(() => _highlight = const _NoHighlight());
      return;
    }
    widget.onChoose?.call(item);
    if (!mounted || widget.onClose != null) return;
    _controller.clear();
    _changed('');
  }

  /// Where the panel's top edge is in the window: below the anchor, by the
  /// gap the inline panel keeps; null before the anchor is laid out.
  double? _panelTop() {
    final anchor = widget.anchorKey?.currentContext?.findRenderObject();
    if (anchor is! RenderBox || !anchor.attached || !anchor.hasSize) {
      return null;
    }
    final bottom = anchor.localToGlobal(Offset(0, anchor.size.height)).dy;
    return bottom + (widget.onClose == null ? EmberSpace.xs : 0);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = EmberColors.of(context);
    final state = ref.watch(quickSearchProvider);
    final items = ref.watch(paletteOfferProvider).match(_controller.text, l10n);
    final (activeItem, active) = _shown(items, _count(state));
    final showPanel =
        (state is! SearchBlank || items.isNotEmpty) &&
        (widget.onClose != null || _focus.hasFocus);
    return OverlayPortal(
      controller: _overlay,
      overlayChildBuilder: (context) => !showPanel
          ? const SizedBox.shrink()
          : Align(
              alignment: Alignment.topLeft,
              child: CompositedTransformFollower(
                link: widget.anchor,
                showWhenUnlinked: false,
                targetAnchor: Alignment.bottomLeft,
                followerAnchor: Alignment.topLeft,
                offset: Offset(0, widget.onClose == null ? EmberSpace.xs : 0),
                // Taps in the panel are not taps outside the field.
                child: TextFieldTapRegion(
                  child: SizedBox(
                    width: widget.panelWidth,
                    child: QuickSearchPanel(
                      state: state,
                      items: items,
                      activeItem: activeItem,
                      onItemHover: (index) => setState(
                        () =>
                            _highlight = _ItemHighlight(items[index].identity),
                      ),
                      onItemChosen: (index) => _choose(items[index]),
                      top: _panelTop,
                      active: active,
                      fullWidth: widget.onClose != null,
                      onHover: (index) =>
                          setState(() => _highlight = _HitHighlight(index)),
                    ),
                  ),
                ),
              ),
            ),
      child: Focus(
        onKeyEvent: _onKey,
        child: Semantics(
          label: l10n.searchLabel,
          textField: true,
          child: SizedBox(
            height: EmberSize.controlLarge,
            child: TextField(
              key: QuickSearchKeys.field,
              controller: _controller,
              focusNode: _focus,
              onChanged: _changed,
              expands: true,
              maxLines: null,
              minLines: null,
              textAlignVertical: TextAlignVertical.center,
              textInputAction: TextInputAction.search,
              // The search action keeps focus, so the results stay open.
              onEditingComplete: () {},
              onSubmitted: (_) => _submit(),
              style: EmberType.body.copyWith(color: colors.ink),
              cursorColor: colors.ink,
              decoration: InputDecoration(
                hintText: l10n.searchPlaceholder,
                isCollapsed: true,
                contentPadding: const EdgeInsets.only(right: EmberSpace.md),
                prefixIcon: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Icon(
                    Icons.search,
                    size: EmberSize.icon,
                    color: colors.inkTertiary,
                  ),
                ),
                prefixIconConstraints: const BoxConstraints(),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// What the field highlights.
sealed class _Highlight {
  const _Highlight();
}

/// Nothing.
final class _NoHighlight extends _Highlight {
  const _NoHighlight();
}

/// The page or command with [identity], wherever it is listed.
final class _ItemHighlight extends _Highlight {
  const _ItemHighlight(this.identity);

  final PaletteIdentity identity;
}

/// The game-data stop at [index]: a result, or the more-matches notice
/// after the last one.
final class _HitHighlight extends _Highlight {
  const _HitHighlight(this.index);

  final int index;
}
