import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaname_client/kaname_client.dart';

import 'connected_access.dart';
import 'corp.dart';
import 'corp_lookup.dart';

enum AssignmentStage {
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
  });
  final GroupRole role;
  final AssignmentStage stage;
  final GroupMatch? match;
  final GroupPerson? row;
  final String? revision;
  final bool undo;
  bool get add => match != null;
  bool get busy =>
      stage == AssignmentStage.sending || stage == AssignmentStage.checking;
  bool get uncertain =>
      stage == AssignmentStage.uncertain || stage == AssignmentStage.checking;
  String get reference => match?.selection ?? row!.remove;
  Assignment at(AssignmentStage next, {String? revision}) => Assignment(
    role,
    next,
    match: match,
    row: row,
    revision: revision ?? this.revision,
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
    ref.watch(corpScopeProvider);
    ref.onDispose(() => _undo?.cancel());
    return null;
  }

  void dismiss() {
    if (state?.busy != true && state?.uncertain != true) {
      _undo?.cancel();
      state = null;
    }
  }

  Future<void> add(GroupRole role, GroupMatch match) async {
    final lookup = ref.read(corpLookupProvider);
    if (lookup?.role != role ||
        !lookup!.rows.contains(match) ||
        match.assigned ||
        state?.busy == true ||
        state?.uncertain == true) {
      return;
    }
    await _submit(Assignment(role, AssignmentStage.sending, match: match));
  }

  Future<void> undo(Assignment offer) async {
    if (!offer.undo || state != offer) return;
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
      assignment: true,
      check: check,
    );
    if (!ref.mounted ||
        state != pending ||
        ref.read(corpScopeProvider) != scope ||
        result == null) {
      return;
    }
    final lookup = ref.read(corpLookupProvider.notifier);
    if (result.issue == GroupIssue.ambiguous) {
      state = null;
      lookup.ambiguous();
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
      lookup.clear();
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
