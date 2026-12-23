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

import '../access_control/access_status.dart' as _ik7kta6b;
import '../sharing/sharing_group.dart' as _i0989xya;
import '../sharing/sharing_policy_version.dart' as _irw4ug5u;

/// A part of the policy's history, newest version first.
abstract class SharingPolicyVersions
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  SharingPolicyVersions._({
    required this.status,
    required this.versions,
    this.previous,
    required this.groups,
  });

  factory SharingPolicyVersions({
    required _ik7kta6b.AccessStatus status,
    required List<_irw4ug5u.SharingPolicyVersion> versions,
    _irw4ug5u.SharingPolicyVersion? previous,
    required List<_i0989xya.SharingGroup> groups,
  }) = _SharingPolicyVersionsImpl;

  factory SharingPolicyVersions.fromJson(
    Map<String, dynamic> jsonSerialization,
  ) {
    return SharingPolicyVersions(
      status: _ik7kta6b.AccessStatus.fromJson(
        (jsonSerialization['status'] as String),
      ),
      versions: _i7wvxdxe.Protocol()
          .deserialize<List<_irw4ug5u.SharingPolicyVersion>>(
            jsonSerialization['versions'],
          ),
      previous: jsonSerialization['previous'] == null
          ? null
          : _i7wvxdxe.Protocol().deserialize<_irw4ug5u.SharingPolicyVersion>(
              jsonSerialization['previous'],
            ),
      groups: _i7wvxdxe.Protocol().deserialize<List<_i0989xya.SharingGroup>>(
        jsonSerialization['groups'],
      ),
    );
  }

  _ik7kta6b.AccessStatus status;

  List<_irw4ug5u.SharingPolicyVersion> versions;

  /// The version before the last listed one, to say what that one changed.
  /// Absent when the first version is listed.
  _irw4ug5u.SharingPolicyVersion? previous;

  /// The groups that these versions name.
  List<_i0989xya.SharingGroup> groups;

  /// Returns a shallow copy of this [SharingPolicyVersions]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  SharingPolicyVersions copyWith({
    _ik7kta6b.AccessStatus? status,
    List<_irw4ug5u.SharingPolicyVersion>? versions,
    _irw4ug5u.SharingPolicyVersion? previous =
        const _UndefinedSharingPolicyVersions$previous(),
    List<_i0989xya.SharingGroup>? groups,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'SharingPolicyVersions',
      'status': status.toJson(),
      'versions': versions.toJson(valueToJson: (v) => v.toJson()),
      if (previous != null) 'previous': previous?.toJson(),
      'groups': groups.toJson(valueToJson: (v) => v.toJson()),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'SharingPolicyVersions',
      'status': status.toJson(),
      'versions': versions.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (previous != null) 'previous': previous?.toJsonForProtocol(),
      'groups': groups.toJson(valueToJson: (v) => v.toJsonForProtocol()),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _UndefinedSharingPolicyVersions$previous extends _isc.UndefinedSentinel
    implements _irw4ug5u.SharingPolicyVersion {
  const _UndefinedSharingPolicyVersions$previous();
}

class _SharingPolicyVersionsImpl extends SharingPolicyVersions {
  _SharingPolicyVersionsImpl({
    required _ik7kta6b.AccessStatus status,
    required List<_irw4ug5u.SharingPolicyVersion> versions,
    _irw4ug5u.SharingPolicyVersion? previous,
    required List<_i0989xya.SharingGroup> groups,
  }) : super._(
         status: status,
         versions: versions,
         previous: previous,
         groups: groups,
       );

  /// Returns a shallow copy of this [SharingPolicyVersions]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  SharingPolicyVersions copyWith({
    _ik7kta6b.AccessStatus? status,
    List<_irw4ug5u.SharingPolicyVersion>? versions,
    _irw4ug5u.SharingPolicyVersion? previous =
        const _UndefinedSharingPolicyVersions$previous(),
    List<_i0989xya.SharingGroup>? groups,
  }) {
    return SharingPolicyVersions(
      status: status ?? this.status,
      versions: versions ?? this.versions.map((e0) => e0.copyWith()).toList(),
      previous: previous is _isc.UndefinedSentinel
          ? this.previous?.copyWith()
          : previous,
      groups: groups ?? this.groups.map((e0) => e0.copyWith()).toList(),
    );
  }
}
