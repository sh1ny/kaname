import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../logic/section_requests.dart';

/// The layout and keyboard heading of a Settings or Admin page.
class SettingsScreen extends StatelessWidget {
  /// Lays out the page [title], introduction and [children].
  const SettingsScreen({
    required this.title,
    required this.children,
    this.description,
    this.action,
    this.maxWidth = 640,
    super.key,
  });

  /// The page's visible heading.
  final String title;

  /// What the page affects, if a heading alone is not enough.
  final String? description;

  /// The page's primary action, beside the heading when space permits.
  final Widget? action;

  /// The maximum width of the page's content.
  final double maxWidth;

  /// The page's contents in reading order.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final narrow = constraints.maxWidth < 600;
      final side = narrow ? EmberSpace.lg : EmberSpace.xxl;
      final colors = EmberColors.of(context);
      final heading = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: EmberSpace.xs,
        children: [
          SettingsHeading(
            child: Text(
              title,
              style: EmberType.headline.copyWith(color: colors.ink),
            ),
          ),
          if (description case final text?)
            Text(
              text,
              style: EmberType.body.copyWith(color: colors.inkSecondary),
            ),
        ],
      );
      final primary = action;
      return SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(side, 44, side, EmberSpace.xxl),
        child: Align(
          alignment: AlignmentDirectional.topStart,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: EmberSpace.lg,
              children: [
                if (primary == null)
                  heading
                else if (narrow)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: EmberSpace.sm,
                    children: [heading, primary],
                  )
                else
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: EmberSpace.md,
                    children: [
                      Expanded(child: heading),
                      primary,
                    ],
                  ),
                ...children,
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// A heading reached on page entry, a bookmark, or a repeated focus request.
///
/// A fragment heading only takes focus for that fragment. The page heading
/// takes it on entry without a fragment. A query-only change, such as opening
/// narrow search, leaves the current focus alone.
class SettingsHeading extends ConsumerStatefulWidget {
  /// Creates the page heading or the heading named by [fragment].
  const SettingsHeading({required this.child, this.fragment = '', super.key});

  /// The heading's text.
  final Widget child;

  /// The fragment that sends focus here instead of to the page heading.
  final String fragment;

  @override
  ConsumerState<SettingsHeading> createState() => _SettingsHeadingState();
}

class _SettingsHeadingState extends ConsumerState<SettingsHeading> {
  late final _focus = FocusNode(
    debugLabel: 'settings section ${widget.fragment}',
    skipTraversal: true,
  );
  String? _path;
  GoRouterDelegate? _route;
  bool _active = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final router = GoRouter.maybeOf(context);
    if (router == null) return;
    final route = router.routerDelegate;
    if (identical(route, _route)) return;
    _route?.removeListener(_moved);
    _route = route..addListener(_moved);
    _path = GoRouterState.of(context).uri.path;
    _moved();
  }

  bool _matches(Uri uri) =>
      uri.path == _path && uri.fragment == widget.fragment;

  void _moved() {
    final active = _matches(_route!.currentConfiguration.uri);
    if (active && !_active) _reveal();
    _active = active;
  }

  void _reveal({bool requested = false}) {
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        final route = _route;
        if (!mounted || route == null) return;
        final current = route.currentConfiguration.uri;
        if (requested ? current.path != _path : !_matches(current)) return;
        Scrollable.ensureVisible(context);
        _focus.requestFocus();
      })
      ..scheduleFrame();
  }

  @override
  void dispose() {
    _route?.removeListener(_moved);
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(settingsSectionRequestProvider, (_, next) {
      if (next != null && _matches(next)) _reveal(requested: true);
    });
    return Focus(
      focusNode: _focus,
      child: ListenableBuilder(
        listenable: _focus,
        builder: (context, child) => DecoratedBox(
          decoration: ShapeDecoration(
            shape: EmberFocusBorder(
              radius: EmberRadius.s,
              focus: EmberColors.of(context).focus,
              ring: _focus.hasFocus ? 1 : 0,
            ),
          ),
          child: child,
        ),
        child: Semantics(header: true, child: widget.child),
      ),
    );
  }
}
