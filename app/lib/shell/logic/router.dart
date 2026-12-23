import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../access_control/logic/access_visibility.dart';
import '../ui/app_frame.dart';
import '../ui/area_gate.dart';
import '../ui/not_found_screen.dart';
import 'area_registry.dart';

export 'area_registry.dart' show notFoundPath;

/// Builds what the shell shows at [location]: the page [frame] builds while
/// the gate is open, the gate's own page otherwise.
typedef GatedBuilder = Widget Function(
  BuildContext context,
  Uri location,
  Widget Function() frame,
);

bool _alwaysOpen() => true;

Widget _ungated(BuildContext context, Uri location, Widget Function() frame) =>
    frame();

NoTransitionPage<void> _page(GoRouterState state, Widget child) =>
    NoTransitionPage<void>(key: state.pageKey, child: child);

/// Builds the app's router: the shell, one branch per registered area of
/// [registry], and a hidden not-found branch.
///
/// The routes are one `StatefulShellRoute.indexedStack` whose branch `i` is
/// the registry's area `i`, followed by a branch for [notFoundPath] that no
/// area lists, so the rail and the bottom bar select nothing there. Inside an
/// area, a page whose path extends another page's path is that page's
/// child, so Back from it returns to the parent. `/` redirects to
/// [rootLocation] (the first visible area's landing page) and any location no
/// route matches redirects to [notFoundPath], which renders inside the frame;
/// the `errorBuilder` only ever shows the gate's page. Pages use no transition: only panels move
/// (DESIGN.md, the One Motion Rule).
///
/// C3: branch indices follow registered areas, never visible ones;
/// visibility is applied in place by each area's page builder ([AreaGate]),
/// never by redirect, so branches keep their state and saved links survive a
/// capability read; branches still build lazily (no `preload`), so a
/// registered but unopened area mounts nothing.
///
/// C10: the shell stays a `StatefulShellRoute`, never a plain `ShellRoute`,
/// so each area keeps its state when the user switches away and back
/// (DESIGN.md, the Centre Holds rule). A plain `ShellRoute` was rejected
/// because it rebuilds the page on every switch.
///
/// C7 (one-step-sign-in): A desktop or phone app with no server skips the gate
/// and has no way to add one until M4b's connect flow.
///
/// [statusBarTrailing] fills the status bar's trailing slot.
GoRouter buildRouter({
  required AreaRegistry registry,
  required String Function() rootLocation,
  String initialLocation = shellRootPath,
  Widget? statusBarTrailing,
  bool Function() gateOpen = _alwaysOpen,
  Listenable? refreshListenable,
  String? Function()? adminLocation,
  Uri? Function(Uri)? settingsLocation,
  GatedBuilder gated = _ungated,
}) {
  return GoRouter(
    initialLocation: initialLocation,
    refreshListenable: refreshListenable,
    redirect: (context, state) {
      if (!gateOpen()) return null;
      if (state.uri.path == shellRootPath) return rootLocation();
      if (settingsLocation?.call(state.uri) case final uri?
          when registry.pageAt(uri.path) != null) {
        return uri.toString();
      }
      if (state.error != null) return notFoundPath;
      if (state.uri.path == adminLandingPath) {
        final path = adminLocation?.call();
        if (path != null) return state.uri.replace(path: path).toString();
      }
      return null;
    },
    errorBuilder: (context, state) =>
        gated(context, state.uri, () => const NotFoundScreen()),
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) => gated(
          context,
          state.uri,
          () => AppFrame(
            registry: registry,
            navigationShell: navigationShell,
            statusBarTrailing: statusBarTrailing,
          ),
        ),
        branches: [
          for (final area in registry.areas)
            // The area's first visit opens its landing page, which need not
            // be the first root route of the branch.
            StatefulShellBranch(
              initialLocation: area.id == BuiltInArea.admin.id
                  ? adminLandingPath
                  : area.landing.path,
              routes: _routes(area),
            ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: notFoundPath,
                pageBuilder: (context, state) =>
                    _page(state, const NotFoundScreen()),
              ),
            ],
          ),
        ],
      ),
    ],
  );
}

/// The area's pages as a route tree: each page under the page with the
/// longest path that is a prefix of its own.
List<RouteBase> _routes(RegisteredArea area) {
  ShellPage? parentOf(ShellPage page) {
    ShellPage? best;
    for (final other in area.pages) {
      if (identical(other, page)) continue;
      if (page.path.startsWith('${other.path}/') &&
          (best == null || other.path.length > best.path.length)) {
        best = other;
      }
    }
    return best;
  }

  GoRoute route(ShellPage page, String? parentPath) => GoRoute(
    path: parentPath == null
        ? page.path
        : page.path.substring(parentPath.length + 1),
    pageBuilder: (context, state) => _page(
      state,
      area.id == BuiltInArea.admin.id
          ? AdminPageGate(area: area, page: page, location: state.uri.path)
          : isCorpDestination(page.path)
          ? Builder(builder: page.builder)
          : AreaGate(
              areaId: area.id,
              child: Builder(builder: page.builder),
            ),
    ),
    routes: [
      for (final child in area.pages)
        if (identical(parentOf(child), page)) route(child, page.path),
    ],
  );

  return [
    if (area.id == BuiltInArea.admin.id)
      GoRoute(
        path: adminLandingPath,
        pageBuilder: (context, state) =>
            _page(state, AdminPageGate(area: area, location: state.uri.path)),
      ),
    for (final page in area.pages)
      if (parentOf(page) == null) route(page, null),
  ];
}

/// The query parameter that marks a location where the narrow quick search
/// is open (design D22). It gives the open search its own browser history
/// entry, so the browser's Back closes it before it leaves the page.
const String searchMarker = 'search';

/// Whether [location] carries the [searchMarker].
bool hasSearchMarker(Uri location) =>
    location.queryParameters.containsKey(searchMarker);

/// [location] with the [searchMarker] added; its path, other query
/// parameters and fragment are kept.
String withSearchMarker(Uri location) => Uri(
  path: location.path,
  queryParameters: {...location.queryParametersAll, searchMarker: ''},
  fragment: location.hasFragment ? location.fragment : null,
).toString();

/// [location] without the [searchMarker]; its path, other query parameters
/// and fragment are kept.
String withoutSearchMarker(Uri location) {
  final rest = {...location.queryParametersAll}..remove(searchMarker);
  return Uri(
    path: location.path,
    queryParameters: rest.isEmpty ? null : rest,
    fragment: location.hasFragment ? location.fragment : null,
  ).toString();
}
