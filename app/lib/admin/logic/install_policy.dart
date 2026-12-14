import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaname_client/kaname_client.dart';

import '../../access_control/logic/access_visibility.dart';
import '../../access_control/logic/connected_access.dart';
import '../../server/logic/server_status.dart';
import '../../static_data/data/rpc_call.dart';
import '../admin_paths.dart';
import 'install_access.dart';

/// The two independent installed-policy reads.
NotifierProvider<InstallPolicy, InstallPolicyView> installPolicyProvider(
  InstallPolicyKind kind,
) => switch (kind) {
  InstallPolicyKind.tree => _treeProvider,
  InstallPolicyKind.rules => _rulesProvider,
};

final _treeProvider =
    NotifierProvider.autoDispose<InstallPolicy, InstallPolicyView>(
      () => InstallPolicy(InstallPolicyKind.tree),
    );
final _rulesProvider =
    NotifierProvider.autoDispose<InstallPolicy, InstallPolicyView>(
      () => InstallPolicy(InstallPolicyKind.rules),
    );

/// Which explicit read is in progress or needs another try.
enum PolicyRead { first, more, names }

/// One loaded slice and the exact cursor used to read it.
final class InstallPolicySlice {
  InstallPolicySlice._(this.after, this.page);

  /// The original page start, null for the first slice.
  final String? after;

  /// Only the configured selectors from this slice.
  final InstalledPolicyPage page;

  /// Whether this slice can benefit from Refresh names.
  late final bool hasPendingNames = page.rows.any(
    (row) => row.nameState == InstallNameState.pending,
  );
}

/// Only completed slices from one visit and one installed configuration.
final class InstallPolicyView {
  const InstallPolicyView._({
    this.slices = const [],
    this.pending,
    this.failed,
    this.restarted = false,
  });

  /// All loaded slices, in the order received, never mutated in place.
  final List<InstallPolicySlice> slices;

  /// The current read, if the view is waiting for one.
  final PolicyRead? pending;

  /// The read that can be retried without losing any accepted slice.
  final PolicyRead? failed;

  /// The server restarted during this visit and the list began again.
  final bool restarted;

  /// The confirmed policy shape and root for the current list.
  InstalledPolicyPage? get first => slices.firstOrNull?.page;

  /// The server has more configured rows, even if a read failed.
  bool get hasMore => slices.lastOrNull?.page.next != null;

  /// Whether a displayed row is still awaiting a label.
  bool get hasPendingNames => slices.any((slice) => slice.hasPendingNames);

  /// Iterates loaded rows in precedence and configuration order.
  Iterable<InstalledPolicyRow> get rows => slices.expand((s) => s.page.rows);
}

/// Pages and refreshes one live policy view without querying unseen subjects.
final class InstallPolicy extends Notifier<InstallPolicyView> {
  /// Binds the notifier to one of the two Admin destinations.
  InstallPolicy(this._kind);

  final InstallPolicyKind _kind;
  Object? _request;

  String get _path => switch (_kind) {
    InstallPolicyKind.tree => organisationTreePath,
    InstallPolicyKind.rules => memberStateRulesPath,
  };

  @override
  InstallPolicyView build() {
    _request = null;
    final current = ref.watch(
      connectedAccessVisibilityProvider.select((path) => path == _path),
    );
    final access = current ? ref.watch(installAccessProvider) : null;
    if (access != null) {
      scheduleMicrotask(() {
        if (_isCurrent(access)) unawaited(_run(PolicyRead.first));
      });
    }
    return const InstallPolicyView._(pending: PolicyRead.first);
  }

  /// Fetches the next slice without clearing the current list.
  Future<void> showMore() => _run(PolicyRead.more);

  /// Refreshes the names of only slices that have pending rows.
  Future<void> refreshNames() => _run(PolicyRead.names);

  /// Repeats only the failed read, with a fresh server admission.
  Future<void> tryAgain() async {
    if (state.failed case final action?) await _run(action);
  }

