import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kaname_client/kaname_client.dart' show OrderedCharacter;
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../esi_sso/logic/account.dart' show SessionSave, sessionSaveProvider;
import '../../esi_sso/ui/account_actions.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../settings/logic/section_requests.dart';
import '../../static_data/logic/quick_search.dart';
import '../../static_data/ui/quick_search_field.dart';
import '../../static_data/ui/quick_search_keys.dart';
import '../logic/area_registry.dart';
import '../logic/browser_history_provider.dart';
import '../logic/palette.dart';
import '../logic/router.dart';
import 'breadcrumbs.dart';
import 'character_chip.dart';
import 'character_renewals.dart';
import 'shell_icon_button.dart';
import 'shell_keys.dart';

/// The 44px top bar (design D5): where the person is, quick search, the
/// inspector toggle and the character chip.
///
/// Above 760px it starts with the breadcrumbs ([crumbs]) and holds the
/// inline search field, [inlineSearchWidth] wide and narrowing to
/// [inlineSearchMinWidth] when the bar is short of room. At or below 760px it
/// starts with the sidebar drawer toggle and the current page's name, then
/// the search button, the inspector toggle and the chip. The app's name is
/// not shown; the window title keeps it.
///
/// Quick search is an inline field when [inlineSearch] and,
/// otherwise, a button that opens a full-width search over the bar; Escape or
/// back closes it and returns focus to the button (design D22). The narrow
/// search is open exactly while the location carries [searchMarker]: opening
/// it adds a history entry, so the browser's Back closes it first and the next
/// Back leaves the page. The bar is
/// always mounted, so it also keeps the static data alive by watching
/// [quickSearchProvider].
///
/// A [searchRequests] notification (Ctrl K) focuses the inline field, or
/// opens the full-width search. A page or command chosen in the search acts
/// as design D12 says: a command that does not navigate runs at once and
/// the search closes the usual way; a page, or Sign in, opens with `go` on
/// a wide window, and in the full-width search replaces the search's
/// history entry, so Back from the page returns to where the search was
/// opened. [onPageOpened] then moves focus to the page; a Settings section
/// focuses its own heading instead (design D10).
///
/// C6: a page choice made in the full-width search before the browser has
/// recorded the search's entry is held on that wait as its only pending
/// target, with the full marked location it was made on. It replaces the
/// entry once the entry is recorded, and only if the location is still
/// exactly that one and the choice still applies (the page still listed,
/// Sign in only while signed out). Escape, Back, a resize out of the narrow
/// layout, any browser report, any app navigation that leaves that marked
/// location (even one that comes back to it before the entry is recorded),
/// or a later choice drops it; none commits once the search is closing. One exception: choosing the location already
/// under the search (Sign in over the account section) closes the search
/// at once, adds or replaces no entry, and asks Settings to show that
/// section again, which focuses its heading.
class ShellTopBar extends ConsumerStatefulWidget {
  /// Creates the top bar.
  const ShellTopBar({
    required this.inspectorOpen,
    required this.onInspectorToggle,
    required this.inspectorToggleFocus,
    required this.crumbs,
    required this.title,
    this.inlineSearch = false,
    this.onDrawerToggle,
    this.drawerOpen = false,
    this.drawerToggleFocus,
    this.drawerToggleLabel,
    this.searchRequests,
    this.onPageOpened,
    this.headingPath,
    super.key,
  });

  /// Whether the inspector is open.
  final bool inspectorOpen;

  /// Called when the inspector toggle is pressed.
  final VoidCallback onInspectorToggle;

  /// Focus node of the inspector toggle, owned by the frame so it can return
  /// focus there.
  final FocusNode inspectorToggleFocus;

  /// Where the person is: the breadcrumbs, the current page last.
  final List<Crumb> crumbs;

  /// The current page's name, shown in place of [crumbs] on a narrow
  /// window.
  final String title;

  /// Whether quick search is an inline field (above 760px) rather than a
  /// button that opens a full-width search; it also chooses breadcrumbs over
  /// the page's name.
  final bool inlineSearch;

  /// Called when the drawer toggle is pressed; null hides the toggle (the
  /// sidebar is docked).
  final VoidCallback? onDrawerToggle;

  /// Whether the sidebar drawer is open.
  final bool drawerOpen;

