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

/// A group as the sharing policy names it; never its members, managers or
/// how many there are.
abstract class SharingGroup
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  SharingGroup._({
    required this.id,
    required this.label,
    required this.archived,
    this.ordinal,
    this.total,
  });

  factory SharingGroup({
    required String id,
    required String label,
    required bool archived,
    int? ordinal,
    int? total,
  }) = _SharingGroupImpl;

  factory SharingGroup.fromJson(Map<String, dynamic> jsonSerialization) {
    return SharingGroup(
      id: jsonSerialization['id'] as String,
      label: jsonSerialization['label'] as String,
      archived: _isc.BoolJsonExtension.fromJson(jsonSerialization['archived']),
      ordinal: jsonSerialization['ordinal'] as int?,
      total: jsonSerialization['total'] as int?,
    );
  }

  String id;

  String label;

  bool archived;

  /// Its place among active groups of the same name, when there are several.
  int? ordinal;

  int? total;

  /// Returns a shallow copy of this [SharingGroup]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  SharingGroup copyWith({
    String? id,
    String? label,
    bool? archived,
    int? ordinal,
    int? total,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'SharingGroup',
      'id': id,
      'label': label,
      'archived': archived,
      if (ordinal != null) 'ordinal': ordinal,
      if (total != null) 'total': total,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'SharingGroup',
      'id': id,
      'label': label,
      'archived': archived,
      if (ordinal != null) 'ordinal': ordinal,
      if (total != null) 'total': total,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _SharingGroupImpl extends SharingGroup {
  _SharingGroupImpl({
    required String id,
    required String label,
    required bool archived,
    int? ordinal,
    int? total,
  }) : super._(
         id: id,
         label: label,
         archived: archived,
         ordinal: ordinal,
         total: total,
       );

  /// Returns a shallow copy of this [SharingGroup]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  SharingGroup copyWith({
    String? id,
    String? label,
    bool? archived,
    Object? ordinal = _Undefined,
    Object? total = _Undefined,
  }) {
    return SharingGroup(
      id: id ?? this.id,
      label: label ?? this.label,
      archived: archived ?? this.archived,
      ordinal: ordinal is int? ? ordinal : this.ordinal,
      total: total is int? ? total : this.total,
    );
  }
}
