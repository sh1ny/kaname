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
import '../access_control/group_issue.dart' as _ictjyct2;
import '../access_control/group_person.dart' as _i9cld6bx;

/// A committed access edit, a known refusal or an unconfirmed outcome.
abstract class AccessMutation
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  AccessMutation._({
    required this.status,
    this.groupId,
    this.group,
    this.revision,
    this.issue,
    this.person,
    this.inserted,
  });

  factory AccessMutation({
    required _ik7kta6b.AccessStatus status,
    String? groupId,
    _iz5chbxm.AccessGroup? group,
    String? revision,
    _ictjyct2.GroupIssue? issue,
    _i9cld6bx.GroupPerson? person,
    bool? inserted,
  }) = _AccessMutationImpl;

  factory AccessMutation.fromJson(Map<String, dynamic> jsonSerialization) {
    return AccessMutation(
      status: _ik7kta6b.AccessStatus.fromJson(
        (jsonSerialization['status'] as String),
      ),
      groupId: jsonSerialization['groupId'] as String?,
      group: jsonSerialization['group'] == null
          ? null
          : _i7wvxdxe.Protocol().deserialize<_iz5chbxm.AccessGroup>(
              jsonSerialization['group'],
            ),
      revision: jsonSerialization['revision'] as String?,
      issue: jsonSerialization['issue'] == null
          ? null
          : _ictjyct2.GroupIssue.fromJson(
              (jsonSerialization['issue'] as String),
            ),
      person: jsonSerialization['person'] == null
          ? null
          : _i7wvxdxe.Protocol().deserialize<_i9cld6bx.GroupPerson>(
              jsonSerialization['person'],
            ),
      inserted: jsonSerialization['inserted'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['inserted']),
    );
  }

  _ik7kta6b.AccessStatus status;

  String? groupId;

  /// Selected group at commit, projected for the acting role.
  _iz5chbxm.AccessGroup? group;

  String? revision;

  _ictjyct2.GroupIssue? issue;

  _i9cld6bx.GroupPerson? person;

  bool? inserted;

  /// Returns a shallow copy of this [AccessMutation]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  AccessMutation copyWith({
    _ik7kta6b.AccessStatus? status,
    String? groupId,
    _iz5chbxm.AccessGroup? group = const _UndefinedAccessMutation$group(),
    String? revision,
    _ictjyct2.GroupIssue? issue,
    _i9cld6bx.GroupPerson? person = const _UndefinedAccessMutation$person(),
    bool? inserted,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'AccessMutation',
      'status': status.toJson(),
      if (groupId != null) 'groupId': groupId,
      if (group != null) 'group': group?.toJson(),
      if (revision != null) 'revision': revision,
      if (issue != null) 'issue': issue?.toJson(),
      if (person != null) 'person': person?.toJson(),
      if (inserted != null) 'inserted': inserted,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'AccessMutation',
      'status': status.toJson(),
      if (groupId != null) 'groupId': groupId,
      if (group != null) 'group': group?.toJsonForProtocol(),
      if (revision != null) 'revision': revision,
      if (issue != null) 'issue': issue?.toJson(),
      if (person != null) 'person': person?.toJsonForProtocol(),
      if (inserted != null) 'inserted': inserted,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedAccessMutation$group extends _isc.UndefinedSentinel
    implements _iz5chbxm.AccessGroup {
  const _UndefinedAccessMutation$group();
}

class _UndefinedAccessMutation$person extends _isc.UndefinedSentinel
    implements _i9cld6bx.GroupPerson {
  const _UndefinedAccessMutation$person();
}

class _AccessMutationImpl extends AccessMutation {
  _AccessMutationImpl({
    required _ik7kta6b.AccessStatus status,
    String? groupId,
    _iz5chbxm.AccessGroup? group,
    String? revision,
    _ictjyct2.GroupIssue? issue,
    _i9cld6bx.GroupPerson? person,
    bool? inserted,
  }) : super._(
         status: status,
         groupId: groupId,
         group: group,
         revision: revision,
         issue: issue,
         person: person,
         inserted: inserted,
       );

  /// Returns a shallow copy of this [AccessMutation]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  AccessMutation copyWith({
    _ik7kta6b.AccessStatus? status,
    Object? groupId = _Undefined,
    _iz5chbxm.AccessGroup? group = const _UndefinedAccessMutation$group(),
    Object? revision = _Undefined,
    Object? issue = _Undefined,
    _i9cld6bx.GroupPerson? person = const _UndefinedAccessMutation$person(),
    Object? inserted = _Undefined,
  }) {
    return AccessMutation(
      status: status ?? this.status,
      groupId: groupId is String? ? groupId : this.groupId,
      group: group is _isc.UndefinedSentinel ? this.group?.copyWith() : group,
      revision: revision is String? ? revision : this.revision,
      issue: issue is _ictjyct2.GroupIssue? ? issue : this.issue,
      person: person is _isc.UndefinedSentinel
          ? this.person?.copyWith()
          : person,
      inserted: inserted is bool? ? inserted : this.inserted,
    );
  }
}
