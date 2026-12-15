import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaname_client/kaname_client.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../logic/connected_access.dart';
import '../logic/corp_people.dart';
import 'corp_lists.dart';
import 'corp_portrait.dart';
import 'corp_search.dart';

/// The person here is the original selected row, even across a list refresh.
final class CorpConfirmation extends ConsumerWidget {
  const CorpConfirmation(
    this.group,
    this.action, {
    required this.admin,
    super.key,
  });
  final AccessGroup group;
  final Assignment action;
  final bool admin;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final owner = ref.read(corpAssignmentProvider.notifier);
    final row = action.row, match = action.match;
    final adding = match != null;
    final isManager = action.role == GroupRole.manager;
    final own = row?.own == true;
    final name =
        match?.name ??
        row?.name ??
        (admin ? l.corpThisAccount : l.corpThisMember);
    final subject = own ? l.corpYourself : name;
    final display =
        match?.name ??
        row?.name ??
        (admin ? l.corpThisAccountUpper : l.corpThisMemberUpper);
    final title = adding
        ? l.corpAppoint(name)
        : isManager
        ? l.corpConfirmManager(subject, group.label)
        : l.corpConfirmRemove(subject, group.label);
    final closeOnly =
        action.stage == AssignmentStage.last ||
        action.stage == AssignmentStage.ineligible;
    final confirm = adding
        ? l.corpMakeAdmin
        : own
        ? l.corpRemoveSelf
        : row!.name == null
        ? l.accessRemoveUnmatched
        : isManager
        ? l.corpRemoveManager
        : l.accessRemove;
    final message = switch (action.stage) {
      AssignmentStage.ineligible => [l.corpNotAdded(name), l.corpIneligible],
      AssignmentStage.last => [
        l.corpLast(display),
        [
          l.corpNeedAdmin,
          if (group.memberCount > 1) l.corpOthers,
          l.corpAppointFirst,
        ].join(' '),
      ],
      AssignmentStage.failed =>
        adding
            ? [l.corpNotAdded(name), l.corpCouldNot]
            : [l.corpRemoveFailed(display), l.corpStill(group.label)],
      AssignmentStage.uncertain || AssignmentStage.checking =>
        adding
            ? [l.corpAddUnknown(name)]
            : [l.corpRemoveUnknown(name), l.corpMayStill(group.label)],
      AssignmentStage.absent => [l.corpAbsent(name, group.label)],
      _ => const <String>[],
    };
    final (button, run) = switch (action.stage) {
      AssignmentStage.sending => (
        adding ? l.corpAdding : l.accessRemoving,
        null,
      ),
      AssignmentStage.failed => (l.requestTryAgain, owner.retry),
      AssignmentStage.uncertain || AssignmentStage.checking => (
        l.corpCheck,
        action.busy ? null : owner.check,
      ),
      AssignmentStage.absent => (l.corpAdd, owner.retry),
      _ => (confirm, owner.confirm),
    };
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): owner.close},
      child: AlertDialog(
        scrollable: true,
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: EmberSpace.md,
          children: [
            if (row?.equalNames != null || match?.equalNames != null)
              _duplicate(l),
            if (message.isNotEmpty)
              Semantics(
                container: true,
                liveRegion: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [for (final line in message) Text(line)],
                ),
              )
            else if (adding)
              Text(l.corpWhole)
            else
              for (final text in _effects(l, row!)) Text(text),
          ],
        ),
        actions: [
          TextButton(
            key: ValueKey(closeOnly),
            autofocus: closeOnly || action.stage == AssignmentStage.asking,
            onPressed: action.busy ? null : owner.close,
            child: Text(
              closeOnly || action.uncertain ? l.corpClose : l.corpCancel,
            ),
          ),
          if (!closeOnly)
            FilledButton(
              key: ValueKey(action.stage),
              autofocus: message.isNotEmpty,
              onPressed: run,
              style: !adding && !action.uncertain
                  ? FilledButton.styleFrom(
                      backgroundColor: Theme.of(context).colorScheme.error,
                    )
                  : null,
              child: Semantics(
                liveRegion: action.busy,
                excludeSemantics: action.stage == AssignmentStage.sending,
                label: action.stage != AssignmentStage.sending
                    ? null
                    : adding
                    ? l.corpAddingWho(name)
                    : l.corpRemoving(name),
                child: Text(button),
              ),
            ),
        ],
      ),
    );
  }

  Widget _duplicate(AppLocalizations l) {
    final match = action.match;
    final row = action.row;
    final chose = match != null ? l.corpChose : l.corpChoseRow;
    final text = match != null
        ? matchDetail(l, match)
        : personDetail(l, row!, admin);
    final spoken = match != null
        ? matchDetail(l, match, spoken: true)
        : text.toLowerCase().replaceAll(' · ', ', ');
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: '$chose $spoken',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(chose),
          Row(
            spacing: EmberSpace.md,
            children: [
              CorpPortrait(match?.portrait ?? row?.portrait),
              Expanded(child: Text(text)),
            ],
          ),
        ],
      ),
    );
  }

  Iterable<String> _effects(AppLocalizations l, GroupPerson row) sync* {
    final missing = row.name == null, own = row.own;
    final outside = !missing && row.account?.state == MemberState.none;
    if (!admin) {
      if (missing) {
        yield l.corpUnknownToYou;
        yield l.corpMayKnow;
      }
      yield own ? l.corpDelegateSelf : l.corpDelegateWarning;
      yield own ? l.corpYouOnly : l.corpIfOnly;
      if (missing) yield l.corpFullToAdd;
      return;
    }
    if (missing) {
      yield l.corpNoAccount;
      yield l.corpNoCharacter;
    }
    switch (action.role) {
      case GroupRole.administrator:
        if (own) {
          yield l.corpSelfWarning;
        } else {
          yield l.corpAdminCan;
          yield l.corpManageAccess;
          yield l.corpManageStatic;
          yield l.corpOpenAdmin;
          yield l.corpAdminLeaves;
        }
        if (outside) yield own ? l.corpYouOnly : l.corpOnlyAccess;
      case GroupRole.manager:
        yield own ? l.corpLoseYourDelegation : l.corpLoseDelegation;
        if (outside) yield own ? l.corpIfYourDelegation : l.corpIfDelegation;
      case GroupRole.member:
        if (group.grants!.contains(staticDataAdminPermission)) {
          yield l.corpMayManage(group.label);
          yield missing
              ? l.corpOtherGroup
              : own
              ? l.corpYouLeave
              : l.corpWholeLeaves;
          if (outside) yield own ? l.corpYouOnly : l.corpOnlyAccess;
        } else {
          yield missing
              ? l.corpGivesNothing
              : own
              ? l.corpNoGrantYou
              : l.corpNoGrant;
        }
    }
    if (missing) yield l.corpCannotReAdd;
  }
}

/// The fixed rights of the protected group are explanatory, never editable.
final class AdministratorRights extends StatelessWidget {
  const AdministratorRights({super.key});
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    Widget right(String label) => Semantics(
      container: true,
      checked: true,
      enabled: false,
      child: Row(
        children: [
          const Checkbox(value: true, onChanged: null),
          Expanded(child: Text(label, style: EmberType.control)),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.all(EmberSpace.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: EmberSpace.sm,
        children: [
          Semantics(
            header: true,
            child: Text(l.corpAdminRights, style: EmberType.title),
          ),
          Text(l.areaCorp, style: EmberType.label),
          right(l.corpAdminAction),
          Text(l.corpAdminGroups),
          Text(l.areaAdmin, style: EmberType.label),
          right(l.accessStaticData),
          right(l.corpHealth),
          Text(l.corpHealthDetail),
          right(l.corpTotals),
          Text(l.corpTotalsDetail),
          Text(l.corpAdminFixed),
        ],
      ),
    );
  }
}
