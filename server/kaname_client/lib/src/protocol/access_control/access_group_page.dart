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

import '../access_control/access_group.dart' as _iz5chbxm;
import '../access_control/access_status.dart' as _ik7kta6b;

/// An ordered page of groups the current viewer may manage.
abstract class AccessGroupPage
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  AccessGroupPage._({
    required this.status,
    required this.groups,
    this.next,
    this.revision,
    this.admin,
  });

  factory AccessGroupPage({
    required _ik7kta6b.AccessStatus status,
    required List<_iz5chbxm.AccessGroup> groups,
    String? next,
    String? revision,
    bool? admin,
  }) = _AccessGroupPageImpl;

  factory AccessGroupPage.fromJson(Map<String, dynamic> jsonSerialization) {
    return AccessGroupPage(
      status: _ik7kta6b.AccessStatus.fromJson(
        (jsonSerialization['status'] as String),
      ),
      groups: _i7wvxdxe.Protocol().deserialize<List<_iz5chbxm.AccessGroup>>(
        jsonSerialization['groups'],
      ),
      next: jsonSerialization['next'] as String?,
      revision: jsonSerialization['revision'] as String?,
      admin: jsonSerialization['admin'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['admin']),
    );
  }

  _ik7kta6b.AccessStatus status;

  List<_iz5chbxm.AccessGroup> groups;

  String? next;

  String? revision;

  bool? admin;

  /// Returns a shallow copy of this [AccessGroupPage]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  AccessGroupPage copyWith({
    _ik7kta6b.AccessStatus? status,
    List<_iz5chbxm.AccessGroup>? groups,
    String? next,
    String? revision,
    bool? admin,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'AccessGroupPage',
      'status': status.toJson(),
      'groups': groups.toJson(valueToJson: (v) => v.toJson()),
      if (next != null) 'next': next,
      if (revision != null) 'revision': revision,
      if (admin != null) 'admin': admin,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'AccessGroupPage',
      'status': status.toJson(),
      'groups': groups.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (next != null) 'next': next,
      if (revision != null) 'revision': revision,
      if (admin != null) 'admin': admin,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _AccessGroupPageImpl extends AccessGroupPage {
  _AccessGroupPageImpl({
    required _ik7kta6b.AccessStatus status,
    required List<_iz5chbxm.AccessGroup> groups,
    String? next,
    String? revision,
    bool? admin,
  }) : super._(
         status: status,
         groups: groups,
         next: next,
         revision: revision,
         admin: admin,
       );

  /// Returns a shallow copy of this [AccessGroupPage]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  AccessGroupPage copyWith({
    _ik7kta6b.AccessStatus? status,
    List<_iz5chbxm.AccessGroup>? groups,
    Object? next = _Undefined,
    Object? revision = _Undefined,
    Object? admin = _Undefined,
  }) {
    return AccessGroupPage(
      status: status ?? this.status,
      groups: groups ?? this.groups.map((e0) => e0.copyWith()).toList(),
      next: next is String? ? next : this.next,
      revision: revision is String? ? revision : this.revision,
      admin: admin is bool? ? admin : this.admin,
    );
  }
}
