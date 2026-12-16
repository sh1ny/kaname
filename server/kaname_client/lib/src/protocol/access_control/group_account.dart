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

/// Additional information visible only to an access administrator.
abstract class GroupAccount
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  GroupAccount._({required this.state, required this.eligible});

  factory GroupAccount({
    required _iehgwyew.MemberState state,
    required bool eligible,
  }) = _GroupAccountImpl;

  factory GroupAccount.fromJson(Map<String, dynamic> jsonSerialization) {
    return GroupAccount(
      state: _iehgwyew.MemberState.fromJson(
        (jsonSerialization['state'] as String),
      ),
      eligible: _isc.BoolJsonExtension.fromJson(jsonSerialization['eligible']),
    );
  }

  _iehgwyew.MemberState state;

  bool eligible;

  /// Returns a shallow copy of this [GroupAccount]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  GroupAccount copyWith({_iehgwyew.MemberState? state, bool? eligible});
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'GroupAccount',
      'state': state.toJson(),
      'eligible': eligible,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'GroupAccount',
      'state': state.toJson(),
      'eligible': eligible,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _GroupAccountImpl extends GroupAccount {
  _GroupAccountImpl({
    required _iehgwyew.MemberState state,
    required bool eligible,
  }) : super._(state: state, eligible: eligible);

  /// Returns a shallow copy of this [GroupAccount]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  GroupAccount copyWith({_iehgwyew.MemberState? state, bool? eligible}) {
    return GroupAccount(
      state: state ?? this.state,
      eligible: eligible ?? this.eligible,
    );
  }
}
