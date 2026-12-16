import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../../settings/logic/section_requests.dart';
import '../logic/breakpoint.dart';
import '../logic/problems.dart';
import 'character_renewals.dart';
import 'shell_keys.dart';
import 'shell_menus.dart';

/// The 28px status bar across the bottom of the window (design D6).
///
/// At its left it counts the problems the app knows about, with a warning
/// dot, and shows nothing when there are none. Activating the count lists
/// each problem in one sentence; choosing one opens where it is fixed. The
/// list follows the problems while open; when the last one leaves, the list
/// closes, the count goes and focus moves to [mainFocus]. [trailing] sits at
/// the right end (the server indicator).
class ShellStatusBar extends ConsumerStatefulWidget {
  /// Creates the status bar.
  const ShellStatusBar({this.mainFocus, this.trailing, super.key});

  /// The main column's focus, which takes focus when the problems the
  /// person was looking at all clear.
  final FocusNode? mainFocus;

  /// What to show at the right end, if anything.
  final Widget? trailing;

  @override
  ConsumerState<ShellStatusBar> createState() => _ShellStatusBarState();
}

class _ShellStatusBarState extends ConsumerState<ShellStatusBar>
    with ShellMenuRegistration<ShellStatusBar> {
  final MenuController _menu = MenuController();

  @override
  MenuController get shellMenu => _menu;
  final FocusNode _count = FocusNode(debugLabel: 'problem count');
  final FocusNode _firstItem = FocusNode(debugLabel: 'first problem');

  @override
  void initState() {
    super.initState();
    ref.listenManual(shellProblemsProvider, (_, next) {
      if (next.isNotEmpty) return;
      // The count is about to leave the tree: hand focus on before it goes.
      final held = _menu.isOpen || _count.hasFocus;
      if (_menu.isOpen) _menu.close();
      if (held) widget.mainFocus?.requestFocus();
    });
  }

  @override
  void dispose() {
    _count.dispose();
    _firstItem.dispose();
    super.dispose();
  }

  void _toggle() {
    if (_menu.isOpen) {
      _menu.close();
      return;
    }
    _menu.open();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _menu.isOpen) _firstItem.requestFocus();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = EmberColors.of(context);
    final problems = ref.watch(shellProblemsProvider);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.canvas,
        border: Border(top: BorderSide(color: colors.hairline)),
      ),
      child: SizedBox(
        height: EmberSize.statusBar,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: EmberSpace.md),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              if (problems.isNotEmpty) _problemCount(l10n, colors, problems),
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child:
                      ShellBreakpoint.of(MediaQuery.sizeOf(context).width) ==
                          ShellBreakpoint.narrow
                      ? null
                      : RenewalStatus(mainFocus: widget.mainFocus),
                ),
              ),
              ?widget.trailing,
            ],
          ),
        ),
      ),
    );
  }

  Widget _problemCount(
    AppLocalizations l10n,
    EmberColors colors,
    List<ShellProblem> problems,
  ) => MenuAnchor(
    controller: _menu,
    childFocusNode: _count,
    menuChildren: [
      Semantics(
        container: true,
        explicitChildNodes: true,
        label: l10n.problemList,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (index, problem) in problems.indexed)
              MenuItemButton(
                key: ShellKeys.problem(problem.id),
                focusNode: index == 0 ? _firstItem : null,
                onPressed: () {
                  ref
                      .read(settingsSectionRequestProvider.notifier)
                      .requestFor(problem.location);
                  context.go(problem.location);
                },
                child: Text(problem.message(l10n)),
              ),
          ],
        ),
      ),
    ],
    builder: (context, controller, _) => TextButton(
      key: ShellKeys.problemCount,
      focusNode: _count,
      onPressed: _toggle,
      style: TextButton.styleFrom(
        minimumSize: const Size(0, EmberSize.statusBar - 4),
        padding: const EdgeInsets.symmetric(horizontal: EmberSpace.sm),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.compact,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colors.warnStrong,
                shape: BoxShape.circle,
              ),
              child: const SizedBox.square(dimension: 8),
            ),
          ),
          const SizedBox(width: EmberSpace.sm),
          Text(
            l10n.problemCount(problems.length),
            style: EmberType.label.copyWith(color: colors.ink),
          ),
        ],
      ),
    ),
  );
}
