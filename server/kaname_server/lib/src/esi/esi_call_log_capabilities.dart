import '../access_control/capability_catalogue.dart';

/// Authority to read released route totals, not another account's receipts.
const esiRouteTotalsCapability = Capability(
  'esi.call-log.totals',
  CapabilityKind.administrator,
  protectedGroupGrant: true,
);
