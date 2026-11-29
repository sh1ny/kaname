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

import '../esi/member_affiliation.dart' as _i96wvccf;

/// Character display data; no grant, owner hash or bearer.
abstract class MemberCharacter
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  MemberCharacter._({
    required this.characterId,
    required this.name,
    required this.blocked,
    this.affiliation,
  });

  factory MemberCharacter({
    required String characterId,
    required String name,
    required bool blocked,
    _i96wvccf.MemberAffiliation? affiliation,
  }) = _MemberCharacterImpl;

  factory MemberCharacter.fromJson(Map<String, dynamic> jsonSerialization) {
    return MemberCharacter(
      characterId: jsonSerialization['characterId'] as String,
      name: jsonSerialization['name'] as String,
      blocked: _isc.BoolJsonExtension.fromJson(jsonSerialization['blocked']),
      affiliation: jsonSerialization['affiliation'] == null
          ? null
          : _i7wvxdxe.Protocol().deserialize<_i96wvccf.MemberAffiliation>(
              jsonSerialization['affiliation'],
            ),
    );
  }

  String characterId;

  String name;

  bool blocked;

  _i96wvccf.MemberAffiliation? affiliation;

  /// Returns a shallow copy of this [MemberCharacter]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  MemberCharacter copyWith({
    String? characterId,
    String? name,
    bool? blocked,
    _i96wvccf.MemberAffiliation? affiliation =
        const _UndefinedMemberCharacter$affiliation(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'MemberCharacter',
      'characterId': characterId,
      'name': name,
      'blocked': blocked,
      if (affiliation != null) 'affiliation': affiliation?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'MemberCharacter',
      'characterId': characterId,
      'name': name,
      'blocked': blocked,
      if (affiliation != null) 'affiliation': affiliation?.toJsonForProtocol(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _UndefinedMemberCharacter$affiliation extends _isc.UndefinedSentinel
    implements _i96wvccf.MemberAffiliation {
  const _UndefinedMemberCharacter$affiliation();
}

class _MemberCharacterImpl extends MemberCharacter {
  _MemberCharacterImpl({
    required String characterId,
    required String name,
    required bool blocked,
    _i96wvccf.MemberAffiliation? affiliation,
  }) : super._(
         characterId: characterId,
         name: name,
         blocked: blocked,
         affiliation: affiliation,
       );

  /// Returns a shallow copy of this [MemberCharacter]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  MemberCharacter copyWith({
    String? characterId,
    String? name,
    bool? blocked,
    _i96wvccf.MemberAffiliation? affiliation =
        const _UndefinedMemberCharacter$affiliation(),
  }) {
    return MemberCharacter(
      characterId: characterId ?? this.characterId,
      name: name ?? this.name,
      blocked: blocked ?? this.blocked,
      affiliation: affiliation is _isc.UndefinedSentinel
          ? this.affiliation?.copyWith()
          : affiliation,
    );
  }
}
