import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../esi_sso/data/connected_account.dart';
import '../../esi_sso/logic/account.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../settings/logic/section_requests.dart';
import '../../settings/settings_sections.dart';
import '../logic/session_actions.dart';
import 'shell_keys.dart';
import 'shell_menus.dart';

/// The widest the chip's name may grow, by window class.
const double _wideNameWidth = 160;
const double _narrowNameWidth = 96;

/// The character chip at the end of the top bar (spec "The character chip
/// is on every screen").
///
/// Signed in, it shows the character's initials and name and opens a menu
/// with Settings and Sign out; Sign out is disabled, with a line saying why,
/// while an account change is finishing. A character with no name shows
/// "Signed in" and no initials. Signed out, it reads "Sign in" and opens the
/// account section of Settings. It never shows an account or character id.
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
      return _ChipFace(
        key: ShellKeys.chip,
        focusNode: _focus,
        name: l10n.chipSignIn,
        onPressed: () {
          ref
              .read(settingsSectionRequestProvider.notifier)
              .request(SettingsSectionId.account);
          context.go(accountSectionLocation);
        },
      );
    }
    final name = session.pilot.name.trim();
    final busy = ref.watch(accountBusyProvider);
    final actions = ref.watch(sessionActionsProvider);
    final colors = EmberColors.of(context);
    return MenuAnchor(
      controller: _menu,
      childFocusNode: _focus,
      onClose: () => _menuSession = null,
      menuChildren: [
        MenuItemButton(
          key: ShellKeys.chipSettings,
          focusNode: _firstItem,
          onPressed: () => context.go(settingsPath),
          child: Text(l10n.navSettings),
        ),
        MenuItemButton(
          key: ShellKeys.chipSignOut,
          onPressed: busy ? null : () => actions.signOutSession(session),
          child: Text(l10n.chipSignOut),
        ),
        if (busy)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              EmberSpace.md,
              EmberSpace.xs,
              EmberSpace.md,
              EmberSpace.sm,
            ),
            child: Text(
              l10n.chipSignOutBusy,
              style: EmberType.label.copyWith(color: colors.inkSecondary),
            ),
          ),
      ],
      builder: (context, controller, _) => _ChipFace(
        key: ShellKeys.chip,
        focusNode: _focus,
        initials: name.isEmpty ? null : _initials(name),
        name: name.isEmpty ? l10n.chipSignedIn : name,
        selected: controller.isOpen,
        onPressed: () => _toggle(session),
      ),
    );
  }
}

/// The first letter of the first and the last word of [name], upper case.
String _initials(String name) {
  final words = name.split(RegExp(r'\s+'));
  final first = words.first.characters.first;
  final last = words.length > 1 ? words.last.characters.first : '';
  return (first + last).toUpperCase();
}

/// The chip itself: a 28px pill with an optional monogram and a name cut
/// with an ellipsis, named [name] for assistive technology.
class _ChipFace extends StatefulWidget {
  const _ChipFace({
    required this.focusNode,
    required this.name,
    required this.onPressed,
    this.initials,
    this.selected = false,
    super.key,
  });

  final FocusNode focusNode;
  final String name;
  final String? initials;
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
    final initials = widget.initials;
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
            start: initials == null ? EmberSpace.md : 3,
            end: EmberSpace.md,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (initials != null) ...[
                _Monogram(initials: initials),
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
            ],
          ),
        ),
      ),
    );
    return Semantics(
      container: true,
      button: true,
      label: widget.name,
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

/// The small monogram: serif initials in Ember Text on a Lifted Card tile.
class _Monogram extends StatelessWidget {
  const _Monogram({required this.initials});

  final String initials;

  @override
  Widget build(BuildContext context) {
    final colors = EmberColors.of(context);
    return Container(
      width: 22,
      height: 22,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colors.raised,
        shape: BoxShape.circle,
        border: Border.all(color: colors.hairline),
      ),
      child: Text(
        initials,
        maxLines: 1,
        style: EmberType.proseSmall.copyWith(
          fontSize: 10.5,
          height: 1,
          fontWeight: FontWeight.w600,
          color: colors.accentText,
        ),
      ),
    );
  }
}
