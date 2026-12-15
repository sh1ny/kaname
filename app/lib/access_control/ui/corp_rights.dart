import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaname_client/kaname_client.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../logic/connected_access.dart';
import '../logic/corp.dart';
import '../logic/corp_edit.dart';
import '../logic/corp_people.dart';

/// Only advertised ordinary actions get a control. A lost reply is neither on nor off.
final class CorpRights extends ConsumerStatefulWidget {
  const CorpRights(this.group, {super.key});
  final AccessGroup group;
  @override
  ConsumerState<CorpRights> createState() => _CorpRightsState();
}

class _CorpRightsState extends ConsumerState<CorpRights> {
  final _heading = FocusNode(skipTraversal: true),
      _box = FocusNode(),
      _check = FocusNode();
  @override
  void dispose() {
    _heading.dispose();
    _box.dispose();
    _check.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final group = widget.group;
    final current = ref.watch(corpEditProvider);
    final edit = current?.kind == EditKind.right ? current : null;
    final offered = ref.read(corpProvider.notifier).offersStatic;
    final stage = edit?.stage;
    final unknown = edit?.uncertain ?? false;
    final active = stage == EditStage.sending
        ? edit!.enabled
        : group.grants!.contains(staticDataAdminPermission);
    final owner = ref.read(corpEditProvider.notifier);
    final assignment = ref.watch(corpAssignmentProvider);
    final disabled =
        edit?.blocksChanges == true || assignment?.blocksChanges == true;
    void toggle() {
      if (!disabled) owner.save(enabled: !active);
    }

    ref.listen(corpEditProvider, (before, next) {
      if (next?.kind != EditKind.right || next!.busy) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || ref.read(corpEditProvider) != next) return;
        final target = next.uncertain
            ? _check
            : !ref.read(corpProvider.notifier).offersStatic
            ? _heading
            : _box;
        target.requestFocus();
      });
    });
    final feedback = switch (stage) {
      EditStage.refused => [l.corpRefused, l.corpCurrent(group.label)],
      EditStage.failed => [l.corpFailed, l.corpEffective],
      EditStage.unknown || EditStage.checking => [
        l.corpSaveUnknown,
        l.corpGrantUnknown(group.label),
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
                if (offered) ...[
                  Text(l.areaAdmin, style: EmberType.label),
                  Semantics(
                    container: true,
                    excludeSemantics: true,
                    label: unknown ? l.corpNotKnown : l.accessStaticData,
                    enabled: !disabled,
                    checked: unknown ? null : active,
                    onTap: disabled ? null : toggle,
                    child: InkWell(
                      focusNode: _box,
                      onTap: toggle,
                      child: Row(
                        children: [
                          ExcludeFocus(
                            child: unknown
                                ? const SizedBox.square(
                                    dimension: 48,
                                    child: Center(child: Text('?')),
                                  )
                                : IgnorePointer(
                                    child: Checkbox(
                                      value: active,
                                      onChanged: (_) => toggle(),
                                    ),
                                  ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l.accessStaticData,
                                  style: EmberType.control,
                                ),
                                Text(l.corpStaticDetail),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (!unknown) Text(active ? l.corpOnTop : l.corpEmptyRights),
                ],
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
                        : () => owner.save(enabled: edit!.enabled),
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
