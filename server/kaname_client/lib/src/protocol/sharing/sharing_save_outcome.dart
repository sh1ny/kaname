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

/// What a save of the sharing policy came to.
enum SharingSaveOutcome implements _isc.SerializableModel {
  /// The content sent is the current version.
  saved,

  /// Another version is in use; nothing was saved.
  changed,

  /// A chosen group isn't active; nothing was saved.
  refused,

  /// The content breaks a rule of the policy; nothing was saved.
  invalid,

  /// Nothing was saved this time.
  unavailable,

  /// The save may or may not have happened.
  unconfirmed,

  /// The person may not manage the policy.
  denied;

  static SharingSaveOutcome fromJson(String name) {
    switch (name) {
      case 'saved':
        return SharingSaveOutcome.saved;
      case 'changed':
        return SharingSaveOutcome.changed;
      case 'refused':
        return SharingSaveOutcome.refused;
      case 'invalid':
        return SharingSaveOutcome.invalid;
      case 'unavailable':
        return SharingSaveOutcome.unavailable;
      case 'unconfirmed':
        return SharingSaveOutcome.unconfirmed;
      case 'denied':
        return SharingSaveOutcome.denied;
      default:
        throw ArgumentError(
          'Value "$name" cannot be converted to "SharingSaveOutcome"',
        );
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
