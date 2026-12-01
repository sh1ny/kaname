/// Distinguishes how a compiled-in capability may be granted (ADR 0022).
enum CapabilityKind {
  /// May come from an ordinary group or startup state policy.
  ordinary,

  /// Requires an explicit protected Administrators group grant.
  administrator,

  /// May also come from a delegation for one ordinary group.
  membership,
}

/// Stable permission declared by the module that checks it.
final class Capability {
  /// Declares [id] and which [kind] of grant the module accepts.
  const Capability(this.id, this.kind, {this.protectedGroupGrant = false});

  /// The ID in deployment configuration, group grants and access summaries.
  final String id;

  /// The authoritative sources this capability trusts.
  final CapabilityKind kind;

  /// Whether membership in the protected Administrators group grants this ID.
  ///
  /// Registering a new capability never grants it to that group implicitly.
  final bool protectedGroupGrant;
}

/// Immutable per-install registry; duplicate declarations stop startup.
final class CapabilityCatalogue {
  /// Registers each module declaration exactly once.
  CapabilityCatalogue(Iterable<Capability> declarations) {
    for (final capability in declarations) {
      if (_byId.containsKey(capability.id)) {
        throw StateError('Duplicate capability declaration: ${capability.id}.');
      }
      _byId[capability.id] = capability;
    }
  }

  final _byId = <String, Capability>{};

  /// Looks up a registered ID; an unknown ID cannot grant anything.
  Capability? lookup(String id) => _byId[id];

  /// Enumerates the install's capability declarations, not any user's grants.
  Iterable<Capability> get declarations => _byId.values;
}
