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

/// An ordered page of account IDs assigned to one group and role.
abstract class AccessAssignmentPage
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  AccessAssignmentPage._({
    required this.status,
    required this.accountIds,
    this.next,
  });

  factory AccessAssignmentPage({
    required _ik7kta6b.AccessStatus status,
    required List<String> accountIds,
    String? next,
  }) = _AccessAssignmentPageImpl;

  factory AccessAssignmentPage.fromJson(
    Map<String, dynamic> jsonSerialization,
  ) {
    return AccessAssignmentPage(
      status: _ik7kta6b.AccessStatus.fromJson(
        (jsonSerialization['status'] as String),
      ),
      accountIds: _i7wvxdxe.Protocol().deserialize<List<String>>(
        jsonSerialization['accountIds'],
      ),
      next: jsonSerialization['next'] as String?,
    );
  }

  _ik7kta6b.AccessStatus status;

  List<String> accountIds;

  String? next;

  /// Returns a shallow copy of this [AccessAssignmentPage]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  AccessAssignmentPage copyWith({
    _ik7kta6b.AccessStatus? status,
    List<String>? accountIds,
    String? next,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'AccessAssignmentPage',
      'status': status.toJson(),
      'accountIds': accountIds.toJson(),
      if (next != null) 'next': next,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'AccessAssignmentPage',
      'status': status.toJson(),
      'accountIds': accountIds.toJson(),
      if (next != null) 'next': next,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _AccessAssignmentPageImpl extends AccessAssignmentPage {
  _AccessAssignmentPageImpl({
    required _ik7kta6b.AccessStatus status,
    required List<String> accountIds,
    String? next,
  }) : super._(status: status, accountIds: accountIds, next: next);

  /// Returns a shallow copy of this [AccessAssignmentPage]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  AccessAssignmentPage copyWith({
    _ik7kta6b.AccessStatus? status,
    List<String>? accountIds,
    Object? next = _Undefined,
  }) {
    return AccessAssignmentPage(
      status: status ?? this.status,
      accountIds: accountIds ?? this.accountIds.map((e0) => e0).toList(),
      next: next is String? ? next : this.next,
    );
  }
}
