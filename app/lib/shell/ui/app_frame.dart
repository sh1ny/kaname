import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../logic/area_registry.dart';
import '../logic/area_visibility.dart';
import '../logic/breakpoint.dart';
import '../logic/inspector_notifier.dart';
import 'bottom_bar.dart';
import 'breadcrumbs.dart';
import 'drawer.dart';
import 'inspector_dock.dart';
import 'inspector_sheet.dart';
import 'nav_item.dart';
import 'rail.dart';
import 'shell_main.dart';
import 'shell_menus.dart';
import 'sidebar.dart';
import 'slide_panel_host.dart';
import 'status_bar.dart';
import 'top_bar.dart';

/// The adaptive frame every destination plugs into.
///
/// Its regions follow the window's width ([ShellBreakpoint]): a top bar and a
/// status bar always; a rail, a docked sidebar and (wide only) a docked
/// inspector; or, on narrow windows, a bottom bar with the sidebar as a
/// drawer. The inspector is an overlay sheet at every width but wide.
///
/// The main column is one keyed subtree that stays mounted across all of
/// these, so a destination's state survives a breakpoint change or a panel
/// opening (DESIGN.md, the Centre Holds rule). The inspector's open state is
/// owned by [inspectorProvider]; the drawer's is local to this widget.
///
/// Panels animate over 200ms with Ember's panel easing; when the platform asks
/// for reduced motion they complete on the next frame.
///
/// Ctrl K (Cmd K on macOS) asks the top bar for the search from anywhere in
/// the frame (design D8). It does nothing while a route above the frame,
/// such as a dialog, is open, or while focus is in a menu.
///
/// C9: Ctrl/Cmd K is the frame's only shortcut. Number-key jumps between
/// areas were deferred by the owner.
class AppFrame extends ConsumerStatefulWidget {
  /// Creates the frame around [navigationShell], the current destination.
  const AppFrame({
    required this.registry,
    required this.navigationShell,
    this.statusBarTrailing,
    super.key,
  });

  /// The registry whose areas are the router's branches.
  final AreaRegistry registry;

  /// The router's shell: the current branch and the way to switch branch.
  final StatefulNavigationShell navigationShell;

  /// What the status bar shows at its right end.
  final Widget? statusBarTrailing;

  @override
  ConsumerState<AppFrame> createState() => _AppFrameState();
}

class _AppFrameState extends ConsumerState<AppFrame> {
  final _toggleFocus = FocusNode(debugLabel: 'inspector toggle');
  final _closeFocus = FocusNode(debugLabel: 'inspector close');
  final _mainFocus = FocusNode(debugLabel: 'main column');
  final _mainKey = GlobalKey(debugLabel: 'main column');
  final _searchRequests = _SearchRequests();
  final _menus = ShellMenus();

  /// Who held focus when the inspector opened, to return focus there.
  FocusNode? _opener;

  /// The opener to record when the open state next flips, set by controls
  /// whose focus request has not been applied yet.
  FocusNode? _pendingOpener;

