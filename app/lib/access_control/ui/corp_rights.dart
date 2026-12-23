import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaname_client/kaname_client.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../logic/connected_access.dart';
import '../logic/corp.dart';
import '../logic/corp_edit.dart';
import '../logic/corp_people.dart';
import 'right_texts.dart';

/// Only advertised ordinary actions get a control. A lost reply is neither on nor off.
final class CorpRights extends ConsumerStatefulWidget {
  const CorpRights(this.group, {super.key});
  final AccessGroup group;
  @override
  ConsumerState<CorpRights> createState() => _CorpRightsState();
}

class _CorpRightsState extends ConsumerState<CorpRights> {
  final _heading = FocusNode(skipTraversal: true), _check = FocusNode();
  final _boxes = {for (final right in GroupRight.values) right: FocusNode()};
  @override
  void dispose() {
    _heading.dispose();
    for (final box in _boxes.values) {
      box.dispose();
    }
    _check.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final group = widget.group;
    final current = ref.watch(corpEditProvider);
    final edit = current?.kind == EditKind.right ? current : null;
    final offered = ref.read(corpProvider.notifier).offered;
    final stage = edit?.stage;
    final unknown = edit?.uncertain ?? false;
    final given = GroupRight.among(group.grants!);
    bool active(GroupRight right) =>
        stage == EditStage.sending && edit!.right == right
        ? edit.enabled
        : given.contains(right);
    final owner = ref.read(corpEditProvider.notifier);
    final assignment = ref.watch(corpAssignmentProvider);
    final disabled =
        edit?.blocksChanges == true || assignment?.blocksChanges == true;
    void toggle(GroupRight right) {
      if (!disabled) owner.save(right: right, enabled: !active(right));
    }

    ref.listen(corpEditProvider, (before, next) {
      if (next?.kind != EditKind.right || next!.busy) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || ref.read(corpEditProvider) != next) return;
        final target = next.uncertain
            ? _check
            : !ref.read(corpProvider.notifier).offered.contains(next.right)
            ? _heading
            : _boxes[next.right]!;
        target.requestFocus();
      });
    });
    final feedback = switch (stage) {
      EditStage.refused => [l.corpRefused, l.corpCurrent(group.label)],
      EditStage.failed => [l.corpFailed, l.corpEffective],
      EditStage.unknown || EditStage.checking => [
        l.corpSaveUnknown,
        l.corpGrantUnknown(group.label, edit!.right!.clause(l)),
      ],
      EditStage.checked => [l.corpCheckedSaved],
      EditStage.unchanged => [l.corpNotSaved],
      _ => const <String>[],
    };
    final colors = EmberColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        Wrap(
          spacing: EmberSpace.md,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Focus(
              focusNode: _heading,
              child: Semantics(
                header: true,
                child: Text(l.corpRights, style: EmberType.uiHeading),
              ),
            ),
            if (stage == EditStage.sending || stage == EditStage.saved)
              Semantics(
                liveRegion: true,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: EmberSpace.sm,
                  children: [
                    DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: stage == EditStage.saved
                            ? colors.ok
                            : Theme.of(context).colorScheme.primary,
                      ),
                      child: const SizedBox.square(dimension: 6),
                    ),
                    Flexible(
                      child: Text(
                        stage == EditStage.saved ? l.corpSaved : l.corpSaving,
                        style: EmberType.label.copyWith(
                          color: colors.inkSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            color: colors.panel,
            borderRadius: BorderRadius.circular(EmberRadius.l),
            border: Border.all(color: colors.hairline),
          ),
          child: Padding(
            padding: const EdgeInsets.all(EmberSpace.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: EmberSpace.sm,
              children: [
                for (final right in offered) ...[
                  Text(right.area(l), style: EmberType.label),
                  _RightBox(
                    right,
                    focus: _boxes[right]!,
                    value: unknown && edit!.right == right
                        ? null
                        : active(right),
                    onToggle: disabled ? null : () => toggle(right),
                  ),
                ],
                if (offered.isNotEmpty && !unknown)
                  Text(offered.any(active) ? l.corpOnTop : l.corpEmptyRights),
                if (feedback.isNotEmpty)
                  Semantics(
                    liveRegion: true,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [for (final line in feedback) Text(line)],
                    ),
                  ),
                if (unknown)
                  TextButton(
                    focusNode: _check,
                    onPressed: edit!.busy ? null : owner.check,
                    child: Text(l.corpCheck),
                  ),
                if (stage == EditStage.failed || stage == EditStage.unchanged)
                  TextButton(
                    onPressed: disabled
                        ? null
                        : () => owner.save(
                            right: edit!.right,
                            enabled: edit.enabled,
                          ),
                    child: Text(l.requestTryAgain),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// One right that saves by itself. A null [value] is a lost reply.
final class _RightBox extends StatelessWidget {
  const _RightBox(
    this.right, {
    required this.focus,
    required this.value,
    required this.onToggle,
  });
  final GroupRight right;
  final FocusNode focus;
  final bool? value;
  final VoidCallback? onToggle;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final label = right.label(l);
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: value == null ? l.corpNotKnown(label) : right.spoken(l),
      enabled: onToggle != null,
      checked: value,
      onTap: onToggle,
      child: InkWell(
        focusNode: focus,
        // A waiting box keeps the focus, so it stays pressable without effect.
        onTap: onToggle ?? () {},
        child: Row(
          children: [
            ExcludeFocus(
              child: value == null
                  ? const SizedBox.square(
                      dimension: 48,
                      child: Center(child: Text('?')),
                    )
                  : IgnorePointer(
                      child: Checkbox(value: value, onChanged: (_) {}),
                    ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: EmberType.control),
                  Text(right.detail(l)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
