import 'package:kaname_core/kaname_core.dart' show DataClass;
import 'package:kaname_esi_sso/kaname_esi_sso.dart';

import '../esi/member_account_endpoint.dart' show memberWireId;
import '../generated/protocol.dart';

/// The most groups one kind's audience may name.
const maxSharingGroups = 20;

/// The privacy data class each kind of the sharing policy stands for.
extension SharingKindClass on SharingKind {
  /// The data class this kind shares.
  DataClass get dataClass => switch (this) {
    SharingKind.charactersAndAlts => DataClass.charactersAndAlts,
    SharingKind.corporationAndAlliance => DataClass.corporationAndAlliance,
    SharingKind.memberStateAndGroups => DataClass.memberStateAndGroups,
    SharingKind.esiRequestHistory => DataClass.esiRequestHistory,
    SharingKind.skills => DataClass.skills,
  };
}

SharingRule _never(SharingKind kind) =>
    SharingRule(kind: kind, level: SharingLevel.never, groupIds: []);

/// The rules of a stored version, one for every kind in the kinds' order.
///
/// A kind the version was saved without reads as Never with an empty
/// audience.
List<SharingRule> completeSharingRules(List<SharingRule> stored) {
  final byKind = {for (final rule in stored) rule.kind: rule};
  return [for (final kind in SharingKind.values) byKind[kind] ?? _never(kind)];
}

/// Whether [rules] may be saved: every kind exactly once, no audience at
/// Never, and at most [maxSharingGroups] well-formed group IDs per kind,
/// each once.
///
/// Whether a named group exists and is active is the database's answer.
bool validSharingRules(List<SharingRule> rules) =>
    rules.length == SharingKind.values.length &&
    {for (final rule in rules) rule.kind}.length == rules.length &&
    rules.every(_validRule);

bool _validRule(SharingRule rule) {
  final SharingRule(:level, :administrators, :everyMember, :groupIds) = rule;
  if (level == SharingLevel.never) {
    return !administrators && !everyMember && groupIds.isEmpty;
  }
  return groupIds.length <= maxSharingGroups &&
      groupIds.toSet().length == groupIds.length &&
      groupIds.every((id) => memberWireId(id) != null);
}

/// Whether two sets of rules say the same, whatever the order of their kinds
/// and groups.
bool sameSharingRules(List<SharingRule> one, List<SharingRule> other) {
  final left = completeSharingRules(one);
  final right = completeSharingRules(other);
  for (final (index, rule) in left.indexed) {
    final against = right[index];
    if (rule.level != against.level ||
        rule.administrators != against.administrators ||
        rule.everyMember != against.everyMember ||
        rule.groupIds.length != against.groupIds.length ||
        !rule.groupIds.toSet().containsAll(against.groupIds)) {
      return false;
    }
  }
  return true;
}

/// The rules of the first version when it is copied from [setting]: its
/// Skills level, and every other kind at Never.
List<SharingRule> importedSharingRules(ScopePolicy setting) => [
  for (final kind in SharingKind.values)
    if (kind == SharingKind.skills)
      _never(kind).copyWith(
        level: switch (setting.skillsLevel) {
          ScopeLevel.required => SharingLevel.required,
          ScopeLevel.optional => SharingLevel.optional,
          ScopeLevel.never => SharingLevel.never,
        },
      )
    else
      _never(kind),
];

/// How EVE's Skills permission is asked for under the stored [rules].
ScopeLevel skillsScopeLevel(List<SharingRule> rules) =>
    switch (completeSharingRules(rules)[SharingKind.skills.index].level) {
      SharingLevel.required => ScopeLevel.required,
      SharingLevel.optional => ScopeLevel.optional,
      SharingLevel.never => ScopeLevel.never,
    };

/// The stored [row] as an editor reads it, with a rule for every kind.
SharingPolicyVersion sharingPolicyVersion(SharingPolicyVersionRow row) =>
    SharingPolicyVersion(
      version: row.version,
      createdAt: row.createdAt,
      source: row.source,
      rules: completeSharingRules(row.rules),
    );
