import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kaname_client/kaname_client.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../esi_sso/data/character_access.dart';
import '../../esi_sso/logic/account.dart';
import '../../esi_sso/logic/character_access.dart';
import '../../esi_sso/logic/member_roster.dart';
import '../../esi_sso/ui/account_character_card.dart';
import '../../esi_sso/ui/permission_sheet.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../settings/settings_sections.dart';
import '../logic/session_actions.dart';
import 'shell_menus.dart';

/// The server knows all of its own rejections. An unseen desktop row may add
/// to them, so even the phone only claims a lower bound before the last page.
String renewalCount(
  AppLocalizations l,
  MemberRosterReady roster, {
  bool spoken = false,
}) {
  final n = roster.renewals;
  if (roster.page.next == null) {
    return n == 1 ? l.menuRenewOne : l.menuRenewMany('$n');
  }
  if (spoken) return n == 1 ? l.menuRenewSpokenOne : l.menuRenewSpoken('$n');
  return n == 1 ? l.menuRenewAtLeastOne : l.menuRenewSome('$n');
}

/// Recheck membership, controller and both revisions before offering approval.
/// The EVE press in the sheet performs its own final check as usual.
Future<void> renewFromShell(
  BuildContext context,
  WidgetRef ref,
  OrderedCharacter target,
) async {
  final before = ref.read(memberRosterProvider);
  final id = target.characterId;
  if (before is! MemberRosterReady ||
      !before.needsRenewal(id) ||
      !before.ordered!.characters.any((r) => identical(target, r)) ||
      ref.read(accountBusyProvider)) {
    return;
  }
  final binding = ref.read(connectedAccountBindingProvider);
  final epoch = ref.read(membershipEpochProvider);
  final owner = ref.read(characterAccessProvider.notifier);
  await owner.open(id);
  if (!context.mounted ||
      !ref.context.mounted ||
      ref.read(connectedAccountBindingProvider) != binding ||
      ref.read(membershipEpochProvider) != epoch) {
    return;
  }
  final value = ref.read(characterAccessProvider);
  if (value.character != id) return;
  final info = value.details;
  final local = before.local[id];
  try {
    if (info == null ||
        info.blocked ||
        info.revision != target.revision ||
        info.generation != target.reading?.generation ||
        info.phase.name != target.reading?.phase ||
        ref.read(accountBusyProvider)) {
      return;
    }
    if (value.localControl) {
      if (local == null || !local.needsApproval || value.local != local) return;
    } else if (!info.canAllow ||
        info.permission != ServerPermission.renew ||
        target.reading?.needsRenewal != true) {
      return;
    }
    await showPermissionSheet(context, PermissionAction.allow, renewal: true);
  } finally {
    if (context.mounted &&
        ref.context.mounted &&
        ref.read(connectedAccountBindingProvider) == binding &&
        ref.read(characterAccessProvider).character == id) {
      owner.close();
    }
  }
}

/// The chip and the renewal picker share portraits, names and available roles.
class CharacterMenuRow extends StatelessWidget {
  const CharacterMenuRow({
    required this.item,
    required this.roster,
    required this.row,
    required this.press,
    this.picker = false,
    this.focusNode,
    super.key,
  });
  final MemberCharacter item;
  final MemberRosterReady roster;
  final OrderedCharacter? row;
  final VoidCallback? press;
  final bool picker;
  final FocusNode? focusNode;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final corp = item.affiliation?.corporationId;
    final organisation = corp == null
        ? null
        : roster.labels[(alliance: false, subject: corp)]?.name;
    final main = item.characterId == roster.page.main?.characterId;
    final renew = roster.needsRenewal(item.characterId);
    final note = [
      if (!picker && renew)
        l.accountRenew
      else ...[
        if (!picker && main) l.accountMain,
        if (!picker && row?.state == MemberState.guest) l.esiRosterGuest,
        ?organisation,
      ],
    ].join(' · ');
    return MenuItemButton(
      key: ValueKey(item.characterId),
      focusNode: focusNode,
      onPressed: press,
      leadingIcon: AccountPortrait(item, size: 32, main: main && !picker),
      child: MenuCaption(item.name, note: note),
    );
  }
}