  bool _drawerOpen = false;
  ShellBreakpoint? _breakpoint;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addEarlyKeyEventHandler(_onKey);
  }

  @override
  void dispose() {
    FocusManager.instance.removeEarlyKeyEventHandler(_onKey);
    _toggleFocus.dispose();
    _closeFocus.dispose();
    _mainFocus.dispose();
    _searchRequests.dispose();
    super.dispose();
  }

  /// Ctrl K, or Cmd K on macOS, wherever focus is, ahead of the focus
  /// tree: a click on a part of the frame that takes no focus leaves focus
  /// on the route's scope, above any shortcut the frame could hold in its
  /// own tree.
  ///
  /// Cmd K on macOS only, as the spec says; an iPad's hardware keyboard
  /// uses Ctrl K like every other platform.
  KeyEventResult _onKey(KeyEvent event) {
    if (event is KeyUpEvent || event.logicalKey != LogicalKeyboardKey.keyK) {
      return KeyEventResult.ignored;
    }
    final keyboard = HardwareKeyboard.instance;
    final apple = defaultTargetPlatform == TargetPlatform.macOS;
    final modifier = apple
        ? keyboard.isMetaPressed && !keyboard.isControlPressed
        : keyboard.isControlPressed && !keyboard.isMetaPressed;
    if (!modifier || keyboard.isShiftPressed || keyboard.isAltPressed) {
      return KeyEventResult.ignored;
    }
    // Handled keys never reach the focus tree, as a shortcut's would not.
    return _requestSearch() ? KeyEventResult.handled : KeyEventResult.ignored;
  }

  /// Asks the top bar for the search, unless a route above the frame or a
  /// menu holds the keyboard; returns whether it asked.
  bool _requestSearch() {
    if (!mounted) return false;
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return false;
    // A menu is open from the frame it opens in, before its first item
    // takes focus.
    if (_menus.anyOpen) return false;
    _searchRequests.request();
    return true;
  }

  void _onInspectorChanged(bool? previous, bool open) {
    if (open == (previous ?? false)) return;
    if (open) {
      _opener = _pendingOpener ?? FocusManager.instance.primaryFocus;
      _pendingOpener = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && ref.read(inspectorProvider)) _closeFocus.requestFocus();
      });
    } else {
      final opener = _opener;
      _opener = null;
      // The opener can be gone (a breakpoint change removed it): then main.
      if (opener != null && opener.parent != null && opener.canRequestFocus) {
        opener.requestFocus();
      } else {
        _mainFocus.requestFocus();
      }
    }
  }

  void _toggleInspector() {
    if (!ref.read(inspectorProvider)) {
      _pendingOpener = _toggleFocus;
      _toggleFocus.requestFocus();
    }
    ref.read(inspectorProvider.notifier).toggle();
  }

  void _select(int index) {
    final shell = widget.navigationShell;
    setState(() => _drawerOpen = false);
    shell.goBranch(index, initialLocation: index == shell.currentIndex);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<bool>(inspectorProvider, _onInspectorChanged);
    final inspectorOpen = ref.watch(inspectorProvider);
    final l10n = AppLocalizations.of(context);
    final colors = EmberColors.of(context);
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : EmberMotion.panel;
    final areas = widget.registry.areas;
    final visible = ref.watch(visibleAreasProvider);
    final current = widget.navigationShell.currentIndex;
    // The not-found branch comes after the areas, and a hidden area's
    // address shows not-found in place: either way nothing is selected.
    final currentArea = current < areas.length ? areas[current] : null;
    final selected = visible.any((area) => identical(area, currentArea))
        ? currentArea
        : null;
    final destinations = [
      for (final area in visible)
        ShellDestination(area: area, branch: areas.indexOf(area)),
    ];
    void closeInspector() => ref.read(inspectorProvider.notifier).close();
    final path = GoRouterState.of(context).uri.path;
    final crumbs = crumbsFor(
      l10n: l10n,
      registry: widget.registry,
      area: selected,
      path: path,
    );
    final title = pageTitleFor(
      l10n: l10n,
      registry: widget.registry,
      area: selected,
      path: path,
    );

    return ShellMenuScope(
      menus: _menus,
      child: _scaffold(
        colors: colors,
        l10n: l10n,
        duration: duration,
        inspectorOpen: inspectorOpen,
        selected: selected,
        destinations: destinations,
        crumbs: crumbs,
        title: title,
        closeInspector: closeInspector,
      ),
    );
  }

  Widget _scaffold({
    required EmberColors colors,
    required AppLocalizations l10n,
    required Duration duration,
    required bool inspectorOpen,
    required RegisteredArea? selected,
    required List<ShellDestination> destinations,
    required List<Crumb> crumbs,
    required String title,
    required VoidCallback closeInspector,
  }) {
    return Scaffold(
      backgroundColor: colors.canvas,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final breakpoint = ShellBreakpoint.of(constraints.maxWidth);
          if (breakpoint != _breakpoint) {
            // A drawer open at narrow width closes when the window widens.
            if (breakpoint != ShellBreakpoint.narrow) _drawerOpen = false;
            _breakpoint = breakpoint;
          }
          final narrow = breakpoint == ShellBreakpoint.narrow;
          final sidebar = ShellSidebar(
            title: selected == null ? l10n.appTitle : selected.label(l10n),
          );
          // The frame keeps inside the system insets (status bar, cutout,
          // home indicator); the canvas fills the rest of the window.
          return SafeArea(
            child: Column(
              children: [
                ShellTopBar(
                  crumbs: crumbs,
                  title: title,
                  searchRequests: _searchRequests,
                  onPageOpened: _mainFocus.requestFocus,
                  inlineSearch: !narrow,
                  inspectorOpen: inspectorOpen,
                  onInspectorToggle: _toggleInspector,
                  inspectorToggleFocus: _toggleFocus,
                  drawerOpen: _drawerOpen,
                  onDrawerToggle: narrow
                      ? () => setState(() => _drawerOpen = !_drawerOpen)
                      : null,
                ),
                Expanded(
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: Row(
                          children: [
                            if (!narrow)
                              ShellRail(
                                destinations: destinations,
                                selected: selected,
                                onSelected: _select,
                              ),
                            if (!narrow) sidebar,
                            Expanded(
                              child: ShellMain(
                                key: _mainKey,
                                focusNode: _mainFocus,
                                child: widget.navigationShell,
                              ),
                            ),
                            if (breakpoint == ShellBreakpoint.wide)
                              InspectorDock(
                                open: inspectorOpen,
                                duration: duration,
                                onClose: closeInspector,
                                closeFocus: _closeFocus,
                              ),
                          ],
                        ),
                      ),
                      if (breakpoint.inspectorIsSheet)
                        Positioned.fill(
                          child: SlidePanelHost(
                            open: inspectorOpen,
                            duration: duration,
                            builder: (context, progress) => InspectorSheet(
                              progress: progress,
                              onClose: closeInspector,
                              closeFocus: _closeFocus,
                            ),
                          ),
                        ),
                      if (narrow)
                        Positioned.fill(
                          child: SlidePanelHost(
                            open: _drawerOpen,
                            duration: duration,
                            builder: (context, progress) => ShellDrawer(
                              progress: progress,
                              onClose: () =>
                                  setState(() => _drawerOpen = false),
                              child: sidebar,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                if (narrow)
                  ShellBottomBar(
                    destinations: destinations,
                    selected: selected,
                    onSelected: _select,
                  ),
                ShellStatusBar(
                  mainFocus: _mainFocus,
                  trailing: widget.statusBarTrailing,
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Ctrl K presses, for the top bar to answer.
final class _SearchRequests extends ChangeNotifier {
  void request() => notifyListeners();
}
