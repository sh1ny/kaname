import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../shell/logic/breakpoint.dart';
import '../logic/section_requests.dart';

/// Gives Settings and Admin controls a 48px target at phone widths.
final class SettingsPhoneControls extends StatelessWidget {
  /// Applies the touch sizing to [child] without changing the app theme.
  const SettingsPhoneControls({
    required this.child,
    this.height = touchHeight,
    super.key,
  });

  /// Page, dialog or drawer contents.
  final Widget child;

  /// The height of a control on a phone.
  final double height;

  /// The minimum phone target for a control outside the button themes.
  static const double touchHeight = 48;

  /// Whether the frame uses its phone layout, including the top-bar heading.
  static bool active(BuildContext context) =>
      ShellBreakpoint.of(MediaQuery.sizeOf(context).width) ==
      ShellBreakpoint.narrow;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // A smaller height is the whole target, so nothing pads it back.
    final target = height < touchHeight
        ? MaterialTapTargetSize.shrinkWrap
        : MaterialTapTargetSize.padded;
    ButtonStyle size(ButtonStyle? style) =>
        (style ?? const ButtonStyle()).copyWith(
          minimumSize: WidgetStatePropertyAll(Size.square(height)),
          tapTargetSize: target,
        );
    ButtonStyle pill(ButtonStyle? style) => height < touchHeight
        ? size(style).copyWith(
            padding: const WidgetStatePropertyAll(
              EdgeInsets.symmetric(horizontal: EmberSpace.lg),
            ),
          )
        : size(style);
    return Theme(
      data: active(context)
          ? theme.copyWith(
              materialTapTargetSize: target,
              filledButtonTheme: FilledButtonThemeData(
                style: pill(theme.filledButtonTheme.style),
              ),
              outlinedButtonTheme: OutlinedButtonThemeData(
                style: pill(theme.outlinedButtonTheme.style),
              ),
              textButtonTheme: TextButtonThemeData(
                style: size(theme.textButtonTheme.style),
              ),
              iconButtonTheme: IconButtonThemeData(
                style: size(theme.iconButtonTheme.style).copyWith(
                  maximumSize: WidgetStatePropertyAll(Size.square(height)),
                ),
              ),
              inputDecorationTheme: theme.inputDecorationTheme.copyWith(
                constraints: BoxConstraints(minHeight: height),
              ),
            )
          : theme,
      child: child,
    );
  }
}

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
  Widget build(BuildContext context) => SettingsPhoneControls(
    child: LayoutBuilder(
      builder: (context, constraints) {
        final inBar = SettingsPhoneControls.active(context);
        final narrow = constraints.maxWidth < 600 || inBar;
        final side = narrow ? EmberSpace.lg : EmberSpace.xxl;
        final colors = EmberColors.of(context);
        final intro = description == null
            ? null
            : Text(
                description!,
                style: EmberType.body.copyWith(color: colors.inkSecondary),
              );
        final heading = inBar
            ? intro
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: EmberSpace.xs,
                children: [
                  SettingsHeading(
                    child: Text(
                      title,
                      style: EmberType.headline.copyWith(color: colors.ink),
                    ),
                  ),
                  ?intro,
                ],
              );
        final primary = action;
        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            side,
            inBar ? EmberSpace.lg : 44,
            side,
            EmberSpace.xxl,
          ),
          child: Align(
            alignment: AlignmentDirectional.topStart,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: EmberSpace.lg,
                children: [
                  if (primary == null || narrow) ...[
                    ?heading,
                    ?primary,
                  ] else
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: EmberSpace.md,
                      children: [
                        Expanded(child: heading!),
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
    ),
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
      child: Semantics(header: true, child: widget.child),
    );
  }
}
