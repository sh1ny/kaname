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

/// Aggregate outcome of the latest accepted full sweep in this boot.
enum AffiliationSweepPhase implements _isc.SerializableModel {
  disabled,
  notYetRun,
  running,
  completed,
  completedWithIssues,
  failed,
  interrupted;

  static AffiliationSweepPhase fromJson(String name) {
    switch (name) {
      case 'disabled':
        return AffiliationSweepPhase.disabled;
      case 'notYetRun':
        return AffiliationSweepPhase.notYetRun;
      case 'running':
        return AffiliationSweepPhase.running;
      case 'completed':
        return AffiliationSweepPhase.completed;
      case 'completedWithIssues':
        return AffiliationSweepPhase.completedWithIssues;
      case 'failed':
        return AffiliationSweepPhase.failed;
      case 'interrupted':
        return AffiliationSweepPhase.interrupted;
      default:
        throw ArgumentError(
          'Value "$name" cannot be converted to "AffiliationSweepPhase"',
        );
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
