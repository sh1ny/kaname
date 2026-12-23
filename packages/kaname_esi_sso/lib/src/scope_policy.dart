import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:kaname_esi/kaname_esi.dart' show esiCatalogue;

/// A compiled group of ESI permissions exposed by Kaname.
enum ScopeClass {
  /// Read a character's own skills.
  characterSkills,
}

/// How a policy treats one class of permissions.
enum ScopeLevel {
  /// Every character allows it.
  required,

  /// Each pilot decides for each character.
  optional,

  /// Nobody is asked for it.
  never,
}

enum _Module { personalSkills }

/// An explicit optional permission for one validated character and policy.
final class ScopeOptIn {
  /// Records the full binding; a different owner or revision cannot reuse it.
  const ScopeOptIn({
    required this.characterId,
    required this.owner,
    required this.policyFingerprint,
    required this.scopeClass,
  });

  /// CCP character ID.
  final int characterId;

  /// Signed CCP owner claim for the character.
  final String owner;

  /// The revision and content of the policy the viewer opted into.
  final String policyFingerprint;

  /// The class the viewer explicitly enabled.
  final ScopeClass scopeClass;
}

/// The operator or desktop policy. A malformed policy grants nothing.
final class ScopePolicy {
  ScopePolicy._(
    this.revision,
    Set<_Module> modules,
    Map<ScopeClass, ScopeLevel> rules,
  ) : _modules = modules,
      _rules = rules,
      fingerprint = sha256
          .convert(
            utf8.encode(
              jsonEncode([
                revision,
                [
                  for (final m in _Module.values)
                    if (modules.contains(m)) m.name,
                ],
                [
                  for (final c in ScopeClass.values)
                    if (rules[c] case final rule?) [c.name, rule.name],
                ],
              ]),
            ),
          )
          .toString();

  final Set<_Module> _modules;
  final Map<ScopeClass, ScopeLevel> _rules;

  /// The operator revision, a part of the [fingerprint].
  final int revision;

  /// The level of Skills. Never when its module is off or it has no rule.
  ScopeLevel get skillsLevel => _modules.contains(_Module.personalSkills)
      ? _rules[ScopeClass.characterSkills] ?? ScopeLevel.never
      : ScopeLevel.never;

  /// Stable digest of the typed policy and operator revision.
  final String fingerprint;

  static final Set<String> _skills = Set.unmodifiable(
    esiCatalogue['GetCharactersCharacterIdSkills']!.scopes,
  );

  /// Parses the exact supported configuration. Use no scopes on failure.
  static ScopePolicy? parse(String? value) {
    if (value == null || value.length > 4096) return null;
    final Object? raw;
    try {
      raw = jsonDecode(value);
    } on FormatException {
      return null;
    }
    if (raw
        case {
          'revision': final int revision,
          'enabledModules': final List<Object?> modules,
          'classes': final Map<String, Object?> classes,
        }
        when revision > 0 && raw is Map<String, Object?> && raw.length == 3) {
      final enabled = <_Module>{};
      for (final module in modules) {
        if (module != 'personalSkills' ||
            !enabled.add(_Module.personalSkills)) {
          return null;
        }
      }
      final rules = <ScopeClass, ScopeLevel>{};
      for (final MapEntry(:key, :value) in classes.entries) {
        final rule = switch (value) {
          'required' => ScopeLevel.required,
          'optional' => ScopeLevel.optional,
          'never' => ScopeLevel.never,
          _ => null,
        };
        if (key != 'characterSkills' || rule == null) return null;
        rules[ScopeClass.characterSkills] = rule;
      }
      return ScopePolicy._(revision, enabled, rules);
    }
    return null;
  }

  /// The canonical desktop policy after the viewer enables local skills.
  static final personalSkills = ScopePolicy._(
    1,
    {_Module.personalSkills},
    {ScopeClass.characterSkills: ScopeLevel.optional},
  );

  /// Builds the policy of a saved sharing policy version, whose Skills rule
  /// is [level].
  ///
  /// It has the [fingerprint] of the parsed setting with the same [revision]
  /// and Skills level, so a permission given under that setting stays valid.
  factory ScopePolicy.forSkills(int revision, ScopeLevel level) =>
      ScopePolicy._(
        revision,
        {_Module.personalSkills},
        {ScopeClass.characterSkills: level},
      );

  /// Whether Skills needs no per-character consent under this policy.
  bool get requiresSkills => skillsLevel == ScopeLevel.required;

  /// Requests the local Skills class before a reservation's owner is known.
  /// This cannot authorize a read. Activation requires a signed matching owner.
  Set<String> get reservationScopes =>
      skillsLevel == ScopeLevel.never ? const {} : _skills;

  /// Scopes for this explicit approval only, not for admitting a read.
  /// Consent is committed only alongside a matching verified EVE grant.
  Set<String> scopesForApproval(int characterId, String owner) => scopesFor(
    characterId,
    owner,
    optIn: ScopeOptIn(
      characterId: characterId,
      owner: owner,
      policyFingerprint: fingerprint,
      scopeClass: ScopeClass.characterSkills,
    ),
  );

  /// Resolves the exact requested scopes for a previously verified identity.
  Set<String> scopesFor(int characterId, String owner, {ScopeOptIn? optIn}) {
    if (characterId <= 0 || owner.isEmpty) return const {};
    return switch (skillsLevel) {
      ScopeLevel.required => _skills,
      ScopeLevel.optional
          when optIn?.characterId == characterId &&
              optIn?.owner == owner &&
              optIn?.policyFingerprint == fingerprint &&
              optIn?.scopeClass == ScopeClass.characterSkills =>
        _skills,
      _ => const {},
    };
  }
}

/// Checks that a signed grant exactly matches the currently allowed scopes.
bool matchesGrantedScopes(Set<String> allowed, Set<String> granted) =>
    allowed.length == granted.length && allowed.containsAll(granted);
