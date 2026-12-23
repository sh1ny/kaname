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

/// The sharing policy in use, for a person who may manage it.
abstract class SharingPolicyPage
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  SharingPolicyPage._({
    required this.status,
    this.current,
    required this.groups,
    this.historyDays,
  });

  factory SharingPolicyPage({
    required _ik7kta6b.AccessStatus status,
    _irw4ug5u.SharingPolicyVersion? current,
    required List<_i0989xya.SharingGroup> groups,
    int? historyDays,
  }) = _SharingPolicyPageImpl;

  factory SharingPolicyPage.fromJson(Map<String, dynamic> jsonSerialization) {
    return SharingPolicyPage(
      status: _ik7kta6b.AccessStatus.fromJson(
        (jsonSerialization['status'] as String),
      ),
      current: jsonSerialization['current'] == null
          ? null
          : _i7wvxdxe.Protocol().deserialize<_irw4ug5u.SharingPolicyVersion>(
              jsonSerialization['current'],
            ),
      groups: _i7wvxdxe.Protocol().deserialize<List<_i0989xya.SharingGroup>>(
        jsonSerialization['groups'],
      ),
      historyDays: jsonSerialization['historyDays'] as int?,
    );
  }

  _ik7kta6b.AccessStatus status;

  /// Absent while the install has no policy.
  _irw4ug5u.SharingPolicyVersion? current;

  /// The groups that the current version names.
  List<_i0989xya.SharingGroup> groups;

  /// How many days the server keeps EVE request history.
  int? historyDays;

  /// Returns a shallow copy of this [SharingPolicyPage]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  SharingPolicyPage copyWith({
    _ik7kta6b.AccessStatus? status,
    _irw4ug5u.SharingPolicyVersion? current =
        const _UndefinedSharingPolicyPage$current(),
    List<_i0989xya.SharingGroup>? groups,
    int? historyDays,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'SharingPolicyPage',
      'status': status.toJson(),
      if (current != null) 'current': current?.toJson(),
      'groups': groups.toJson(valueToJson: (v) => v.toJson()),
      if (historyDays != null) 'historyDays': historyDays,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'SharingPolicyPage',
      'status': status.toJson(),
      if (current != null) 'current': current?.toJsonForProtocol(),
      'groups': groups.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (historyDays != null) 'historyDays': historyDays,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedSharingPolicyPage$current extends _isc.UndefinedSentinel
    implements _irw4ug5u.SharingPolicyVersion {
  const _UndefinedSharingPolicyPage$current();
}

class _SharingPolicyPageImpl extends SharingPolicyPage {
  _SharingPolicyPageImpl({
    required _ik7kta6b.AccessStatus status,
    _irw4ug5u.SharingPolicyVersion? current,
    required List<_i0989xya.SharingGroup> groups,
    int? historyDays,
  }) : super._(
         status: status,
         current: current,
         groups: groups,
         historyDays: historyDays,
       );

  /// Returns a shallow copy of this [SharingPolicyPage]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  SharingPolicyPage copyWith({
    _ik7kta6b.AccessStatus? status,
    _irw4ug5u.SharingPolicyVersion? current =
        const _UndefinedSharingPolicyPage$current(),
    List<_i0989xya.SharingGroup>? groups,
    Object? historyDays = _Undefined,
  }) {
    return SharingPolicyPage(
      status: status ?? this.status,
      current: current is _isc.UndefinedSentinel
          ? this.current?.copyWith()
          : current,
      groups: groups ?? this.groups.map((e0) => e0.copyWith()).toList(),
      historyDays: historyDays is int? ? historyDays : this.historyDays,
    );
  }
}
