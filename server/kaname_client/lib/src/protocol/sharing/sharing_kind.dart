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

/// A kind of member data that a sharing policy may share.
///
/// Each value names one shareable data class of the privacy module.
enum SharingKind implements _isc.SerializableModel {
  charactersAndAlts,
  corporationAndAlliance,
  memberStateAndGroups,
  esiRequestHistory,
  skills;

  static SharingKind fromJson(String name) {
    switch (name) {
      case 'charactersAndAlts':
        return SharingKind.charactersAndAlts;
      case 'corporationAndAlliance':
        return SharingKind.corporationAndAlliance;
      case 'memberStateAndGroups':
        return SharingKind.memberStateAndGroups;
      case 'esiRequestHistory':
        return SharingKind.esiRequestHistory;
      case 'skills':
        return SharingKind.skills;
      default:
        throw ArgumentError(
          'Value "$name" cannot be converted to "SharingKind"',
        );
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
