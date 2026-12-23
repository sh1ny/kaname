import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaname_client/kaname_client.dart';

import '../../esi_sso/data/session_credential.dart';
import '../data/access_client.dart';
import 'access_visibility.dart';
import 'connected_access.dart';

/// The exact transport, grant generation and selected protected target.
typedef CorpScope = ({AccessClient client, AccessReady access, String? group});

/// A retained branch, prior summary or navigation label grants no access.
final corpScopeProvider = Provider<CorpScope?>((ref) {
  final path = ref.watch(connectedAccessVisibilityProvider);
  if (path == null ||
      !(path == corpPath || path.startsWith('$corpPath?group='))) {
    return null;
  }
  final access = ref.watch(connectedAccessProvider);
  final client = ref.watch(connectedAccessClientProvider);
  if (access is! AccessReady ||
      !access.summary.managesGroups ||
      access.summary.groupProtocol != 1 ||
      client == null) {
    return null;
  }
  return (
    client: client,
    access: access.corpProof,
    group: corpGroup(Uri.parse(path)),
  );
});

/// A section keeps its own cursor and never borrows rows from another view.
final class CorpList<T> {
  const CorpList({
    this.rows = const [],
    this.next,
    this.failed = false,
    this.loading = false,
    this.expanded = false,
  });
  final List<T> rows;
  final String? next;
  final bool failed;
  final bool loading;
  final bool expanded;
  bool get received => rows.isNotEmpty || !failed && !loading;
  int get shown => expanded || rows.length <= 5 ? rows.length : 5;
  CorpList<T> pending() => CorpList(
    rows: rows,
    next: next,
    loading: true,
    failed: failed,
    expanded: expanded,
  );
  CorpList<T> rejected() =>
      CorpList(rows: rows, next: next, failed: true, expanded: expanded);
  CorpList<T> append(List<T> batch, String? cursor, String Function(T) key) {
    if (rows.isEmpty) {
      return CorpList(rows: batch, next: cursor, expanded: expanded);
    }
    // A rename or concurrent reassignment can move an item past the cursor.
    final known = rows.map(key).toSet();
    return CorpList(
      rows: [
        ...rows,
        for (final row in batch)
          if (known.add(key(row))) row,
      ],
      next: cursor,
      expanded: expanded,
    );
  }
}

/// One authorized view. The index and a selected detail never coexist.
final class CorpView {
  const CorpView({
    this.groups = const CorpList(loading: true),
    this.people = const {},
    this.revision,
    this.missing = false,
  });
  final CorpList<AccessGroup> groups;
  final Map<GroupRole, CorpList<GroupPerson>> people;
  final String? revision;
  final bool missing;
}

/// The only owner of the selected group's data.
final corpProvider = NotifierProvider.autoDispose<Corp, CorpView>(Corp.new);

/// One write at a time. Independent sections own independent read budgets.
final class Corp extends Notifier<CorpView> {
  late CorpScope _scope;
  final _reads = <void Function()>{};
  bool _sending = false;
  int _changes = 0;
  final _pages = <GroupRole, Object>{};
  bool get sending => _sending;

  /// The ordinary rights the server offers, which are the ones with a box.
  late List<GroupRight> offered;
  bool get _admin => _scope.access.allows(accessAdminPermission);
  AccessReady get _currentGrant =>
      ref.read(connectedAccessProvider) as AccessReady;
  bool get _current => ref.mounted && ref.read(corpScopeProvider) == _scope;

  @override
  CorpView build() {
    final scope = ref.watch(corpScopeProvider);
    if (scope == null) return const CorpView();
    _scope = scope;
    offered = GroupRight.among(scope.access.summary.ordinaryCapabilities);
    if (scope.group == '' ||
        scope.group != null &&
            scope.access.refusedGroup == scope.group &&
            !_admin) {
      return const CorpView(missing: true);
    }
    ref.onDispose(() {
      for (final cancel in _reads) {
        cancel();
      }
      _reads.clear();
      _pages.clear();
      _sending = false;
    });
    scheduleMicrotask(() {
      if (_current && _scope == scope) unawaited(groups());
    });
    return const CorpView();
  }

  Future<T?> _read<T>(
    Future<T> Function(EndpointAccessControl) request, {
    bool once = false,
  }) async {
    final scope = _scope;
    final read = accessRead<T>(ref, scope.client);
    _reads.add(read.cancel);
    try {
      return await read.run(request, retryBusy: !once);
    } on ServerpodClientHttpException catch (e) {
      if (once && e.statusCode == 429) rethrow;
      if (_current && scope == _scope) {
        final refusal = sessionRefusalOf(e.statusCode);
        if (refusal != null) {
          ref
              .read(connectedAccessProvider.notifier)
              .refuseRead(_currentGrant, refusal: refusal);
        }
      }
      return null;
    } finally {
      _reads.remove(read.cancel);
    }
  }

