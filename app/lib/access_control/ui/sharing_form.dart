import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaname_client/kaname_client.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../../settings/ui/settings_screen.dart';
import '../logic/sharing_draft.dart';
import 'sharing_parts.dart';
import 'sharing_words.dart';

/// The buttons and the message that a closed dialog gives its focus back to.
final class SharingFormFocus {
  /// Creates the nodes.
  SharingFormFocus();

  /// The message above the form.
  final message = FocusNode(skipTraversal: true);

  /// Check in that message.
  final check = FocusNode();

  /// Review changes.
  final review = FocusNode();

  /// Cancel.
  final cancel = FocusNode();

  /// Add a group, for each kind.
  final add = {for (final kind in SharingKind.values) kind: FocusNode()};

  /// Releases the nodes.
  void dispose() {
    for (final node in [message, check, review, cancel, ...add.values]) {
      node.dispose();
    }
  }
}

/// The form with one panel for each kind of data.
final class SharingFormView extends ConsumerStatefulWidget {
  /// Creates the form for [draft].
  const SharingFormView(
    this.draft, {
    required this.focus,
    required this.stacked,
    super.key,
  });

  /// The unsaved changes.
  final SharingDraft draft;

  /// Where the focus returns to.
  final SharingFormFocus focus;

  /// Whether the level stands under the name, at full width.
  final bool stacked;

  @override
  ConsumerState<SharingFormView> createState() => _SharingFormViewState();
}

class _SharingFormViewState extends ConsumerState<SharingFormView> {
  /// The kind whose sentence is announced, because its level just changed.
  SharingKind? _spoken;

