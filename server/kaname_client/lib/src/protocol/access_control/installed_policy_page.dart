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

import '../access_control/access_status.dart' as _ik7kta6b;
import '../access_control/installed_policy_row.dart' as _inon11dp;
import '../access_control/installed_tree_kind.dart' as _iovp394r;

/// A bounded, boot-scoped view of installed policy, never a roster.
abstract class InstalledPolicyPage
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  InstalledPolicyPage._({
    required this.status,
    this.boot,
    this.tree,
    this.coalitionSize,
    required this.rows,
    this.next,
  });

  factory InstalledPolicyPage({
    required _ik7kta6b.AccessStatus status,
    String? boot,
    _iovp394r.InstalledTreeKind? tree,
    int? coalitionSize,
    required List<_inon11dp.InstalledPolicyRow> rows,
    String? next,
  }) = _InstalledPolicyPageImpl;

  factory InstalledPolicyPage.fromJson(Map<String, dynamic> jsonSerialization) {
    return InstalledPolicyPage(
      status: _ik7kta6b.AccessStatus.fromJson(
        (jsonSerialization['status'] as String),
      ),
      boot: jsonSerialization['boot'] as String?,
      tree: jsonSerialization['tree'] == null
          ? null
          : _iovp394r.InstalledTreeKind.fromJson(
              (jsonSerialization['tree'] as String),
            ),
      coalitionSize: jsonSerialization['coalitionSize'] as int?,
      rows: _i7wvxdxe.Protocol()
          .deserialize<List<_inon11dp.InstalledPolicyRow>>(
            jsonSerialization['rows'],
          ),
      next: jsonSerialization['next'] as String?,
    );
  }

  _ik7kta6b.AccessStatus status;

  String? boot;

  _iovp394r.InstalledTreeKind? tree;

  int? coalitionSize;

  List<_inon11dp.InstalledPolicyRow> rows;

  String? next;

  /// Returns a shallow copy of this [InstalledPolicyPage]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  InstalledPolicyPage copyWith({
    _ik7kta6b.AccessStatus? status,
    String? boot,
    _iovp394r.InstalledTreeKind? tree,
    int? coalitionSize,
    List<_inon11dp.InstalledPolicyRow>? rows,
    String? next,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'InstalledPolicyPage',
      'status': status.toJson(),
      if (boot != null) 'boot': boot,
      if (tree != null) 'tree': tree?.toJson(),
      if (coalitionSize != null) 'coalitionSize': coalitionSize,
      'rows': rows.toJson(valueToJson: (v) => v.toJson()),
      if (next != null) 'next': next,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'InstalledPolicyPage',
      'status': status.toJson(),
      if (boot != null) 'boot': boot,
      if (tree != null) 'tree': tree?.toJson(),
      if (coalitionSize != null) 'coalitionSize': coalitionSize,
      'rows': rows.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (next != null) 'next': next,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _InstalledPolicyPageImpl extends InstalledPolicyPage {
  _InstalledPolicyPageImpl({
    required _ik7kta6b.AccessStatus status,
    String? boot,
    _iovp394r.InstalledTreeKind? tree,
    int? coalitionSize,
    required List<_inon11dp.InstalledPolicyRow> rows,
    String? next,
  }) : super._(
         status: status,
         boot: boot,
         tree: tree,
         coalitionSize: coalitionSize,
         rows: rows,
         next: next,
       );

  /// Returns a shallow copy of this [InstalledPolicyPage]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  InstalledPolicyPage copyWith({
    _ik7kta6b.AccessStatus? status,
    Object? boot = _Undefined,
    Object? tree = _Undefined,
    Object? coalitionSize = _Undefined,
    List<_inon11dp.InstalledPolicyRow>? rows,
    Object? next = _Undefined,
  }) {
    return InstalledPolicyPage(
      status: status ?? this.status,
      boot: boot is String? ? boot : this.boot,
      tree: tree is _iovp394r.InstalledTreeKind? ? tree : this.tree,
      coalitionSize: coalitionSize is int? ? coalitionSize : this.coalitionSize,
      rows: rows ?? this.rows.map((e0) => e0.copyWith()).toList(),
      next: next is String? ? next : this.next,
    );
  }
}
