import 'dart:convert';

import '../generated/protocol.dart';
import 'capability_catalogue.dart';

/// Startup-only grants from the account's strongest current member state.
final class StateCapabilityPolicy {
  StateCapabilityPolicy._(this._member, this._guest);

  /// Validates a deployment grant list; diagnostics identify only the setting.
  factory StateCapabilityPolicy.fromEnvironment(
    CapabilityCatalogue catalogue,
    Map<String, String> environment,
  ) {
    final value = environment[_setting];
    final member = <Capability>{};
    final guest = <Capability>{};
    if (value != null && value.isNotEmpty) {
      if (value.length > _maxBytes || utf8.encode(value).length > _maxBytes) {
        throw _invalid;
      }
      for (final entry in value.split(',')) {
        final (grants, id) = switch (entry
            .split(':')
            .map((part) => part.trim())
            .toList()) {
          ['member', final id] => (member, id),
          ['guest', final id] => (guest, id),
          _ => throw _invalid,
        };
        final capability = catalogue.lookup(id);
        if (capability == null ||
            capability.kind != CapabilityKind.ordinary ||
            !grants.add(capability)) {
          throw _invalid;
        }
      }
    }
    return StateCapabilityPolicy._(member, guest);
  }

  static const _setting = 'KANAME_STATE_CAPABILITY_GRANTS';
  static const _maxBytes = 16 * 1024;
  static const _invalid = FormatException(
    'Invalid KANAME_STATE_CAPABILITY_GRANTS: expected at most 16 KiB of '
    'unique state and capability pairs for member or guest, using declared '
    'ordinary capabilities.',
  );
  final Set<Capability> _member;
  final Set<Capability> _guest;

  /// Whether this startup policy grants [capability] to [state].
  bool grants(MemberState state, Capability capability) => switch (state) {
    MemberState.member => _member.contains(capability),
    MemberState.guest => _guest.contains(capability),
    MemberState.none => false,
  };
}
