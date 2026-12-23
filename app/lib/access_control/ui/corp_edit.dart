import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../../settings/ui/settings_screen.dart';
import '../logic/access_visibility.dart';
import '../logic/connected_access.dart';
import '../logic/corp.dart';
import '../logic/corp_edit.dart';
import 'right_texts.dart';

/// The modal and its barrier leave with the protected subtree. No retained
/// navigator route, exit animation or back-stack entry can outlive a grant.
final class CorpModal extends StatelessWidget {
  const CorpModal({required this.child, required this.dialog, super.key});
  final Widget child;
  final Widget? dialog;
  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      ExcludeFocus(
        excluding: dialog != null,
        child: ExcludeSemantics(excluding: dialog != null, child: child),
      ),
      if (dialog != null) ...[
        const ModalBarrier(dismissible: false, color: Colors.black54),
        SettingsPhoneControls(child: _DialogFocus(dialog!)),
      ],
    ],
  );
}

class _DialogFocus extends StatefulWidget {
  const _DialogFocus(this.child);
  final Widget child;
  @override
  State<_DialogFocus> createState() => _DialogFocusState();
}

class _DialogFocusState extends State<_DialogFocus> {
  final node = FocusScopeNode(
    traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop,
  );
  @override
  void dispose() {
    node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      FocusScope(node: node, autofocus: true, child: widget.child);
}

/// Dialogs stay in the protected page, with stacked actions on a phone.
final class CorpSheet extends StatelessWidget {
  const CorpSheet({
    required this.title,
    required this.content,
    required this.actions,
    super.key,
  });
  final Widget title;
  final Widget content;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final phone = SettingsPhoneControls.active(context);
    final colors = EmberColors.of(context);
    return AlertDialog(
      alignment: phone ? Alignment.bottomCenter : Alignment.center,
      insetPadding: phone
          ? EdgeInsets.zero
          : const EdgeInsets.all(EmberSpace.lg),
      constraints: phone
          ? const BoxConstraints(minWidth: double.infinity)
          : const BoxConstraints(maxWidth: 440),
      backgroundColor: colors.panel,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: colors.hairlineStrong),
        borderRadius: phone
            ? const BorderRadius.vertical(top: Radius.circular(16))
            : BorderRadius.circular(EmberRadius.l),
      ),
      scrollable: true,
      title: title,
      titleTextStyle: EmberType.title.copyWith(color: colors.ink),
      titlePadding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
      content: content,
      contentPadding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      actions: phone
          ? [
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: EmberSpace.sm,
                children: actions,
              ),
            ]
          : actions,
    );
  }
}

/// Name and archive questions share an exact submission and recovery path.
final class CorpEditDialog extends ConsumerStatefulWidget {
  const CorpEditDialog(this.edit, {super.key});
  final GroupEdit edit;
  @override
  ConsumerState<CorpEditDialog> createState() => _EditDialogState();
}

class _EditDialogState extends ConsumerState<CorpEditDialog> {
  final _name = TextEditingController();
  final _field = FocusNode(), _primary = FocusNode();
  bool get _archive => widget.edit.kind == EditKind.archive;
  @override
  void initState() {
    super.initState();
    if (widget.edit.kind == EditKind.rename ||
        widget.edit.kind == EditKind.create && widget.edit.name.isNotEmpty) {
      final text = widget.edit.name.isNotEmpty
          ? widget.edit.name
          : ref.read(corpProvider).groups.rows.single.label;
      _name.value = TextEditingValue(
        text: text,
        selection: TextSelection(baseOffset: 0, extentOffset: text.length),
      );
    }
  }

