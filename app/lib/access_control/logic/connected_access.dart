import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaname_client/kaname_client.dart';

import '../../esi_sso/data/session_credential.dart';
import '../../esi_sso/logic/account.dart';
import '../../esi_sso/logic/session_platform.dart';
import '../../server/data/secure_for_admin.dart';
import '../../server/data/server_address.dart';
import '../../server/logic/server_status.dart';
import '../data/access_client.dart';
import '../data/access_read.dart';
import 'access_visibility.dart';

/// Capability checked for manual static-data actions and settings writes.
const staticDataAdminPermission = 'static-data.admin';

/// Capability checked independently for the ESI route totals.
const esiRouteTotalsPermission = 'esi.call-log.totals';

/// Capability for reading and changing the sharing policy.
const sharingPolicyPermission = 'sharing-policy.manage';

/// The ordinary rights this app knows, in the order it lists them.
///
/// A right that only the server knows stays hidden, and one that the server
/// doesn't offer gets no box.
enum GroupRight {
  /// Changing what members are asked to share.
  sharingPolicy(sharingPolicyPermission),

  /// Updating static data.
  staticData(staticDataAdminPermission);

  const GroupRight(this.id);

  /// The server's capability id.
  final String id;

  /// The known rights among [ids].
  static List<GroupRight> among(Iterable<String> ids) => [
    for (final right in values)
      if (ids.contains(right.id)) right,
  ];
}

/// Capability for editing groups and appointing access administrators.
const accessAdminPermission = 'access.admin';

