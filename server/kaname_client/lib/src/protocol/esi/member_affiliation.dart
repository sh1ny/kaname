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

/// The stored, public affiliation of a character on the viewer's own roster.
abstract class MemberAffiliation
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  MemberAffiliation._({
    required this.corporationId,
    this.allianceId,
    required this.observedAt,
  });

  factory MemberAffiliation({
    required String corporationId,
    String? allianceId,
    required DateTime observedAt,
  }) = _MemberAffiliationImpl;

  factory MemberAffiliation.fromJson(Map<String, dynamic> jsonSerialization) {
    return MemberAffiliation(
      corporationId: jsonSerialization['corporationId'] as String,
      allianceId: jsonSerialization['allianceId'] as String?,
      observedAt: _isc.DateTimeJsonExtension.fromJson(
        jsonSerialization['observedAt'],
      ),
    );
  }

  String corporationId;

  String? allianceId;

  DateTime observedAt;

  /// Returns a shallow copy of this [MemberAffiliation]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  MemberAffiliation copyWith({
    String? corporationId,
    String? allianceId,
    DateTime? observedAt,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'MemberAffiliation',
      'corporationId': corporationId,
      if (allianceId != null) 'allianceId': allianceId,
      'observedAt': observedAt.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'MemberAffiliation',
      'corporationId': corporationId,
      if (allianceId != null) 'allianceId': allianceId,
      'observedAt': observedAt.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _MemberAffiliationImpl extends MemberAffiliation {
  _MemberAffiliationImpl({
    required String corporationId,
    String? allianceId,
    required DateTime observedAt,
  }) : super._(
         corporationId: corporationId,
         allianceId: allianceId,
         observedAt: observedAt,
       );

  /// Returns a shallow copy of this [MemberAffiliation]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  MemberAffiliation copyWith({
    String? corporationId,
    Object? allianceId = _Undefined,
    DateTime? observedAt,
  }) {
    return MemberAffiliation(
      corporationId: corporationId ?? this.corporationId,
      allianceId: allianceId is String? ? allianceId : this.allianceId,
      observedAt: observedAt ?? this.observedAt,
    );
  }
}
