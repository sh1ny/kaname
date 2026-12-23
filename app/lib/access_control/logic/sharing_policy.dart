import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaname_client/kaname_client.dart';

import '../../esi_sso/data/session_credential.dart';
import '../data/access_client.dart';
import 'access_visibility.dart';
import 'connected_access.dart';
import 'sharing_draft.dart';
import 'sharing_rules.dart';

/// The connection and the confirmed right that one visit to the page uses.
typedef PolicyScope = ({AccessClient client, AccessReady access});

/// Present while the page is open and the server has confirmed the right.
final policyScopeProvider = Provider<PolicyScope?>((ref) {
  if (ref.watch(connectedAccessVisibilityProvider) != sharingPolicyPath) {
    return null;
  }
  final client = ref.watch(connectedAccessClientProvider);
  return switch (ref.watch(connectedAccessProvider)) {
    final AccessReady access
        when client != null && access.allows(sharingPolicyPermission) =>
      (client: client, access: access),
    _ => null,
  };
});

/// Reads one part of the policy for [scope].
///
/// Null means that there is no usable answer. A refusal also sends the page
/// back to the access check.
Future<T?> readPolicy<T>(
  Ref ref,
  PolicyScope scope,
  Future<T> Function(EndpointAccessControl) ask,
  AccessStatus Function(T) status,
) async {
  final read = accessRead<T>(ref, scope.client);
  ref.onDispose(read.cancel);
  T? page;
  SessionRefusal? refusal;
  try {
    page = await read.run(ask);
  } on ServerpodClientHttpException catch (error) {
    refusal = sessionRefusalOf(error.statusCode);
  }
  if (!ref.mounted || ref.read(policyScopeProvider) != scope) return null;
  final access = ref.read(connectedAccessProvider.notifier);
  if (refusal != null) {
    access.refuseRead(scope.access, refusal: refusal);
    return null;
  }
  if (page == null) return null;
  switch (status(page)) {
    case AccessStatus.ok:
      return page;
    case AccessStatus.denied:
      access.recheckPolicy(scope.access);
      return null;
    default:
      return null;
  }
}

/// What the page knows about the policy in use.
sealed class SharingPolicyState {
  const SharingPolicyState();
}

/// The policy is on its way.
final class SharingPolicyLoading extends SharingPolicyState {
  /// Creates the state. [again] says that Try again asked for it.
  const SharingPolicyLoading({this.again = false});

  /// Whether an earlier read failed, so the failure stays in place.
  final bool again;
}

/// The policy did not load.
final class SharingPolicyFailed extends SharingPolicyState {
  /// Creates the state.
  const SharingPolicyFailed();
}

/// How the version on the page came to be there, when the page says so.
enum SharingNotice {
  /// The server answered the save.
  saved,

  /// The answer was lost, and Check found the policy in use.
  checked,
}

/// The policy in use.
final class SharingPolicyLoaded extends SharingPolicyState {
  /// Creates the state from one reply.
  const SharingPolicyLoaded({
    required this.current,
    required this.names,
    required this.historyDays,
    this.notice,
  });

  /// The version in use, or null when there is no policy yet.
  final SharingPolicyVersion? current;

  /// The groups that the version names.
  final SharingNames names;

  /// How many days the server keeps EVE request history.
  final int? historyDays;

  /// The word beside the version after a save.
  final SharingNotice? notice;
}

/// The policy in use, read again on every visit.
final sharingPolicyProvider =
    NotifierProvider.autoDispose<SharingPolicy, SharingPolicyState>(
      SharingPolicy.new,
    );

/// Owns the policy that the page shows.
final class SharingPolicy extends Notifier<SharingPolicyState> {
  /// The groups that a refused save named as archived during this visit.
  ///
  /// The page may have read them before that, and no archive is undone.
  final _archived = <String>{};

