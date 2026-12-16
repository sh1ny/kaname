import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:kaname_client/kaname_client.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../../settings/settings_sections.dart';
import '../data/account_types.dart';
import '../data/character_access.dart';
import '../data/desktop_platform.dart';
import '../logic/account.dart';
import '../logic/account_destination.dart';
import '../logic/character_access.dart';
import '../logic/session_platform.dart';
import '../logic/sign_in.dart';
import 'character_membership.dart';
import 'character_monogram.dart';
import 'permission_sheet.dart';
import 'skills_refusal_view.dart';

/// One selection on the current sign-in, beside Settings or over it on phones.
Future<void> showCharacterDetails(
  BuildContext context,
  MemberCharacter character, {
  FocusNode? registration,
  bool renew = false,
}) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final owner = container.read(characterAccessProvider.notifier);
  unawaited(owner.open(character.characterId));
  final register = await showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    transitionBuilder: (context, animation, secondary, child) =>
        SlideTransition(
          position: Tween<Offset>(begin: const Offset(1, 0), end: Offset.zero)
              .animate(
                CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
              ),
          child: child,
        ),
    pageBuilder: (context, animation, secondary) =>
        _Details(character, renew: renew),
  );
  if (!context.mounted) return;
  if (container.read(characterAccessProvider).character ==
      character.characterId) {
    owner.close();
  }
  if (register == true) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.go(thisComputerPath, extra: EveRegistrationEntry.characterDetails);
      await WidgetsBinding.instance.endOfFrame;
    }
  }
  if (register == true && registration?.context != null) {
    final field = registration!.context!;
    registration.requestFocus();
    if (field.mounted) await Scrollable.ensureVisible(field, alignment: 0.3);
  }
}

final class _Details extends ConsumerStatefulWidget {
  const _Details(this.character, {required this.renew});
  final bool renew;
  final MemberCharacter character;
  @override
  ConsumerState<_Details> createState() => _DetailsState();
}

final class _DetailsState extends ConsumerState<_Details> {
  final _skills = FocusNode(skipTraversal: true);
  final _remove = FocusNode();
  final _give = FocusNode();
  final _notice = OverlayPortalController();
  Timer? _timer;
  Timer? _refreshTime;
  Timer? _loading;
  bool _announce = false;
  bool _offered = false;
  String _message = '';
  bool _hovering = false;
  bool _focused = false;
  CharacterAccessNotifier get _owner =>
      ref.read(characterAccessProvider.notifier);
  @override
  void initState() {
    super.initState();
    _loading = Timer(const Duration(seconds: 1), () {
      if (mounted &&
          ref.read(characterAccessProvider).work == AccessWork.loading) {
        setState(() => _announce = true);
      }
    });
  }

  @override
  void dispose() {
    _skills.dispose();
    _remove.dispose();
    _give.dispose();
    _timer?.cancel();
    _refreshTime?.cancel();
    _loading?.cancel();
    super.dispose();
  }

  void _schedule() {
    _timer?.cancel();
    if (!_hovering && !_focused) {
      _timer = Timer(const Duration(milliseconds: 2600), _notice.hide);
    }
  }