/// A client bound to the exact current session, not a way to obtain authority.
final connectedAccessClientProvider = Provider<AccessClient?>((ref) {
  final viewer = ref.watch(connectedAccountSessionProvider);
  if (ref.watch(serverTargetProvider) case ConfiguredServer(:final uri)
      when viewer != null) {
    if ((isSecureForAdmin(uri), viewer.credentialFor(uri)) case (
      true,
      final SessionCredential credential,
    )) {
      final client = AccessClient(
        uri,
        credential,
        factory: ref.watch(kanameClientFactoryProvider),
      );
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

/// Which Corp pages one set of confirmed rights opens.
typedef CorpPages = ({bool groups, bool policy});

/// No Corp page at all.
const noCorpPages = (groups: false, policy: false);

/// The Corp pages that [summary] opens.
CorpPages corpPagesOf(AccessSummary summary) => (
  groups: summary.managesGroups,
  policy: summary.capabilityIds.contains(sharingPolicyPermission),
);

/// No secure, signed-in connection is available.
final class AccessDisconnected extends ConnectedAccessState {
  const AccessDisconnected._();
}

/// Access is unconfirmed. Prior labels for the same viewer are not grants.
final class AccessLoading extends ConnectedAccessState {
  const AccessLoading._([
    this.previousCapabilityIds,
    this.previousCorp = noCorpPages,
    this.lost = false,
  ]);

  /// Keeps navigation labels, never commands, during a same-session check.
  final CorpPages previousCorp;

  /// Capabilities used only to preserve Admin labels during a recheck.
  final List<String>? previousCapabilityIds;

  /// The server confirmed that no Corp right is left, or it has just refused
  /// the sharing policy. What was unsaved under that right goes.
  final bool lost;
}

/// The connected server could not confirm access, including on older servers.
final class AccessUnavailable extends ConnectedAccessState {
  const AccessUnavailable._({this.refused = false});

  /// The server refused this viewer's operation, rather than timing out.
  final bool refused;
}

/// Display-only confirmation, never a row or a reusable assignment reference.
typedef SelfRemoval = ({String group, GroupRole role, String? name});

/// Completes a submitted command against the newly authorized page, never
/// against its discarded notifier. This must not issue another write.
typedef CorpCompletion = void Function(Ref page, AccessMutation result);

/// Only the submitted operation survives an unavailable post-write summary.
typedef InterruptedChange = ({
  bool admin,
  GroupRole? role,
  bool archived,
  AccessMutation result,
  CorpCompletion complete,
});

/// Identity (not value equality) is the fence for one set of protected replies.
final class AccessReady extends ConnectedAccessState {
  /// Holds the confirmed result of one exact-session read.
  const AccessReady(
    this.summary, {
    this.refusedGroup,
    this.selectedName,
    this.archivedName,
    this.removed,
  }) : _original = null;

  AccessReady._sameRole(this.summary, AccessReady from)
    : _original = from.corpProof,
      removed = null,
      selectedName = from.selectedName,
      archivedName = null,
      refusedGroup = null;

  final AccessReady? _original;

  /// Retain the Corp visit across unrelated changes to ordinary rights.
  /// Only Corp may use this identity. Other areas check the new summary.
  AccessReady get corpProof => _original ?? this;

  /// A confirmed self-removal on the same visit and with the same role.
  final SelfRemoval? removed;

  /// Present only on the first authorized read after a click in this list.
  final String? selectedName;

  /// One-shot confirmation for a return to the same admin's group index.
  final String? archivedName;

  /// A confirmed delegate may still be unable to open this one group.
  final String? refusedGroup;

  /// Grants and management rights returned by the connected server.
  final AccessSummary summary;
}

/// One presentation authority shared by Corp, static data and ESI.
final connectedAccessProvider =
    NotifierProvider<ConnectedAccess, ConnectedAccessState>(
      ConnectedAccess.new,
    );

/// The Corp pages to list: the confirmed ones, or the earlier ones while the
/// same viewer's access is checked again. A listed page is not an admission.
final corpPagesProvider = Provider<CorpPages>(
  (ref) => switch (ref.watch(connectedAccessProvider)) {
    AccessReady(:final summary) => corpPagesOf(summary),
    AccessLoading(:final previousCorp) => previousCorp,
    AccessDisconnected() || AccessUnavailable() => noCorpPages,
  },
);

/// Lists Groups and access.
final groupsPageListedProvider = Provider<bool>(
  (ref) => ref.watch(corpPagesProvider).groups,
);

/// Lists Sharing policy.
final policyPageListedProvider = Provider<bool>(
  (ref) => ref.watch(corpPagesProvider).policy,
);

/// One clock for access deadlines and retries.
final accessSummaryRetryTimerProvider =
    Provider<Timer Function(Duration, void Function())>((ref) => Timer.new);

/// Delay before retrying an access summary refused by the ingress as busy.
final accessSummaryRetryDelayProvider = Provider<Duration Function()>((ref) {
  final random = Random();
  return () => Duration(milliseconds: 1000 + random.nextInt(2001));
});

/// Isolated access read using the shared admission and deadline policy.
AccessRead<T> accessRead<T>(Ref ref, AccessClient client) => AccessRead(
  client,
  ref.read(accessSummaryRetryTimerProvider),
  ref.read(accessSummaryRetryDelayProvider),
);

/// Refreshes and invalidates the live access snapshot without signing out.
final class ConnectedAccess extends Notifier<ConnectedAccessState> {
  int _read = 0;
  int? _summaryGeneration;
  AccessRead<AccessSummary>? _pending;
  String? _refusedGroup;
  bool? _refusedAdmin;
  bool _refusedPolicy = false;
  (String, String, bool)? _opening;
  String? _archived;
  InterruptedChange? _interrupted;
  ({
    SelfRemoval receipt,
    String origin,
    SessionCredential credential,
    String account,
    bool admin,
  })?
  _removed;
  bool _requested = false;

  @override
  ConnectedAccessState build() {
    final client = ref.watch(connectedAccessClientProvider);
    final viewer = ref.watch(connectedAccountSessionProvider);
    // The viewer reload can rebuild this notifier even for the same session.
    if (viewer == null ||
        _removed?.origin != viewer.origin ||
        _removed?.credential != viewer.credential ||
        _removed?.account != viewer.pilot.memberId) {
      _removed = null;
    }
    final generation = ++_read;
    _summaryGeneration = null;
    _requested = false;
    _refusedGroup = null;
    _refusedAdmin = null;
    _refusedPolicy = false;
    _opening = null;
    _archived = null;
    _interrupted = null;
    ref.onDispose(() => _pending?.cancel());
    if (client == null || viewer == null) return const AccessDisconnected._();
    ref.listen(connectedAccessVisibilityProvider, (before, path) {
      _interrupted = null;
      _removed = null;
      if (path != corpPath ||
          before == null ||
          !before.startsWith('$corpPath?group=')) {
        _archived = null;
      }
      if (before != corpPath || path != '$corpPath?group=${_opening?.$1}') {
        _opening = null;
      }
      if (path == null) {
        _invalidate();
        _requested = false;
        _loading();
      } else if (before == null ||
          (isAccessDestination(path) &&
              !(before == adminLandingPath &&
                  path.startsWith('/admin/') &&
                  state is AccessReady))) {
        unawaited(_requestRead());
      }
    });
    if (ref.read(connectedAccessVisibilityProvider) != null) {
      scheduleMicrotask(() {
        if (ref.mounted && _read == generation) unawaited(refresh());
      });
    }
    return const AccessLoading._();
  }

  /// Discards the old grants and rechecks the exact viewer.
  ///
  /// Repeated presses share an ongoing check. A new protected visit, unlike a
  /// repeat press, supersedes earlier evidence.
  Future<void> refresh() {
    if (_requested || _summaryGeneration != null) return Future.value();
    return _requestRead();
  }

  /// Updates the frame without dropping the pending result of the same role.
  void updateCorpRights(AccessSummary summary) {
    state = AccessReady._sameRole(summary, state as AccessReady);
  }

  /// Discards evidence contradicted by a protected read for this viewer only.
  ///
  /// The next explicit or foreground check may confirm access again.
  void refuseRead(
    AccessReady issuedUnder, {
    SessionRefusal? refusal,
    InterruptedChange? interrupted,
  }) {
    if (!identical(state, issuedUnder)) return;
    _interrupted = interrupted;
    final viewer = ref.read(connectedAccountSessionProvider);
    _invalidate();
    _requested = false;
    state = const AccessUnavailable._();
    if (refusal == SessionRefusal.checkSession && viewer != null) {
      unawaited(ref.read(accountProvider.notifier).checkSession(viewer));
    }
  }

  /// Archives have no remaining group to open. All other results must wait
  /// for the selected group or index to confirm the caller's role again.
  InterruptedChange? resumeCorp(Ref page, {required bool archived}) {
    final held = _interrupted;
    if (held == null || held.archived != archived) return null;
    _interrupted = null;
    held.complete(page, held.result);
    return held;
  }

  /// Carry a label only through the immediately following detail navigation.
  void opening(AccessReady from, AccessGroup group) {
    if (identical(state, from)) {
      _opening = (group.id, group.label, from.allows(accessAdminPermission));
    }
  }

  /// Retain the acknowledged name only for the next authorized list visit.
  void archived(AccessReady from, String name) {
    if (state case AccessReady(:final corpProof)
        when identical(corpProof, from)) {
      _archived = name;
    }
  }

  /// No protected controls between a self-removal and the new standing.
  Future<void> afterSelfRemoval(AccessReady from, SelfRemoval receipt) async {
    if (!identical(state, from)) return;
    final viewer = ref.read(connectedAccountSessionProvider)!;
    _removed = (
      receipt: receipt,
      origin: viewer.origin,
      credential: viewer.credential,
      account: from.summary.accountId!,
      admin: from.allows(accessAdminPermission),
    );
    _invalidate();
    _loading();
    final generation = _read;
    final known = await ref
        .read(accountProvider.notifier)
        .reloadViewer(checkingAccess: true);
    if (!ref.mounted || _read != generation) return;
    if (!known) {
      _removed = null;
      state = const AccessUnavailable._();
      return;
    }
    await refresh();
  }

  /// A delegate may have lost just this group, or the whole area.
  void recheckGroup(AccessReady issuedUnder, String? group) {
    if (identical(state, issuedUnder)) {
      _interrupted = null;
      unawaited(
        _requestRead(
          refusedGroup: group,
          refusedAdmin: group == null
              ? issuedUnder.allows(accessAdminPermission)
              : null,
        ),
      );
    }
  }

  /// The server refused the sharing policy to a viewer it had confirmed.
  void recheckPolicy(AccessReady issuedUnder) {
    if (!identical(state, issuedUnder)) return;
    _interrupted = null;
    unawaited(_requestRead(refusedPolicy: true));
  }

  Future<void> _requestRead({
    String? refusedGroup,
    bool? refusedAdmin,
    bool refusedPolicy = false,
  }) {
    if (ref.read(connectedAccessClientProvider) == null) return Future.value();
    _invalidate();
    _refusedPolicy = refusedPolicy;
    _refusedGroup = refusedGroup;
    _refusedAdmin = refusedAdmin;
    _requested = true;
    _loading(lost: refusedPolicy);
    return _drain();
  }

  void _loading({bool lost = false}) {
    final previous = switch (state) {
      AccessReady(:final summary) => summary.capabilityIds,
      AccessLoading(:final previousCapabilityIds) => previousCapabilityIds,
      _ => null,
    };
    final corp = switch (state) {
      AccessReady(:final summary) => corpPagesOf(summary),
      AccessLoading(:final previousCorp) => previousCorp,
      _ => noCorpPages,
    };
    state = AccessLoading._(previous, corp, lost);
  }

  bool get _onCorp => switch (ref.read(connectedAccessVisibilityProvider)) {
    final path? => isCorpDestination(path),
    null => false,
  };

  void _invalidate() {
    ++_read;
    // Admin and Settings serialize re-entry behind a pending summary.
    // A Corp target change starts a fresh budget, never a queued selection.
    if (_pending?.retryScheduled == true || _onCorp) {
      _pending?.cancel();
    }
  }

  Future<void> _drain() async {
    if (!_requested || _summaryGeneration != null) return;
    final client = ref.read(connectedAccessClientProvider);
    final viewer = ref.read(connectedAccountSessionProvider);
    if (client == null || viewer == null) return;
    _requested = false;
    final generation = _summaryGeneration = _read;
    AccessSummary? result;
    var checkSession = false;
    var refused = false;
    final read = _pending = accessRead<AccessSummary>(ref, client);
    try {
      result = await read.run((api) => api.summary());
    } on ServerpodClientHttpException catch (error) {
      final refusal = sessionRefusalOf(error.statusCode);
      checkSession = refusal == SessionRefusal.checkSession;
      refused = refusal != null;
    }
    if (identical(_pending, read)) _pending = null;
    if (!ref.mounted ||
        _summaryGeneration != generation ||
        !identical(ref.read(connectedAccessClientProvider), client)) {
      return;
    }
    _summaryGeneration = null;
    if (_read != generation) {
      await _drain();
      return;
    }
    if (checkSession) {
      unawaited(ref.read(accountProvider.notifier).checkSession(viewer));
    }
    final account = viewer.pilot.memberId;
    if (refused ||
        result != null &&
            result.status != AccessStatus.busy &&
            result.status != AccessStatus.unavailable &&
            (result.status != AccessStatus.ok ||
                result.accountId != account ||
                result.groupProtocol != 1 ||
                !result.managesGroups ||
                _interrupted?.admin !=
                    result.capabilityIds.contains(accessAdminPermission))) {
      _interrupted = null;
    }
    if ((state, result)
        case (
          AccessLoading(:final previousCapabilityIds, :final previousCorp),
          final reply?,
        )
        when previousCorp != noCorpPages &&
            reply.status == AccessStatus.ok &&
            reply.accountId == account &&
            corpPagesOf(reply) == noCorpPages &&
            _onCorp) {
      // Said at once: the account may answer late, or not at all.
      state = AccessLoading._(previousCapabilityIds, previousCorp, true);
      final known = await ref
          .read(accountProvider.notifier)
          .reloadViewer(checkingAccess: true);
      if (!ref.mounted ||
          generation != _read ||
          !identical(ref.read(connectedAccessClientProvider), client)) {
        return;
      }
      if (!known) {
        state = const AccessUnavailable._();
        return;
      }
    }
    final opening = _opening;
    _opening = null;
    final archived = _archived;
    _archived = null;
    final removed = _removed;
    _removed = null;
    state = switch (result) {
      // The summary still claims the refused role. Don't retry a protected
      // read in a loop or show stale controls. A manual check starts fresh.
      final reply?
          when reply.managesGroups &&
              _refusedAdmin ==
                  reply.capabilityIds.contains(accessAdminPermission) =>
        const AccessUnavailable._(),
      final reply? when _refusedPolicy && corpPagesOf(reply).policy =>
        const AccessUnavailable._(),
      final reply?
          when reply.status == AccessStatus.ok && reply.accountId == account =>
        AccessReady(
          reply,
          refusedGroup: _refusedGroup,
          removed:
              removed != null &&
                  reply.managesGroups &&
                  reply.groupProtocol == 1 &&
                  removed.admin ==
                      reply.capabilityIds.contains(accessAdminPermission) &&
                  ref.read(connectedAccessVisibilityProvider) ==
                      '$corpPath?group=${removed.receipt.group}'
              ? removed.receipt
              : null,
          archivedName: reply.capabilityIds.contains(accessAdminPermission)
              ? archived
              : null,
          selectedName:
              opening != null &&
                  reply.managesGroups &&
                  reply.groupProtocol == 1 &&
                  opening.$3 ==
                      reply.capabilityIds.contains(accessAdminPermission)
              ? opening.$2
              : null,
        ),
      _ => const AccessUnavailable._(),
    };
  }

  /// Clears only the generation that received a server-side refusal.
  void refuse(AccessReady snapshot) {
    if (!identical(state, snapshot)) return;
    _invalidate();
    _requested = false;
    state = const AccessUnavailable._(refused: true);
  }
}