  @override
  SharingPolicyState build() {
    _archived.clear();
    final scope = ref.watch(policyScopeProvider);
    if (scope == null) return const SharingPolicyLoading();
    ref.listen(sharingDraftProvider, (_, next) {
      switch (next) {
        case SharingSettled(:final current, :final names, :final notice):
          _adopt(current, names, notice);
        // The changes may be dropped from here, and then this version shows.
        case SharingDraft(step: SharingConflict(:final current, :final names)):
          _adopt(current, names);
        case SharingDraft(:final names):
          _archived.addAll([
            for (final group in names.values)
              if (group.archived) group.id,
          ]);
          acknowledge();
        case SharingIdle():
      }
    });
    scheduleMicrotask(() {
      if (ref.mounted && ref.read(policyScopeProvider) == scope) _load(scope);
    });
    return const SharingPolicyLoading();
  }

  /// Reads the policy again after a failure.
  void retry() {
    final scope = ref.read(policyScopeProvider);
    if (scope == null || state is! SharingPolicyFailed) return;
    state = const SharingPolicyLoading(again: true);
    unawaited(_load(scope));
  }

  /// Takes the word about the last save away, and marks the archived groups.
  void acknowledge() {
    if (state
        case SharingPolicyLoaded(
          :final current,
          :final names,
          :final historyDays,
          :final notice,
        )
        when notice != null || _outdated(names)) {
      state = SharingPolicyLoaded(
        current: current,
        names: _marked(names),
        historyDays: historyDays,
      );
    }
  }

  bool _outdated(SharingNames names) => names.values.any(
    (group) => !group.archived && _archived.contains(group.id),
  );

  SharingNames _marked(SharingNames names) => {
    for (final MapEntry(key: id, value: group) in names.entries)
      id: _archived.contains(id) ? group.copyWith(archived: true) : group,
  };

  /// Shows [current], unless the page already knows a newer version.
  void _adopt(
    SharingPolicyVersion current,
    SharingNames names, [
    SharingNotice? notice,
  ]) {
    switch (state) {
      case SharingPolicyLoaded(current: final shown?)
          when shown.version > current.version:
        return;
      case SharingPolicyLoaded(:final historyDays):
        state = SharingPolicyLoaded(
          current: current,
          names: _marked(names),
          historyDays: historyDays,
          notice: notice,
        );
      // A read that began before the save may not show it.
      case SharingPolicyLoading() || SharingPolicyFailed():
        if (ref.read(policyScopeProvider) case final scope?) {
          state = const SharingPolicyLoading();
          unawaited(_load(scope, (current.version, notice)));
        }
    }
  }

  Object? _latest;

  /// Reads the policy. The notice in [settled] belongs to its version only.
  Future<void> _load(
    PolicyScope scope, [
    (int, SharingNotice?)? settled,
  ]) async {
    final mine = _latest = Object();
    final page = await readPolicy(
      ref,
      scope,
      (api) => api.sharingPolicy(),
      (page) => page.status,
    );
    if (!ref.mounted ||
        ref.read(policyScopeProvider) != scope ||
        !identical(_latest, mine)) {
      return;
    }
    state = page == null
        ? const SharingPolicyFailed()
        : SharingPolicyLoaded(
            current: page.current,
            names: _marked(sharingNames(page.groups)),
            historyDays: page.historyDays,
            notice: page.current?.version == settled?.$1 ? settled?.$2 : null,
          );
    if (page?.current case final current?) {
      ref
          .read(sharingDraftProvider.notifier)
          .seen(current, sharingNames(page!.groups));
    }
  }
}

/// The list of earlier versions under the table.
sealed class SharingHistoryState {
  const SharingHistoryState();
}

/// The list is closed.
final class SharingHistoryHidden extends SharingHistoryState {
  /// Creates the state.
  const SharingHistoryHidden();
}

/// The list is open. A part that fails leaves the listed versions in place.
final class SharingHistoryShown extends SharingHistoryState {
  /// Creates the state.
  const SharingHistoryShown({
    this.versions = const [],
    this.previous,
    this.names = const {},
    this.loading = false,
    this.failed = false,
  });

  /// The listed versions, newest first.
  final List<SharingPolicyVersion> versions;

  /// The version before the last listed one, or null when the first is listed.
  final SharingPolicyVersion? previous;

  /// The groups that the listed versions name.
  final SharingNames names;

  /// Whether a part is on its way.
  final bool loading;

  /// Whether the last part did not load.
  final bool failed;

  /// The version that the one at [index] followed, or null for the first.
  SharingPolicyVersion? before(int index) =>
      index + 1 < versions.length ? versions[index + 1] : previous;
}

