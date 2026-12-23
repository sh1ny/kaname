import '../access_control/capability_catalogue.dart';

/// Authority to read and change the organisation's sharing policy.
const sharingPolicyCapability = Capability(
  'sharing-policy.manage',
  CapabilityKind.ordinary,
  protectedGroupGrant: true,
);
