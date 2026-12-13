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
import '../esi/member_state.dart' as _iehgwyew;
import '../esi/roster_reading.dart' as _ittd2wxc;

abstract class OrderedCharacter
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  OrderedCharacter._({
    required this.characterId,
    required this.name,
    required this.blocked,
    required this.state,
    this.affiliation,
    required this.revision,
    this.reading,
  });

  factory OrderedCharacter({
    required String characterId,
    required String name,
    required bool blocked,
    required _iehgwyew.MemberState state,
    _i96wvccf.MemberAffiliation? affiliation,
    required String revision,
    _ittd2wxc.RosterReading? reading,
  }) = _OrderedCharacterImpl;

  factory OrderedCharacter.fromJson(Map<String, dynamic> jsonSerialization) {
    return OrderedCharacter(
      characterId: jsonSerialization['characterId'] as String,
      name: jsonSerialization['name'] as String,
      blocked: _isc.BoolJsonExtension.fromJson(jsonSerialization['blocked']),
      state: _iehgwyew.MemberState.fromJson(
        (jsonSerialization['state'] as String),
      ),
      affiliation: jsonSerialization['affiliation'] == null
          ? null
          : _i7wvxdxe.Protocol().deserialize<_i96wvccf.MemberAffiliation>(
              jsonSerialization['affiliation'],
            ),
      revision: jsonSerialization['revision'] as String,
      reading: jsonSerialization['reading'] == null
          ? null
          : _i7wvxdxe.Protocol().deserialize<_ittd2wxc.RosterReading>(
              jsonSerialization['reading'],
            ),
    );
  }

  String characterId;

  String name;

  bool blocked;

  _iehgwyew.MemberState state;

  _i96wvccf.MemberAffiliation? affiliation;

  String revision;

  _ittd2wxc.RosterReading? reading;

  /// Returns a shallow copy of this [OrderedCharacter]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  OrderedCharacter copyWith({
    String? characterId,
    String? name,
    bool? blocked,
    _iehgwyew.MemberState? state,
    _i96wvccf.MemberAffiliation? affiliation =
        const _UndefinedOrderedCharacter$affiliation(),
    String? revision,
    _ittd2wxc.RosterReading? reading =
        const _UndefinedOrderedCharacter$reading(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'OrderedCharacter',
      'characterId': characterId,
      'name': name,
      'blocked': blocked,
      'state': state.toJson(),
      if (affiliation != null) 'affiliation': affiliation?.toJson(),
      'revision': revision,
      if (reading != null) 'reading': reading?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'OrderedCharacter',
      'characterId': characterId,
      'name': name,
      'blocked': blocked,
      'state': state.toJson(),
      if (affiliation != null) 'affiliation': affiliation?.toJsonForProtocol(),
      'revision': revision,
      if (reading != null) 'reading': reading?.toJsonForProtocol(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _UndefinedOrderedCharacter$affiliation extends _isc.UndefinedSentinel
    implements _i96wvccf.MemberAffiliation {
  const _UndefinedOrderedCharacter$affiliation();
}

class _UndefinedOrderedCharacter$reading extends _isc.UndefinedSentinel
    implements _ittd2wxc.RosterReading {
  const _UndefinedOrderedCharacter$reading();
}

class _OrderedCharacterImpl extends OrderedCharacter {
  _OrderedCharacterImpl({
    required String characterId,
    required String name,
    required bool blocked,
    required _iehgwyew.MemberState state,
    _i96wvccf.MemberAffiliation? affiliation,
    required String revision,
    _ittd2wxc.RosterReading? reading,
  }) : super._(
         characterId: characterId,
         name: name,
         blocked: blocked,
         state: state,
         affiliation: affiliation,
         revision: revision,
         reading: reading,
       );

  /// Returns a shallow copy of this [OrderedCharacter]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  OrderedCharacter copyWith({
    String? characterId,
    String? name,
    bool? blocked,
    _iehgwyew.MemberState? state,
    _i96wvccf.MemberAffiliation? affiliation =
        const _UndefinedOrderedCharacter$affiliation(),
    String? revision,
    _ittd2wxc.RosterReading? reading =
        const _UndefinedOrderedCharacter$reading(),
  }) {
    return OrderedCharacter(
      characterId: characterId ?? this.characterId,
      name: name ?? this.name,
      blocked: blocked ?? this.blocked,
      state: state ?? this.state,
      affiliation: affiliation is _isc.UndefinedSentinel
          ? this.affiliation?.copyWith()
          : affiliation,
      revision: revision ?? this.revision,
      reading: reading is _isc.UndefinedSentinel
          ? this.reading?.copyWith()
          : reading,
    );
  }
}