  /// Focus returned to the page-list opener on dismissal.
  final FocusNode? drawerToggleFocus;

  /// The active area's name for its page-list opener or closer.
  final String? drawerToggleLabel;

  /// Notifies when the person asks for the search (Ctrl K).
  final Listenable? searchRequests;

  /// Called after a page chosen in the search opens, to move focus to it.
  final VoidCallback? onPageOpened;

  /// The current phone page, when its visible heading takes focus here.
  final String? headingPath;

  /// The inline search field's width when the bar has room.
  static const double inlineSearchWidth = 360;

  /// The narrowest the inline search field gets.
  static const double inlineSearchMinWidth = 240;

  /// The width the bar keeps for everything but the inline field: the
  /// breadcrumbs' room, the inspector toggle and the chip.
  static const double _reservedWidth = 520;

  /// The inline field's width in a bar [barWidth] wide.
  static double inlineSearchWidthFor(double barWidth) =>
      (barWidth - _reservedWidth).clamp(
        inlineSearchMinWidth,
        inlineSearchWidth,
      );

  @override
  ConsumerState<ShellTopBar> createState() => _ShellTopBarState();
}

class _ShellTopBarState extends ConsumerState<ShellTopBar> {
  final _searchLink = LayerLink();

  /// The widget the search panel hangs from, measured for the panel's room.
  final _searchTarget = GlobalKey(debugLabel: 'search anchor');
  final _searchButtonFocus = FocusNode(debugLabel: 'search button');
  final _headingFocus = FocusNode(
    debugLabel: 'settings section ',
    skipTraversal: true,
  );

  /// The search field's focus, inline or full width: one exists at a time.
  final _fieldFocus = FocusNode(debugLabel: 'quick search field');
  GoRouteInformationProvider? _locations;

  /// Whether the full-width search is open (narrow windows).
  ///
  /// It follows the location's [searchMarker], and every marked history
  /// entry comes right after the same location unmarked: the bar adds marked
  /// entries only by pushing them from there, and tags each in the browser;
  /// a page loaded on an untagged marked entry is unmarked in place, with
  /// the search closed, while a tagged one already is such a pair; and a
  /// marked
  /// location the app itself navigates to, such as a branch's remembered
  /// location, is unmarked in place. Only a location the browser reports
  /// (Back or Forward) may arrive marked, and it is one of those pairs. So
  /// closing the search in a browser always steps back, onto the same page
  /// without the marker, and leaves no dead entry.
  bool _searchOpen = false;

  /// The path the open search belongs to: where it was opened, or where the
  /// browser brought a marked entry back. A marked location at another path
  /// is another page's search, which the app restores only by navigating.
  String? _openPath;

  Uri get _location => _locations!.value.uri;

