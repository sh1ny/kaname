import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../access_control/ui/access_settings_section.dart';
import '../../esi_sso/ui/call_log_panel.dart';
import '../../esi_sso/ui/esi_account_section.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../server/ui/server_section.dart';
import '../logic/section_requests.dart';
import '../settings_sections.dart';
import 'about_section.dart';
import 'appearance_section.dart';
import 'static_data_section.dart';

/// The widest the Settings content grows, for comfortable line lengths.
const double _maxContentWidth = 640;

/// The window width below which Settings uses the tighter side padding.
const double _narrowWidth = 600;

/// The Settings destination: Appearance, Server, Static data and About.
///
/// The sections stack vertically and the column scrolls vertically only, so a
/// 390px window needs no horizontal scrolling.
///
/// An address naming a section (`#server`, `#account`, `#game-data`) scrolls
/// that section into view and moves focus to its heading: when Settings opens
/// on it, when the fragment changes, and on each [SectionRequest], so a
/// control that leads to the section shown now shows it again. An unknown or
/// missing fragment opens Settings at its top, and a change to one from a
/// section's fragment returns it there; a rebuild with the same fragment
/// leaves the scroll where the person put it. Coming back from another page
/// (licences, another area, not-found) counts as opening Settings again: a section's address shows that
/// section, even when the fragment is the one shown before, and any other
/// address opens Settings at its top.
class SettingsScreen extends ConsumerStatefulWidget {
  /// Creates the screen.
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _headings = <SettingsSectionId, SectionHeadingState>{};

  final _scroll = ScrollController();

  /// The fragment last answered, so a rebuild does not scroll again.
  String? _fragment;

  /// Whether another page (licences, another area, not-found) was shown
  /// since [_fragment] was answered: coming back to Settings is then a
  /// return, not a rebuild.
  bool _away = false;
  bool _account = false;
  final _row = FocusNode();

  /// The router's location, which names every branch's page; Settings
  /// stays mounted while another area or the not-found page is shown.
  ValueListenable<RouteInformation>? _router;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final router = GoRouter.of(context).routeInformationProvider;
    if (!identical(router, _router)) {
      _router?.removeListener(_onRouterLocation);
      _router = router..addListener(_onRouterLocation);
    }
    _answer(GoRouterState.of(context).uri);
  }

  /// A location from the router: leaving Settings for another branch is
  /// noted, so coming back to it, by Back or Forward, shows its section
  /// again; coming back is answered here, since Settings' own route state
  /// may not change.
  void _onRouterLocation() {
    if (_router?.value.uri case final location?) _answer(location);
  }

  void _answer(Uri location) {
    // A page above Settings (licences), another area or the not-found page:
    // its fragment is not one Settings answered.
    if (!isSettingsPage(location)) {
      _away = true;
      _account = location.path == accountPath;
      return;
    }
    final returning = _away;
    _away = false;
    final changed = location.fragment != _fragment;
    if (!changed && !returning) return;
    final opening = _fragment == null;
    _fragment = location.fragment;
    if (returning && _account) {
      _account = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _away || _row.context == null) return;
        Scrollable.ensureVisible(_row.context!);
        _row.requestFocus();
      });
    } else if (SettingsSectionId.of(location) case final section?) {
      _showAfterFrame(section);
    } else if ((changed || returning) && !opening) {
      _toTopAfterFrame();
    }
  }

  @override
  void dispose() {
    _router?.removeListener(_onRouterLocation);
    _scroll.dispose();
    _row.dispose();
    super.dispose();
  }

  void _toTopAfterFrame() {
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (mounted && _scroll.hasClients) _scroll.jumpTo(0);
      })
      ..scheduleFrame();
  }

  void _showAfterFrame(SettingsSectionId section) {
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (mounted) _show(section);
      })
      ..scheduleFrame();
  }

  void _show(SettingsSectionId section) {
    final heading = _headings[section];
    if (heading == null) return;
    Scrollable.ensureVisible(heading.context);
    heading.focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(settingsSectionRequestProvider, (_, request) {
      if (request != null) _showAfterFrame(request.section);
    });
    final l10n = AppLocalizations.of(context);
    return _SectionHeadings(
      headings: _headings,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final side = constraints.maxWidth < _narrowWidth
              ? EmberSpace.lg
              : EmberSpace.xxl;
          return SingleChildScrollView(
            controller: _scroll,
            padding: EdgeInsets.fromLTRB(side, 44, side, EmberSpace.xxl),
            child: Align(
              alignment: Alignment.topLeft,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: _maxContentWidth),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        l10n.settingsTitle,
                        style: EmberType.headline.copyWith(
                          color: EmberColors.of(context).ink,
                        ),
                      ),
                    ),
                    const SizedBox(height: EmberSpace.xl),
                    const AppearanceSection(),
                    const SizedBox(height: EmberSpace.xl),
                    const ServerSection(),
                    const SizedBox(height: EmberSpace.xl),
                    const StaticDataSection(),
                    const SizedBox(height: EmberSpace.xl),
                    EsiAccountSection(linkFocus: _row),
                    const AccessSettingsSection(),
                    const SizedBox(height: EmberSpace.xl),
                    const CallLogPanel(),
                    const AboutSection(),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// The section headings Settings can show, by section.
class _SectionHeadings extends InheritedWidget {
  const _SectionHeadings({required this.headings, required super.child});

  final Map<SettingsSectionId, SectionHeadingState> headings;

  @override
  bool updateShouldNotify(_SectionHeadings oldWidget) =>
      !identical(headings, oldWidget.headings);
}

/// The heading of a section that has an address: it can take focus, and
/// registers with the [SettingsScreen] around it.
class SectionHeading extends StatefulWidget {
  /// Creates the heading of section [id] around [child].
  const SectionHeading({required this.id, required this.child, super.key});

  /// The section.
  final SettingsSectionId id;

  /// The heading's text.
  final Widget child;

  @override
  State<SectionHeading> createState() => SectionHeadingState();
}

/// The state of a [SectionHeading]: its focus node.
class SectionHeadingState extends State<SectionHeading> {
  /// The heading's focus node.
  late final FocusNode focus = FocusNode(
    debugLabel: 'settings section ${widget.id.fragment}',
    skipTraversal: true,
  );

  Map<SettingsSectionId, SectionHeadingState>? _headings;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final headings = context
        .dependOnInheritedWidgetOfExactType<_SectionHeadings>()
        ?.headings;
    if (identical(headings, _headings)) return;
    _unregister();
    _headings = headings?..[widget.id] = this;
  }

  void _unregister() {
    if (_headings case final headings?
        when identical(headings[widget.id], this)) {
      headings.remove(widget.id);
    }
  }

  @override
  void dispose() {
    _unregister();
    focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = EmberColors.of(context);
    return Focus(
      focusNode: focus,
      child: ListenableBuilder(
        listenable: focus,
        // Ember's focus ring, so a keyboard user sees where focus landed.
        builder: (context, child) => DecoratedBox(
          decoration: ShapeDecoration(
            shape: EmberFocusBorder(
              radius: EmberRadius.s,
              focus: colors.focus,
              ring: focus.hasFocus ? 1 : 0,
            ),
          ),
          child: child,
        ),
        child: widget.child,
      ),
    );
  }
}