/// Keep names and reasons within the menu on narrow windows.
class MenuCaption extends StatelessWidget {
  const MenuCaption(this.title, {this.note = '', super.key});
  final String title;
  final String note;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: (MediaQuery.sizeOf(context).width - 112).clamp(120, 248).toDouble(),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: EmberSpace.xs),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
          if (note.isNotEmpty)
            Text(
              note,
              style: EmberType.label.copyWith(
                color: EmberColors.of(context).inkSecondary,
              ),
            ),
        ],
      ),
    ),
  );
}

/// An independent status action. It never replaces a server or data problem.
class RenewalStatus extends ConsumerStatefulWidget {
  const RenewalStatus({required this.mainFocus, super.key});
  final FocusNode? mainFocus;
  @override
  ConsumerState<RenewalStatus> createState() => _StatusState();
}

class _StatusState extends ConsumerState<RenewalStatus>
    with ShellMenuRegistration<RenewalStatus> {
  @override
  final shellMenu = MenuController();
  final _first = FocusNode();
  final _focus = FocusNode();
  @override
  void initState() {
    super.initState();
    ref.listenManual(connectedAccountBindingProvider, (_, _) => _close());
    ref.listenManual(memberRosterProvider, (_, next) {
      if (next is! MemberRosterReady || next.renewals == 0) _close();
    });
  }

  void _close() {
    final held = _focus.hasFocus || shellMenu.isOpen;
    if (shellMenu.isOpen) shellMenu.close();
    if (held) widget.mainFocus?.requestFocus();
  }

  @override
  void dispose() {
    _focus.dispose();
    _first.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final roster = ref.watch(memberRosterProvider);
    if (roster is! MemberRosterReady || roster.renewals == 0) {
      return const SizedBox.shrink();
    }
    final l = AppLocalizations.of(context);
    final rows = roster.ordered!.characters;
    final affected = <(int, OrderedCharacter, String)>[];
    for (final (index, row) in rows.indexed) {
      if (row.reading?.needsRenewal != true &&
          roster.local[row.characterId]?.needsApproval != true) {
        continue;
      }
      final key = row.name.toLowerCase();
      final place = affected.indexWhere((e) => key.compareTo(e.$3) < 0);
      if (place < 0) {
        if (affected.length < 6) affected.add((index, row, key));
      } else {
        affected.insert(place, (index, row, key));
        if (affected.length > 6) affected.removeLast();
      }
    }
    final count = renewalCount(l, roster);
    final busy = ref.watch(accountBusyProvider);
    void renew(OrderedCharacter row) =>
        unawaited(renewFromShell(context, ref, row));
    return MenuAnchor(
      controller: shellMenu,
      childFocusNode: _focus,
      menuChildren: [
        Padding(
          padding: const EdgeInsets.all(EmberSpace.md),
          child: Text(l.menuRenewTitle, style: EmberType.uiHeading),
        ),
        for (final (i, (index, row, _)) in affected.indexed)
          CharacterMenuRow(
            item: roster.page.characters[index],
            roster: roster,
            row: row,
            picker: true,
            press: busy ? null : () => renew(row),
            focusNode: i == 0 ? _first : null,
          ),
        if (roster.renewals > 6 || roster.renewals > affected.length)
          MenuItemButton(
            onPressed: () => context.go(accountPath),
            child: Text(l.menuAll),
          ),
      ],
      builder: (context, controller, child) => TextButton(
        focusNode: _focus,
        style: TextButton.styleFrom(
          minimumSize: const Size(0, EmberSize.statusBar - 4),
          padding: const EdgeInsets.symmetric(horizontal: EmberSpace.sm),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          visualDensity: VisualDensity.compact,
        ),
        onPressed: busy
            ? null
            : () {
                if (controller.isOpen) {
                  controller.close();
                  return;
                }
                if (roster.renewals == 1 && affected.length == 1) {
                  renew(affected.first.$2);
                  return;
                }
                controller.open();
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted && controller.isOpen) _first.requestFocus();
                });
              },
        child: Text(
          count,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: EmberType.label.copyWith(
            color: EmberColors.of(context).warnInk,
          ),
        ),
      ),
    );
  }
}