  /// Holds focus anywhere in the open narrow search: field, close button
  /// and results.
  final _searchArea = FocusNode(
    debugLabel: 'narrow search',
    skipTraversal: true,
    canRequestFocus: false,
  );

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
    widget.searchRequests?.addListener(_onSearchRequest);
    // The browser history reads the tag of the entry the page loaded on when
    // it is created, which must come before the router's first report.
    ref.read(browserHistoryProvider);
    _focusNewHeading();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final locations = GoRouter.of(context).routeInformationProvider;
    if (identical(locations, _locations)) return;
    _locations?.removeListener(_onLocation);
    _locations = locations..addListener(_onLocation);
    if (hasSearchMarker(_location)) _afterFrame(_loadedMarked);
  }

  /// A page loaded with the marker. An entry the bar tagged when it pushed
  /// it, reopened by a reload or by Back or Forward from another site, is
  /// already right after the same location unmarked: a narrow window shows
  /// its search, a wide one steps back over it. Either way the router's
  /// first report replaced the entry and dropped its tag, so the entry is
  /// tagged again once that report is recorded: Forward can return to it,
  /// and a reload there must still find a pair (pre-ship rounds 40 and 43).
  /// Any other marked load, such as a typed or shared link, opens the page
  /// unmarked with the search closed (pre-ship round 12, owner's choice): a
  /// history entry pushed before the user acts on the page is one the
  /// browser's Back may skip.
  void _loadedMarked() {
    final history = ref.read(browserHistoryProvider);
    if (history == null || !history.loadedOnTaggedEntry) {
      _dropMarker();
      return;
    }
    final narrow = !widget.inlineSearch;
    if (narrow) {
      _openPath = _location.path;
      setState(() => _searchOpen = true);
    }
    _awaitRecording(closeAfter: !narrow);
  }

  @override
  void didUpdateWidget(ShellTopBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.searchRequests, widget.searchRequests)) {
      oldWidget.searchRequests?.removeListener(_onSearchRequest);
      widget.searchRequests?.addListener(_onSearchRequest);
    }
    if (oldWidget.headingPath != widget.headingPath) _focusNewHeading();
    if (oldWidget.inlineSearch == widget.inlineSearch) return;
    // The other kind of field replaces the one that held the text, so the
    // query and its results end together with it. A narrow search that was
    // open is left with its entry; on narrowing, the search opens empty if
    // the location is marked and the bar is not leaving its entry, since
    // that Back is about to leave it (pre-ship round 38). The provider and
    // the location are changed after this frame builds.
    final wasOpen = _searchOpen;
    _searchOpen =
        !widget.inlineSearch && hasSearchMarker(_location) && !_wait.leaving;
    _openPath = _location.path;
    _afterFrame(() {
      ref.read(quickSearchProvider.notifier).clear();
      if (wasOpen) _leaveMarkedEntry();
    });
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    widget.searchRequests?.removeListener(_onSearchRequest);
    _fieldFocus.dispose();
    _searchArea.dispose();
    _locations?.removeListener(_onLocation);
    _searchButtonFocus.dispose();
    _headingFocus.dispose();
    super.dispose();
  }

  /// Runs [run] after the next frame, and asks for that frame: nothing else
  /// may be drawing (pre-ship round 46).
  void _afterFrame(VoidCallback run) {
    final binding = WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (mounted) run();
      });
    binding.scheduleFrame();
  }

  // Replacing the search with the bar must not refocus an unchanged page.
  void _focusNewHeading() {
    final path = widget.headingPath;
    if (path == null) return;
    _afterFrame(() {
      final current = GoRouter.of(context)
          .routerDelegate
          .currentConfiguration
          .uri;
      if (!_searchOpen &&
          widget.headingPath == path &&
          current.path == path &&
          current.fragment.isEmpty) {
        _headingFocus.requestFocus();
      }
    });
  }

  void _focusOpenedPage() {
    if (widget.headingPath == null) {
      widget.onPageOpened?.call();
    } else {
      _headingFocus.requestFocus();
    }
  }

  /// What the bar waits for from the browser's history. Every change to it
  /// goes through the transitions below, and a deferred callback acts only
  /// while the wait it was scheduled for is still current.
  _HistoryWait _wait = const _Settled();

  /// Numbers the recordings, so a deferred callback knows its own.
  int _recordings = 0;

  /// Follows the location: the browser's Back or Forward, or a navigation
  /// made while the search was open. A marked location the app navigated to
  /// itself, such as the remembered location of a branch the user switched
  /// back to, is unmarked in place, after the router reported it, and ends a
  /// search open on another page. The wide
  /// bar has no narrow search and otherwise ignores the marker.
  void _onLocation() {
    final marked = hasSearchMarker(_location);
    final fromBrowser = _reportedByBrowser(_locations!.value);
    if (fromBrowser) _browserReported();
    // A report that leaves the marked location a page choice was made on
    // drops the choice for good, even if a later one comes back to it.
    if (_wait case final _Recording recording
        when recording.pending != null &&
            recording.pending!.on != _location.toString()) {
      _wait = recording.copyWith(pending: null);
    }
    final ownEntry = _searchOpen && _location.path == _openPath;
    if (marked && !fromBrowser && !ownEntry) {
      // Tied to this report: a Back or Forward the browser reports before
      // the frame, such as one landing on a marked entry, decides for
      // itself (pre-ship round 42).
      final reports = _browserReports;
      _afterFrame(() {
        if (_browserReports == reports) _dropMarker();
      });
      // The app navigated: focus is the navigation's to place.
      if (_searchOpen) _endSearch(focusButton: false);
      return;
    }
    if (marked) _openPath = _location.path;
    if (widget.inlineSearch) return;
    switch ((marked, _searchOpen)) {
      case (true, false):
        setState(() => _searchOpen = true);
      case (false, true):
        // Back closes the search with nothing chosen, so focus returns to
        // its button; an app navigation (a problem, a link) places focus
        // itself, such as on a section's heading.
        _endSearch(focusButton: fromBrowser);
      case _:
        break;
    }
  }

  /// How many locations the browser reported, by Back or Forward.
  int _browserReports = 0;

  /// The browser reported a location: the answer to a Back the bar asked
  /// for, or a navigation of the user's own. Either way that location now
  /// decides whether the search is open, and a wait for a recording is
  /// over: the entry it would tag or step back off may no longer be the
  /// current one (pre-ship round 46).
  void _browserReported() {
    _browserReports++;
    final reopen = switch (_wait) {
      _SteppingBack(:final reopenAfter) => reopenAfter,
      _Recording() || _Settled() => false,
    };
    _wait = const _Settled();
    if (!reopen) return;
    // Checked again when it runs: the frame between can widen the window,
    // whose layout has no narrow search to open (pre-ship round 39).
    _afterFrame(() {
      if (!widget.inlineSearch && !hasSearchMarker(_location)) _openSearch();
    });
  }

  /// Escape closes the open narrow search also while focus is elsewhere in
  /// the shell, such as the page or the bottom navigation. Within the search
  /// its own shortcuts answer, and a route over the shell, such as a dialog,
  /// keeps its Escape.
  bool _onKey(KeyEvent event) {
    if (event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.escape ||
        !mounted ||
        !_searchOpen ||
        widget.inlineSearch ||
        _searchArea.hasFocus ||
        !(ModalRoute.of(context)?.isCurrent ?? true)) {
      return false;
    }
    _closeSearch();
    return true;
  }

  /// Whether the browser reported [location], by Back or Forward.
  ///
  /// go_router keeps the state the browser hands back with an entry, the
  /// match list it encoded as a map when it reported the entry; a location
  /// the app navigates to carries go_router's own state object instead.
  static bool _reportedByBrowser(RouteInformation location) =>
      location.state is Map;

  /// Opens the narrow search: pushes the marked entry, or, while the bar is
  /// leaving the last search's entry, waits for the browser's Back, since
  /// a push now would land on that entry (pre-ship round 41).
  void _openSearch() {
    switch (_wait) {
      case _SteppingBack():
        _wait = const _SteppingBack(reopenAfter: true);
      case _Recording(closeAfter: true) && final recording:
        _wait = recording.copyWith(reopenAfter: true);
      case _Recording() || _Settled():
        if (_searchOpen) return;
        _openPath = _location.path;
        setState(() => _searchOpen = true);
        GoRouter.of(context).go(withSearchMarker(_location));
        _awaitRecording(closeAfter: false);
    }
  }

  /// Waits for the browser to record the current marked entry, then tags
  /// it, and with [closeAfter] steps back off it.
  ///
  /// The router reports the entry after the next frame and the browser
  /// records it after that report's own turn, so the work waits for both.
  /// It is dropped if the browser reports a location meanwhile, which then
  /// decides, or if the wait has moved on.
  void _awaitRecording({required bool closeAfter}) {
    if (ref.read(browserHistoryProvider) == null) return;
    final id = ++_recordings;
    _wait = _Recording(id: id, path: _location.path, closeAfter: closeAfter);
    _afterFrame(
      () => Timer.run(() {
        if (!mounted) return;
        if (_wait case final _Recording recording when recording.id == id) {
          _recorded(recording);
        }
      }),
    );
  }

  /// The entry [recording] waited for is recorded.
  void _recorded(_Recording recording) {
    _wait = const _Settled();
    final history = ref.read(browserHistoryProvider);
    if (history == null) return;
    final marked = hasSearchMarker(_location);
    final sameEntry = marked && _location.path == recording.path;
    if (recording.pending case final pending?
        when !recording.closeAfter &&
            _searchOpen &&
            _location.toString() == pending.on &&
            ref.read(paletteOfferProvider).offers(pending.identity)) {
      _commit(pending.location);
      return;
    }
    if (recording.closeAfter) {
      if (sameEntry) {
        history.tagCurrentEntry();
        _stepBack(reopenAfter: recording.reopenAfter);
      } else if (recording.reopenAfter && !widget.inlineSearch) {
        // No Back is needed after all, so the reopen waits for none.
        _openSearch();
      }
      return;
    }
    if (_searchOpen && sameEntry) history.tagCurrentEntry();
  }

  /// Steps back off the marked entry, once until the browser reports that
  /// Back: a second Back, such as from widening the window again, would
  /// leave the page under the search.
  void _stepBack({bool reopenAfter = false}) {
    final history = ref.read(browserHistoryProvider);
    if (history == null || _wait is _SteppingBack) return;
    _wait = _SteppingBack(reopenAfter: reopenAfter);
    history.back();
  }

  /// Closes the search from inside the app: Escape, the close button or the
  /// platform's back.
  ///
  /// It acts once: the search is marked closed before the browser is asked
  /// to step back, so a second close that comes before the browser answers,
  /// such as Escape right after the close button, finds it closed and does
  /// not step back off the page.
  void _closeSearch() {
    if (!_searchOpen) return;
    _endSearch();
    _leaveMarkedEntry();
  }

  /// Leaves the marked location: in a browser by stepping back onto the
  /// unmarked entry before it, once that entry is recorded, elsewhere by
  /// removing the marker in place.
  void _leaveMarkedEntry() {
    if (!hasSearchMarker(_location)) return;
    if (ref.read(browserHistoryProvider) == null) {
      _dropMarker();
      return;
    }
    switch (_wait) {
      case final _Recording recording:
        _wait = recording.copyWith(
          closeAfter: true,
          reopenAfter: false,
          pending: null,
        );
      case _SteppingBack():
        break;
      case _Settled():
        _stepBack();
    }
  }

  /// Removes the marker in place, replacing the current history entry.
  void _dropMarker() {
    if (!hasSearchMarker(_location)) return;
    final router = GoRouter.of(context);
    Router.neglect(context, () => router.go(withoutSearchMarker(_location)));
  }

  /// Ends the search; with [focusButton], focus returns to the search
  /// button after the frame.
  void _endSearch({bool focusButton = true}) {
    ref.read(quickSearchProvider.notifier).clear();
    setState(() => _searchOpen = false);
    if (focusButton) _afterFrame(_searchButtonFocus.requestFocus);
  }

  /// Ctrl K: focuses the inline field, or opens the full-width search, or
  /// focuses its field when it is open.
  void _onSearchRequest() {
    if (!mounted) return;
    if (widget.inlineSearch || _searchOpen) {
      _fieldFocus.requestFocus();
    } else {
      _openSearch();
    }
  }

  /// Acts on what the person chose in the search (design D12).
  void _choose(PaletteItem item) {
    switch (item) {
      case PaletteCommand(action: AccountPrompt(:final target)):
        if (!widget.inlineSearch) _closeSearch();
        _afterFrame(() {
          if (!ref.read(paletteOfferProvider).offers(item.identity)) return;
          if (target is OrderedCharacter) {
            unawaited(renewFromShell(context, ref, target));
          } else {
            unawaited(showAccountAdd(context, ref));
          }
        });
      case PaletteCommand(action: RunNow(:final run)):
        // Against the target it was listed for; history is not touched.
        // Taken before the await: the notice outlives the search.
        final messenger = ScaffoldMessenger.of(context);
        final l10n = AppLocalizations.of(context);
        unawaited(
          run().then((notice) {
            if (notice == null) return;
            messenger
              ..hideCurrentSnackBar()
              ..showSnackBar(SnackBar(content: Text(notice(l10n))));
          }),
        );
        if (!widget.inlineSearch) _closeSearch();
      case PaletteCommand(action: OpenLocation(:final location)):
        _open(location, item.identity);
      case PalettePage(:final page):
        _open(page.path, item.identity);
    }
  }

  /// Opens [location], chosen as the row with [identity].
  void _open(String location, PaletteIdentity identity) {
    if (widget.inlineSearch) {
      final section = _requestSection(location);
      GoRouter.of(context).go(location);
      if (!section) _afterFrame(_focusOpenedPage);
      return;
    }
    if (!_searchOpen) return;
    // Already there: the search closes and nothing is added to history.
    // Focus goes where a page choice sends it, after the search button's
    // focus that closing schedules: the section's heading, or the page.
    if (withoutSearchMarker(_location) == location) {
      _closeSearch();
      if (!_requestSection(location)) {
        _afterFrame(_focusOpenedPage);
      }
      return;
    }
    switch (_wait) {
      case _SteppingBack():
        // The search is closing: nothing commits.
        break;
      case final _Recording recording:
        if (recording.closeAfter) break;
        // The latest choice replaces any earlier one.
        _wait = recording.copyWith(
          pending: (
            location: location,
            identity: identity,
            on: _location.toString(),
          ),
        );
      case _Settled():
        _commit(location);
    }
  }

  /// Replaces the search's marked entry with [location] and closes the
  /// search, focus going to the page.
  void _commit(String location) {
    ref.read(quickSearchProvider.notifier).clear();
    setState(() => _searchOpen = false);
    final router = GoRouter.of(context);
    final section = _requestSection(location);
    Router.neglect(context, () => router.go(location));
    if (!section) _afterFrame(_focusOpenedPage);
  }

  /// A Settings section shows itself again even when it is shown now, and
  /// its heading takes focus: true when [location] names one, and then the
  /// page's focus is left to it.
  bool _requestSection(String location) =>
      ref.read(settingsSectionRequestProvider.notifier).requestFor(location);

  @override
  Widget build(BuildContext context) {
    ref.listen(sessionSaveProvider, (_, next) {
      if (next == SessionSave.saved) _afterFrame(_focusOpenedPage);
    });
    final l10n = AppLocalizations.of(context);
    final colors = EmberColors.of(context);
    ref.listen(settingsSectionRequestProvider, (_, next) {
      if (next != null &&
          next.path == widget.headingPath &&
          next.fragment.isEmpty) {
        _focusNewHeading();
      }
    });
    // Keeps the static data running for as long as the app is.
    ref.watch(quickSearchProvider.select((_) => null));
    final fullWidthSearch = !widget.inlineSearch && _searchOpen;
    final bar = PopScope(
      canPop: !fullWidthSearch,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _closeSearch();
      },
      child: CompositedTransformTarget(
        key: fullWidthSearch ? _searchTarget : null,
        link: fullWidthSearch ? _searchLink : LayerLink(),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.canvas,
            border: Border(bottom: BorderSide(color: colors.hairline)),
          ),
          child: SizedBox(
            height: EmberSize.topBar,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: EmberSpace.sm),
              child: fullWidthSearch
                  ? _fullWidthSearch(l10n)
                  : LayoutBuilder(
                      builder: (context, constraints) => _bar(
                        l10n,
                        colors,
                        ShellTopBar.inlineSearchWidthFor(constraints.maxWidth),
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
    if (!fullWidthSearch) return bar;
    // The router asks a branch's navigator before the shell route, so the
    // PopScope alone would let Back pop a nested page (such as Licences)
    // under the open search. The listener takes priority over the router
    // while the search is open, so the first Back only closes it.
    return BackButtonListener(
      onBackButtonPressed: () async {
        _closeSearch();
        return true;
      },
      child: bar,
    );
  }

  // Escape closes the search wherever focus is within it, the close button
  // included; the field handles its own Escape first.
  Widget _fullWidthSearch(AppLocalizations l10n) => CallbackShortcuts(
    bindings: {const SingleActivator(LogicalKeyboardKey.escape): _closeSearch},
    child: Focus(
      focusNode: _searchArea,
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          children: [
            ShellIconButton(
              key: QuickSearchKeys.closeButton,
              label: l10n.searchClose,
              icon: const Icon(Icons.arrow_back),
              onPressed: _closeSearch,
            ),
            const SizedBox(width: EmberSpace.xs),
            Expanded(
              child: QuickSearchField(
                anchor: _searchLink,
                anchorKey: _searchTarget,
                // The panel spans the window: the bar's width plus its padding.
                panelWidth: constraints.maxWidth + 2 * EmberSpace.sm,
                onClose: _closeSearch,
                onChoose: _choose,
                focusNode: _fieldFocus,
                autofocus: true,
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _phoneTitle(EmberColors colors) {
    final title = Text(
      widget.title,
      key: ShellKeys.pageTitle,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: EmberType.uiHeading.copyWith(color: colors.ink),
    );
    return widget.headingPath == null
        ? title
        : Focus(
            focusNode: _headingFocus,
            child: Semantics(header: true, child: title),
          );
  }

  Widget _bar(
    AppLocalizations l10n,
    EmberColors colors,
    double fieldWidth,
  ) => Row(
    children: [
      if (widget.onDrawerToggle case final onDrawerToggle?)
        ShellIconButton(
          key: ShellKeys.drawerToggle,
          label:
              widget.drawerToggleLabel ??
              (widget.drawerOpen ? l10n.sidebarClose : l10n.sidebarOpen),
          focusNode: widget.drawerToggleFocus,
          selected: widget.drawerOpen,
          icon: const Icon(Icons.menu),
          onPressed: onDrawerToggle,
        ),
      Expanded(
        child: widget.inlineSearch
            ? ShellBreadcrumbs(crumbs: widget.crumbs)
            : Padding(
                padding: const EdgeInsets.symmetric(horizontal: EmberSpace.sm),
                child: _phoneTitle(colors),
              ),
      ),
      if (widget.inlineSearch)
        CompositedTransformTarget(
          key: _searchTarget,
          link: _searchLink,
          child: SizedBox(
            width: fieldWidth,
            child: QuickSearchField(
              anchor: _searchLink,
              anchorKey: _searchTarget,
              panelWidth: fieldWidth,
              onChoose: _choose,
              focusNode: _fieldFocus,
            ),
          ),
        )
      else
        ShellIconButton(
          key: QuickSearchKeys.openButton,
          focusNode: _searchButtonFocus,
          label: l10n.searchOpen,
          icon: const Icon(Icons.search),
          onPressed: _openSearch,
        ),
      const SizedBox(width: EmberSpace.sm),
      ShellIconButton(
        key: ShellKeys.inspectorToggle,
        focusNode: widget.inspectorToggleFocus,
        label: widget.inspectorOpen ? l10n.inspectorClose : l10n.inspectorOpen,
        selected: widget.inspectorOpen,
        icon: const Icon(Icons.view_sidebar_outlined),
        selectedIcon: const Icon(Icons.view_sidebar),
        onPressed: widget.onInspectorToggle,
      ),
      const SizedBox(width: EmberSpace.sm),
      const CharacterChip(),
    ],
  );
}

/// What the top bar waits for from the browser's history.
sealed class _HistoryWait {
  const _HistoryWait();

  /// Whether the bar is leaving the current marked entry, or will once it
  /// is recorded.
  bool get leaving;
}

/// Nothing: the history is as the bar left it.
final class _Settled extends _HistoryWait {
  const _Settled();

  @override
  bool get leaving => false;
}

/// The browser has yet to record the marked entry at [path], which the bar
/// pushed or the page loaded on; once it does, the bar tags it and, with
/// [closeAfter], steps back off it, then with [reopenAfter] opens the
/// search again.
final class _Recording extends _HistoryWait {
  const _Recording({
    required this.id,
    required this.path,
    required this.closeAfter,
    this.reopenAfter = false,
    this.pending,
  });

  /// Which recording this is, so a stale callback can tell.
  final int id;

  final String path;
  final bool closeAfter;
  final bool reopenAfter;

  /// A page choice made before the entry was recorded: where it leads, the
  /// row it was, and the full marked location it was made on.
  final _PendingChoice? pending;

  @override
  bool get leaving => closeAfter;

  _Recording copyWith({
    bool? closeAfter,
    bool? reopenAfter,
    Object? pending = _keep,
  }) => _Recording(
    id: id,
    path: path,
    closeAfter: closeAfter ?? this.closeAfter,
    reopenAfter: reopenAfter ?? this.reopenAfter,
    pending: identical(pending, _keep)
        ? this.pending
        : pending as _PendingChoice?,
  );
}

/// A page choice waiting for the search's entry to be recorded.
typedef _PendingChoice = ({
  String location,
  PaletteIdentity identity,
  String on,
});

/// Keeps a [_Recording.copyWith] field as it is.
const Object _keep = Object();

/// The bar asked the browser to step back off a marked entry and the
/// browser has not reported the result yet; with [reopenAfter] the search
/// opens again once it has.
final class _SteppingBack extends _HistoryWait {
  const _SteppingBack({this.reopenAfter = false});

  final bool reopenAfter;

  @override
  bool get leaving => true;
}
