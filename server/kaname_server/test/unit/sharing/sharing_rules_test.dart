import 'package:kaname_core/kaname_core.dart';
import 'package:kaname_esi_sso/kaname_esi_sso.dart';
import 'package:kaname_server/src/generated/protocol.dart';
import 'package:kaname_server/src/sharing/sharing_rules.dart';
import 'package:test/test.dart';

SharingRule _rule(
  SharingKind kind, {
  SharingLevel level = SharingLevel.never,
  bool administrators = false,
  bool everyMember = false,
  List<String> groups = const [],
}) => SharingRule(
  kind: kind,
  level: level,
  administrators: administrators,
  everyMember: everyMember,
  groupIds: [...groups],
);

/// Every kind at Never, except that [changed] replaces its own kind.
List<SharingRule> _rules([SharingRule? changed]) => [
  for (final kind in SharingKind.values)
    changed?.kind == kind ? changed! : _rule(kind),
];

SharingRule _skills(SharingLevel level, {List<String> groups = const []}) =>
    _rule(SharingKind.skills, level: level, groups: groups);

ScopePolicy _setting(
  String classes, {
  int revision = 1,
  String modules = '"personalSkills"',
}) => ScopePolicy.parse(
  '{"revision":$revision,"enabledModules":[$modules],"classes":{$classes}}',
)!;

void main() {
  test('every shareable data class has exactly one kind', () {
    expect(
      [for (final kind in SharingKind.values) kind.dataClass],
      unorderedEquals([
        for (final dataClass in DataClass.values)
          if (!dataClass.ownOnly) dataClass,
      ]),
    );
  });

  test('a kind missing from stored rules reads as Never with no audience', () {
    final read = completeSharingRules([
      _skills(SharingLevel.required, groups: ['4']),
      _rule(
        SharingKind.charactersAndAlts,
        level: SharingLevel.optional,
        everyMember: true,
      ),
    ]);
    expect([for (final rule in read) rule.kind], SharingKind.values);
    expect(read.last.level, SharingLevel.required);
    expect(read.last.groupIds, ['4']);
    expect(read.first.everyMember, isTrue);
    for (final rule in read.sublist(1, 4)) {
      expect(rule.level, SharingLevel.never);
      expect(rule.administrators || rule.everyMember, isFalse);
      expect(rule.groupIds, isEmpty);
    }
  });

  test('repeated, missing, over-full and Never-with-audience rules are '
      'invalid', () {
    List<String> ids(int count) => [for (var i = 1; i <= count; i++) '$i'];
    expect(validSharingRules(_rules()), isTrue);
    expect(validSharingRules(_rules().reversed.toList()), isTrue);
    expect(
      validSharingRules(
        _rules(_skills(SharingLevel.optional, groups: ids(20))),
      ),
      isTrue,
    );
    // Required and Optional may be visible to the member alone.
    expect(validSharingRules(_rules(_skills(SharingLevel.required))), isTrue);

    final invalid = {
      'a kind twice': [..._rules().skip(1), _rule(SharingKind.skills)],
      'an extra copy': [..._rules(), _rule(SharingKind.skills)],
      'a kind left out': _rules().sublist(1),
      'no kind': <SharingRule>[],
      '21 groups': _rules(_skills(SharingLevel.optional, groups: ids(21))),
      'a group twice': _rules(
        _skills(SharingLevel.optional, groups: ['7', '7']),
      ),
      'a malformed group': _rules(
        _skills(SharingLevel.optional, groups: ['07']),
      ),
      'administrators at Never': _rules(
        _rule(SharingKind.skills, administrators: true),
      ),
      'every member at Never': _rules(
        _rule(SharingKind.skills, everyMember: true),
      ),
      'a group at Never': _rules(_rule(SharingKind.skills, groups: ['7'])),
    };
    for (final MapEntry(key: name, value: rules) in invalid.entries) {
      expect(validSharingRules(rules), isFalse, reason: name);
    }
  });

  test('a comparison ignores the order of kinds and groups', () {
    final saved = _rules(_skills(SharingLevel.optional, groups: ['1', '2']));
    expect(
      sameSharingRules(
        saved,
        _rules(_skills(SharingLevel.optional, groups: ['2', '1'])).reversed
            .toList(),
      ),
      isTrue,
    );
    // An older version without a kind says the same as Never.
    expect(sameSharingRules(_rules().sublist(1), _rules()), isTrue);
    for (final other in [
      _skills(SharingLevel.required, groups: ['1', '2']),
      _skills(SharingLevel.optional, groups: ['1']),
      _skills(SharingLevel.optional, groups: ['1', '3']),
      _skills(SharingLevel.optional, groups: ['1', '2'])..administrators = true,
      _skills(SharingLevel.optional, groups: ['1', '2'])..everyMember = true,
    ]) {
      expect(sameSharingRules(saved, _rules(other)), isFalse, reason: '$other');
    }
  });

  test('a copied setting gives its Skills level and Never for the rest', () {
    SharingLevel level(ScopePolicy setting) {
      final rules = importedSharingRules(setting);
      expect(validSharingRules(rules), isTrue);
      expect(
        sameSharingRules(rules, _rules(rules.last)),
        isTrue,
        reason: 'every other kind is Never',
      );
      return rules.last.level;
    }

    expect(
      level(_setting('"characterSkills":"required"', revision: 37)),
      SharingLevel.required,
    );
    expect(
      level(_setting('"characterSkills":"optional"')),
      SharingLevel.optional,
    );
    expect(level(_setting('"characterSkills":"never"')), SharingLevel.never);
    expect(level(_setting('')), SharingLevel.never);
    expect(
      level(_setting('"characterSkills":"required"', modules: '')),
      SharingLevel.never,
      reason: 'the module is off',
    );
  });
}