  bool _accept(AccessStatus? status, bool? admin) {
    switch (status) {
      case AccessStatus.notFound:
        state = const CorpView(missing: true);
        return false;
      case AccessStatus.denied:
      case AccessStatus.ok when admin != _admin:
        ref
            .read(connectedAccessProvider.notifier)
            .recheckGroup(
              _currentGrant,
              status == AccessStatus.denied && !_admin ? _scope.group : null,
            );
        return false;
      default:
        return true;
    }
  }

  /// Loads the index or a single selected detail before reading people.
  Future<void> groups() async {
    if (!_current || _reads.isNotEmpty) return;
    final scope = _scope;
    final id = scope.group;
    final frame = ref.read(connectedAccessProvider.notifier);
    if (frame.resumeCorp(ref, archived: true) != null) return;
    final current = state.groups;
    state = CorpView(groups: current.pending(), revision: state.revision);
    final page = await _read((api) => api.groupIndex(id, current.next));
    if (!_current || scope != _scope || !_accept(page?.status, page?.admin)) {
      return;
    }
    if (page?.status == AccessStatus.invalid && current.next != null) {
      state = const CorpView();
      return groups();
    }
    if (page == null ||
        page.status != AccessStatus.ok ||
        page.revision == null ||
        id != null &&
            (page.groups.length != 1 || page.groups.single.id != id)) {
      state = CorpView(groups: current.rejected(), revision: state.revision);
      return;
    }
    state = CorpView(
      groups: current.append(page.groups, page.next, (g) => g.id),
      revision: page.revision,
    );
    final held = frame.resumeCorp(ref, archived: false);
    if (id == null) return;
    Future<void> firstPage(GroupRole role) {
      final pin = held?.role == role ? held!.result.person : null;
      return people(role, reload: pin != null, pin: pin);
    }

    final protected = page.groups.single.isProtected;
    await firstPage(protected ? GroupRole.administrator : GroupRole.member);
    if (_current &&
        scope == _scope &&
        !state.missing &&
        !protected &&
        _admin &&
        !state.people.containsKey(GroupRole.manager)) {
      await firstPage(GroupRole.manager);
    }
  }

  /// Expands the section locally before requesting another page.
  void expand(GroupRole role) {
    final list = state.people[role]!;
    state = CorpView(
      groups: state.groups,
      revision: state.revision,
      people: {
        ...state.people,
        role: CorpList(
          rows: list.rows,
          next: list.next,
          expanded: true,
          loading: list.loading,
          failed: list.failed,
        ),
      },
    );
  }

  /// Reads only one authorized section.
  Future<void> people(
    GroupRole role, {
    GroupPerson? pin,
    String? remove,
    bool reload = false,
  }) async {
    if (!_current || !reload && state.people[role]?.loading == true) return;
    final scope = _scope;
    final pageKey = _pages[role] = Object();
    final changes = _changes;
    void update(CorpList<GroupPerson> list, [String? revision]) {
      state = CorpView(
        groups: state.groups,
        people: {...state.people, role: list},
        revision: changes == _changes
            ? revision ?? state.revision
            : state.revision,
      );
    }

    final previous = state.people[role] ?? const CorpList<GroupPerson>();
    final current = reload
        ? CorpList<GroupPerson>(
            rows: [
              ?pin,
              for (final row in previous.rows)
                if (row.key != pin?.key && row.key != remove) row,
            ],
            expanded: previous.expanded,
          )
        : previous;
    update(current.pending());
    final page = await _read(
      (api) => api.groupPeople(scope.group!, role, current.next),
    );
    if (!_current ||
        scope != _scope ||
        _pages[role] != pageKey ||
        state.missing ||
        !_accept(page?.status, page?.admin)) {
      return;
    }
    if (page?.status == AccessStatus.invalid && current.next != null) {
      return people(role, reload: true);
    }
    // Show all may have expanded the section while this read was in flight.
    final latest = state.people[role]!;
    if (page == null ||
        page.status != AccessStatus.ok ||
        page.revision == null) {
      update(latest.rejected());
      return;
    }
    if (current.next == null) {
      final loaded = page.people;
      final pinned = pin == null
          ? null
          : loaded.where((row) => row.key == pin.key).firstOrNull ??
                (page.next != null ? pin : null);
      update(
        CorpList(
          rows: pinned == null
              ? loaded
              : [
                  pinned,
                  for (final row in loaded)
                    if (row.key != pinned.key) row,
                ],
          next: page.next,
          expanded: latest.expanded,
        ),
        page.revision,
      );
    } else {
      update(
        latest.append(page.people, page.next, (p) => p.key),
        page.revision,
      );
    }
  }

  /// No retry for a search: even a failed match can consume a slot.
  Future<GroupSearch?> search(
    GroupRole role,
    String query,
    void Function(void Function()) register,
  ) async {
    final scope = _scope;
    final read = accessRead<GroupSearch>(ref, scope.client);
    register(read.cancel);
    GroupSearch? result;
    try {
      result = await read.run(
        (api) => api.groupSearch(scope.group!, role, _admin, query),
        retryBusy: false,
      );
    } on ServerpodClientHttpException catch (e) {
      final refusal = sessionRefusalOf(e.statusCode);
      if (refusal != null && _current && scope == _scope) {
        ref
            .read(connectedAccessProvider.notifier)
            .refuseRead(_currentGrant, refusal: refusal);
      }
    }
    if (!_current || scope != _scope) return null;
    return _accept(result?.status, _admin) ? result : null;
  }