  bool _isCurrent(InstallAccess access) =>
      ref.mounted &&
      ref.read(connectedAccessVisibilityProvider) == _path &&
      ref.read(installAccessProvider) == access;

  bool _owns(InstallAccess access, Object request) =>
      identical(_request, request) && _isCurrent(access);

  Future<void> _run(PolicyRead action) async {
    final access = ref.read(installAccessProvider);
    if (_request != null || access == null || !_isCurrent(access)) return;
    final existing = state;
    if (action == PolicyRead.more && !existing.hasMore ||
        action == PolicyRead.names && !existing.hasPendingNames) {
      return;
    }
    final request = _request = Object();
    final loaded = existing.slices;
    state = InstallPolicyView._(
      slices: loaded,
      pending: action,
      failed: existing.failed,
      restarted: existing.restarted,
    );
    try {
      if (action == PolicyRead.names) {
        final updates = <int, InstallPolicySlice>{};
        for (var index = 0; index < loaded.length; index++) {
          final slice = loaded[index];
          if (!slice.hasPendingNames) continue;
          final result = await _read(access, request, slice.after);
          if (!_owns(access, request)) return;
          if (_differentBoot(result, existing.first!.boot!)) {
            await _restart(
              access,
              request,
              first: slice.after == null ? result : null,
            );
            return;
          }
          if (!_usable(result)) {
            state = InstallPolicyView._(slices: loaded, failed: action);
            return;
          }
          updates[index] = InstallPolicySlice._(slice.after, result!);
        }
        state = InstallPolicyView._(
          slices: [
            for (var index = 0; index < loaded.length; index++)
              updates[index] ?? loaded[index],
          ],
        );
        return;
      }
      final after = action == PolicyRead.more ? loaded.last.page.next : null;
      final result = await _read(access, request, after);
      if (!_owns(access, request)) return;
      if (after != null && _differentBoot(result, existing.first!.boot!)) {
        await _restart(access, request);
      } else if (_usable(result)) {
        state = InstallPolicyView._(
          slices: [...loaded, InstallPolicySlice._(after, result!)],
        );
      } else {
        state = InstallPolicyView._(
          slices: loaded,
          failed: action,
          restarted: existing.restarted,
        );
      }
    } finally {
      if (identical(_request, request)) _request = null;
    }
  }

  static bool _usable(InstalledPolicyPage? page) =>
      page != null &&
      page.status == AccessStatus.ok &&
      page.boot != null &&
      page.tree != null;

  static bool _differentBoot(InstalledPolicyPage? page, String boot) =>
      page?.status == AccessStatus.notFound ||
      _usable(page) && page!.boot != boot;

  Future<void> _restart(
    InstallAccess access,
    Object request, {
    InstalledPolicyPage? first,
  }) async {
    state = const InstallPolicyView._(
      pending: PolicyRead.first,
      restarted: true,
    );
    final reply = _usable(first) ? first : await _read(access, request, null);
    if (!_owns(access, request)) return;
    state = _usable(reply)
        ? InstallPolicyView._(
            slices: [InstallPolicySlice._(null, reply!)],
            restarted: true,
          )
        : const InstallPolicyView._(failed: PolicyRead.first, restarted: true);
  }

  Future<InstalledPolicyPage?> _read(
    InstallAccess access,
    Object request,
    String? after,
  ) async {
    final result = await startRpc(
      () => access.client.installedPolicy(_kind, after),
      answerTimeout: ref.read(serverCheckTimeoutProvider),
    ).answer;
    if (!_owns(access, request)) return null;
    final authority = ref.read(connectedAccessProvider.notifier);
    switch (result) {
      case RpcAnswered(
        value: InstalledPolicyPage(
          status: AccessStatus.denied || AccessStatus.unavailable,
        ),
      ):
        authority.refuseRead(access.grant);
        return null;
      case RpcAnswered(:final value):
        return value;
      case RpcUnanswered(:final refusal?):
        authority.refuseRead(access.grant, refusal: refusal);
        return null;
      case RpcUnanswered():
        return null;
    }
  }
}
