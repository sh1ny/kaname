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

/// Outcome of an access read or requested-state edit.
enum AccessStatus implements _isc.SerializableModel {
  ok,
  denied,
  unavailable,
  busy,
  invalid,
  notFound,
  lastAdministrator,
  notConfirmed;

  static AccessStatus fromJson(String name) {
    switch (name) {
      case 'ok':
        return AccessStatus.ok;
      case 'denied':
        return AccessStatus.denied;
      case 'unavailable':
        return AccessStatus.unavailable;
      case 'busy':
        return AccessStatus.busy;
      case 'invalid':
        return AccessStatus.invalid;
      case 'notFound':
        return AccessStatus.notFound;
      case 'lastAdministrator':
        return AccessStatus.lastAdministrator;
      case 'notConfirmed':
        return AccessStatus.notConfirmed;
      default:
        throw ArgumentError(
          'Value "$name" cannot be converted to "AccessStatus"',
        );
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
