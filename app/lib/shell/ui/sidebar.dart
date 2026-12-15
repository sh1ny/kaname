import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';

/// A destination shown in the contextual page list.
typedef SidebarPage = ({
  String name,
  String path,
  bool selected,
  String? group,
});

/// The contextual page list, docked or shown in the phone drawer.
class ShellSidebar extends StatelessWidget {
  /// Creates the sidebar headed by [title].
  const ShellSidebar({
    required this.title,
    this.pages = const [],
    this.onSelected,
    this.currentFocus,
    this.footer,
    super.key,
  });

  /// The current destination's name.
  final String title;

  /// The allowed pages in navigation order.
  final List<SidebarPage> pages;

  /// Opens a listed page.
  final ValueChanged<String>? onSelected;

  /// Focus for the current drawer entry when the drawer opens.
  final FocusNode? currentFocus;

  /// A message or retry action after the last group.
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = EmberColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.panel,
        border: Border(right: BorderSide(color: colors.hairline)),
      ),
      child: SizedBox(
        width: EmberSize.sidebar,
        child: Padding(
          padding: const EdgeInsets.all(EmberSpace.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: EmberType.uiHeading.copyWith(color: colors.ink),
              ),
              const SizedBox(height: EmberSpace.sm),
              if (pages.isEmpty && onSelected == null)
                Text(
                  l10n.sidebarEmpty,
                  style: EmberType.body.copyWith(color: colors.inkSecondary),
                )
              else
                Expanded(
                  child: ListView(
                    padding: EdgeInsets.zero,
                    children: [
                      for (final (index, page) in pages.indexed) ...[
                        if (page.group case final group?
                            when index == 0 || group != pages[index - 1].group)
                          Padding(
                            padding: const EdgeInsets.only(
                              top: EmberSpace.md,
                              bottom: EmberSpace.xs,
                            ),
                            child: Semantics(
                              header: true,
                              child: Text(
                                group,
                                style: EmberType.body.copyWith(
                                  color: colors.inkSecondary,
                                ),
                              ),
                            ),
                          ),
                        Semantics(
                          selected: page.selected,
                          child: TextButton(
                            key: ValueKey(page.path),
                            focusNode: page.selected ? currentFocus : null,
                            style: TextButton.styleFrom(
                              alignment: AlignmentDirectional.centerStart,
                              backgroundColor: page.selected
                                  ? colors.hover
                                  : null,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(
                                  EmberRadius.s,
                                ),
                              ),
                              foregroundColor: page.selected
                                  ? colors.ink
                                  : colors.inkSecondary,
                            ),
                            onPressed: () => onSelected?.call(page.path),
                            child: Text(page.name),
                          ),
                        ),
                      ],
                      ?footer,
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
