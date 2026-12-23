import 'package:kaname_esi_sso/kaname_esi_sso.dart';
import 'package:test/test.dart';

const _skills = 'esi-skills.read_skills.v1';

ScopePolicy _policy(String rule, {int revision = 1, bool enabled = true}) =>
    ScopePolicy.parse('''
{"revision":$revision,"enabledModules":[${enabled ? '"personalSkills"' : ''}],
 "classes":{$rule}}
''')!;

void main() {
  test('Enabled module and permitted classes', () {
    final required = _policy('"characterSkills":"required"');
    final optional = _policy('"characterSkills":"optional"');
    final choice = ScopeOptIn(
      characterId: 41,
      owner: 'test-owner',
      policyFingerprint: optional.fingerprint,
      scopeClass: ScopeClass.characterSkills,
    );
    expect(required.scopesFor(41, 'test-owner'), {_skills});
    expect(optional.scopesFor(41, 'test-owner', optIn: choice), {_skills});
    expect(
      _policy('"characterSkills":"never"').scopesFor(41, 'test-owner'),
      isEmpty,
    );
    expect(
      _policy(
        '"characterSkills":"required"',
        enabled: false,
      ).scopesFor(41, 'test-owner'),
      isEmpty,
    );
  });

  test('Missing policy or optional opt-in', () {
    final optional = _policy('"characterSkills":"optional"');
    final choice = ScopeOptIn(
      characterId: 41,
      owner: 'test-owner',
      policyFingerprint: optional.fingerprint,
      scopeClass: ScopeClass.characterSkills,
    );
    expect(ScopePolicy.parse(null), isNull);
    expect(_policy('').scopesFor(41, 'test-owner'), isEmpty);
    expect(optional.scopesFor(41, 'test-owner'), isEmpty);
    expect(optional.scopesForApproval(41, 'test-owner'), {_skills});
    expect(optional.scopesFor(41, 'test-owner'), isEmpty);
    expect(_policy('').scopesForApproval(41, 'test-owner'), isEmpty);
    expect(
      _policy('"characterSkills":"never"').scopesForApproval(41, 'test-owner'),
      isEmpty,
    );
    expect(optional.scopesFor(42, 'test-owner', optIn: choice), isEmpty);
    expect(optional.scopesFor(41, 'different-owner', optIn: choice), isEmpty);
    expect(
      _policy(
        '"characterSkills":"optional"',
        revision: 2,
      ).scopesFor(41, 'test-owner', optIn: choice),
      isEmpty,
    );
    expect(
      ScopePolicy.parse('''
{"revision":1,"enabledModules":["personalSkills","unknown"],
 "classes":{"characterSkills":"required"}}
'''),
      isNull,
    );
  });

  test('Grant differs from the permitted request', () {
    final required = _policy('"characterSkills":"required"');
    final scopes = required.scopesFor(41, 'test-owner');
    expect(matchesGrantedScopes(scopes, {_skills}), isTrue);
    expect(matchesGrantedScopes(scopes, {_skills, 'extra'}), isFalse);
    expect(matchesGrantedScopes(scopes, const {}), isFalse);
    expect(matchesGrantedScopes(const {}, {_skills}), isFalse);
  });

  test('a parsed policy tells its revision and Skills level', () {
    for (final revision in [1, 37]) {
      for (final level in [ScopeLevel.required, ScopeLevel.optional]) {
        final policy = _policy(
          '"characterSkills":"${level.name}"',
          revision: revision,
        );
        expect(policy.revision, revision);
        expect(policy.skillsLevel, level);
      }
    }
    // Skills asks for nothing without its module or its class.
    expect(
      _policy('"characterSkills":"required"', enabled: false).skillsLevel,
      ScopeLevel.never,
    );
    expect(_policy('').skillsLevel, ScopeLevel.never);
  });

  test('only the level and revision change the fingerprint', () {
    // Taken from the build before sharing policies existed. Permissions that
    // pilots gave then are stored under these values.
    const stored = {
      (1, ScopeLevel.required):
          '4e5d6f97407d8133139f3825590b75c818f7c5ab08bbd91f0e6170ffef086f3c',
      (37, ScopeLevel.required):
          '39adbe103fa93397e52ce5f6507d9adf3fa2df4025d4f4505df6c3c90e1efba7',
      (1, ScopeLevel.optional):
          'e31534af200c9ee8cfc9bba87a00203fa04512d668024acefc4e795087a62aaf',
      (37, ScopeLevel.optional):
          '6065a0aa756be6e199e387bf55b1e7d151cca123685c52ce34209b5d052dc99e',
      (37, ScopeLevel.never):
          '78c98f7aa4e5c90486db2cd53c4f17d25cbeee59f5794ea283c94dc5cd012311',
    };
    for (final MapEntry(key: (revision, level), value: fingerprint)
        in stored.entries) {
      final built = ScopePolicy.forSkills(revision, level);
      expect(built.fingerprint, fingerprint);
      expect(built.revision, revision);
      expect(built.skillsLevel, level);
      expect(
        _policy(
          '"characterSkills":"${level.name}"',
          revision: revision,
        ).fingerprint,
        fingerprint,
      );
    }
  });
}