  Future<void> _launch(PermissionAction action, {bool resume = false}) async {
    final before = ref.read(characterAccessProvider);
    await showPermissionSheet(context, action, resume: resume);
    if (!mounted) return;
    final after = ref.read(characterAccessProvider);
    if (after.character != before.character || identical(after, before)) return;
    final l = AppLocalizations.of(context);
    final name = widget.character.name;
    _message = switch (after.result) {
      AccessResult.localRemoved => l.characterRemovedLocal,
      AccessResult.removed =>
        before.details?.phase == ReadingPhase.toDevice ||
                before.local?.independent == true
            ? l.characterRemovedServer
            : l.characterRemoved(name),
      AccessResult.granted => switch (action) {
        PermissionAction.take => l.characterTaken(name),
        PermissionAction.giveBack => l.characterReturned(name),
        _ => l.characterApproved(name),
      },
      _ => '',
    };
    if (_message.isNotEmpty) {
      _notice.show();
      _schedule();
    }
    final focus =
        after.localControl &&
            after.local?.phase == LocalPhase.blocked &&
            !after.details!.blocked
        ? _give
        : after.result == AccessResult.granted
        ? _remove
        : _skills;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && focus.context != null) focus.requestFocus();
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(characterAccessProvider);
    if (widget.renew &&
        !_offered &&
        state.work == AccessWork.idle &&
        state.character == widget.character.characterId &&
        state.details != null) {
      _offered = true;
      if (!state.details!.blocked &&
          (state.localControl && state.local?.phase == LocalPhase.reserved ||
              state.details!.canAllow &&
                  (state.details!.permission == ServerPermission.renew ||
                      state.details!.permission == ServerPermission.saved &&
                          !state.details!.canRead))) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && identical(ref.read(characterAccessProvider), state)) {
            unawaited(_launch(PermissionAction.allow));
          }
        });
      }
    }
    if (state.character != widget.character.characterId) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final route = ModalRoute.of(context);
        if (route != null && route.isActive) {
          Navigator.of(context).removeRoute(route);
        }
      });
      return const SizedBox.shrink();
    }
    final l = AppLocalizations.of(context);
    final c = EmberColors.of(context);
    final name = state.details?.pilot.name ?? widget.character.name;
    final width = MediaQuery.sizeOf(context).width;
    return Align(
      alignment: AlignmentDirectional.centerEnd,
      child: SizedBox(
        width: width < 600 ? width : 440,
        height: double.infinity,
        child: Material(
          color: c.panel,
          elevation: 8,
          child: SafeArea(
            child: OverlayPortal(
              controller: _notice,
              overlayChildBuilder: (context) => SafeArea(
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: const EdgeInsets.all(EmberSpace.lg),
                    child: MouseRegion(
                      opaque: false,
                      hitTestBehavior: HitTestBehavior.translucent,
                      onEnter: (_) {
                        _hovering = true;
                        _schedule();
                      },
                      onExit: (_) {
                        _hovering = false;
                        _schedule();
                      },
                      child: Focus(
                        onFocusChange: (value) {
                          _focused = value;
                          _schedule();
                        },
                        child: IgnorePointer(
                          child: Material(
                            color: c.raised,
                            elevation: 4,
                            borderRadius: BorderRadius.circular(EmberRadius.l),
                            child: Padding(
                              padding: const EdgeInsets.all(EmberSpace.md),
                              child: Semantics(
                                liveRegion: true,
                                child: Text(
                                  _message,
                                  style: EmberType.body.copyWith(color: c.ink),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(EmberSpace.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: EmberSpace.md,
                  children: [
                    Row(
                      children: [
                        CharacterMonogram(name, size: 56),
                        const SizedBox(width: EmberSpace.md),
                        Expanded(
                          child: Focus(
                            autofocus: true,
                            skipTraversal: true,
                            child: Semantics(
                              header: true,
                              child: Text(name, style: EmberType.title),
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: l.unlinkClose,
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                    CharacterMembership(
                      character: widget.character,
                      info: state.details,
                      idle: state.work == AccessWork.idle,
                    ),
                    Semantics(
                      header: true,
                      child: Text(l.characterMay, style: EmberType.uiHeading),
                    ),
                    if (state.details case final info?)
                      ..._content(l, state, info)
                    else if (state.work == AccessWork.loading)
                      Semantics(
                        liveRegion: _announce,
                        label: _announce ? l.characterLoading(name) : null,
                        child: const LinearProgressIndicator(),
                      )
                    else if (state.result == AccessResult.unsupported)
                      Text(l.characterUnsupported)
                    else ...[
                      Semantics(
                        liveRegion: true,
                        child: Text(l.characterLoadFailed(name)),
                      ),
                      _button(l.gateTryAgain, _owner.refresh),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _button(
    String text,
    VoidCallback? onPressed, {
    FocusNode? focus,
    bool primary = false,
  }) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: primary
          ? FilledButton(onPressed: onPressed, child: Text(text))
          : OutlinedButton(
              focusNode: focus,
              onPressed: onPressed,
              child: Text(text),
            ),
    ),
  );

  List<Widget> _content(
    AppLocalizations l,
    CharacterAccessState view,
    CharacterInfo info,
  ) {
    final c = EmberColors.of(context);
    final desktop = ref.watch(desktopAccountProvider).value;
    final device =
        hasDesktopHolder && ref.watch(webSessionPlatformProvider) == null;
    final address = Uri.parse(
      ref.watch(connectedAccountBindingProvider)!.base.origin,
    ).authority;
    final local = view.local;
    final here = view.localControl;
    final name = info.pilot.name;
    final phase = local?.phase;
    final uncertain =
        phase == LocalPhase.taking ||
        phase == LocalPhase.stopped ||
        phase == LocalPhase.stopping;
    final blocked = info.blocked;
    final solo = local?.standalone == true;
    final soloOnly = solo && info.phase == ReadingPhase.unassigned;
    final otherOrigin = phase == LocalPhase.otherOrigin;
    final localBlock =
        here && phase == LocalPhase.blocked ||
        soloOnly && phase == LocalPhase.standaloneBlocked;
    final elsewhere =
        info.phase == ReadingPhase.deviceReserved && !here && !uncertain;
    final parking = info.phase == ReadingPhase.toDevice && !uncertain;
    final policyMissing =
        info.policy == SkillsPolicy.unavailable ||
        info.policy == SkillsPolicy.disabled;
    final server =
        info.phase == ReadingPhase.serverHeld ||
        info.phase == ReadingPhase.serverReserved;
    final working = view.work != AccessWork.idle;
    final pending = ref.watch(webSessionPlatformProvider) != null
        ? ref.watch(signInProvider.select((flow) => flow.attempt?.shown))
        : null;
    final remove = here ? local!.canRemove : info.canRemove;
    final renew = here
        ? local!.needsApproval
        : info.permission == ServerPermission.renew ||
              server &&
                  info.permission == ServerPermission.saved &&
                  info.canAllow &&
                  !info.canRead;
    final allow =
        !blocked &&
        !localBlock &&
        !uncertain &&
        !view.canRead &&
        (here ||
            info.canAllow &&
                (desktop?.permitsServerGrant(info.pilot.characterId) ?? true));
    final status = switch (true) {
      _ when elsewhere => l.characterElsewhere,
      _ when localBlock => l.characterLocalBlocked,
      _ when soloOnly => l.characterSoloManaged,
      _ when blocked && here && remove => l.characterLocalSaved,
      _ when blocked && !remove => l.characterBlockedHere(name),
      _ when parking => remove ? l.characterWhileMoving : l.characterNotSaved,
      _ when blocked || !here && policyMissing && remove => l.characterPast,
      _ when view.canRead => l.characterAllowed,
      _ when renew => l.characterRenew,
      _ when !here && info.permission == ServerPermission.consent =>
        l.characterConsent,
      _ when !here && info.policy == SkillsPolicy.required =>
        l.characterRequired,
      _ => l.characterNever,
    };
    final reader = switch (true) {
      _ when uncertain => l.characterUnconfirmed,
      _ when elsewhere => l.characterOther,
      _ when soloOnly => l.characterComputer,
      _ when here && view.canRead => l.characterComputerOnly,
      _ when here && view.result == AccessResult.moved => l.characterUnfinished,
      _ when here => l.characterComputer,
      _ when server || parking => l.characterServer,
      _ => l.characterNobody,
    };
    final actions = <Widget>[
      if (allow)
        OutlinedButton(
          onPressed: working || pending != null
              ? null
              : () => _launch(PermissionAction.allow),
          child: Text(renew ? l.characterAgain : l.characterAllow),
        ),
      if (remove)
        TextButton(
          focusNode: _remove,
          onPressed:
              pending != null || working && view.work != AccessWork.reading
              ? null
              : () => _launch(PermissionAction.remove),
          child: Text(l.characterRemove),
        ),
    ];
    final inline =
        actions.length == 1 &&
        MediaQuery.textScalerOf(context).scale(14) <= 17 &&
        MediaQuery.sizeOf(context).width >= 360;
    final warning = renew || blocked || localBlock;
    return [
      if (blocked)
        Text(
          '${l.characterBlocked(name)}${here || elsewhere || local?.independent == true ? '' : ' ${l.characterCannot}'}',
        )
      else if (policyMissing && soloOnly)
        Text(
          '${info.policy == SkillsPolicy.disabled ? l.characterSoloDisabled : l.characterSoloRules} ${l.characterJoinRefusal(name)}',
        )
      else if (policyMissing && !here && !elsewhere && !uncertain)
        Text(
          '${info.policy == SkillsPolicy.disabled ? l.characterDisabled : l.characterRules}${remove ? ' ${l.characterStillRemove}' : ''}',
        ),
      if (!uncertain) ...[
        Row(
          children: [
            Container(
              width: 28,
              height: 22,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                border: Border.all(color: c.hairlineStrong),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Icon(
                warning
                    ? Icons.warning_amber_outlined
                    : view.canRead
                    ? Icons.check
                    : Icons.add,
                color: warning
                    ? c.warnInk
                    : view.canRead
                    ? c.ok
                    : c.inkSecondary,
                size: 14,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Focus(
                    focusNode: _skills,
                    child: Text(l.characterSkills, style: EmberType.uiHeading),
                  ),
                  if (!policyMissing ||
                      remove ||
                      here ||
                      elsewhere ||
                      blocked ||
                      soloOnly)
                    Text(
                      status,
                      style: EmberType.body.copyWith(
                        fontSize: 12,
                        color: warning ? c.warnInk : c.inkSecondary,
                      ),
                    ),
                ],
              ),
            ),
            if (inline) ...[
              const SizedBox(width: 10),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44),
                child: actions.single,
              ),
            ],
          ],
        ),
        if (pending != null && actions.isNotEmpty)
          Semantics(
            liveRegion: true,
            child: Text(pending ? l.menuAddBusy : l.accountCancelledApproval),
          ),
        if (!inline && actions.isNotEmpty)
          Wrap(
            spacing: EmberSpace.sm,
            runSpacing: EmberSpace.sm,
            children: [
              for (final button in actions)
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 44),
                  child: button,
                ),
            ],
          ),
      ],
      if ((!blocked || here || elsewhere || parking || uncertain || soloOnly) &&
          !(otherOrigin && info.phase == ReadingPhase.unassigned)) ...[
        Divider(height: 1, color: c.hairline),
        Semantics(
          header: true,
          child: Text(
            view.canRead ||
                    info.phase == ReadingPhase.unassigned &&
                        !uncertain &&
                        !soloOnly
                ? l.characterReadBy
                : l.characterControl,
            style: EmberType.uiHeading,
          ),
        ),
        Row(
          children: [
            if (!uncertain &&
                (here || elsewhere || server || parking || soloOnly)) ...[
              Icon(
                here || elsewhere || soloOnly
                    ? Icons.desktop_windows_outlined
                    : Icons.dns_outlined,
                size: 16,
                color: c.inkSecondary,
              ),
              const SizedBox(width: EmberSpace.sm),
            ],
            Expanded(
              child: Text(
                reader,
                style: EmberType.body.copyWith(fontWeight: FontWeight.w500),
              ),
            ),
          ],
        ),
        if (uncertain) ...[
          Text(switch (phase) {
            LocalPhase.taking => l.characterTakeUnknown(name),
            LocalPhase.stopped => l.characterReturnUnknown(name),
            _ => l.characterStopUnknown(name),
          }),
          if (!blocked)
            _button(
              l.gateTryAgain,
              working
                  ? null
                  : () => _launch(
                      phase == LocalPhase.taking
                          ? PermissionAction.take
                          : PermissionAction.giveBack,
                      resume: true,
                    ),
            ),
        ] else if (elsewhere) ...[
          Text(
            blocked
                ? l.characterBlockedRemote
                : local?.independent == true
                ? l.characterConflictReturn
                : l.characterRemote(name),
          ),
          Text(l.characterLost),
        ] else if (here) ...[
          if (blocked) ...[
            if (remove) Text(l.characterBlockedControl),
            Text(l.characterBlockedGive(name)),
          ] else ...[
            Text(
              localBlock
                  ? l.characterBlockedOnly(name)
                  : view.canRead
                  ? l.characterLocal(name)
                  : view.result == AccessResult.moved
                  ? l.characterUnfinishedHere
                  : l.characterReserved(name),
            ),
            if (!localBlock &&
                !view.canRead &&
                view.result == AccessResult.moved)
              _button(
                l.characterContinueMove,
                working ? null : () => _launch(PermissionAction.allow),
              ),
            _button(
              l.characterGive,
              working ? null : () => _launch(PermissionAction.giveBack),
              focus: _give,
            ),
          ],
        ] else if (parking) ...[
          Text(address),
          Text(l.characterParking),
          Text(l.characterLostMove),
        ] else if (server) ...[
          Text(address, style: EmberType.body.copyWith(color: c.inkSecondary)),
          if (view.canRead) ...[
            Text(l.characterServerReads(name)),
            if (!device)
              Text(l.characterApp)
            else if (desktop == null || phase == LocalPhase.inaccessible)
              Text(l.esiNativeUnavailable)
            else if (desktop.clientId == null) ...[
              Text(l.characterRegistration),
              _button(
                l.characterEnterId,
                () => Navigator.of(context).pop(true),
              ),
            ] else if (desktop is CharacterDesktop &&
                phase == LocalPhase.absent)
              _button(
                l.characterMove,
                working ? null : () => _launch(PermissionAction.take),
              ),
          ] else if (allow)
            Text(l.characterNeeds(name)),
        ] else if (soloOnly) ...[
          Text(l.characterSoloInfo(name)),
          if (view.canJoin)
            _button(
              l.characterGive,
              working ? null : () => _launch(PermissionAction.giveBack),
              focus: _give,
            ),
        ] else if (allow)
          Text(l.characterStart),
      ],
      if (otherOrigin || solo && !soloOnly) ...[
        Divider(height: 1, color: c.hairline),
        Semantics(
          header: true,
          child: Text(l.characterOnComputer, style: EmberType.uiHeading),
        ),
        if (otherOrigin) ...[
          Text(l.characterOtherServer(name)),
          Text(l.characterOtherHelp),
        ] else ...[
          Text(
            '${l.characterSoloReads(name)} ${elsewhere ? l.characterConflictOther(name) : l.characterConflictServer(name)}',
          ),
          if (hasDesktopHolder &&
              desktop?.canDisableSoloFor(info.pilot.characterId) == true)
            Text(l.characterSoloStop),
        ],
      ],
      if (view.canRead && !uncertain) ...[
        Divider(height: 1, color: c.hairline),
        ..._reading(l, view),
      ],
    ];
  }

  List<Widget> _reading(AppLocalizations l, CharacterAccessState view) {
    final now = ref.watch(characterClockProvider)();
    final last = view.last;
    final waiting = view.work == AccessWork.reading;
    final failed =
        view.result == AccessResult.readFailed ||
        view.result == AccessResult.busy;
    final delay = view.retryAt?.difference(now);
    final wait = delay != null && delay > Duration.zero;
    final elapsed = last == null ? Duration.zero : now.difference(last.at);
    final time = elapsed.inMinutes <= 0
        ? l.characterNow
        : l.characterMinutes('${elapsed.inMinutes}');
    final number = NumberFormat.decimalPattern(l.localeName);
    _refreshTime?.cancel();
    Duration? next = last == null
        ? null
        : Duration(minutes: elapsed.inMinutes + 1) - elapsed;
    if (wait && (next == null || delay < next)) next = delay;
    if (next != null) {
      _refreshTime = Timer(next, () {
        if (mounted) setState(() {});
      });
    }
    return [
      Text(l.characterSkills, style: EmberType.uiHeading),
      if (last == null)
        Text(l.characterEmpty)
      else ...[
        Text(
          l.characterStats(
            number.format(last.stats.count),
            number.format(last.stats.totalSp),
          ),
        ),
        Text(failed ? l.characterLast(time) : l.characterUpdated(time)),
      ],
      if (failed) ...[
        Semantics(liveRegion: true, child: Text(l.characterReadFailed)),
        if (wait)
          Text(
            delay.inSeconds <= 60
                ? l.characterTryOne
                : l.characterTryIn('${(delay.inMilliseconds / 60000).ceil()}'),
          ),
        if (view.refusal case final refusal?)
          SkillsRefusalView(refusal, now: now)
        else
          Text(
            view.result == AccessResult.busy
                ? l.esiSkillsBusy
                : l.esiUnavailable,
          ),
      ],
      _button(
        waiting
            ? l.characterReading
            : last == null
            ? l.characterRead
            : l.characterReread,
        view.work == AccessWork.idle && !wait ? _owner.readSkills : null,
        primary: true,
      ),
    ];
  }
}
