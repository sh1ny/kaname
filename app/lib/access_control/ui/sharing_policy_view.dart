import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaname_client/kaname_client.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../../settings/ui/settings_screen.dart';
import '../logic/sharing_draft.dart';
import '../logic/sharing_policy.dart';
import 'corp_edit.dart';
import 'sharing_dialogs.dart';
import 'sharing_form.dart';
import 'sharing_history.dart';
import 'sharing_parts.dart';
import 'sharing_table.dart';
import 'sharing_words.dart';

/// The open page: the policy with its earlier versions, or the form.
final class SharingPolicyView extends ConsumerStatefulWidget {
  /// Creates the page for a viewer whose right is confirmed.
  const SharingPolicyView({super.key});

  @override
  ConsumerState<SharingPolicyView> createState() => _SharingPolicyViewState();
}

class _SharingPolicyViewState extends ConsumerState<SharingPolicyView> {
  final _heading = FocusNode(skipTraversal: true);
  final _start = FocusNode();
  final _retry = FocusNode();
  final _versions = FocusNode();
  final _form = SharingFormFocus();

  @override
  void dispose() {
    _heading.dispose();
    _start.dispose();
    _retry.dispose();
    _versions.dispose();
    _form.dispose();
    super.dispose();
  }

  void _focus(FocusNode? node) {
    if (node == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // A node keeps the context of a control that has left the page.
      final target = node.context?.mounted ?? false ? node : _heading;
      if (!mounted || !(target.context?.mounted ?? false)) return;
      target.requestFocus();
      Scrollable.ensureVisible(
        target.context!,
        alignmentPolicy: target == _heading
            ? ScrollPositionAlignmentPolicy.explicit
            : ScrollPositionAlignmentPolicy.keepVisibleAtStart,
      );
    });
  }

  /// Where the focus goes when the edit moves from [old] to [next]. A dialog
  /// takes it by itself.
  FocusNode? _target(SharingDraftState? old, SharingDraftState next) =>
      switch (next) {
        SharingSettled() => _heading,
        SharingIdle() => _start,
        SharingDraft() when old is! SharingDraft => _heading,
        SharingDraft(step: SharingForm(:final archived))
            when archived.isNotEmpty =>
          _form.message,
        SharingDraft(step: SharingForm()) =>
          switch ((old! as SharingDraft).step) {
            SharingPicking(:final kind) => _form.add[kind],
            SharingDiscard() => _form.cancel,
            SharingForm() =>
              (next.step as SharingForm).unchanged ? _form.review : null,
            _ => _form.review,
          },
        SharingDraft(step: SharingUnknown(inForm: true)) => _form.check,
        SharingDraft() => null,
      };

  @override
  Widget build(BuildContext context) {
    ref.listen(sharingDraftProvider, (old, next) => _focus(_target(old, next)));
    ref.listen(sharingPolicyProvider, (old, next) {
      if (old case SharingPolicyLoading(:final again)) {
        if (next is SharingPolicyFailed && again) _focus(_retry);
        if (next is SharingPolicyLoaded && again) _focus(_heading);
      }
    });
    ref.listen(sharingHistoryProvider, (old, next) {
      if (old is SharingHistoryShown &&
          next is SharingHistoryHidden &&
          ref.read(sharingDraftProvider) is! SharingDraft &&
          ref.read(sharingPolicyProvider) is SharingPolicyLoaded) {
        _focus(_versions);
      }
    });
    final draft = ref.watch(sharingDraftProvider);
    final phone = SettingsPhoneControls.active(context);
    return SharingTracking(
      child: CorpModal(
        dialog: draft is SharingDraft ? sharingDialog(draft) : null,
        child: SettingsPhoneControls(
          height: sharingTouch,
          child: LayoutBuilder(
            builder: (context, box) {
              // The column decides, not the window: a sidebar or large text can
              // leave too little room for four columns.
              final stacked =
                  phone ||
                  box.maxWidth < 620 ||
                  MediaQuery.textScalerOf(context).scale(14) > 18;
              return SingleChildScrollView(
                padding: phone
                    ? const EdgeInsets.all(16)
                    : const EdgeInsets.fromLTRB(32, 28, 32, 48),
                child: Align(
                  alignment: AlignmentDirectional.topStart,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 920),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 14,
                      children: switch (draft) {
                        final SharingDraft draft => _editing(
                          draft,
                          phone: phone,
                          stacked: stacked,
                        ),
                        SharingIdle() || SharingSettled() => _reading(
                          phone: phone,
                          stacked: stacked,
                        ),
                      },
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _head(
    String title, {
    required bool phone,
    String? intro,
    bool inBar = false,
    Widget? action,
  }) {
    final heading = Focus(
      focusNode: _heading,
      autofocus: true,
      child: Semantics(
        header: true,
        label: inBar ? title : null,
        child: inBar
            ? const SizedBox(width: double.infinity)
            : Text(
                title,
                style: phone ? EmberType.uiHeading : EmberType.display,
              ),
      ),
    );
    if (phone) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          heading,
          if (intro != null) Text(intro, style: sharingMuted(context)),
          if (action != null)
            Padding(padding: const EdgeInsets.only(top: 14), child: action),
          if (!inBar) const SizedBox(height: 10),
        ],
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        spacing: 16,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                heading,
                if (intro != null) Text(intro, style: sharingQuiet(context)),
              ],
            ),
          ),
          ?action,
        ],
      ),
    );
  }

  Widget _notice(AppLocalizations l) =>
      SharingBanner(title: l.sharingNotice, detail: l.sharingNoticeDetail);

  List<Widget> _editing(
    SharingDraft draft, {
    required bool phone,
    required bool stacked,
  }) {
    final l = AppLocalizations.of(context);
    return [
      _head(
        draft.base == null ? l.sharingMake : l.sharingEditTitle,
        phone: phone,
        intro: phone ? null : l.sharingEditIntro,
      ),
      _notice(l),
      SharingFormView(draft, focus: _form, stacked: stacked),
    ];
  }

  List<Widget> _reading({required bool phone, required bool stacked}) {
    final l = AppLocalizations.of(context);
    final page = ref.watch(sharingPolicyProvider);
    Widget head([Widget? action]) => _head(
      l.pageSharingPolicy,
      phone: phone,
      intro: l.sharingIntro,
      inBar: phone,
      action: action,
    );
    switch (page) {
      case SharingPolicyLoading(again: false):
        return [head(), SharingSkeleton(l.sharingLoading)];
      case SharingPolicyLoading() || SharingPolicyFailed():
        return [
          head(),
          if (page is SharingPolicyLoading) SharingSkeleton(l.sharingLoading),
          SharingBanner(
            tone: SharingTone.error,
            live: true,
            title: l.sharingLoadFailed,
            action: l.requestTryAgain,
            actionFocus: _retry,
            run: ref.read(sharingPolicyProvider.notifier).retry,
          ),
        ];
      case SharingPolicyLoaded(:final current, :final names):
        void start() =>
            ref.read(sharingDraftProvider.notifier).start(current, names);
        if (current == null) {
          return [
            head(),
            SharingEmpty(
              title: l.sharingNone,
              detail: l.sharingNoneDetail,
              action: FilledButton(
                focusNode: _start,
                onPressed: start,
                child: Text(l.sharingMake),
              ),
            ),
          ];
        }
        return [
          head(
            FilledButton(
              focusNode: _start,
              onPressed: start,
              child: Text(l.sharingEdit),
            ),
          ),
          _notice(l),
          ..._policy(l, page, current, stacked: stacked),
        ];
    }
  }

  List<Widget> _policy(
    AppLocalizations l,
    SharingPolicyLoaded page,
    SharingPolicyVersion current, {
    required bool stacked,
  }) {
    final history = ref.watch(sharingHistoryProvider);
    final when = sharingTime(l, current.createdAt);
    final line = Text(switch (current.source) {
      SharingPolicySource.imported => l.sharingVersionImported(
        '${current.version}',
        when,
      ),
      SharingPolicySource.saved => l.sharingVersionSaved(
        '${current.version}',
        when,
      ),
    }, style: sharingQuiet(context));
    final mark = switch (page.notice) {
      SharingNotice.saved => _SavedMark(
        l.corpSaved,
        spoken: l.sharingSavedSpoken('${current.version}'),
      ),
      SharingNotice.checked => _SavedMark(
        l.sharingCheckedSaved,
        spoken: l.sharingCheckedSaved,
      ),
      null => null,
    };
    final earlier = history is SharingHistoryHidden
        ? SharingLink(
            l.sharingShowHistory,
            focusNode: _versions,
            onPressed: () {
              ref.read(sharingPolicyProvider.notifier).acknowledge();
              ref.read(sharingHistoryProvider.notifier).show();
            },
          )
        : null;
    // A phone has no room for a long line, its mark and the command together.
    final below =
        stacked &&
        (mark != null || current.source == SharingPolicySource.imported);
    return [
      if (below)
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            line,
            if (mark != null || earlier != null)
              SharingEnds(start: mark ?? const SizedBox(), end: earlier),
          ],
        )
      else
        SharingEnds(
          start: Wrap(
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [line, ?mark],
          ),
          end: earlier,
        ),
      SharingTable(
        rules: current.rules,
        names: page.names,
        historyDays: page.historyDays,
        stacked: stacked,
      ),
      if (page.names.values.any((group) => group.archived))
        Text(l.sharingArchivedNote, style: sharingMuted(context)),
      if (history is SharingHistoryShown)
        SharingHistoryView(history, stacked: stacked),
    ];
  }
}

/// The green dot and its words after a save.
final class _SavedMark extends StatelessWidget {
  const _SavedMark(this.text, {required this.spoken});
  final String text;
  final String spoken;

  @override
  Widget build(BuildContext context) {
    final colors = EmberColors.of(context);
    return Semantics(
      container: true,
      liveRegion: true,
      excludeSemantics: true,
      label: spoken,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 7,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(shape: BoxShape.circle, color: colors.ok),
          ),
          Flexible(
            child: Text(
              text,
              style: EmberType.body.copyWith(
                fontSize: 12,
                color: colors.inkSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