/// The earlier versions, closed again whenever the policy or the visit changes.
final sharingHistoryProvider =
    NotifierProvider.autoDispose<SharingHistory, SharingHistoryState>(
      SharingHistory.new,
    );

/// Owns the list of versions.
final class SharingHistory extends Notifier<SharingHistoryState> {
  @override
  SharingHistoryState build() {
    ref.watch(policyScopeProvider);
    ref.watch(sharingDraftProvider.select((draft) => draft is SharingDraft));
    ref.watch(
      sharingPolicyProvider.select(
        (page) => switch (page) {
          SharingPolicyLoaded(:final current) => current?.version,
          _ => null,
        },
      ),
    );
    return const SharingHistoryHidden();
  }

  /// Opens the list and reads its first part.
  void show() {
    if (state is SharingHistoryShown) return;
    state = const SharingHistoryShown();
    unawaited(more());
  }

  /// Closes the list.
  void hide() => state = const SharingHistoryHidden();

  /// Reads the next part, or the one that failed.
  Future<void> more() async {
    final scope = ref.read(policyScopeProvider);
    final shown = state;
    if (scope == null || shown is! SharingHistoryShown || shown.loading) return;
    final asked = state = SharingHistoryShown(
      versions: shown.versions,
      previous: shown.previous,
      names: shown.names,
      loading: true,
      failed: shown.failed,
    );
    final part = await readPolicy(
      ref,
      scope,
      (api) => api.sharingPolicyVersions(shown.versions.lastOrNull?.version),
      (page) => page.status,
    );
    if (!ref.mounted || !identical(state, asked)) return;
    state = part == null
        ? SharingHistoryShown(
            versions: shown.versions,
            previous: shown.previous,
            names: shown.names,
            failed: true,
          )
        : SharingHistoryShown(
            versions: [...shown.versions, ...part.versions],
            previous: part.previous,
            names: {...shown.names, ...sharingNames(part.groups)},
          );
  }
}

/// The groups that the open picker offers so far.
final class SharingGroupChoices {
  /// Creates the list.
  const SharingGroupChoices({
    this.groups = const [],
    this.next,
    this.loading = false,
    this.failed = false,
  });

  /// The groups in name order.
  final List<SharingGroup> groups;

  /// Reads the next part; null at the end.
  final String? next;

  /// Whether a part is on its way.
  final bool loading;

  /// Whether the last part did not load.
  final bool failed;

  /// Whether the server has no group to offer.
  bool get none => groups.isEmpty && !loading && !failed;
}

/// The groups to choose from, read again each time the picker opens.
final sharingGroupsProvider =
    NotifierProvider.autoDispose<SharingGroups, SharingGroupChoices>(
      SharingGroups.new,
    );

/// Owns the picker's list. The ticks belong to the draft.
final class SharingGroups extends Notifier<SharingGroupChoices> {
  @override
  SharingGroupChoices build() {
    final scope = ref.watch(policyScopeProvider);
    if (scope != null) {
      scheduleMicrotask(() {
        if (ref.mounted && ref.read(policyScopeProvider) == scope) {
          unawaited(_read(scope, state));
        }
      });
    }
    return const SharingGroupChoices(loading: true);
  }

  /// Reads the next part, or the one that failed.
  Future<void> more() async {
    final scope = ref.read(policyScopeProvider);
    if (scope != null && !state.loading) await _read(scope, state);
  }

  Future<void> _read(PolicyScope scope, SharingGroupChoices shown) async {
    final asked = state = SharingGroupChoices(
      groups: shown.groups,
      next: shown.next,
      loading: true,
      failed: shown.failed,
    );
    final part = await readPolicy(
      ref,
      scope,
      (api) => api.sharingPolicyGroups(shown.next),
      (page) => page.status,
    );
    if (!ref.mounted || !identical(state, asked)) return;
    final known = {for (final group in shown.groups) group.id};
    state = part == null
        ? SharingGroupChoices(
            groups: shown.groups,
            next: shown.next,
            failed: true,
          )
        : SharingGroupChoices(
            // A rename can move a group past the last part.
            groups: [
              ...shown.groups,
              for (final group in part.groups)
                if (known.add(group.id)) group,
            ],
            next: part.next,
          );
  }
}
