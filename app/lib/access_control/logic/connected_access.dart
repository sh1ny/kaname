import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaname_client/kaname_client.dart';

import '../../esi_sso/logic/account.dart';
import '../../server/data/secure_for_admin.dart';
import '../../server/data/server_address.dart';
import '../../server/logic/server_status.dart';
import '../data/access_client.dart';
import 'access_visibility.dart';

/// Capability checked for manual static-data actions and settings writes.
const staticDataAdminPermission = 'static-data.admin';

/// Capability checked independently for the ESI route totals.
const esiRouteTotalsPermission = 'esi.call-log.totals';

/// Capability for editing groups and appointing access administrators.
const accessAdminPermission = 'access.admin';

/// A client bound to the exact current session, not a way to obtain authority.
final connectedAccessClientProvider = Provider<AccessClient?>((ref) {
  final viewer = ref.watch(connectedAccountSessionProvider);
  if (ref.watch(serverTargetProvider) case ConfiguredServer(:final uri)
      when viewer != null) {
    if ((isSecureForAdmin(uri), viewer.bearerFor(uri)) case (
      true,
      final String bearer,
    )) {
      final client = AccessClient(uri, bearer);
      ref.onDispose(client.close);
      return client;
    }
  }
  return null;
});

/// Presentation grants for this exact connection. Every server action rechecks.
sealed class ConnectedAccessState {
  const ConnectedAccessState();

  /// Whether this confirmed snapshot can display the privileged controls.
  bool allows(String id) => switch (this) {
    AccessReady(:final summary) => summary.capabilityIds.contains(id),
    _ => false,
  };
}

/// No secure, signed-in connection is available.
final class AccessDisconnected extends ConnectedAccessState {
  const AccessDisconnected._();
}

/// An old snapshot must not be used while the replacement is loading.
final class AccessLoading extends ConnectedAccessState {
  const AccessLoading._();
}

/// The connected server could not confirm access, including on older servers.
final class AccessUnavailable extends ConnectedAccessState {
  const AccessUnavailable._();
}

/// Identity (not value equality) is the fence for one set of protected replies.
final class AccessReady extends ConnectedAccessState {
  /// Holds the confirmed result of one exact-session read.
  const AccessReady(this.summary, {this.afterWrite});

  /// Grants and management rights returned by the connected server.
  final AccessSummary summary;

  /// Outcome to report after an access-changing write forces a new snapshot.
  final AccessStatus? afterWrite;
}

/// One presentation authority shared by group settings, static data and ESI.
final connectedAccessProvider =
    NotifierProvider<ConnectedAccess, ConnectedAccessState>(
      ConnectedAccess.new,
    );

/// Refreshes and invalidates the live access snapshot without signing out.
final class ConnectedAccess extends Notifier<ConnectedAccessState> {
  int _read = 0;

  @override
  ConnectedAccessState build() {
    final client = ref.watch(connectedAccessClientProvider);
    final viewer = ref.watch(connectedAccountSessionProvider);
    final generation = ++_read;
    if (client == null || viewer == null) return const AccessDisconnected._();
    ref.listen(connectedAccessVisibilityProvider, (_, path) {
      if (path != null) unawaited(refresh());
      if (path == null) {
        ++_read;
        state = const AccessLoading._();
      }
    });
    if (ref.read(connectedAccessVisibilityProvider) != null) {
      unawaited(
        Future.microtask(() async {
          if (ref.mounted && _read == generation) await refresh();
        }),
      );
    }
    return const AccessLoading._();
  }

  /// Rechecks the same bearer and immediately discards the old grants.
  Future<void> refresh({AccessStatus? afterWrite}) async {
    final client = ref.read(connectedAccessClientProvider);
    final account = ref.read(connectedAccountSessionProvider)?.pilot.memberId;
    if (client == null || account == null) return;
    final generation = ++_read;
    state = const AccessLoading._();
    AccessSummary? result;
    try {
      result = await client.summary();
    } on Object {
      // An older server and a temporarily unavailable one both deny controls.
    }
    if (!ref.mounted ||
        _read != generation ||
        !identical(ref.read(connectedAccessClientProvider), client)) {
      return;
    }
    state = switch (result) {
      final reply?
          when reply.status == AccessStatus.ok && reply.accountId == account =>
        AccessReady(reply, afterWrite: afterWrite),
      _ => const AccessUnavailable._(),
    };
  }

  /// Clears only the generation that received a server-side refusal.
  void refuse(AccessReady snapshot) {
    if (!identical(state, snapshot)) return;
    ++_read;
    state = const AccessUnavailable._();
  }
}
