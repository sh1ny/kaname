import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../access_control/data/access_client.dart';
import '../../access_control/logic/connected_access.dart';

/// A confirmed exact-viewer admission to the install's read-only details.
///
/// Compare the record at dispatch and completion; a new summary or transport
/// makes old replies inapplicable even for the same account.
typedef InstallAccess = ({AccessClient client, AccessReady grant});

/// The current view's right to read install health and policy, if confirmed.
final installAccessProvider = Provider<InstallAccess?>((ref) {
  final grant = ref.watch(connectedAccessProvider);
  final client = ref.watch(connectedAccessClientProvider);
  if (grant case AccessReady(:final summary)
      when client != null &&
          summary.capabilityIds.contains(accessAdminPermission)) {
    return (client: client, grant: grant);
  }
  return null;
});
