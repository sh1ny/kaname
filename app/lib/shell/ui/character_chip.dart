import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kaname_client/kaname_client.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../esi_sso/data/connected_account.dart';
import '../../esi_sso/logic/account.dart';
import '../../esi_sso/logic/account_destination.dart';
import '../../esi_sso/logic/member_roster.dart';
import '../../esi_sso/logic/session_platform.dart';
import '../../esi_sso/logic/sessions.dart';
import '../../esi_sso/logic/sign_in.dart';
import '../../esi_sso/ui/account_actions.dart';
import '../../esi_sso/ui/account_character_card.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../server/data/server_address.dart';
import '../../server/logic/server_target.dart';
import '../../settings/settings_sections.dart';
import '../logic/session_actions.dart';
import 'character_renewals.dart';
import 'shell_keys.dart';
import 'shell_menus.dart';

/// The widest the chip's name may grow, by window class.
const double _wideNameWidth = 160;
const double _narrowNameWidth = 96;

/// The character chip at the end of the top bar (spec "The character chip
/// is on every screen").
///
/// Only a confirmed main supplies the name, never the signing character as
/// a substitute. Signed out, the chip opens the account section of Settings.
///
/// When the session the menu was opened for ends or is replaced, even by a
/// session of the same character, the menu closes and focus returns to the
/// chip; Sign out always acts through [SessionActions.signOutSession] with
/// the session it was offered for, so a late activation does nothing.
class CharacterChip extends ConsumerStatefulWidget {
  /// Creates the chip.
  const CharacterChip({super.key});

  @override
  ConsumerState<CharacterChip> createState() => _CharacterChipState();
}

class _CharacterChipState extends ConsumerState<CharacterChip>
    with ShellMenuRegistration<CharacterChip> {
  final MenuController _menu = MenuController();

  @override
  MenuController get shellMenu => _menu;
  final FocusNode _focus = FocusNode(debugLabel: 'character chip');
  final FocusNode _firstItem = FocusNode(debugLabel: 'chip menu first item');
  ConnectedSession? _menuSession;

  @override
  void initState() {
    super.initState();
    ref.listenManual(connectedAccountSessionProvider, (_, next) {
      if (_menu.isOpen && !identical(next, _menuSession)) {
        _menu.close();
        _focus.requestFocus();
      }
    });
  }

  @override
  void dispose() {
    _focus.dispose();
    _firstItem.dispose();
    super.dispose();
  }

  void _toggle(ConnectedSession session) {
    if (_menu.isOpen) {
      _menu.close();
      return;
    }
    _menuSession = session;
    _menu.open();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _menu.isOpen) _firstItem.requestFocus();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final session = ref.watch(connectedAccountSessionProvider);
    if (session == null) {
      final standalone = ref.watch(serverTargetProvider) is NoServer;
      if (standalone && !ref.watch(desktopHolderSupportedProvider)) {
        return Text(l10n.settingsStandalone);
      }
      return _ChipFace(
        key: ShellKeys.chip,
        focusNode: _focus,
        name: l10n.chipSignIn,
        onPressed: () =>
            context.go(standalone ? thisComputerPath : accountPath),
      );
    }
    final view = ref.watch(memberRosterProvider);
    final ready = view is MemberRosterReady ? view : null;
    final main = ready?.page.main;
    final name = main?.name.trim() ?? '';
    final text = name.isEmpty ? l10n.chipSignedIn : name;
    final busy = ref.watch(accountBusyProvider);
    final endingBlocked = ref.watch(signOutHereBusyProvider);
    final waiting = ref.watch(
      signInProvider.select((flow) => flow.attempt?.shown),
    );
    final web = ref.watch(webSessionPlatformProvider) != null;
    final rows = ready?.page.characters ?? const <MemberCharacter>[];
    final warn = ready != null && ready.renewals > 0;
    final actions = ref.watch(sessionActionsProvider);
    final colors = EmberColors.of(context);
    bool current() =>
        mounted &&
        identical(ref.read(connectedAccountSessionProvider), session);
    void account() {
      if (current()) context.go(accountPath);
    }

    Future<void> select(
      MemberCharacter item,
      OrderedCharacter? row,
      bool renew,
    ) async {
      if (!current() || !identical(ref.read(memberRosterProvider), ready)) {
        return;
      }
      if (renew && row != null) {
        await renewFromShell(context, ref, row);
        if (current()) _focus.requestFocus();
        return;
      }
      ref.read(accountDestinationProvider.notifier).select(item);
      account();
    }

    return MenuAnchor(
      controller: _menu,
      childFocusNode: _focus,
      onClose: () => _menuSession = null,
      menuChildren: [
        Padding(
          padding: const EdgeInsets.all(EmberSpace.md),
          child: Semantics(
            header: true,
            child: Text(l10n.menuCharacters, style: EmberType.uiHeading),
          ),
        ),
        if (ready != null) ...[
          for (final (i, item) in rows.take(6).indexed)
            CharacterMenuRow(
              item: item,
              roster: ready,
              row: ready.ordered?.characters[i],
              focusNode: i == 0 ? _firstItem : null,
              press: busy && ready.needsRenewal(item.characterId)
                  ? null
                  : () => unawaited(
                      select(
                        item,
                        ready.ordered?.characters[i],
                        ready.needsRenewal(item.characterId),
                      ),
                    ),
            ),
          if (rows.length > 6 || ready.page.next != null)
            MenuItemButton(onPressed: account, child: Text(l10n.menuAll)),
        ] else if (view is MemberRosterFailed) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: EmberSpace.md),
            child: Semantics(
              liveRegion: true,
              child: MenuCaption(l10n.menuReadFailed),
            ),
          ),
          MenuItemButton(
            closeOnActivate: false,
            onPressed: () => ref.read(memberRosterProvider.notifier).refresh(),
            child: Text(l10n.gateTryAgain),
          ),
        ] else
          for (var i = 0; i < 2; i++)
            ExcludeSemantics(
              child: Container(
                width: 220,
                height: 30,
                margin: const EdgeInsets.all(EmberSpace.sm),
                color: colors.hover,
              ),
            ),
        const Divider(),
        MenuItemButton(
          onPressed: busy
              ? null
              : () {
                  if (current() && !ref.read(accountBusyProvider)) {
                    unawaited(showAccountAdd(context, ref));
                  }
                },
          leadingIcon: const Icon(Icons.add),
          child: MenuCaption(
            l10n.accountAdd,
            note: busy
                ? switch (waiting) {
                    true => l10n.menuAddBusy,
                    false => l10n.accountCancelledApproval,
                    null => l10n.chipSignOutBusy,
                  }
                : rows.length == 1
                ? l10n.menuAddHint
                : '',
          ),
        ),
        MenuItemButton(
          focusNode: rows.isEmpty ? _firstItem : null,
          onPressed: account,
          leadingIcon: const Icon(Icons.manage_accounts_outlined),
          child: Text(l10n.accountTitle),
        ),
        MenuItemButton(
          key: ShellKeys.chipSettings,
          onPressed: () {
            if (current()) context.go(settingsPath);
          },
          leadingIcon: const Icon(Icons.settings_outlined),
          child: Text(l10n.navSettings),
        ),
        const Divider(),
        MenuItemButton(
          key: ShellKeys.chipSignOut,
          onPressed: endingBlocked
              ? null
              : () => actions.signOutSession(session),
          leadingIcon: const Icon(Icons.logout),
          child: MenuCaption(
            l10n.chipSignOut,
            note: endingBlocked
                ? l10n.chipSignOutBusy
                : web
                ? l10n.menuBrowser
                : l10n.menuApp,
          ),
        ),
      ],
      builder: (context, controller, _) => _ChipFace(
        key: ShellKeys.chip,
        focusNode: _focus,
        main: name.isEmpty ? null : main,
        name: text,
        warning: warn,
        spoken: warn
            ? l10n.menuWithCount(text, renewalCount(l10n, ready, spoken: true))
            : l10n.menuLabel(text),
        selected: controller.isOpen,
        onPressed: () => _toggle(session),
      ),
    );
  }
}

