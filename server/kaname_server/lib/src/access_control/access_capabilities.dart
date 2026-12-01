import 'capability_catalogue.dart';

/// Authority to change access policy and administer the protected group.
const accessAdminCapability = Capability(
  'access.admin',
  CapabilityKind.administrator,
  protectedGroupGrant: true,
);

/// Authority to read and change the membership of a particular ordinary group.
const groupMembershipCapability = Capability(
  'access.group.membership',
  CapabilityKind.membership,
  protectedGroupGrant: true,
);

/// Permanent protected group key; the unique row records the one-time claim.
const administratorsGroupKey = 'administrators';
