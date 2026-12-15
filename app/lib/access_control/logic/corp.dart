import 'dart:async';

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
  return (client: client, access: access, group: corpGroup(Uri.parse(path)));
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

/// Serializes group reads and drops every response on scope invalidation.
final class Corp extends Notifier<CorpView> {
  late CorpScope _scope;
  void Function()? _cancel;
  bool get _admin => _scope.access.allows(accessAdminPermission);
  bool get _current => ref.mounted && ref.read(corpScopeProvider) == _scope;

  @override
  CorpView build() {
    final scope = ref.watch(corpScopeProvider);
    if (scope == null) return const CorpView();
    _scope = scope;
    if (scope.group == '' ||
        scope.group != null &&
            scope.access.refusedGroup == scope.group &&
            !_admin) {
      return const CorpView(missing: true);
    }
    ref.onDispose(() {
      _cancel?.call();
      _cancel = null;
    });
    scheduleMicrotask(() {
      if (_current && _scope == scope) unawaited(groups());
    });
    return const CorpView();
  }

  Future<T?> _read<T>(Future<T> Function(EndpointAccessControl) request) async {
    final scope = _scope;
    final read = accessRead<T>(ref, scope.client);
    _cancel = read.cancel;
    try {
      return await read.run(request);
    } on ServerpodClientHttpException catch (e) {
      if (_current && scope == _scope) {
        final refusal = sessionRefusalOf(e.statusCode);
        if (refusal != null) {
          ref
              .read(connectedAccessProvider.notifier)
              .refuseRead(scope.access, refusal: refusal);
        }
      }
      return null;
    } finally {
      if (scope == _scope) _cancel = null;
    }
  }

  bool _accept(AccessStatus? status, bool? admin) {
    switch (status) {
      case AccessStatus.notFound:
        state = const CorpView(missing: true);
        return false;
      case AccessStatus.denied:
        if (_admin || _scope.group == null) {
          ref.read(connectedAccessProvider.notifier).refuse(_scope.access);
        } else {
          ref
              .read(connectedAccessProvider.notifier)
              .recheckGroup(_scope.access, _scope.group);
        }
        return false;
      case AccessStatus.ok when admin != _admin:
        ref.read(connectedAccessProvider.notifier).refuseRead(_scope.access);
        return false;
      default:
        return true;
    }
  }

  /// Loads the index or a single selected detail before reading people.
  Future<void> groups() async {
    if (!_current || _cancel != null) return;
    final scope = _scope;
    final id = scope.group;
    final current = state.groups;
    state = CorpView(groups: current.pending(), revision: state.revision);
    final page = await _read((api) => api.groupIndex(id, current.next));
    if (!_current || scope != _scope || !_accept(page?.status, page?.admin)) {
      return;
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
    if (id == null) return;
    final protected = page.groups.single.isProtected;
    await people(protected ? GroupRole.administrator : GroupRole.member);
    if (_current && scope == _scope && !state.missing && !protected && _admin) {
      await people(GroupRole.manager);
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
        role: CorpList(rows: list.rows, next: list.next, expanded: true),
      },
    );
  }

  /// Reads only one authorized section.
  Future<void> people(GroupRole role) async {
    if (!_current || _cancel != null) return;
    final scope = _scope;
    void update(CorpList<GroupPerson> list, [String? revision]) {
      state = CorpView(
        groups: state.groups,
        people: {...state.people, role: list},
        revision: revision ?? state.revision,
      );
    }

    final current = state.people[role] ?? const CorpList<GroupPerson>();
    update(current.pending());
    final page = await _read(
      (api) => api.groupPeople(scope.group!, role, current.next),
    );
    if (!_current || scope != _scope || !_accept(page?.status, page?.admin)) {
      return;
    }
    if (page == null ||
        page.status != AccessStatus.ok ||
        page.revision == null) {
      update(current.rejected());
      return;
    }
    update(current.append(page.people, page.next, (p) => p.key), page.revision);
  }
}
