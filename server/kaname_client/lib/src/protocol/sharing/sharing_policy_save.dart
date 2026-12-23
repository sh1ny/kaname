/* AUTOMATICALLY GENERATED CODE DO NOT MODIFY */
/*   To generate run: "serverpod generate"    */

// ignore_for_file: implementation_imports
// ignore_for_file: library_private_types_in_public_api
// ignore_for_file: non_constant_identifier_names
// ignore_for_file: public_member_api_docs
// ignore_for_file: type_literal_in_constant_pattern
// ignore_for_file: use_super_parameters
// ignore_for_file: invalid_use_of_internal_member

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'package:kaname_client/src/protocol/protocol.dart' as _i7wvxdxe;
import 'package:serverpod_client/serverpod_client.dart' as _isc;

import '../sharing/sharing_group.dart' as _i0989xya;
import '../sharing/sharing_kind.dart' as _imj38f23;
import '../sharing/sharing_policy_version.dart' as _irw4ug5u;
import '../sharing/sharing_save_outcome.dart' as _iapcm4zr;

/// The reply to a save of the sharing policy.
abstract class SharingPolicySave
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  SharingPolicySave._({
    required this.outcome,
    this.current,
    required this.groups,
    required this.faults,
  });

  factory SharingPolicySave({
    required _iapcm4zr.SharingSaveOutcome outcome,
    _irw4ug5u.SharingPolicyVersion? current,
    required List<_i0989xya.SharingGroup> groups,
    required Map<_imj38f23.SharingKind, List<String>> faults,
  }) = _SharingPolicySaveImpl;

  factory SharingPolicySave.fromJson(Map<String, dynamic> jsonSerialization) {
    return SharingPolicySave(
      outcome: _iapcm4zr.SharingSaveOutcome.fromJson(
        (jsonSerialization['outcome'] as String),
      ),
      current: jsonSerialization['current'] == null
          ? null
          : _i7wvxdxe.Protocol().deserialize<_irw4ug5u.SharingPolicyVersion>(
              jsonSerialization['current'],
            ),
      groups: _i7wvxdxe.Protocol().deserialize<List<_i0989xya.SharingGroup>>(
        jsonSerialization['groups'],
      ),
      faults: _i7wvxdxe.Protocol()
          .deserialize<Map<_imj38f23.SharingKind, List<String>>>(
            jsonSerialization['faults'],
          ),
    );
  }

  _iapcm4zr.SharingSaveOutcome outcome;

  /// The version in use, when the policy was saved or had changed.
  _irw4ug5u.SharingPolicyVersion? current;

  /// The groups that the version in use names.
  List<_i0989xya.SharingGroup> groups;

  /// The groups that aren't active, by the kind that names them.
  Map<_imj38f23.SharingKind, List<String>> faults;

  /// Returns a shallow copy of this [SharingPolicySave]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  SharingPolicySave copyWith({
    _iapcm4zr.SharingSaveOutcome? outcome,
    _irw4ug5u.SharingPolicyVersion? current =
        const _UndefinedSharingPolicySave$current(),
    List<_i0989xya.SharingGroup>? groups,
    Map<_imj38f23.SharingKind, List<String>>? faults,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'SharingPolicySave',
      'outcome': outcome.toJson(),
      if (current != null) 'current': current?.toJson(),
      'groups': groups.toJson(valueToJson: (v) => v.toJson()),
      'faults': faults.toJson(
        keyToJson: (k) => k.toJson(),
        valueToJson: (v) => v.toJson(),
      ),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'SharingPolicySave',
      'outcome': outcome.toJson(),
      if (current != null) 'current': current?.toJsonForProtocol(),
      'groups': groups.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      'faults': faults.toJson(
        keyToJson: (k) => k.toJson(),
        valueToJson: (v) => v.toJson(),
      ),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _UndefinedSharingPolicySave$current extends _isc.UndefinedSentinel
    implements _irw4ug5u.SharingPolicyVersion {
  const _UndefinedSharingPolicySave$current();
}

class _SharingPolicySaveImpl extends SharingPolicySave {
  _SharingPolicySaveImpl({
    required _iapcm4zr.SharingSaveOutcome outcome,
    _irw4ug5u.SharingPolicyVersion? current,
    required List<_i0989xya.SharingGroup> groups,
    required Map<_imj38f23.SharingKind, List<String>> faults,
  }) : super._(
         outcome: outcome,
         current: current,
         groups: groups,
         faults: faults,
       );

  /// Returns a shallow copy of this [SharingPolicySave]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  SharingPolicySave copyWith({
    _iapcm4zr.SharingSaveOutcome? outcome,
    _irw4ug5u.SharingPolicyVersion? current =
        const _UndefinedSharingPolicySave$current(),
    List<_i0989xya.SharingGroup>? groups,
    Map<_imj38f23.SharingKind, List<String>>? faults,
  }) {
    return SharingPolicySave(
      outcome: outcome ?? this.outcome,
      current: current is _isc.UndefinedSentinel
          ? this.current?.copyWith()
          : current,
      groups: groups ?? this.groups.map((e0) => e0.copyWith()).toList(),
      faults:
          faults ??
          this.faults.map(
            (key0, value0) => MapEntry(key0, value0.map((e1) => e1).toList()),
          ),
    );
  }
}
