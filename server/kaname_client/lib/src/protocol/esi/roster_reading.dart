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

abstract class RosterReading
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  RosterReading._({
    required this.phase,
    required this.generation,
    required this.policy,
    required this.permission,
    required this.canRead,
    required this.needsRenewal,
  });

  factory RosterReading({
    required String phase,
    required String generation,
    required String policy,
    required String permission,
    required bool canRead,
    required bool needsRenewal,
  }) = _RosterReadingImpl;

  factory RosterReading.fromJson(Map<String, dynamic> jsonSerialization) {
    return RosterReading(
      phase: jsonSerialization['phase'] as String,
      generation: jsonSerialization['generation'] as String,
      policy: jsonSerialization['policy'] as String,
      permission: jsonSerialization['permission'] as String,
      canRead: _isc.BoolJsonExtension.fromJson(jsonSerialization['canRead']),
      needsRenewal: _isc.BoolJsonExtension.fromJson(
        jsonSerialization['needsRenewal'],
      ),
    );
  }

  String phase;

  String generation;

  String policy;

  String permission;

  bool canRead;

  bool needsRenewal;

  /// Returns a shallow copy of this [RosterReading]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  RosterReading copyWith({
    String? phase,
    String? generation,
    String? policy,
    String? permission,
    bool? canRead,
    bool? needsRenewal,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'RosterReading',
      'phase': phase,
      'generation': generation,
      'policy': policy,
      'permission': permission,
      'canRead': canRead,
      'needsRenewal': needsRenewal,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'RosterReading',
      'phase': phase,
      'generation': generation,
      'policy': policy,
      'permission': permission,
      'canRead': canRead,
      'needsRenewal': needsRenewal,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _RosterReadingImpl extends RosterReading {
  _RosterReadingImpl({
    required String phase,
    required String generation,
    required String policy,
    required String permission,
    required bool canRead,
    required bool needsRenewal,
  }) : super._(
         phase: phase,
         generation: generation,
         policy: policy,
         permission: permission,
         canRead: canRead,
         needsRenewal: needsRenewal,
       );

  /// Returns a shallow copy of this [RosterReading]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  RosterReading copyWith({
    String? phase,
    String? generation,
    String? policy,
    String? permission,
    bool? canRead,
    bool? needsRenewal,
  }) {
    return RosterReading(
      phase: phase ?? this.phase,
      generation: generation ?? this.generation,
      policy: policy ?? this.policy,
      permission: permission ?? this.permission,
      canRead: canRead ?? this.canRead,
      needsRenewal: needsRenewal ?? this.needsRenewal,
    );
  }
}
