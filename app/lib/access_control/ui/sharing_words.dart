import 'package:intl/intl.dart';
import 'package:kaname_client/kaname_client.dart';

import '../../l10n/generated/app_localizations.dart';
import '../logic/sharing_rules.dart';

/// The words for one kind of data.
extension SharingKindWords on SharingKind {
  /// What the kind is called.
  String label(AppLocalizations l) => switch (this) {
    SharingKind.charactersAndAlts => l.sharingCharacters,
    SharingKind.corporationAndAlliance => l.sharingCorporation,
    SharingKind.memberStateAndGroups => l.sharingState,
    SharingKind.esiRequestHistory => l.sharingHistory,
    SharingKind.skills => l.sharingSkills,
  };

  /// What the kind holds.
  String detail(AppLocalizations l) => switch (this) {
    SharingKind.charactersAndAlts => l.sharingCharactersDetail,
    SharingKind.corporationAndAlliance => l.sharingCorporationDetail,
    SharingKind.memberStateAndGroups => l.sharingStateDetail,
    SharingKind.esiRequestHistory => l.sharingHistoryDetail,
    SharingKind.skills => l.sharingSkillsDetail,
  };

  /// How long the server keeps it. Only request history has a past.
  String kept(AppLocalizations l, int? historyDays) => switch (this) {
    SharingKind.esiRequestHistory when historyDays != null => l.sharingDays(
      historyDays,
    ),
    _ => l.sharingCurrentOnly,
  };
}

/// The words for one level.
extension SharingLevelWords on SharingLevel {
  /// What the level is called.
  String label(AppLocalizations l) => switch (this) {
    SharingLevel.required => l.sharingRequired,
    SharingLevel.optional => l.sharingOptional,
    SharingLevel.never => l.sharingNever,
  };

  /// What the level means for [kind].
  String detail(AppLocalizations l, SharingKind kind) => switch (this) {
    SharingLevel.required => l.sharingRequiredDetail,
    SharingLevel.optional => l.sharingOptionalDetail,
    SharingLevel.never when kind == SharingKind.skills => l.sharingNeverSkills,
    SharingLevel.never => l.sharingNeverDetail,
  };
}

/// A group's name, with its place when active groups share the name.
String sharingGroupName(AppLocalizations l, SharingGroup group) =>
    switch (group) {
      SharingGroup(:final ordinal?, :final total?) when !group.archived =>
        l.sharingEqualName(group.label, '$ordinal', '$total'),
      _ => group.label,
    };

/// The groups that [rule] names, in name order.
List<SharingGroup> sharingGroups(SharingRule rule, SharingNames names) =>
    [for (final id in rule.groupIds) ?names[id]]..sort(
      (a, b) =>
          switch (a.label.toLowerCase().compareTo(b.label.toLowerCase())) {
            0 => (a.ordinal ?? 0).compareTo(b.ordinal ?? 0),
            final order => order,
          },
    );

/// Joins [parts] for a sentence: "a", "a and b", "a, b and c".
String sharingJoin(AppLocalizations l, List<String> parts) => parts.length < 2
    ? parts.join()
    : l.accessJoinNames(
        parts.sublist(0, parts.length - 1).reduce(l.sharingListAnd),
        parts.last,
      );

/// Who may see the data of [rule], inside a sentence.
///
/// A sentence has no room for the tag of the table, so the word "archived"
/// follows the name in brackets.
String sharingAudience(
  AppLocalizations l,
  SharingRule rule,
  SharingNames names,
) => rule.isPrivate
    ? l.sharingOnlyMemberInList
    : sharingJoin(l, [
        if (rule.administrators) l.sharingAdministrators,
        if (rule.everyMember) l.sharingEveryMemberInList,
        for (final group in sharingGroups(rule, names))
          group.archived
              ? l.sharingArchivedName(sharingGroupName(l, group))
              : sharingGroupName(l, group),
      ]);

/// The lines that say what [change] changes.
///
/// A first policy has nothing to compare with, so its lines name no earlier
/// choice.
List<String> sharingLines(
  AppLocalizations l,
  SharingChange change,
  SharingNames names,
) {
  final SharingChange(:before, :after) = change;
  return [
    if (change.level)
      before == null
          ? l.sharingAskedFor(after.level.label(l))
          : l.sharingAskedForWas(after.level.label(l), before.level.label(l)),
    if (change.audience)
      before == null
          ? l.sharingSeenBy(sharingAudience(l, after, names))
          : l.sharingSeenByWas(
              sharingAudience(l, after, names),
              sharingAudience(l, before, names),
            ),
  ];
}

/// A version's time in the viewer's zone and the app's date format.
String sharingTime(AppLocalizations l, DateTime at) =>
    DateFormat.yMMMd(l.localeName).add_Hm().format(at.toLocal());
