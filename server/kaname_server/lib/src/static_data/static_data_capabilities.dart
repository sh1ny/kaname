import '../access_control/capability_catalogue.dart';

/// Authority to request an operator update, rollback or auto-update change.
const staticDataAdminCapability = Capability(
  'static-data.admin',
  CapabilityKind.ordinary,
  protectedGroupGrant: true,
);
