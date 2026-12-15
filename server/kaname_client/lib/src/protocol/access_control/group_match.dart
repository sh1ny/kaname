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

import '../esi/member_state.dart' as _iehgwyew;

/// One name match, with a selection only when addable.
abstract class GroupMatch
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  GroupMatch._({
    required this.name,
    required this.portrait,
    required this.assigned,
    this.selection,
    this.main,
    this.isMain,
    this.state,
    this.position,
    this.equalNames,
  });

  factory GroupMatch({
    required String name,
    required String portrait,
    required bool assigned,
    String? selection,
    String? main,
    bool? isMain,
    _iehgwyew.MemberState? state,
    int? position,
    int? equalNames,
  }) = _GroupMatchImpl;

  factory GroupMatch.fromJson(Map<String, dynamic> jsonSerialization) {
    return GroupMatch(
      name: jsonSerialization['name'] as String,
      portrait: jsonSerialization['portrait'] as String,
      assigned: _isc.BoolJsonExtension.fromJson(jsonSerialization['assigned']),
      selection: jsonSerialization['selection'] as String?,
      main: jsonSerialization['main'] as String?,
      isMain: jsonSerialization['isMain'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['isMain']),
      state: jsonSerialization['state'] == null
          ? null
          : _iehgwyew.MemberState.fromJson(
              (jsonSerialization['state'] as String),
            ),
      position: jsonSerialization['position'] as int?,
      equalNames: jsonSerialization['equalNames'] as int?,
    );
  }

  String name;

  String portrait;

  bool assigned;

  String? selection;

  String? main;

  bool? isMain;

  _iehgwyew.MemberState? state;

  int? position;

  int? equalNames;

  /// Returns a shallow copy of this [GroupMatch]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  GroupMatch copyWith({
    String? name,
    String? portrait,
    bool? assigned,
    String? selection,
    String? main,
    bool? isMain,
    _iehgwyew.MemberState? state,
    int? position,
    int? equalNames,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'GroupMatch',
      'name': name,
      'portrait': portrait,
      'assigned': assigned,
      if (selection != null) 'selection': selection,
      if (main != null) 'main': main,
      if (isMain != null) 'isMain': isMain,
      if (state != null) 'state': state?.toJson(),
      if (position != null) 'position': position,
      if (equalNames != null) 'equalNames': equalNames,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'GroupMatch',
      'name': name,
      'portrait': portrait,
      'assigned': assigned,
      if (selection != null) 'selection': selection,
      if (main != null) 'main': main,
      if (isMain != null) 'isMain': isMain,
      if (state != null) 'state': state?.toJson(),
      if (position != null) 'position': position,
      if (equalNames != null) 'equalNames': equalNames,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _GroupMatchImpl extends GroupMatch {
  _GroupMatchImpl({
    required String name,
    required String portrait,
    required bool assigned,
    String? selection,
    String? main,
    bool? isMain,
    _iehgwyew.MemberState? state,
    int? position,
    int? equalNames,
  }) : super._(
         name: name,
         portrait: portrait,
         assigned: assigned,
         selection: selection,
         main: main,
         isMain: isMain,
         state: state,
         position: position,
         equalNames: equalNames,
       );

  /// Returns a shallow copy of this [GroupMatch]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  GroupMatch copyWith({
    String? name,
    String? portrait,
    bool? assigned,
    Object? selection = _Undefined,
    Object? main = _Undefined,
    Object? isMain = _Undefined,
    Object? state = _Undefined,
    Object? position = _Undefined,
    Object? equalNames = _Undefined,
  }) {
    return GroupMatch(
      name: name ?? this.name,
      portrait: portrait ?? this.portrait,
      assigned: assigned ?? this.assigned,
      selection: selection is String? ? selection : this.selection,
      main: main is String? ? main : this.main,
      isMain: isMain is bool? ? isMain : this.isMain,
      state: state is _iehgwyew.MemberState? ? state : this.state,
      position: position is int? ? position : this.position,
      equalNames: equalNames is int? ? equalNames : this.equalNames,
    );
  }
}
