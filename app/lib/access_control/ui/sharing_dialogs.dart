import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaname_client/kaname_client.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../../settings/ui/settings_screen.dart';
import '../logic/sharing_draft.dart';
import '../logic/sharing_policy.dart';
import '../logic/sharing_rules.dart';
import 'corp_edit.dart';
import 'sharing_parts.dart';
import 'sharing_words.dart';

/// The dialog over the form at the draft's step, or null for the form alone.
Widget? sharingDialog(SharingDraft draft) => switch (draft.step) {
  SharingForm() || SharingUnknown(inForm: true) => null,
  SharingDiscard() => const _Question(key: ValueKey('discard')),
  SharingPicking(:final kind) => _Picker(draft, kind, key: ValueKey(kind)),
  SharingReview() ||
  SharingSaving() ||
  SharingUnknown() => _Review(draft, key: const ValueKey('review')),
  SharingConflict(:final current) => _Question(
    version: current.version,
    key: const ValueKey('conflict'),
  ),
};

/// Escape leads back to the form, except while a save is out.
final class _Sheet extends ConsumerWidget {
  const _Sheet({
    required this.title,
    required this.content,
    required this.actions,
  });
  final String title;
  final List<Widget> content;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context, WidgetRef ref) => SettingsPhoneControls(
    height: sharingTouch,
    child: CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): ref
            .read(sharingDraftProvider.notifier)
            .back,
      },
      child: CorpSheet(
        title: Text(title),
        content: SharingTracking(
          child: SizedBox(
            width: double.maxFinite,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              spacing: 14,
              children: content,
            ),
          ),
        ),
        actions: actions,
      ),
    ),
  );
}

void _focusLater(State state, FocusNode node) =>
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (state.mounted && (node.context?.mounted ?? false)) {
        node.requestFocus();
      }
    });

/// The two short questions: drop the changes, or which version to go on with.
final class _Question extends ConsumerStatefulWidget {
  const _Question({this.version, super.key});

  /// The version that someone else saved, or null for the first question.
  final int? version;

  @override
  ConsumerState<_Question> createState() => _QuestionState();
}

class _QuestionState extends ConsumerState<_Question> {
  final _safe = FocusNode();

  @override
  void initState() {
    super.initState();
    _focusLater(this, _safe);
  }

  @override
  void dispose() {
    _safe.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final editor = ref.read(sharingDraftProvider.notifier);
    final version = widget.version;
    if (version == null) {
      return _Sheet(
        title: l.sharingDiscardTitle,
        content: [Text(l.sharingDiscardDetail)],
        actions: [
          OutlinedButton(
            focusNode: _safe,
            onPressed: editor.back,
            child: Text(l.sharingKeepEditing),
          ),
          FilledButton(
            onPressed: editor.discard,
            child: Text(l.sharingDiscard),
          ),
        ],
      );
    }
    return _Sheet(
      title: l.sharingConflict,
      content: [
        Semantics(
          container: true,
          liveRegion: true,
          label: '${l.sharingConflict}. ${l.sharingConflictDetail('$version')}',
          excludeSemantics: true,
          child: Text(l.sharingConflictDetail('$version')),
        ),
      ],
      actions: [
        OutlinedButton(
          onPressed: editor.openNew,
          child: Text(l.sharingOpenNew),
        ),
        FilledButton(
          focusNode: _safe,
          onPressed: editor.keep,
          child: Text(l.sharingKeepChanges),
        ),
      ],
    );
  }
}

/// The review, which stays in place while the save is out and after it failed.
final class _Review extends ConsumerStatefulWidget {
  const _Review(this.draft, {super.key});
  final SharingDraft draft;

  @override
  ConsumerState<_Review> createState() => _ReviewState();
}

class _ReviewState extends ConsumerState<_Review> {
  final _cancel = FocusNode(), _main = FocusNode();

  @override
  void initState() {
    super.initState();
    _focusLater(this, switch (widget.draft.step) {
      SharingReview(problem: null) => _cancel,
      _ => _main,
    });
  }

  @override
  void didUpdateWidget(_Review old) {
    super.didUpdateWidget(old);
    final step = widget.draft.step;
    if (!identical(old.draft.step, step) && step is! SharingSaving) {
      _focusLater(this, _main);
    }
  }

