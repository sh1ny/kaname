import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaname_client/kaname_client.dart';

import 'connected_access.dart';
import 'corp.dart';
import 'corp_lookup.dart';

enum AssignmentStage {
  asking,
  ineligible,
  last,
  sending,
  failed,
  moved,
  uncertain,
  checking,
  absent,
  added,
  removed,
  present,
}

/// The selected row, its submitted revision and any resulting removal proof.
final class Assignment {
  const Assignment(
    this.role,
    this.stage, {
    this.match,
    this.row,
    this.revision,
    this.undo = false,
    this.dialog = false,
    this.closed = false,
    this.removedName,
  });
  final GroupRole role;
  final AssignmentStage stage;
  final GroupMatch? match;
  final GroupPerson? row;
  final String? revision;
  final bool undo;
  final bool dialog, closed;
  final String? removedName;
  bool get add => match != null;
  bool get busy =>
      stage == AssignmentStage.sending || stage == AssignmentStage.checking;
  bool get blocksChanges => busy || uncertain;
  bool get uncertain =>
      stage == AssignmentStage.uncertain || stage == AssignmentStage.checking;
  String get reference => match?.selection ?? row!.remove;
  Assignment at(AssignmentStage next, {String? revision}) => Assignment(
    role,
    next,
    match: match,
    row: row,
    revision: revision ?? this.revision,
    dialog:
        dialog &&
        next != AssignmentStage.removed &&
        next != AssignmentStage.moved,
    closed: closed,
  );
}

final corpAssignmentProvider =
    NotifierProvider.autoDispose<CorpAssignments, Assignment?>(
      CorpAssignments.new,
    );

/// Never infer the target of an action from a name, row number or a later page.
final class CorpAssignments extends Notifier<Assignment?> {
  Timer? _undo;
  @override
  Assignment? build() {
    final scope = ref.watch(corpScopeProvider);
    ref.onDispose(() => _undo?.cancel());
    final receipt = scope?.access.removed;
    if (receipt == null || scope?.group != receipt.group) return null;
    return Assignment(
      receipt.role,
      AssignmentStage.removed,
      removedName: receipt.name,
    );
  }

  void dismiss() {
    if (state?.blocksChanges != true) {
      _undo?.cancel();
      state = null;
    }
  }

  Future<void> add(GroupRole role, GroupMatch match) async {
    final lookup = ref.read(corpLookupProvider);
    if (lookup?.role != role ||
        !lookup!.rows.contains(match) ||
        match.assigned ||
        state?.blocksChanges == true) {
      return;
    }
    if (role == GroupRole.administrator) {
      _undo?.cancel();
      state = Assignment(
        role,
        AssignmentStage.asking,
        match: match,
        dialog: true,
      );
      return;
    }
    await _submit(Assignment(role, AssignmentStage.sending, match: match));
  }

  void askRemove(GroupRole role, GroupPerson row) {
    final view = ref.read(corpProvider);
    if (state?.blocksChanges == true ||
        !view.people[role]!.rows.contains(row)) {
      return;
    }
    _undo?.cancel();
    ref.read(corpLookupProvider.notifier).clear();
    state = Assignment(role, AssignmentStage.asking, row: row, dialog: true);
  }

  Future<void> confirm() async {
    if (state?.stage == AssignmentStage.asking) {
      await _submit(state!.at(AssignmentStage.sending));
    }
  }

  void close() {
    final action = state;
    if (action == null || action.busy) return;
    if (!action.uncertain) {
      if (action.stage == AssignmentStage.ineligible) {
        ref.read(corpLookupProvider.notifier).clear();
      }
      dismiss();
      return;
    }
    state = Assignment(
      action.role,
      action.stage,
      match: action.match,
      row: action.row,
      revision: action.revision,
      closed: !action.add,
    );
    if (action.add) ref.read(corpLookupProvider.notifier).clear();
  }

  Future<void> undo(Assignment offer) async {
    if (!offer.undo || state != offer) return;
    ref.read(corpLookupProvider.notifier).clear();
    await _submit(
      Assignment(offer.role, AssignmentStage.sending, row: offer.row),
    );
  }