  @override
  void dispose() {
    _field.dispose();
    _primary.dispose();
    _name.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(CorpEditDialog old) {
    super.didUpdateWidget(old);
    final stage = widget.edit.stage;
    if (old.edit.stage == stage || widget.edit.busy) return;
    final focus = switch (stage) {
      EditStage.failed || EditStage.unknown || EditStage.unchanged => _primary,
      _ => _field,
    };
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && focus.context != null) focus.requestFocus();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final edit = widget.edit;
    final owner = ref.read(corpEditProvider.notifier);
    final create = edit.kind == EditKind.create;
    final group = create ? null : ref.watch(corpProvider).groups.rows.single;
    final title = create
        ? l.corpNew
        : _archive
        ? l.corpArchiveWhat(group!.label)
        : l.corpRenameWhat(group!.label);
    final error = switch (edit.stage) {
      EditStage.blank => l.corpBlank,
      EditStage.long => l.corpLong,
      EditStage.taken => l.corpTaken,
      _ => null,
    };
    final retry =
        edit.stage == EditStage.failed || edit.stage == EditStage.unchanged;
    final message = edit.uncertain
        ? switch (edit.kind) {
            EditKind.archive => l.corpArchiveUnknown(group!.label),
            EditKind.create => l.corpCreateUnknown(edit.name),
            _ => l.corpNameUnknown,
          }
        : retry
        ? (_archive
              ? l.corpNotArchived(group!.label)
              : create
              ? l.corpNotCreated
              : l.corpNotRenamed)
        : null;
    final submit = edit.uncertain
        ? l.corpCheck
        : retry
        ? l.requestTryAgain
        : edit.busy
        ? (_archive
              ? l.corpArchiving
              : create
              ? l.corpCreating
              : l.corpSaving)
        : _archive
        ? l.accessArchive
        : create
        ? l.accessCreate
        : l.corpSaveName;
    void save() {
      if (edit.uncertain) {
        owner.check();
      } else {
        owner.save(label: _name.text);
      }
    }

    void cancel() {
      if (edit.busy) return;
      owner.clear();
      if (!edit.uncertain) return;
      if (_archive) {
        context.go(corpPath);
      } else {
        ref.read(connectedAccessProvider.notifier).refresh();
      }
    }

    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): cancel},
      child: CorpSheet(
        title: Text(title),
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          spacing: EmberSpace.md,
          children: [
            if (!_archive && !edit.uncertain)
              TextField(
                controller: _name,
                autofocus: true,
                focusNode: _field,
                readOnly: edit.busy,
                decoration: InputDecoration(
                  labelText: l.accessGroupName,
                  errorText: error,
                ),
                onSubmitted: (_) => save(),
                onChanged: (_) => owner.editing(),
              ),
            if (_archive && !edit.uncertain && group != null) ...[
              if (rightsClause(l, GroupRight.among(group.grants!))
                  case final what? when group.memberCount > 0)
                Text(
                  group.memberCount == 1
                      ? l.corpLoseOne(what)
                      : l.corpLoseRight('${group.memberCount}', what),
                ),
              if (group.managerCount! > 0)
                Text(
                  group.managerCount == 1
                      ? l.corpLoseManager
                      : l.corpLoseManagers('${group.managerCount}'),
                ),
              Text(l.corpPermanent),
            ],
            if (message != null)
              Semantics(
                liveRegion: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(message),
                    if (edit.uncertain && _archive) Text(l.corpNoRightsMaybe),
                    if (edit.stage == EditStage.failed)
                      Text(_archive ? l.corpArchiveFailed : l.corpCouldNot),
                  ],
                ),
              ),
          ],
        ),
        actions: [
          OutlinedButton(
            autofocus: _archive,
            onPressed: edit.busy ? null : cancel,
            child: Text(edit.uncertain ? l.corpClose : l.corpCancel),
          ),
          FilledButton(
            focusNode: _primary,
            onPressed: edit.busy ? null : save,
            child: Semantics(
              liveRegion: edit.busy,
              excludeSemantics: edit.stage == EditStage.sending,
              label: edit.stage == EditStage.sending
                  ? (_archive
                        ? l.corpArchivingSpoken
                        : create
                        ? l.corpCreatingSpoken
                        : l.corpSaving)
                  : null,
              child: Text(submit),
            ),
          ),
        ],
      ),
    );
  }
}
