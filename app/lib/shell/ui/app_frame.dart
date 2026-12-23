import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../access_control/logic/access_visibility.dart';
import '../../access_control/logic/corp.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../settings/logic/section_requests.dart';
import '../../settings/settings_sections.dart';
import '../../settings/ui/settings_screen.dart';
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
  final _drawerToggleFocus = FocusNode(debugLabel: 'pages drawer toggle');
  final _drawerCurrentFocus = FocusNode(debugLabel: 'current drawer page');
  String? _lastAdminPath;
  String? _lastCorpPath;
  String? _previousPath;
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
    _drawerToggleFocus.dispose();
    _drawerCurrentFocus.dispose();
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
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape &&
        _drawerOpen) {
      _closeDrawer(restoreFocus: true);
      return KeyEventResult.handled;
    }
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

  void _closeDrawer({required bool restoreFocus}) {
    if (_drawerOpen) setState(() => _drawerOpen = false);
    if (restoreFocus) _drawerToggleFocus.requestFocus();
  }

  void _toggleDrawer() {
    if (_drawerOpen) {
      _closeDrawer(restoreFocus: true);
      return;
    }
    setState(() => _drawerOpen = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _drawerOpen && _drawerCurrentFocus.context != null) {
        _drawerCurrentFocus.requestFocus();
      }
    });
  }

  bool _listed(ShellPage? page) =>
      page?.listedWhen == null || ref.read(page!.listedWhen!);

  void _select(int index) {
    final shell = widget.navigationShell;
    _closeDrawer(restoreFocus: false);
    final area = widget.registry.areas[index];
    if (area.id == BuiltInArea.corp.id &&
        !ref.read(corpAdmissionProvider).confirmed) {
      return;
    }
    if (area.id == BuiltInArea.corp.id) {
      final page = ref.read(corpLandingPageProvider);
      final last = _lastCorpPath;
      if (page != null &&
          (index == shell.currentIndex ||
              last == null ||
              !_listed(widget.registry.pageAt(last)))) {
        context.go(page.path);
        return;
      }
    }
    var reset = index == shell.currentIndex;
    if (area.id == BuiltInArea.admin.id) {
      final last = _lastAdminPath;
      final page = last == null ? null : widget.registry.pageAt(last);
      reset =
          reset ||
          page == null ||
          !area.allows(page, ref.read(shellCapabilitiesProvider));
    }
    shell.goBranch(index, initialLocation: reset);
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
    final uri = GoRouterState.of(context).uri;
    final path = uri.path;
    final returnToLicences = _previousPath == licencesPath && path == aboutPath;
    _previousPath = path;
    if (returnToLicences) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _previousPath == aboutPath) {
          ref
              .read(settingsSectionRequestProvider.notifier)
              .requestFor(aboutLicencesFocus);
        }
      });
    }
    final admin = currentArea?.id == BuiltInArea.admin.id ? currentArea : null;
    final currentPage = widget.registry.pageAt(path);
    final showAdminTitle =
        admin != null &&
        currentPage != null &&
        ref.watch(connectedAccessVisibilityProvider) == path &&
        admin.allows(currentPage, ref.watch(shellCapabilitiesProvider));
    if (showAdminTitle) _lastAdminPath = path;
    final isCorp = currentArea?.id == BuiltInArea.corp.id;
    final onCorp =
        isCorp &&
        ref.watch(corpAdmissionProvider).confirmed &&
        ref.watch(connectedAccessVisibilityProvider) == accessDestination(uri);
    // The other Corp page's address names nothing the viewer can't open.
    final corpPage =
        onCorp &&
            currentPage != null &&
            (currentPage.listedWhen == null ||
                ref.watch(currentPage.listedWhen!))
        ? currentPage
        : null;
    // Also a refused page: it is what the branch would restore.
    if (isCorp) _lastCorpPath = path;
    final corpLanding = ref.watch(corpLandingPageProvider)?.path;
    final key = corpPage?.path == corpPath ? corpGroup(uri) : null;
    final group = key == null
        ? null
        : ref.watch(
                corpProvider.select(
                  (view) => view.groups.rows.firstOrNull?.label,
                ),
              ) ??
              ref.watch(corpScopeProvider)?.access.selectedName ??
              l10n.corpGroup;
    final crumbs = isCorp
        ? <Crumb>[
            (label: l10n.areaCorp, location: onCorp ? corpLanding : null),
            if (corpPage != null)
              (
                label: corpPage.label(l10n),
                location: key == null ? null : corpPath,
              ),
            if (group != null) (label: group, location: null),
          ]
        : admin == null
        ? crumbsFor(
            l10n: l10n,
            registry: widget.registry,
            area: selected,
            path: path,
          )
        : [
            (
              label: l10n.areaAdmin,
              location: showAdminTitle ? adminLandingPath : null,
            ),
            if (showAdminTitle)
              (label: currentPage.label(l10n), location: null),
          ];
    final title = isCorp
        ? (group ?? corpPage?.label(l10n) ?? l10n.areaCorp)
        : admin == null
        ? pageTitleFor(
            l10n: l10n,
            registry: widget.registry,
            area: selected,
            path: path,
          )
        : showAdminTitle
        ? currentPage.label(l10n)
        : l10n.areaAdmin;
    final adminLabels = admin == null
        ? null
        : ref.watch(adminNavigationGrantsProvider);
    final settings = currentArea?.id == BuiltInArea.settings.id
        ? currentArea
        : null;
    final pageListArea = onCorp ? currentArea : admin ?? settings;
    if (isCorp && !onCorp) _drawerOpen = false;
    final pages = pageListArea == null
        ? null
        : [
            for (final page
                in settings == null
                    ? pageListArea.pages
                    : [
                        ...settings.pages.where(
                          (page) => _personalSetting(page.path),
                        ),
                        ...settings.pages.where(
                          (page) => !_personalSetting(page.path),
                        ),
                      ])
              if (page.inSidebar &&
                  (admin == null || admin.allows(page, adminLabels)) &&
                  (page.listedWhen == null || ref.watch(page.listedWhen!)))
                (
                  name: page.label(l10n),
                  path: page.path,
                  selected:
                      path == page.path ||
                      (admin != null && path.startsWith('${page.path}/')),
                  group: isCorp
                      ? page.section?.call(l10n)
                      : settings == null
                      ? null
                      : switch (page.path) {
                          final path when _personalSetting(path) =>
                            l10n.settingsGroupYou,
                          _ => l10n.settingsGroupApp,
                        },
                ),
          ];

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
        headingPath: isCorp
            ? (corpPage == null ? null : accessDestination(uri))
            : currentPage?.headingInTopBar == true &&
                  (admin == null || showAdminTitle)
            ? path
            : null,
        pages: pages,
        isSettings: settings != null,
        isCorp: isCorp,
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
    required String? headingPath,
    required List<SidebarPage>? pages,
    required bool isSettings,
    required bool isCorp,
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
          final headingInBar = narrow && headingPath != null;
          final sidebar = ShellSidebar(
            title: isCorp
                ? l10n.areaCorp
                : pages != null && !isSettings
                ? l10n.areaAdmin
                : selected == null
                ? l10n.appTitle
                : selected.label(l10n),
            pages: pages ?? const [],
            currentFocus: _drawerCurrentFocus,
            onSelected: pages == null
                ? null
                : (path) {
                    if (isCorp && !ref.read(corpAdmissionProvider).confirmed) {
                      return;
                    }
                    _closeDrawer(restoreFocus: false);
                    context.go(path);
                  },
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
                  headingPath: headingInBar ? headingPath : null,
                  inlineSearch: !narrow,
                  inspectorOpen: inspectorOpen,
                  onInspectorToggle: _toggleInspector,
                  inspectorToggleFocus: _toggleFocus,
                  drawerOpen: _drawerOpen,
                  onDrawerToggle: narrow && (!isCorp || pages != null)
                      ? _toggleDrawer
                      : null,
                  drawerToggleFocus: _drawerToggleFocus,
                  drawerToggleLabel: isCorp || pages == null
                      ? null
                      : isSettings
                      ? (_drawerOpen
                            ? l10n.settingsPagesClose
                            : l10n.settingsPagesOpen)
                      : (_drawerOpen
                            ? l10n.adminPagesClose
                            : l10n.adminPagesOpen),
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
                            if (!narrow && (!isCorp || pages != null)) sidebar,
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
                              onClose: () => _closeDrawer(restoreFocus: true),
                              child: pages == null
                                  ? sidebar
                                  : SettingsPhoneControls(child: sidebar),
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

bool _personalSetting(String path) =>
    path == accountPath || path == ownRequestsPath || path == thisComputerPath;

/// Ctrl K presses, for the top bar to answer.
final class _SearchRequests extends ChangeNotifier {
  void request() => notifyListeners();
}