  /// A Check uses the submitted revision, never a later list's revision.
  /// Unknown outcomes have no automatic retry, including HTTP rate limits.
  Future<AccessMutation?> send(
    Future<AccessMutation> Function(EndpointAccessControl) request, {
    required CorpCompletion resume,
    bool check = false,
    GroupRole? assignment,
    bool archive = false,
    SelfRemoval? removingSelf,
  }) async {
    if (!_current || state.missing || _sending) return null;
    final scope = _scope;
    bool active() => _current && scope == _scope && !state.missing;
    _sending = true;
    try {
      AccessMutation? result;
      try {
        result = await _read(request, once: true);
      } on ServerpodClientHttpException {
        result = AccessMutation(status: AccessStatus.busy);
      }
      if (!active()) return null;
      result ??= AccessMutation(status: AccessStatus.notConfirmed);
      if (removingSelf != null &&
          result.status == AccessStatus.ok &&
          result.person == null) {
        await ref
            .read(connectedAccessProvider.notifier)
            .afterSelfRemoval(_currentGrant, removingSelf);
        return null;
      }
      if (!_accept(result.status, _admin)) return null;
      if (result.status == AccessStatus.ok && result.revision == null) {
        result = AccessMutation(status: AccessStatus.notConfirmed);
      }
      if (check && result.status != AccessStatus.ok) {
        return AccessMutation(status: AccessStatus.notConfirmed);
      }
      if (result.status != AccessStatus.ok &&
          result.status != AccessStatus.notConfirmed &&
          result.status != AccessStatus.invalid) {
        return result;
      }
      if (result.status == AccessStatus.invalid &&
          result.issue != null &&
          result.issue != GroupIssue.stale) {
        return result;
      }
      final granted = await _read((api) => api.summary());
      if (!active()) return null;
      final old = _currentGrant.summary;
      final frame = ref.read(connectedAccessProvider.notifier);
      if (granted == null ||
          granted.status != AccessStatus.ok ||
          granted.accountId != old.accountId) {
        final temporary =
            granted == null ||
            granted.status == AccessStatus.busy ||
            granted.status == AccessStatus.unavailable;
        frame.refuseRead(
          _currentGrant,
          interrupted: temporary
              ? (
                  admin: _admin,
                  role: assignment,
                  archived:
                      archive &&
                      result.status == AccessStatus.ok &&
                      (!check || result.groupId == null),
                  result: result,
                  complete: resume,
                )
              : null,
        );
        return null;
      }
      final sameRights = listEquals(granted.capabilityIds, old.capabilityIds);
      if (!granted.managesGroups ||
          granted.groupProtocol != 1 ||
          granted.capabilityIds.contains(accessAdminPermission) != _admin) {
        await frame.refresh();
        return null;
      }
      if (!sameRights) frame.updateCorpRights(granted);
      offered = GroupRight.among(granted.ordinaryCapabilities);
      if (result.status == AccessStatus.ok) {
        _changes++;
        state = CorpView(
          groups: state.groups,
          people: state.people,
          revision: result.revision,
        );
      }
      final id = scope.group;
      // A confirmed absence after archive or a creation will change routes.
      if (assignment == null) {
        if (archive && !check && result.status != AccessStatus.invalid) {
          return result;
        }
        if (result.status == AccessStatus.ok) {
          if (id == null || archive && result.groupId == null) return result;
          if (result.groupId == null) {
            state = const CorpView(missing: true);
            return null;
          }
        }
      }
      final snapshot = await _read((api) => api.groupIndex(id, null));
      if (!active() || !_accept(snapshot?.status, snapshot?.admin)) return null;
      if (snapshot == null ||
          snapshot.status != AccessStatus.ok ||
          snapshot.revision == null ||
          id != null &&
              (snapshot.groups.length != 1 ||
                  snapshot.groups.single.id != id)) {
        if (result.status == AccessStatus.invalid) {
          frame.refuseRead(_currentGrant);
          return null;
        }
        final receipt = result.group;
        if (result.status == AccessStatus.ok &&
            !check &&
            receipt != null &&
            receipt.id == id &&
            (receipt.grants != null) == _admin) {
          state = CorpView(
            groups: CorpList(rows: [receipt]),
            people: state.people,
            revision: result.revision,
          );
          return result;
        }
        return AccessMutation(status: AccessStatus.notConfirmed);
      }
      _changes++;
      state = CorpView(
        groups: CorpList(rows: snapshot.groups, next: snapshot.next),
        people: state.people,
        revision: snapshot.revision,
      );
      return result;
    } finally {
      if (scope == _scope) _sending = false;
    }
  }
}