  SharingEditor get _editor => ref.read(sharingDraftProvider.notifier);

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final draft = widget.draft;
    final changed = {for (final change in draft.edits) change.kind};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        ?_message(l),
        for (final rule in draft.rules)
          _panel(l, rule, changed: changed.contains(rule.kind)),
        _foot(l, dirty: changed.isNotEmpty),
      ],
    );
  }

  Widget? _message(AppLocalizations l) => switch (widget.draft.step) {
    SharingUnknown(:final checking, inForm: true) => SharingBanner(
      tone: SharingTone.warning,
      live: true,
      title: l.sharingNoAnswer,
      detail: l.sharingNoAnswerDetail,
      action: checking ? l.sharingChecking : l.corpCheck,
      actionFocus: widget.focus.check,
      // The guard in the notifier keeps a second press without effect, so the
      // button can keep the focus.
      run: _editor.check,
    ),
    SharingForm(:final archived, :final archivedKinds)
        when archived.isNotEmpty =>
      Focus(
        focusNode: widget.focus.message,
        child: SharingBanner(
          tone: SharingTone.warning,
          live: true,
          title: l.sharingGroupsGone(
            archived.length,
            [for (final group in archived) group.label].join(', '),
          ),
          detail: l.sharingGroupsGoneDetail(
            sharingJoin(l, [for (final kind in archivedKinds) kind.label(l)]),
          ),
        ),
      ),
    _ => null,
  };

  Widget _panel(AppLocalizations l, SharingRule rule, {required bool changed}) {
    final closed = widget.draft.closed;
    final kind = rule.kind;
    final name = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Semantics(
              header: true,
              child: Text(kind.label(l), style: EmberType.uiHeading),
            ),
            if (changed) SharingTag(l.sharingChangedTag),
          ],
        ),
        Text(kind.detail(l), style: sharingMuted(context)),
      ],
    );
    final level = EmberSegmentedControl<SharingLevel>(
      semanticLabel: l.sharingLevelOf(kind.label(l)),
      pressed: true,
      value: rule.level,
      fillWidth: widget.stacked,
      optionHeight: SettingsPhoneControls.active(context)
          ? sharingTouch
          : EmberSize.segment,
      onChanged: closed
          ? null
          : (level) {
              setState(() => _spoken = kind);
              _editor.level(kind, level);
            },
      segments: [
        for (final level in SharingLevel.values)
          EmberSegment(
            value: level,
            label: level.label(l),
            key: ValueKey((kind, level)),
          ),
      ],
    );
    return SharingPanel(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          if (widget.stacked)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 10,
              children: [name, level],
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 16,
              children: [
                Expanded(child: name),
                level,
              ],
            ),
          Semantics(
            container: true,
            liveRegion: _spoken == kind,
            child: Text(
              rule.level.detail(l, kind),
              style: sharingMuted(context),
            ),
          ),
          if (rule.level != SharingLevel.never)
            _audience(l, rule, closed: closed),
        ],
      ),
    );
  }

  Widget _audience(
    AppLocalizations l,
    SharingRule rule, {
    required bool closed,
  }) {
    final kind = rule.kind;
    final colors = EmberColors.of(context);
    final boxes = [
      SharingBox(
        key: ValueKey((kind, 'administrators')),
        label: l.sharingAdministrators,
        value: rule.administrators,
        onChanged: closed
            ? null
            : (chosen) => _editor.administrators(kind, chosen: chosen),
      ),
      SharingBox(
        key: ValueKey((kind, 'every')),
        label: l.sharingEveryMember,
        detail: l.sharingEveryMemberDetail,
        value: rule.everyMember,
        onChanged: closed
            ? null
            : (chosen) => _editor.everyMember(kind, chosen: chosen),
      ),
    ];
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: l.sharingAudience,
      child: Container(
        padding: const EdgeInsets.only(top: 10),
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: colors.hairline)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 6,
          children: [
            ExcludeSemantics(
              child: Text(
                l.sharingAudience,
                style: EmberType.label.copyWith(color: colors.inkTertiary),
              ),
            ),
            if (widget.stacked)
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: boxes,
              )
            else
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 20,
                children: [for (final box in boxes) Expanded(child: box)],
              ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final group in sharingGroups(rule, widget.draft.names))
                  _GroupChip(
                    sharingGroupName(l, group),
                    onRemove: closed
                        ? null
                        : () {
                            _editor.group(kind, group, chosen: false);
                            widget.focus.add[kind]!.requestFocus();
                          },
                  ),
                OutlinedButton.icon(
                  key: ValueKey((kind, 'add')),
                  focusNode: widget.focus.add[kind],
                  onPressed: closed ? null : () => _editor.pick(kind),
                  icon: const Icon(Icons.add, size: 14),
                  label: Text(l.sharingAddGroup),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _foot(AppLocalizations l, {required bool dirty}) {
    final draft = widget.draft;
    final status = switch (draft.step) {
      SharingForm(unchanged: true) => l.sharingUnchanged,
      _ when dirty => l.sharingUnsaved,
      _ => null,
    };
    final buttons = [
      FilledButton(
        focusNode: widget.focus.review,
        onPressed: draft.closed ? null : _editor.review,
        child: Text(l.sharingReviewChanges),
      ),
      OutlinedButton(
        focusNode: widget.focus.cancel,
        onPressed: draft.closed ? null : _editor.cancel,
        child: Text(l.corpCancel),
      ),
    ];
    return Container(
      padding: const EdgeInsets.only(top: 14),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: EmberColors.of(context).hairline),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          if (status != null)
            Semantics(
              container: true,
              liveRegion: true,
              child: Text(status, style: sharingMuted(context)),
            ),
          if (SettingsPhoneControls.active(context))
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: buttons,
            )
          else
            Wrap(spacing: 8, runSpacing: 8, children: buttons),
        ],
      ),
    );
  }
}

/// A chosen group with the cross that takes it away.
final class _GroupChip extends StatelessWidget {
  const _GroupChip(this.name, {required this.onRemove});
  final String name;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final colors = EmberColors.of(context);
    final phone = SettingsPhoneControls.active(context);
    final target = phone ? sharingTouch : 24.0;
    return Container(
      constraints: BoxConstraints(minHeight: phone ? sharingTouch : 28),
      padding: EdgeInsetsDirectional.only(
        start: phone ? 14 : 10,
        end: phone ? 0 : 1,
      ),
      decoration: ShapeDecoration(
        shape: StadiumBorder(side: BorderSide(color: colors.hairlineStrong)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 5,
        children: [
          Flexible(child: Text(name, style: EmberType.label)),
          IconButton(
            onPressed: onRemove,
            tooltip: l.sharingRemoveGroup(name),
            icon: const Icon(Icons.close),
            style: ButtonStyle(
              iconSize: const WidgetStatePropertyAll(13),
              minimumSize: WidgetStatePropertyAll(Size.square(target)),
              maximumSize: WidgetStatePropertyAll(Size.square(target)),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              shape: WidgetStateProperty.resolveWith(
                (states) => EmberFocusBorder.pill(
                  focus: colors.focus,
                  placement: EmberRingPlacement.inside,
                  ring: states.contains(WidgetState.focused) ? 1 : 0,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