  Future<void> retry() async {
    if (state?.stage == AssignmentStage.failed ||
        state?.stage == AssignmentStage.absent) {
      await _submit(state!.at(AssignmentStage.sending));
    }
  }

  Future<void> check() async {
    if (state?.stage == AssignmentStage.uncertain) {
      await _submit(state!.at(AssignmentStage.checking));
    }
  }

  Future<void> _submit(Assignment action) async {
    final scope = ref.read(corpScopeProvider);
    final owner = ref.read(corpProvider.notifier);
    if (scope == null || owner.sending) return;
    final check = action.stage == AssignmentStage.checking;
    final revision = check
        ? action.revision!
        : ref.read(corpProvider).revision!;
    final role = action.role,
        group = scope.group!,
        admin = scope.access.allows(accessAdminPermission);
    _undo?.cancel();
    final pending = state = action.at(action.stage, revision: revision);
    final result = await owner.send(
      (api) => check
          ? api.groupAssignmentCheck(
              group,
              role,
              admin,
              action.add,
              action.reference,
              revision,
            )
          : api.groupAssignment(
              group,
              role,
              admin,
              action.add,
              action.reference,
              revision,
            ),
      resume: _resume(pending),
      assignment: role,
      check: check,
      removingSelf: !action.add && action.row!.own
          ? (group: group, role: role, name: action.row!.name)
          : null,
    );
    if (!ref.mounted ||
        state != pending ||
        ref.read(corpScopeProvider) != scope ||
        result == null) {
      return;
    }
    _finish(pending, result);
  }

  static CorpCompletion _resume(Assignment pending) =>
      (page, result) => page
          .read(corpAssignmentProvider.notifier)
          ._finish(pending, result, restoring: true);

  void _finish(
    Assignment pending,
    AccessMutation result, {
    bool restoring = false,
  }) {
    final role = pending.role;
    final check = pending.stage == AssignmentStage.checking;
    final action = pending;
    final owner = ref.read(corpProvider.notifier);
    final lookup = ref.read(corpLookupProvider.notifier);
    if (result.status == AccessStatus.lastAdministrator) {
      state = pending.at(AssignmentStage.last);
      return;
    }
    if (result.issue == GroupIssue.ineligible) {
      state = pending.at(AssignmentStage.ineligible);
      return;
    }
    if (result.issue == GroupIssue.ambiguous) {
      state = null;
      lookup.ambiguous(role, action.match!.name);
      return;
    }
    if (result.issue == GroupIssue.moved) {
      state = pending.at(AssignmentStage.moved);
      return;
    }
    if (result.status == AccessStatus.notConfirmed) {
      state = pending.at(AssignmentStage.uncertain);
      return;
    }
    if (result.issue == GroupIssue.replaced) {
      state = null;
      unawaited(owner.people(role, reload: true, remove: action.row!.key));
      return;
    }
    if (result.status != AccessStatus.ok) {
      state = pending.at(AssignmentStage.failed);
      return;
    }
    final row = result.person;
    if (action.add) {
      if (row == null) {
        state = pending.at(
          check ? AssignmentStage.absent : AssignmentStage.uncertain,
        );
        return;
      }
      if (role == GroupRole.manager) {
        lookup.typed(role, '');
      } else {
        lookup.clear();
      }
      final undo =
          !check && result.inserted == true && role != GroupRole.administrator;
      final offer = state = Assignment(
        role,
        AssignmentStage.added,
        match: action.match,
        row: row,
        undo: undo,
      );
      if (undo) {
        _undo = ref.read(accessSummaryRetryTimerProvider)(
          const Duration(seconds: 8),
          () {
            if (ref.mounted && state == offer) {
              state = offer.at(AssignmentStage.added);
            }
          },
        );
      }
    } else {
      state = row == null
          ? pending.at(AssignmentStage.removed)
          : Assignment(role, AssignmentStage.present, row: row);
    }
    // A resumed page reads both sections in order and pins the same receipt.
    if (restoring) return;
    unawaited(
      owner.people(
        role,
        reload: true,
        pin: row,
        remove: action.add ? null : action.row!.key,
      ),
    );
  }
}
