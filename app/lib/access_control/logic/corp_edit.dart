import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaname_client/kaname_client.dart';

import 'connected_access.dart';
import 'corp.dart';

enum EditKind { create, rename, archive, right }

enum EditStage {
  ready,
  blank,
  long,
  taken,
  sending,
  failed,
  unknown,
  checking,
  refused,
  saved,
  checked,
  unchanged,
}

/// The exact command under review. Check never synthesizes another write.
final class GroupEdit {
  const GroupEdit(
    this.kind, {
    this.stage = EditStage.ready,
    this.name = '',
    this.originalName,
    this.right,
    this.enabled = false,
    this.revision,
    this.request,
  });
  final EditKind kind;
  final EditStage stage;
  final String name;
  final String? originalName;

  /// The one box this command changes, when it changes a right.
  final GroupRight? right;
  final bool enabled;
  final String? revision, request;
  bool get busy => stage == EditStage.sending || stage == EditStage.checking;
  bool get blocksChanges => busy || uncertain;
  bool get uncertain =>
      stage == EditStage.unknown || stage == EditStage.checking;
  bool get dialog => kind != EditKind.right && stage != EditStage.saved;
  GroupEdit at(EditStage next) => GroupEdit(
    kind,
    stage: next,
    name: name,
    originalName: originalName,
    right: right,
    enabled: enabled,
    revision: revision,
    request: request,
  );
}

final corpEditProvider = NotifierProvider.autoDispose<CorpEditor, GroupEdit?>(
  CorpEditor.new,
);

/// Bound to the current grant and target, independent of lazy list children.
final class CorpEditor extends Notifier<GroupEdit?> {
  @override
  GroupEdit? build() {
    ref.watch(corpScopeProvider);
    return null;
  }

  bool get _blocked =>
      state?.blocksChanges == true || ref.read(corpProvider.notifier).sending;
  void open(EditKind kind) {
    if (!_blocked) state = GroupEdit(kind);
  }

  void clear() {
    if (state?.busy != true) state = null;
  }

  void editing() {
    if (!_blocked && state?.stage != EditStage.ready) {
      state = GroupEdit(state!.kind);
    }
  }

  /// Saves the open name or archive, or one [right] as [enabled].
  Future<void> save({
    String? label,
    GroupRight? right,
    bool enabled = false,
  }) async {
    if (_blocked) return;
    final view = ref.read(corpProvider);
    final kind = right == null ? state!.kind : EditKind.right;
    final name = label?.trim() ?? '';
    if (kind == EditKind.create || kind == EditKind.rename) {
      if (name.isEmpty || name.contains('\u0000')) {
        state = GroupEdit(kind, stage: EditStage.blank);
        return;
      }
      if (name.runes.take(81).length > 80) {
        state = GroupEdit(kind, stage: EditStage.long);
        return;
      }
      if (kind == EditKind.rename && name == view.groups.rows.single.label) {
        clear();
        return;
      }
    }
    final random = kind == EditKind.create ? Random.secure() : null;
    await _submit(
      GroupEdit(
        kind,
        name: name,
        originalName: kind == EditKind.rename || kind == EditKind.archive
            ? view.groups.rows.single.label
            : null,
        right: right,
        enabled: enabled,
        revision: view.revision!,
        stage: EditStage.sending,
        request: random == null
            ? null
            : List.generate(
                16,
                (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
              ).join(),
      ),
    );
  }

  Future<void> check() async {
    if (state?.stage == EditStage.unknown) {
      await _submit(state!.at(EditStage.checking));
    }
  }

  Future<void> _submit(GroupEdit command) async {
    final scope = ref.read(corpScopeProvider)!;
    final id = scope.group, revision = command.revision!, kind = command.kind;
    final checking = command.stage == EditStage.checking;
    state = command;
    final result = await ref
        .read(corpProvider.notifier)
        .send(
          (api) => checking
              ? api.groupCheck(id, command.request, revision)
              : switch (kind) {
                  EditKind.create => api.groupCreate(
                    command.name,
                    command.request!,
                    revision,
                  ),
                  EditKind.rename => api.groupRename(
                    id!,
                    command.name,
                    revision,
                  ),
                  EditKind.archive => api.groupArchive(id!, revision),
                  EditKind.right => api.groupRight(
                    id!,
                    command.right!.id,
                    command.enabled,
                    revision,
                  ),
                },
          resume: _resume(command),
          check: checking,
          archive: kind == EditKind.archive,
        );
    if (!ref.mounted ||
        ref.read(corpScopeProvider) != scope ||
        state != command ||
        result == null) {
      return;
    }
    _finish(command, result);
  }

  static CorpCompletion _resume(GroupEdit command) => (page, result) {
    final editor = page.read(corpEditProvider.notifier);
    editor.state = command;
    editor._finish(command, result);
  };

  void _finish(GroupEdit command, AccessMutation result) {
    final kind = command.kind, checking = command.stage == EditStage.checking;
    final current = ref.read(corpProvider).groups.rows.firstOrNull;
    final next = switch (result.status) {
      AccessStatus.notConfirmed => EditStage.unknown,
      AccessStatus.invalid when result.issue == GroupIssue.taken =>
        EditStage.taken,
      AccessStatus.invalid when kind == EditKind.right => EditStage.refused,
      AccessStatus.ok when kind == EditKind.create && result.groupId == null =>
        EditStage.unchanged,
      AccessStatus.ok
          when checking && kind == EditKind.archive && result.groupId != null =>
        EditStage.failed,
      AccessStatus.ok
          when checking &&
              kind == EditKind.rename &&
              current?.label == command.originalName =>
        EditStage.unchanged,
      AccessStatus.ok when checking && kind == EditKind.right =>
        current!.grants!.contains(command.right!.id) == command.enabled
            ? EditStage.checked
            : EditStage.unchanged,
      AccessStatus.ok => EditStage.saved,
      _ => EditStage.failed,
    };
    if (next == EditStage.saved && kind == EditKind.archive) {
      ref
          .read(connectedAccessProvider.notifier)
          .archived(ref.read(corpScopeProvider)!.access, command.originalName!);
    }
    state = next == EditStage.saved && kind == EditKind.create
        ? GroupEdit(kind, stage: next, name: result.groupId!)
        : command.at(next);
  }
}
