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
import 'package:serverpod_client/serverpod_client.dart' as _isc;

import '../access_control/access_status.dart' as _ik7kta6b;

/// A committed access edit, a known refusal or an unconfirmed outcome.
abstract class AccessMutation
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  AccessMutation._({required this.status, this.groupId});

  factory AccessMutation({
    required _ik7kta6b.AccessStatus status,
    String? groupId,
  }) = _AccessMutationImpl;

  factory AccessMutation.fromJson(Map<String, dynamic> jsonSerialization) {
    return AccessMutation(
      status: _ik7kta6b.AccessStatus.fromJson(
        (jsonSerialization['status'] as String),
      ),
      groupId: jsonSerialization['groupId'] as String?,
    );
  }

  _ik7kta6b.AccessStatus status;

  String? groupId;

  /// Returns a shallow copy of this [AccessMutation]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  AccessMutation copyWith({_ik7kta6b.AccessStatus? status, String? groupId});
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'AccessMutation',
      'status': status.toJson(),
      if (groupId != null) 'groupId': groupId,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'AccessMutation',
      'status': status.toJson(),
      if (groupId != null) 'groupId': groupId,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _AccessMutationImpl extends AccessMutation {
  _AccessMutationImpl({required _ik7kta6b.AccessStatus status, String? groupId})
    : super._(status: status, groupId: groupId);

  /// Returns a shallow copy of this [AccessMutation]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  AccessMutation copyWith({
    _ik7kta6b.AccessStatus? status,
    Object? groupId = _Undefined,
  }) {
    return AccessMutation(
      status: status ?? this.status,
      groupId: groupId is String? ? groupId : this.groupId,
    );
  }
}
