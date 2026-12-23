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

import '../sharing/sharing_kind.dart' as _imj38f23;
import '../sharing/sharing_level.dart' as _ih7w2dem;

/// What the policy says about one kind of data.
///
/// The audience is the union of the three audience fields. It is a choice of
/// the organisation, not permission to read: members have not agreed to it.
abstract class SharingRule
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  SharingRule._({
    required this.kind,
    required this.level,
    bool? administrators,
    bool? everyMember,
    required this.groupIds,
  }) : administrators = administrators ?? false,
       everyMember = everyMember ?? false;

  factory SharingRule({
    required _imj38f23.SharingKind kind,
    required _ih7w2dem.SharingLevel level,
    bool? administrators,
    bool? everyMember,
    required List<String> groupIds,
  }) = _SharingRuleImpl;

  factory SharingRule.fromJson(Map<String, dynamic> jsonSerialization) {
    return SharingRule(
      kind: _imj38f23.SharingKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      level: _ih7w2dem.SharingLevel.fromJson(
        (jsonSerialization['level'] as String),
      ),
      administrators: jsonSerialization['administrators'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(
              jsonSerialization['administrators'],
            ),
      everyMember: jsonSerialization['everyMember'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['everyMember']),
      groupIds: _i7wvxdxe.Protocol().deserialize<List<String>>(
        jsonSerialization['groupIds'],
      ),
    );
  }

  _imj38f23.SharingKind kind;

  _ih7w2dem.SharingLevel level;

  bool administrators;

  bool everyMember;

  /// IDs of the ordinary groups in the audience.
  List<String> groupIds;

  /// Returns a shallow copy of this [SharingRule]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  SharingRule copyWith({
    _imj38f23.SharingKind? kind,
    _ih7w2dem.SharingLevel? level,
    bool? administrators,
    bool? everyMember,
    List<String>? groupIds,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'SharingRule',
      'kind': kind.toJson(),
      'level': level.toJson(),
      'administrators': administrators,
      'everyMember': everyMember,
      'groupIds': groupIds.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'SharingRule',
      'kind': kind.toJson(),
      'level': level.toJson(),
      'administrators': administrators,
      'everyMember': everyMember,
      'groupIds': groupIds.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _SharingRuleImpl extends SharingRule {
  _SharingRuleImpl({
    required _imj38f23.SharingKind kind,
    required _ih7w2dem.SharingLevel level,
    bool? administrators,
    bool? everyMember,
    required List<String> groupIds,
  }) : super._(
         kind: kind,
         level: level,
         administrators: administrators,
         everyMember: everyMember,
         groupIds: groupIds,
       );

  /// Returns a shallow copy of this [SharingRule]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  SharingRule copyWith({
    _imj38f23.SharingKind? kind,
    _ih7w2dem.SharingLevel? level,
    bool? administrators,
    bool? everyMember,
    List<String>? groupIds,
  }) {
    return SharingRule(
      kind: kind ?? this.kind,
      level: level ?? this.level,
      administrators: administrators ?? this.administrators,
      everyMember: everyMember ?? this.everyMember,
      groupIds: groupIds ?? this.groupIds.map((e0) => e0).toList(),
    );
  }
}
