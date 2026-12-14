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

import '../esi/member_character.dart' as _idwuil4b;
import '../esi/member_state.dart' as _iehgwyew;

abstract class RosterAccess
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  RosterAccess._({
    required this.rank,
    required this.tree,
    this.treeId,
    required this.contributors,
    required this.contributorCount,
    required this.corporationCount,
    required this.groups,
    required this.groupCount,
  });

  factory RosterAccess({
    required _iehgwyew.MemberState rank,
    required String tree,
    String? treeId,
    required List<_idwuil4b.MemberCharacter> contributors,
    required int contributorCount,
    required int corporationCount,
    required List<String> groups,
    required int groupCount,
  }) = _RosterAccessImpl;

  factory RosterAccess.fromJson(Map<String, dynamic> jsonSerialization) {
    return RosterAccess(
      rank: _iehgwyew.MemberState.fromJson(
        (jsonSerialization['rank'] as String),
      ),
      tree: jsonSerialization['tree'] as String,
      treeId: jsonSerialization['treeId'] as String?,
      contributors: _i7wvxdxe.Protocol()
          .deserialize<List<_idwuil4b.MemberCharacter>>(
            jsonSerialization['contributors'],
          ),
      contributorCount: jsonSerialization['contributorCount'] as int,
      corporationCount: jsonSerialization['corporationCount'] as int,
      groups: _i7wvxdxe.Protocol().deserialize<List<String>>(
        jsonSerialization['groups'],
      ),
      groupCount: jsonSerialization['groupCount'] as int,
    );
  }

  _iehgwyew.MemberState rank;

  String tree;

  String? treeId;

  List<_idwuil4b.MemberCharacter> contributors;

  int contributorCount;

  int corporationCount;

  List<String> groups;

  int groupCount;

  /// Returns a shallow copy of this [RosterAccess]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  RosterAccess copyWith({
    _iehgwyew.MemberState? rank,
    String? tree,
    String? treeId,
    List<_idwuil4b.MemberCharacter>? contributors,
    int? contributorCount,
    int? corporationCount,
    List<String>? groups,
    int? groupCount,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'RosterAccess',
      'rank': rank.toJson(),
      'tree': tree,
      if (treeId != null) 'treeId': treeId,
      'contributors': contributors.toJson(valueToJson: (v) => v.toJson()),
      'contributorCount': contributorCount,
      'corporationCount': corporationCount,
      'groups': groups.toJson(),
      'groupCount': groupCount,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'RosterAccess',
      'rank': rank.toJson(),
      'tree': tree,
      if (treeId != null) 'treeId': treeId,
      'contributors': contributors.toJson(
        valueToJson: (v) => v.toJsonForProtocol(),
      ),
      'contributorCount': contributorCount,
      'corporationCount': corporationCount,
      'groups': groups.toJson(),
      'groupCount': groupCount,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _RosterAccessImpl extends RosterAccess {
  _RosterAccessImpl({
    required _iehgwyew.MemberState rank,
    required String tree,
    String? treeId,
    required List<_idwuil4b.MemberCharacter> contributors,
    required int contributorCount,
    required int corporationCount,
    required List<String> groups,
    required int groupCount,
  }) : super._(
         rank: rank,
         tree: tree,
         treeId: treeId,
         contributors: contributors,
         contributorCount: contributorCount,
         corporationCount: corporationCount,
         groups: groups,
         groupCount: groupCount,
       );

  /// Returns a shallow copy of this [RosterAccess]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  RosterAccess copyWith({
    _iehgwyew.MemberState? rank,
    String? tree,
    Object? treeId = _Undefined,
    List<_idwuil4b.MemberCharacter>? contributors,
    int? contributorCount,
    int? corporationCount,
    List<String>? groups,
    int? groupCount,
  }) {
    return RosterAccess(
      rank: rank ?? this.rank,
      tree: tree ?? this.tree,
      treeId: treeId is String? ? treeId : this.treeId,
      contributors:
          contributors ?? this.contributors.map((e0) => e0.copyWith()).toList(),
      contributorCount: contributorCount ?? this.contributorCount,
      corporationCount: corporationCount ?? this.corporationCount,
      groups: groups ?? this.groups.map((e0) => e0).toList(),
      groupCount: groupCount ?? this.groupCount,
    );
  }
}
