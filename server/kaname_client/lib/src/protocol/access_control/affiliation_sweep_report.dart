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

import '../access_control/access_status.dart' as _ik7kta6b;
import '../access_control/affiliation_sweep_phase.dart' as _i1d9zwqn;

/// An authorized aggregate of one full sweep, without character data.
abstract class AffiliationSweepReport
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  AffiliationSweepReport._({
    required this.status,
    this.phase,
    this.startedAt,
    this.finishedAt,
  });

  factory AffiliationSweepReport({
    required _ik7kta6b.AccessStatus status,
    _i1d9zwqn.AffiliationSweepPhase? phase,
    DateTime? startedAt,
    DateTime? finishedAt,
  }) = _AffiliationSweepReportImpl;

  factory AffiliationSweepReport.fromJson(
    Map<String, dynamic> jsonSerialization,
  ) {
    return AffiliationSweepReport(
      status: _ik7kta6b.AccessStatus.fromJson(
        (jsonSerialization['status'] as String),
      ),
      phase: jsonSerialization['phase'] == null
          ? null
          : _i1d9zwqn.AffiliationSweepPhase.fromJson(
              (jsonSerialization['phase'] as String),
            ),
      startedAt: jsonSerialization['startedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['startedAt']),
      finishedAt: jsonSerialization['finishedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(
              jsonSerialization['finishedAt'],
            ),
    );
  }

  _ik7kta6b.AccessStatus status;

  _i1d9zwqn.AffiliationSweepPhase? phase;

  DateTime? startedAt;

  DateTime? finishedAt;

  /// Returns a shallow copy of this [AffiliationSweepReport]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  AffiliationSweepReport copyWith({
    _ik7kta6b.AccessStatus? status,
    _i1d9zwqn.AffiliationSweepPhase? phase,
    DateTime? startedAt = const _isc.$UndefinedDateTime(),
    DateTime? finishedAt = const _isc.$UndefinedDateTime(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'AffiliationSweepReport',
      'status': status.toJson(),
      if (phase != null) 'phase': phase?.toJson(),
      if (startedAt != null) 'startedAt': startedAt?.toJson(),
      if (finishedAt != null) 'finishedAt': finishedAt?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'AffiliationSweepReport',
      'status': status.toJson(),
      if (phase != null) 'phase': phase?.toJson(),
      if (startedAt != null) 'startedAt': startedAt?.toJson(),
      if (finishedAt != null) 'finishedAt': finishedAt?.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _AffiliationSweepReportImpl extends AffiliationSweepReport {
  _AffiliationSweepReportImpl({
    required _ik7kta6b.AccessStatus status,
    _i1d9zwqn.AffiliationSweepPhase? phase,
    DateTime? startedAt,
    DateTime? finishedAt,
  }) : super._(
         status: status,
         phase: phase,
         startedAt: startedAt,
         finishedAt: finishedAt,
       );

  /// Returns a shallow copy of this [AffiliationSweepReport]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  AffiliationSweepReport copyWith({
    _ik7kta6b.AccessStatus? status,
    Object? phase = _Undefined,
    DateTime? startedAt = const _isc.$UndefinedDateTime(),
    DateTime? finishedAt = const _isc.$UndefinedDateTime(),
  }) {
    return AffiliationSweepReport(
      status: status ?? this.status,
      phase: phase is _i1d9zwqn.AffiliationSweepPhase? ? phase : this.phase,
      startedAt: startedAt is _isc.UndefinedSentinel
          ? this.startedAt
          : startedAt,
      finishedAt: finishedAt is _isc.UndefinedSentinel
          ? this.finishedAt
          : finishedAt,
    );
  }
}
