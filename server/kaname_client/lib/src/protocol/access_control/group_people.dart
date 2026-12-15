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
import '../access_control/group_person.dart' as _i9cld6bx;

/// One page in a single authorized role.
abstract class GroupPeople
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  GroupPeople._({
    required this.status,
    required this.people,
    this.next,
    this.revision,
    this.admin,
  });

  factory GroupPeople({
    required _ik7kta6b.AccessStatus status,
    required List<_i9cld6bx.GroupPerson> people,
    String? next,
    String? revision,
    bool? admin,
  }) = _GroupPeopleImpl;

  factory GroupPeople.fromJson(Map<String, dynamic> jsonSerialization) {
    return GroupPeople(
      status: _ik7kta6b.AccessStatus.fromJson(
        (jsonSerialization['status'] as String),
      ),
      people: _i7wvxdxe.Protocol().deserialize<List<_i9cld6bx.GroupPerson>>(
        jsonSerialization['people'],
      ),
      next: jsonSerialization['next'] as String?,
      revision: jsonSerialization['revision'] as String?,
      admin: jsonSerialization['admin'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['admin']),
    );
  }

  _ik7kta6b.AccessStatus status;

  List<_i9cld6bx.GroupPerson> people;

  String? next;

  String? revision;

  bool? admin;

  /// Returns a shallow copy of this [GroupPeople]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  GroupPeople copyWith({
    _ik7kta6b.AccessStatus? status,
    List<_i9cld6bx.GroupPerson>? people,
    String? next,
    String? revision,
    bool? admin,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'GroupPeople',
      'status': status.toJson(),
      'people': people.toJson(valueToJson: (v) => v.toJson()),
      if (next != null) 'next': next,
      if (revision != null) 'revision': revision,
      if (admin != null) 'admin': admin,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'GroupPeople',
      'status': status.toJson(),
      'people': people.toJson(valueToJson: (v) => v.toJsonForProtocol()),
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

class _GroupPeopleImpl extends GroupPeople {
  _GroupPeopleImpl({
    required _ik7kta6b.AccessStatus status,
    required List<_i9cld6bx.GroupPerson> people,
    String? next,
    String? revision,
    bool? admin,
  }) : super._(
         status: status,
         people: people,
         next: next,
         revision: revision,
         admin: admin,
       );

  /// Returns a shallow copy of this [GroupPeople]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  GroupPeople copyWith({
    _ik7kta6b.AccessStatus? status,
    List<_i9cld6bx.GroupPerson>? people,
    Object? next = _Undefined,
    Object? revision = _Undefined,
    Object? admin = _Undefined,
  }) {
    return GroupPeople(
      status: status ?? this.status,
      people: people ?? this.people.map((e0) => e0.copyWith()).toList(),
      next: next is String? ? next : this.next,
      revision: revision is String? ? revision : this.revision,
      admin: admin is bool? ? admin : this.admin,
    );
  }
}
