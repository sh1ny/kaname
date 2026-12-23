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

import '../sharing/sharing_policy_source.dart' as _ikztqotk;
import '../sharing/sharing_rule.dart' as _i37ne8bs;

/// One saved version of the sharing policy as an editor reads it.
///
/// It holds no person: who saved it is not stored.
abstract class SharingPolicyVersion
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  SharingPolicyVersion._({
    required this.version,
    required this.createdAt,
    required this.source,
    required this.rules,
  });

  factory SharingPolicyVersion({
    required int version,
    required DateTime createdAt,
    required _ikztqotk.SharingPolicySource source,
    required List<_i37ne8bs.SharingRule> rules,
  }) = _SharingPolicyVersionImpl;

  factory SharingPolicyVersion.fromJson(
    Map<String, dynamic> jsonSerialization,
  ) {
    return SharingPolicyVersion(
      version: jsonSerialization['version'] as int,
      createdAt: _isc.DateTimeJsonExtension.fromJson(
        jsonSerialization['createdAt'],
      ),
      source: _ikztqotk.SharingPolicySource.fromJson(
        (jsonSerialization['source'] as String),
      ),
      rules: _i7wvxdxe.Protocol().deserialize<List<_i37ne8bs.SharingRule>>(
        jsonSerialization['rules'],
      ),
    );
  }

  int version;

  DateTime createdAt;

  _ikztqotk.SharingPolicySource source;

  /// One rule for every kind of data.
  List<_i37ne8bs.SharingRule> rules;

  /// Returns a shallow copy of this [SharingPolicyVersion]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  SharingPolicyVersion copyWith({
    int? version,
    DateTime? createdAt,
    _ikztqotk.SharingPolicySource? source,
    List<_i37ne8bs.SharingRule>? rules,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'SharingPolicyVersion',
      'version': version,
      'createdAt': createdAt.toJson(),
      'source': source.toJson(),
      'rules': rules.toJson(valueToJson: (v) => v.toJson()),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'SharingPolicyVersion',
      'version': version,
      'createdAt': createdAt.toJson(),
      'source': source.toJson(),
      'rules': rules.toJson(valueToJson: (v) => v.toJsonForProtocol()),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _SharingPolicyVersionImpl extends SharingPolicyVersion {
  _SharingPolicyVersionImpl({
    required int version,
    required DateTime createdAt,
    required _ikztqotk.SharingPolicySource source,
    required List<_i37ne8bs.SharingRule> rules,
  }) : super._(
         version: version,
         createdAt: createdAt,
         source: source,
         rules: rules,
       );

  /// Returns a shallow copy of this [SharingPolicyVersion]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  SharingPolicyVersion copyWith({
    int? version,
    DateTime? createdAt,
    _ikztqotk.SharingPolicySource? source,
    List<_i37ne8bs.SharingRule>? rules,
  }) {
    return SharingPolicyVersion(
      version: version ?? this.version,
      createdAt: createdAt ?? this.createdAt,
      source: source ?? this.source,
      rules: rules ?? this.rules.map((e0) => e0.copyWith()).toList(),
    );
  }
}
