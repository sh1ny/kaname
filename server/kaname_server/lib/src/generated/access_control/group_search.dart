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
import 'package:kaname_server/src/generated/protocol.dart' as _iwxagaxh;
import 'package:serverpod/serverpod.dart' as _is;

import '../access_control/access_status.dart' as _ik7kta6b;
import '../access_control/group_match.dart' as _il103s99;

/// Bounded results for a single role, never a continuation or directory.
abstract class GroupSearch
    implements _is.SerializableModel, _is.ProtocolSerialization {
  GroupSearch._({
    required this.status,
    required this.matches,
    bool? more,
    bool? ambiguous,
    bool? limited,
  }) : more = more ?? false,
       ambiguous = ambiguous ?? false,
       limited = limited ?? false;

  factory GroupSearch({
    required _ik7kta6b.AccessStatus status,
    required List<_il103s99.GroupMatch> matches,
    bool? more,
    bool? ambiguous,
    bool? limited,
  }) = _GroupSearchImpl;

  factory GroupSearch.fromJson(Map<String, dynamic> jsonSerialization) {
    return GroupSearch(
      status: _ik7kta6b.AccessStatus.fromJson(
        (jsonSerialization['status'] as String),
      ),
      matches: _iwxagaxh.Protocol().deserialize<List<_il103s99.GroupMatch>>(
        jsonSerialization['matches'],
      ),
      more: jsonSerialization['more'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['more']),
      ambiguous: jsonSerialization['ambiguous'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['ambiguous']),
      limited: jsonSerialization['limited'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['limited']),
    );
  }

  _ik7kta6b.AccessStatus status;

  List<_il103s99.GroupMatch> matches;

  bool more;

  bool ambiguous;

  bool limited;

  /// Returns a shallow copy of this [GroupSearch]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  GroupSearch copyWith({
    _ik7kta6b.AccessStatus? status,
    List<_il103s99.GroupMatch>? matches,
    bool? more,
    bool? ambiguous,
    bool? limited,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'GroupSearch',
      'status': status.toJson(),
      'matches': matches.toJson(valueToJson: (v) => v.toJson()),
      'more': more,
      'ambiguous': ambiguous,
      'limited': limited,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'GroupSearch',
      'status': status.toJson(),
      'matches': matches.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      'more': more,
      'ambiguous': ambiguous,
      'limited': limited,
    };
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _GroupSearchImpl extends GroupSearch {
  _GroupSearchImpl({
    required _ik7kta6b.AccessStatus status,
    required List<_il103s99.GroupMatch> matches,
    bool? more,
    bool? ambiguous,
    bool? limited,
  }) : super._(
         status: status,
         matches: matches,
         more: more,
         ambiguous: ambiguous,
         limited: limited,
       );

  /// Returns a shallow copy of this [GroupSearch]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  GroupSearch copyWith({
    _ik7kta6b.AccessStatus? status,
    List<_il103s99.GroupMatch>? matches,
    bool? more,
    bool? ambiguous,
    bool? limited,
  }) {
    return GroupSearch(
      status: status ?? this.status,
      matches: matches ?? this.matches.map((e0) => e0.copyWith()).toList(),
      more: more ?? this.more,
      ambiguous: ambiguous ?? this.ambiguous,
      limited: limited ?? this.limited,
    );
  }
}