  @override
  void dispose() {
    _cancel.dispose();
    _main.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final draft = widget.draft;
    final step = draft.step;
    final editor = ref.read(sharingDraftProvider.notifier);
    final changes = draft.changes;
    final saving = step is SharingSaving;
    final unknown = step is SharingUnknown;
    final checking = step is SharingUnknown && step.checking;
    final banner = switch (step) {
      SharingUnknown() => SharingBanner(
        tone: SharingTone.warning,
        live: true,
        title: l.sharingNoAnswer,
        detail: l.sharingNoAnswerDetail,
      ),
      SharingReview(problem: SharingProblem.failed) => SharingBanner(
        key: ValueKey(draft.pending),
        tone: SharingTone.error,
        live: true,
        title: draft.pending ? l.sharingNotSavedYet : l.sharingNotSaved,
        detail: draft.pending
            ? l.sharingNotSavedYetDetail
            : l.sharingNotSavedDetail,
      ),
      SharingReview(problem: SharingProblem.notYet) => SharingBanner(
        live: true,
        title: l.sharingCheckedNotYet,
        detail: l.sharingCheckedNotYetDetail,
      ),
      _ => null,
    };
    final warning = unknown
        ? null
        : switch (skillsWarning(changes)) {
            SkillsWarning.askedAgain => SharingBanner(
              tone: SharingTone.warning,
              title: l.sharingAgain,
              detail: l.sharingAgainDetail,
            ),
            SkillsWarning.stopped => SharingBanner(
              tone: SharingTone.warning,
              title: l.sharingStops,
              detail: l.sharingStopsDetail,
            ),
            null => null,
          };
    return _Sheet(
      title: l.sharingReviewTitle,
      content: [
        ?banner,
        ?warning,
        if (draft.compared) Text(l.sharingCompared('${draft.base!.version}')),
        SharingChanges(changes, draft.names),
        if (banner == null) Text(l.sharingBecomes('${draft.next}')),
      ],
      actions: [
        OutlinedButton(
          focusNode: _cancel,
          onPressed: saving || checking ? null : editor.back,
          child: Text(unknown ? l.corpClose : l.corpCancel),
        ),
        FilledButton(
          focusNode: _main,
          // Its words stay readable on the dimmed colour while it waits.
          style: FilledButton.styleFrom(
            disabledForegroundColor: EmberColors.of(context).accentInk,
          ),
          onPressed: saving
              ? null
              : unknown
              ? editor.check
              : editor.save,
          child: Semantics(
            liveRegion: saving || checking,
            excludeSemantics: saving,
            label: saving ? l.sharingSavingSpoken : null,
            child: Text(switch (step) {
              SharingSaving() => l.corpSaving,
              SharingUnknown(:final checking) =>
                checking ? l.sharingChecking : l.corpCheck,
              SharingReview(problem: SharingProblem.failed) =>
                l.requestTryAgain,
              _ => l.sharingSave,
            }),
          ),
        ),
      ],
    );
  }
}

/// The groups to choose from, a part at a time.
final class _Picker extends ConsumerStatefulWidget {
  const _Picker(this.draft, this.kind, {super.key});
  final SharingDraft draft;
  final SharingKind kind;

  @override
  ConsumerState<_Picker> createState() => _PickerState();
}

class _PickerState extends ConsumerState<_Picker> {
  final _box = FocusNode(), _retry = FocusNode(), _done = FocusNode();

  /// The first row of the part that arrived last.
  int _first = 0;

  @override
  void initState() {
    super.initState();
    _focusLater(this, _done);
  }

  @override
  void dispose() {
    _box.dispose();
    _retry.dispose();
    _done.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final colors = EmberColors.of(context);
    final choices = ref.watch(sharingGroupsProvider);
    ref.listen(sharingGroupsProvider, (old, next) {
      if (next.loading) return;
      if (next.failed) {
        _focusLater(this, _retry);
      } else if (next.groups.length > (old?.groups.length ?? 0)) {
        setState(() => _first = old?.groups.length ?? 0);
        _focusLater(this, _box);
      }
    });
    final editor = ref.read(sharingDraftProvider.notifier);
    final more = ref.read(sharingGroupsProvider.notifier).more;
    final chosen = widget.draft.rules.of(widget.kind).groupIds;
    final full = chosen.length >= sharingGroupLimit;
    return _Sheet(
      title: l.sharingPickTitle(widget.kind.label(l)),
      content: [
        Text(l.sharingPickDetail, style: sharingMuted(context)),
        if (choices.none)
          SharingEmpty(title: l.corpNoGroups, detail: l.sharingPickNoneDetail),
        if (choices.groups.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 6),
            decoration: BoxDecoration(
              border: Border.symmetric(
                horizontal: BorderSide(color: colors.hairline),
              ),
            ),
            child: Column(
              children: [
                for (final (i, group) in choices.groups.indexed)
                  sharingArrived(
                    i == _first && i > 0
                        ? l.corpMoreGroups('${choices.groups.length - i}')
                        : null,
                    SharingBox(
                      key: ValueKey(group.id),
                      focusNode: i == _first ? _box : null,
                      label: sharingGroupName(l, group),
                      value: chosen.contains(group.id),
                      onChanged: full && !chosen.contains(group.id)
                          ? null
                          : (on) =>
                                editor.group(widget.kind, group, chosen: on),
                    ),
                  ),
              ],
            ),
          ),
        if (choices.failed)
          SharingBanner(
            tone: SharingTone.error,
            live: true,
            title: l.sharingPickFailed,
            action: l.requestTryAgain,
            actionFocus: _retry,
            run: more,
          )
        else if (choices.next != null)
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: OutlinedButton(
              onPressed: more,
              child: Text(l.sharingShowMore),
            ),
          )
        else if (choices.loading)
          SharingLoadingLine(l.sharingPickLoading),
        if (choices.groups.isNotEmpty)
          Text(
            l.sharingPickLimit('$sharingGroupLimit'),
            style: sharingMuted(context),
          ),
      ],
      actions: [
        FilledButton(
          focusNode: _done,
          onPressed: editor.back,
          child: Text(l.sharingDone),
        ),
      ],
    );
  }
}
