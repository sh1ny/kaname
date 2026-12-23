import 'package:kaname_client/kaname_client.dart';

/// The most groups that one audience may name.
const sharingGroupLimit = 20;

/// The groups that rules name, by ID.
typedef SharingNames = Map<String, SharingGroup>;

/// The groups of one reply, by ID.
SharingNames sharingNames(Iterable<SharingGroup> groups) => {
  for (final group in groups) group.id: group,
};

/// The rules a first policy starts from: nobody is asked for anything.
List<SharingRule> everythingNever() => [
  for (final kind in SharingKind.values)
    SharingRule(kind: kind, level: SharingLevel.never, groupIds: const []),
];

/// Reads rules by the kind they are about.
extension SharingRules on List<SharingRule> {
  /// The rule about [kind].
  SharingRule of(SharingKind kind) => firstWhere((rule) => rule.kind == kind);

  /// These rules with [rule] in place of the one about the same kind.
  List<SharingRule> replacing(SharingRule rule) => [
    for (final old in this)
      if (old.kind == rule.kind) rule else old,
  ];

  /// What a save sends. A kind that nobody is asked for has no audience, even
  /// while the form still remembers its ticks.
  List<SharingRule> get settled => [for (final rule in this) rule.settled];
}

/// What one rule says about who may see the data.
extension SharingAudience on SharingRule {
  /// This rule without an audience when its level is Never.
  SharingRule get settled => level == SharingLevel.never
      ? SharingRule(kind: kind, level: level, groupIds: const [])
      : this;

  /// Whether only the member sees the data.
  bool get isPrivate => !administrators && !everyMember && groupIds.isEmpty;

  /// Whether both audiences are the same. The order of groups means nothing.
  bool sameAudience(SharingRule other) =>
      administrators == other.administrators &&
      everyMember == other.everyMember &&
      groupIds.length == other.groupIds.length &&
      groupIds.toSet().containsAll(other.groupIds);
}

/// How one kind differs between two versions.
///
/// Without [before] there was no policy, so everything about the kind is new.
final class SharingChange {
  /// Creates the difference from [before] to [after].
  const SharingChange(this.before, this.after);

  /// The earlier rule, or null for a first policy.
  final SharingRule? before;

  /// The later rule.
  final SharingRule after;

  /// The kind both rules are about.
  SharingKind get kind => after.kind;

  /// Whether members are asked differently.
  bool get level => before?.level != after.level;

  /// Whether other people may see the data.
  bool get audience => switch (before) {
    final before? => !before.sameAudience(after),
    null => true,
  };
}

/// What [after] changes compared with [before], in the order of the kinds.
///
/// Without [before] every kind is listed.
List<SharingChange> sharingChanges(
  List<SharingRule>? before,
  List<SharingRule> after,
) => [
  for (final kind in SharingKind.values)
    if (SharingChange(before?.of(kind).settled, after.of(kind).settled)
        case final change when change.level || change.audience)
      change,
];

/// What a new policy does to permissions that pilots already gave for Skills.
enum SkillsWarning {
  /// Permissions given under the other choice stop working.
  askedAgain,

  /// Nobody can read skills here any more.
  stopped,
}

/// The warning for [changes], or null when no working permission stops.
///
/// At Never no permission works, so leaving Never stops nothing.
SkillsWarning? skillsWarning(List<SharingChange> changes) {
  for (final change in changes) {
    if (change.kind != SharingKind.skills || !change.level) continue;
    return switch ((change.before?.level, change.after.level)) {
      (null || SharingLevel.never, _) => null,
      (_, SharingLevel.never) => SkillsWarning.stopped,
      _ => SkillsWarning.askedAgain,
    };
  }
  return null;
}
