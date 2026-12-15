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

import '../access_control/group_account.dart' as _iry2sfnh;

/// The displayed character and controls for one assignment.
abstract class GroupPerson
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  GroupPerson._({
    required this.key,
    required this.own,
    this.name,
    this.portrait,
    this.position,
    this.equalNames,
    this.account,
    required this.remove,
  });

  factory GroupPerson({
    required String key,
    required bool own,
    String? name,
    String? portrait,
    int? position,
    int? equalNames,
    _iry2sfnh.GroupAccount? account,
    required String remove,
  }) = _GroupPersonImpl;

  factory GroupPerson.fromJson(Map<String, dynamic> jsonSerialization) {
    return GroupPerson(
      key: jsonSerialization['key'] as String,
      own: _isc.BoolJsonExtension.fromJson(jsonSerialization['own']),
      name: jsonSerialization['name'] as String?,
      portrait: jsonSerialization['portrait'] as String?,
      position: jsonSerialization['position'] as int?,
      equalNames: jsonSerialization['equalNames'] as int?,
      account: jsonSerialization['account'] == null
          ? null
          : _i7wvxdxe.Protocol().deserialize<_iry2sfnh.GroupAccount>(
              jsonSerialization['account'],
            ),
      remove: jsonSerialization['remove'] as String,
    );
  }

  String key;

  bool own;

  String? name;

  String? portrait;

  int? position;

  int? equalNames;

  _iry2sfnh.GroupAccount? account;

  String remove;

  /// Returns a shallow copy of this [GroupPerson]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  GroupPerson copyWith({
    String? key,
    bool? own,
    String? name,
    String? portrait,
    int? position,
    int? equalNames,
    _iry2sfnh.GroupAccount? account = const _UndefinedGroupPerson$account(),
    String? remove,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'GroupPerson',
      'key': key,
      'own': own,
      if (name != null) 'name': name,
      if (portrait != null) 'portrait': portrait,
      if (position != null) 'position': position,
      if (equalNames != null) 'equalNames': equalNames,
      if (account != null) 'account': account?.toJson(),
      'remove': remove,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'GroupPerson',
      'key': key,
      'own': own,
      if (name != null) 'name': name,
      if (portrait != null) 'portrait': portrait,
      if (position != null) 'position': position,
      if (equalNames != null) 'equalNames': equalNames,
      if (account != null) 'account': account?.toJsonForProtocol(),
      'remove': remove,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedGroupPerson$account extends _isc.UndefinedSentinel
    implements _iry2sfnh.GroupAccount {
  const _UndefinedGroupPerson$account();
}

class _GroupPersonImpl extends GroupPerson {
  _GroupPersonImpl({
    required String key,
    required bool own,
    String? name,
    String? portrait,
    int? position,
    int? equalNames,
    _iry2sfnh.GroupAccount? account,
    required String remove,
  }) : super._(
         key: key,
         own: own,
         name: name,
         portrait: portrait,
         position: position,
         equalNames: equalNames,
         account: account,
         remove: remove,
       );

  /// Returns a shallow copy of this [GroupPerson]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  GroupPerson copyWith({
    String? key,
    bool? own,
    Object? name = _Undefined,
    Object? portrait = _Undefined,
    Object? position = _Undefined,
    Object? equalNames = _Undefined,
    _iry2sfnh.GroupAccount? account = const _UndefinedGroupPerson$account(),
    String? remove,
  }) {
    return GroupPerson(
      key: key ?? this.key,
      own: own ?? this.own,
      name: name is String? ? name : this.name,
      portrait: portrait is String? ? portrait : this.portrait,
      position: position is int? ? position : this.position,
      equalNames: equalNames is int? ? equalNames : this.equalNames,
      account: account is _isc.UndefinedSentinel
          ? this.account?.copyWith()
          : account,
      remove: remove ?? this.remove,
    );
  }
}
