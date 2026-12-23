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

/// A part of the groups an audience may name, in name order.
abstract class SharingGroupPage
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  SharingGroupPage._({required this.status, required this.groups, this.next});

  factory SharingGroupPage({
    required _ik7kta6b.AccessStatus status,
    required List<_i0989xya.SharingGroup> groups,
    String? next,
  }) = _SharingGroupPageImpl;

  factory SharingGroupPage.fromJson(Map<String, dynamic> jsonSerialization) {
    return SharingGroupPage(
      status: _ik7kta6b.AccessStatus.fromJson(
        (jsonSerialization['status'] as String),
      ),
      groups: _i7wvxdxe.Protocol().deserialize<List<_i0989xya.SharingGroup>>(
        jsonSerialization['groups'],
      ),
      next: jsonSerialization['next'] as String?,
    );
  }

  _ik7kta6b.AccessStatus status;

  List<_i0989xya.SharingGroup> groups;

  /// Reads the next part; absent at the end.
  String? next;

  /// Returns a shallow copy of this [SharingGroupPage]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  SharingGroupPage copyWith({
    _ik7kta6b.AccessStatus? status,
    List<_i0989xya.SharingGroup>? groups,
    String? next,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'SharingGroupPage',
      'status': status.toJson(),
      'groups': groups.toJson(valueToJson: (v) => v.toJson()),
      if (next != null) 'next': next,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'SharingGroupPage',
      'status': status.toJson(),
      'groups': groups.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (next != null) 'next': next,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _SharingGroupPageImpl extends SharingGroupPage {
  _SharingGroupPageImpl({
    required _ik7kta6b.AccessStatus status,
    required List<_i0989xya.SharingGroup> groups,
    String? next,
  }) : super._(status: status, groups: groups, next: next);

  /// Returns a shallow copy of this [SharingGroupPage]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  SharingGroupPage copyWith({
    _ik7kta6b.AccessStatus? status,
    List<_i0989xya.SharingGroup>? groups,
    Object? next = _Undefined,
  }) {
    return SharingGroupPage(
      status: status ?? this.status,
      groups: groups ?? this.groups.map((e0) => e0.copyWith()).toList(),
      next: next is String? ? next : this.next,
    );
  }
}
