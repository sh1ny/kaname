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

/// One group this viewer manages; delegates cannot read its grants.
abstract class AccessGroup
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  AccessGroup._({
    required this.id,
    required this.label,
    required this.isProtected,
    this.grants,
  });

  factory AccessGroup({
    required String id,
    required String label,
    required bool isProtected,
    List<String>? grants,
  }) = _AccessGroupImpl;

  factory AccessGroup.fromJson(Map<String, dynamic> jsonSerialization) {
    return AccessGroup(
      id: jsonSerialization['id'] as String,
      label: jsonSerialization['label'] as String,
      isProtected: _isc.BoolJsonExtension.fromJson(
        jsonSerialization['isProtected'],
      ),
      grants: jsonSerialization['grants'] == null
          ? null
          : _i7wvxdxe.Protocol().deserialize<List<String>>(
              jsonSerialization['grants'],
            ),
    );
  }

  String id;

  String label;

  bool isProtected;

  List<String>? grants;

  /// Returns a shallow copy of this [AccessGroup]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  AccessGroup copyWith({
    String? id,
    String? label,
    bool? isProtected,
    List<String>? grants = const _isc.$UndefinedList<String>(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'AccessGroup',
      'id': id,
      'label': label,
      'isProtected': isProtected,
      if (grants != null) 'grants': grants?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'AccessGroup',
      'id': id,
      'label': label,
      'isProtected': isProtected,
      if (grants != null) 'grants': grants?.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _AccessGroupImpl extends AccessGroup {
  _AccessGroupImpl({
    required String id,
    required String label,
    required bool isProtected,
    List<String>? grants,
  }) : super._(id: id, label: label, isProtected: isProtected, grants: grants);

  /// Returns a shallow copy of this [AccessGroup]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  AccessGroup copyWith({
    String? id,
    String? label,
    bool? isProtected,
    List<String>? grants = const _isc.$UndefinedList<String>(),
  }) {
    return AccessGroup(
      id: id ?? this.id,
      label: label ?? this.label,
      isProtected: isProtected ?? this.isProtected,
      grants: grants is _isc.UndefinedSentinel
          ? this.grants?.map((e0) => e0).toList()
          : grants,
    );
  }
}
