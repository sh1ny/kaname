import 'package:go_router/go_router.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../logic/area_registry.dart';
import 'shell_keys.dart';

/// One step of the breadcrumbs: its label and, for a step that is not the
/// current page, where it leads.
typedef Crumb = ({String label, String? location});

/// The breadcrumbs for the page at [path] (spec "The top bar names where the
/// person is").
///
/// In a visible [area]: the area, leading to its first page, then the page
/// at [path] when it is not that first page. With no visible area (an
/// unknown address, or the address of an area that is not visible): the
/// not-found page's name alone. A page names itself by its own label,
/// whether or not the search lists it.
List<Crumb> crumbsFor({
  required AppLocalizations l10n,
  required AreaRegistry registry,
  required RegisteredArea? area,
  required String path,
}) {
  if (area == null) return [(label: l10n.notFoundTitle, location: null)];
  final page = registry.pageAt(path);
  if (page == null ||
      (identical(page, area.landing) && area.id != BuiltInArea.settings.id)) {
    return [(label: area.label(l10n), location: null)];
  }
  return [
    (
      label: area.label(l10n),
      location: identical(page, area.landing) ? null : area.landing.path,
    ),
    (label: page.label(l10n), location: null),
  ];
}

/// The current page's name for the phone's top bar (spec "The top bar names
/// where the person is"): the page at [path] by its own label, an area's
/// first page included, so a first page named apart from its area shows its
/// own name. With no visible [area], the not-found page's name; at an
/// address no page of the area holds, the area's name.
String pageTitleFor({
  required AppLocalizations l10n,
  required AreaRegistry registry,
  required RegisteredArea? area,
  required String path,
}) {
  if (area == null) return l10n.notFoundTitle;
  return registry.pageAt(path)?.label(l10n) ?? area.label(l10n);
}

/// The top bar's breadcrumbs: each step but the last leads to its page; the
/// last is the current page and is not a control.
class ShellBreadcrumbs extends StatelessWidget {
  /// Creates the breadcrumbs.
  const ShellBreadcrumbs({required this.crumbs, super.key});

  /// The steps, the current page last.
  final List<Crumb> crumbs;

  @override
  Widget build(BuildContext context) {
    final colors = EmberColors.of(context);
    final l10n = AppLocalizations.of(context);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: l10n.breadcrumbs,
      child: Row(
        children: [
          for (final (index, crumb) in crumbs.indexed) ...[
            if (index > 0)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: EmberSpace.xs),
                child: Icon(
                  Icons.chevron_right,
                  size: EmberSize.icon,
                  color: colors.inkTertiary,
                ),
              ),
            Flexible(
              child: switch (crumb.location) {
                final location? => TextButton(
                  key: ShellKeys.crumb(index),
                  onPressed: () => context.go(location),
                  child: Text(
                    crumb.label,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                null => Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: EmberSpace.sm,
                  ),
                  child: Semantics(
                    key: ShellKeys.crumb(index),
                    container: true,
                    child: Text(
                      crumb.label,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: EmberType.uiHeading.copyWith(color: colors.ink),
                    ),
                  ),
                ),
              },
            ),
          ],
        ],
      ),
    );
  }
}
