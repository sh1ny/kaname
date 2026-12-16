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

abstract class OrganisationLabel
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  OrganisationLabel._({
    required this.alliance,
    required this.subject,
    required this.name,
    required this.ticker,
  });

  factory OrganisationLabel({
    required bool alliance,
    required String subject,
    required String name,
    required String ticker,
  }) = _OrganisationLabelImpl;

  factory OrganisationLabel.fromJson(Map<String, dynamic> jsonSerialization) {
    return OrganisationLabel(
      alliance: _isc.BoolJsonExtension.fromJson(jsonSerialization['alliance']),
      subject: jsonSerialization['subject'] as String,
      name: jsonSerialization['name'] as String,
      ticker: jsonSerialization['ticker'] as String,
    );
  }

  bool alliance;

  String subject;

  String name;

  String ticker;

  /// Returns a shallow copy of this [OrganisationLabel]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  OrganisationLabel copyWith({
    bool? alliance,
    String? subject,
    String? name,
    String? ticker,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'OrganisationLabel',
      'alliance': alliance,
      'subject': subject,
      'name': name,
      'ticker': ticker,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'OrganisationLabel',
      'alliance': alliance,
      'subject': subject,
      'name': name,
      'ticker': ticker,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _OrganisationLabelImpl extends OrganisationLabel {
  _OrganisationLabelImpl({
    required bool alliance,
    required String subject,
    required String name,
    required String ticker,
  }) : super._(
         alliance: alliance,
         subject: subject,
         name: name,
         ticker: ticker,
       );

  /// Returns a shallow copy of this [OrganisationLabel]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  OrganisationLabel copyWith({
    bool? alliance,
    String? subject,
    String? name,
    String? ticker,
  }) {
    return OrganisationLabel(
      alliance: alliance ?? this.alliance,
      subject: subject ?? this.subject,
      name: name ?? this.name,
      ticker: ticker ?? this.ticker,
    );
  }
}
