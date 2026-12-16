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

import '../access_control/install_name_state.dart' as _iz7ezl01;
import '../access_control/installed_policy_selector.dart' as _igu3c548;
import '../esi/member_state.dart' as _iehgwyew;

/// One installed selector and its optional outcome and public label.
abstract class InstalledPolicyRow
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  InstalledPolicyRow._({
    required this.selector,
    this.subject,
    this.state,
    this.nameState,
    this.name,
    this.ticker,
  });

  factory InstalledPolicyRow({
    required _igu3c548.InstalledPolicySelector selector,
    String? subject,
    _iehgwyew.MemberState? state,
    _iz7ezl01.InstallNameState? nameState,
    String? name,
    String? ticker,
  }) = _InstalledPolicyRowImpl;

  factory InstalledPolicyRow.fromJson(Map<String, dynamic> jsonSerialization) {
    return InstalledPolicyRow(
      selector: _igu3c548.InstalledPolicySelector.fromJson(
        (jsonSerialization['selector'] as String),
      ),
      subject: jsonSerialization['subject'] as String?,
      state: jsonSerialization['state'] == null
          ? null
          : _iehgwyew.MemberState.fromJson(
              (jsonSerialization['state'] as String),
            ),
      nameState: jsonSerialization['nameState'] == null
          ? null
          : _iz7ezl01.InstallNameState.fromJson(
              (jsonSerialization['nameState'] as String),
            ),
      name: jsonSerialization['name'] as String?,
      ticker: jsonSerialization['ticker'] as String?,
    );
  }

  _igu3c548.InstalledPolicySelector selector;

  String? subject;

  _iehgwyew.MemberState? state;

  _iz7ezl01.InstallNameState? nameState;

  String? name;

  String? ticker;

  /// Returns a shallow copy of this [InstalledPolicyRow]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  InstalledPolicyRow copyWith({
    _igu3c548.InstalledPolicySelector? selector,
    String? subject,
    _iehgwyew.MemberState? state,
    _iz7ezl01.InstallNameState? nameState,
    String? name,
    String? ticker,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'InstalledPolicyRow',
      'selector': selector.toJson(),
      if (subject != null) 'subject': subject,
      if (state != null) 'state': state?.toJson(),
      if (nameState != null) 'nameState': nameState?.toJson(),
      if (name != null) 'name': name,
      if (ticker != null) 'ticker': ticker,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'InstalledPolicyRow',
      'selector': selector.toJson(),
      if (subject != null) 'subject': subject,
      if (state != null) 'state': state?.toJson(),
      if (nameState != null) 'nameState': nameState?.toJson(),
      if (name != null) 'name': name,
      if (ticker != null) 'ticker': ticker,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _InstalledPolicyRowImpl extends InstalledPolicyRow {
  _InstalledPolicyRowImpl({
    required _igu3c548.InstalledPolicySelector selector,
    String? subject,
    _iehgwyew.MemberState? state,
    _iz7ezl01.InstallNameState? nameState,
    String? name,
    String? ticker,
  }) : super._(
         selector: selector,
         subject: subject,
         state: state,
         nameState: nameState,
         name: name,
         ticker: ticker,
       );

  /// Returns a shallow copy of this [InstalledPolicyRow]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  InstalledPolicyRow copyWith({
    _igu3c548.InstalledPolicySelector? selector,
    Object? subject = _Undefined,
    Object? state = _Undefined,
    Object? nameState = _Undefined,
    Object? name = _Undefined,
    Object? ticker = _Undefined,
  }) {
    return InstalledPolicyRow(
      selector: selector ?? this.selector,
      subject: subject is String? ? subject : this.subject,
      state: state is _iehgwyew.MemberState? ? state : this.state,
      nameState: nameState is _iz7ezl01.InstallNameState?
          ? nameState
          : this.nameState,
      name: name is String? ? name : this.name,
      ticker: ticker is String? ? ticker : this.ticker,
    );
  }
}
