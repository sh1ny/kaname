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

/// Current access for this exact viewer; not a session claim.
abstract class AccessSummary
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  AccessSummary._({
    required this.status,
    this.accountId,
    required this.capabilityIds,
    required this.managesGroups,
    required this.ordinaryCapabilities,
    this.groupProtocol,
  });

  factory AccessSummary({
    required _ik7kta6b.AccessStatus status,
    String? accountId,
    required List<String> capabilityIds,
    required bool managesGroups,
    required List<String> ordinaryCapabilities,
    int? groupProtocol,
  }) = _AccessSummaryImpl;

  factory AccessSummary.fromJson(Map<String, dynamic> jsonSerialization) {
    return AccessSummary(
      status: _ik7kta6b.AccessStatus.fromJson(
        (jsonSerialization['status'] as String),
      ),
      accountId: jsonSerialization['accountId'] as String?,
      capabilityIds: _i7wvxdxe.Protocol().deserialize<List<String>>(
        jsonSerialization['capabilityIds'],
      ),
      managesGroups: _isc.BoolJsonExtension.fromJson(
        jsonSerialization['managesGroups'],
      ),
      ordinaryCapabilities: _i7wvxdxe.Protocol().deserialize<List<String>>(
        jsonSerialization['ordinaryCapabilities'],
      ),
      groupProtocol: jsonSerialization['groupProtocol'] as int?,
    );
  }

  _ik7kta6b.AccessStatus status;

  String? accountId;

  List<String> capabilityIds;

  bool managesGroups;

  List<String> ordinaryCapabilities;

  int? groupProtocol;

  /// Returns a shallow copy of this [AccessSummary]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  AccessSummary copyWith({
    _ik7kta6b.AccessStatus? status,
    String? accountId,
    List<String>? capabilityIds,
    bool? managesGroups,
    List<String>? ordinaryCapabilities,
    int? groupProtocol,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'AccessSummary',
      'status': status.toJson(),
      if (accountId != null) 'accountId': accountId,
      'capabilityIds': capabilityIds.toJson(),
      'managesGroups': managesGroups,
      'ordinaryCapabilities': ordinaryCapabilities.toJson(),
      if (groupProtocol != null) 'groupProtocol': groupProtocol,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'AccessSummary',
      'status': status.toJson(),
      if (accountId != null) 'accountId': accountId,
      'capabilityIds': capabilityIds.toJson(),
      'managesGroups': managesGroups,
      'ordinaryCapabilities': ordinaryCapabilities.toJson(),
      if (groupProtocol != null) 'groupProtocol': groupProtocol,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _AccessSummaryImpl extends AccessSummary {
  _AccessSummaryImpl({
    required _ik7kta6b.AccessStatus status,
    String? accountId,
    required List<String> capabilityIds,
    required bool managesGroups,
    required List<String> ordinaryCapabilities,
    int? groupProtocol,
  }) : super._(
         status: status,
         accountId: accountId,
         capabilityIds: capabilityIds,
         managesGroups: managesGroups,
         ordinaryCapabilities: ordinaryCapabilities,
         groupProtocol: groupProtocol,
       );

  /// Returns a shallow copy of this [AccessSummary]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  AccessSummary copyWith({
    _ik7kta6b.AccessStatus? status,
    Object? accountId = _Undefined,
    List<String>? capabilityIds,
    bool? managesGroups,
    List<String>? ordinaryCapabilities,
    Object? groupProtocol = _Undefined,
  }) {
    return AccessSummary(
      status: status ?? this.status,
      accountId: accountId is String? ? accountId : this.accountId,
      capabilityIds:
          capabilityIds ?? this.capabilityIds.map((e0) => e0).toList(),
      managesGroups: managesGroups ?? this.managesGroups,
      ordinaryCapabilities:
          ordinaryCapabilities ??
          this.ordinaryCapabilities.map((e0) => e0).toList(),
      groupProtocol: groupProtocol is int? ? groupProtocol : this.groupProtocol,
    );
  }
}