/// The chip itself: a 28px pill with an optional monogram and a name cut
/// with an ellipsis, named [name] for assistive technology.
class _ChipFace extends StatefulWidget {
  const _ChipFace({
    required this.focusNode,
    required this.name,
    required this.onPressed,
    this.main,
    this.warning = false,
    this.spoken,
    this.selected = false,
    super.key,
  });

  final FocusNode focusNode;
  final String name;
  final MemberCharacter? main;
  final bool warning;
  final String? spoken;
  final bool selected;
  final VoidCallback onPressed;

  @override
  State<_ChipFace> createState() => _ChipFaceState();
}

class _ChipFaceState extends State<_ChipFace> {
  bool _focused = false;
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final colors = EmberColors.of(context);
    final narrow = MediaQuery.sizeOf(context).width <= 760;
    final active = widget.selected || _hovered;
    final foreground = widget.selected ? colors.accentText : colors.ink;
    final showInitials = widget.main != null;
    final face = DecoratedBox(
      decoration: ShapeDecoration(
        color: widget.selected
            ? colors.accentSoft
            : active
            ? colors.hover
            : null,
        shape: EmberFocusBorder(
          radius: EmberRadius.pill,
          side: BorderSide(
            color: widget.selected ? colors.accentLine : colors.hairlineStrong,
          ),
          focus: colors.focus,
          ring: _focused ? 1 : 0,
        ),
      ),
      child: SizedBox(
        height: EmberSize.control,
        child: Padding(
          padding: EdgeInsetsDirectional.only(
            start: !showInitials ? EmberSpace.md : 3,
            end: showInitials ? EmberSpace.sm : EmberSpace.md,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (showInitials) ...[
                AccountPortrait(widget.main!, size: 22),
                const SizedBox(width: EmberSpace.xs + 2),
              ],
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: narrow ? _narrowNameWidth : _wideNameWidth,
                ),
                child: Text(
                  widget.name,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: EmberType.control.copyWith(color: foreground),
                ),
              ),
              if (showInitials || widget.warning) ...[
                const SizedBox(width: EmberSpace.xs + 2),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: widget.warning ? colors.warnStrong : colors.ok,
                    shape: BoxShape.circle,
                  ),
                  child: const SizedBox.square(dimension: 7),
                ),
                const SizedBox(width: EmberSpace.xs),
                Icon(Icons.expand_more, size: 14, color: colors.inkSecondary),
              ],
            ],
          ),
        ),
      ),
    );
    return Semantics(
      container: true,
      button: true,
      label: widget.spoken ?? widget.name,
      liveRegion: widget.warning,
      child: FocusableActionDetector(
        focusNode: widget.focusNode,
        mouseCursor: SystemMouseCursors.click,
        onShowFocusHighlight: (value) => setState(() => _focused = value),
        onShowHoverHighlight: (value) => setState(() => _hovered = value),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              widget.onPressed();
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onPressed,
          child: ExcludeSemantics(child: Center(child: face)),
        ),
      ),
    );
  }
}
