import 'dart:ui' show SemanticsRole;

import 'package:kaname_client/kaname_client.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../logic/sharing_rules.dart';
import 'sharing_parts.dart';
import 'sharing_words.dart';

/// The policy as a table, or as one block per kind where it is narrow.
final class SharingTable extends StatelessWidget {
  /// Creates the table.
  const SharingTable({
    required this.rules,
    required this.names,
    required this.historyDays,
    required this.stacked,
    super.key,
  });

  /// The rules in the order of the kinds.
  final List<SharingRule> rules;

  /// The groups that the rules name.
  final SharingNames names;

  /// How many days the server keeps EVE request history.
  final int? historyDays;

  /// Whether each value stands under its kind, beside its label.
  final bool stacked;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final colors = EmberColors.of(context);
    final headings = [
      l.sharingColumnKind,
      l.sharingColumnLevel,
      l.sharingColumnAudience,
      l.sharingColumnKept,
    ];
    final label = EmberType.label.copyWith(color: colors.inkTertiary);
    return SharingPanel(
      child: Semantics(
        role: SemanticsRole.table,
        label: l.sharingTable,
        container: true,
        explicitChildNodes: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!stacked)
              _row(
                context,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                child: _columns([
                  for (final heading in headings)
                    Semantics(
                      role: SemanticsRole.columnHeader,
                      container: true,
                      child: Text(heading, style: label),
                    ),
                ]),
              ),
            for (final rule in rules) _kind(context, l, rule, headings),
            _never(context, l, colors),
          ],
        ),
      ),
    );
  }

  Widget _row(
    BuildContext context, {
    required Widget child,
    EdgeInsets? padding,
    bool last = false,
  }) => Semantics(
    role: SemanticsRole.row,
    container: true,
    explicitChildNodes: true,
    child: Container(
      padding:
          padding ??
          EdgeInsets.symmetric(horizontal: 14, vertical: stacked ? 12 : 11),
      decoration: last
          ? null
          : BoxDecoration(
              border: Border(
                bottom: BorderSide(color: EmberColors.of(context).hairline),
              ),
            ),
      child: child,
    ),
  );

  Widget _columns(List<Widget> cells) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 18,
    children: [
      Expanded(flex: 15, child: cells[0]),
      SizedBox(width: 92, child: cells[1]),
      Expanded(flex: 11, child: cells[2]),
      SizedBox(width: 104, child: cells[3]),
    ],
  );

  Widget _cell(String spoken, Widget child) => Semantics(
    role: SemanticsRole.cell,
    container: true,
    excludeSemantics: true,
    label: spoken,
    child: child,
  );

  Widget _kind(
    BuildContext context,
    AppLocalizations l,
    SharingRule rule,
    List<String> headings,
  ) {
    final groups = sharingGroups(rule, names);
    final people = [
      if (rule.administrators) l.sharingAdministrators,
      if (rule.everyMember)
        rule.administrators ? l.sharingEveryMemberInList : l.sharingEveryMember,
    ];
    final audience = rule.isPrivate
        ? [(l.sharingOnlyMember, false)]
        : [
            for (final name in people) (name, false),
            for (final group in groups)
              (sharingGroupName(l, group), group.archived),
          ];
    final level = rule.level.label(l);
    final kept = rule.kind.kept(l, historyDays);
    final cells = [
      _cell(
        rule.kind.label(l),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(rule.kind.label(l), style: sharingStrong(context)),
            Text(rule.kind.detail(l), style: sharingMuted(context)),
          ],
        ),
      ),
      _cell(level, Text(level, style: sharingStrong(context))),
      _cell(
        [
          for (final (name, archived) in audience) ...[
            name,
            if (archived) l.sharingArchivedTag,
          ],
        ].join(', '),
        Text.rich(
          TextSpan(
            children: [
              for (final (i, (name, archived)) in audience.indexed) ...[
                TextSpan(text: '${i == 0 ? '' : ', '}$name'),
                if (archived)
                  WidgetSpan(
                    alignment: PlaceholderAlignment.middle,
                    child: Padding(
                      padding: const EdgeInsetsDirectional.only(start: 4),
                      child: SharingTag(l.sharingArchivedTag),
                    ),
                  ),
              ],
            ],
          ),
          style: EmberType.body,
        ),
      ),
      _cell(kept, Text(kept, style: sharingQuiet(context))),
    ];
    return _row(
      context,
      child: stacked
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 6,
              children: [
                cells[0],
                for (var i = 1; i < cells.length; i++)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 8,
                    children: [
                      SizedBox(
                        width: 112,
                        child: ExcludeSemantics(
                          child: Text(
                            headings[i],
                            style: EmberType.body.copyWith(
                              color: EmberColors.of(context).inkTertiary,
                            ),
                          ),
                        ),
                      ),
                      Expanded(child: cells[i]),
                    ],
                  ),
              ],
            )
          : _columns(cells),
    );
  }

  Widget _never(BuildContext context, AppLocalizations l, EmberColors colors) {
    final cells = [
      _cell(
        l.sharingNeverShared,
        Text(l.sharingNeverShared, style: sharingStrong(context)),
      ),
      _cell(
        l.sharingNeverSharedDetail,
        Text(l.sharingNeverSharedDetail, style: sharingQuiet(context)),
      ),
    ];
    return _row(
      context,
      last: true,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: stacked
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 4,
              children: cells,
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 18,
              children: [
                Expanded(flex: 15, child: cells[0]),
                Expanded(flex: 24, child: cells[1]),
              ],
            ),
    );
  }
}

/// Grey bars in place of rows that are on their way.
final class SharingSkeleton extends StatelessWidget {
  /// Creates the bars. [spoken] is announced once.
  const SharingSkeleton(this.spoken, {this.rows = 4, super.key});

  /// What a screen reader says meanwhile.
  final String spoken;

  /// How many rows of bars it shows.
  final int rows;

  @override
  Widget build(BuildContext context) {
    final colors = EmberColors.of(context);
    Widget bar(double share) => FractionallySizedBox(
      alignment: AlignmentDirectional.centerStart,
      widthFactor: share,
      child: Container(
        height: 12,
        decoration: BoxDecoration(
          color: colors.press,
          borderRadius: BorderRadius.circular(5),
        ),
      ),
    );
    return Semantics(
      container: true,
      liveRegion: true,
      label: spoken,
      child: SharingPanel(
        child: Column(
          children: [
            for (final (i, share) in const [
              .62,
              .48,
              .70,
              .54,
            ].take(rows).indexed)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: i == rows - 1
                    ? null
                    : BoxDecoration(
                        border: Border(
                          bottom: BorderSide(color: colors.hairline),
                        ),
                      ),
                child: Row(
                  children: [
                    Expanded(flex: 78, child: bar(share / .78)),
                    Expanded(flex: 22, child: bar(1)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
