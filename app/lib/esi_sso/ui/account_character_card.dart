import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaname_client/kaname_client.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../data/account_picture.dart';
import '../data/account_types.dart';
import '../logic/account_destination.dart';
import '../logic/account_reading.dart';
import '../logic/character_access.dart';
import '../logic/member_roster.dart';
import 'account_picture.dart';
import 'character_details.dart';
import 'character_monogram.dart';

/// Portrait with a stable size while loading, offline or missing.
final class AccountPortrait extends StatelessWidget {
  const AccountPortrait(
    this.pilot, {
    required this.size,
    this.main = false,
    super.key,
  });

  /// Distinguish the main on cards and in the character menu.
  final bool main;

  /// Verified public character.
  final MemberCharacter pilot;

  /// Logical pixels.
  final double size;
  @override
  Widget build(BuildContext context) {
    final portrait = ClipOval(
      child: AccountImage(
        picture: AccountPicture.portrait,
        id: int.tryParse(pilot.characterId),
        size: size,
        fallback: CharacterMonogram(pilot.name, size: size),
      ),
    );
    if (!main) return ExcludeSemantics(child: portrait);
    final colors = EmberColors.of(context);
    return ExcludeSemantics(
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          portrait,
          Positioned(
            right: -2,
            bottom: -2,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colors.raised,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.star,
                size: size <= 32 ? 12 : 18,
                color: colors.accentText,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A card is an entry to details, not a way to change the signing identity.
final class AccountCharacterCard extends ConsumerStatefulWidget {
  const AccountCharacterCard({
    required this.item,
    required this.role,
    required this.view,
    required this.showFailure,
    required this.entry,
    super.key,
  });

  /// Per-character rank and controller.
  final OrderedCharacter item;

  /// The same row as used by the shared permission controls.
  final MemberCharacter role;

  /// Roles and projections from a single run.
  final MemberRosterReady view;

  /// An all-missing batch gets a single error above the grid.
  final bool showFailure;

  /// Identifies the first added row for keyboard focus.
  final Key? entry;
  @override
  ConsumerState<AccountCharacterCard> createState() => _CardState();
}

final class _CardState extends ConsumerState<AccountCharacterCard> {
  final _more = FocusNode();
  bool _retrying = false;
  @override
  void dispose() {
    _more.dispose();
    super.dispose();
  }

  Future<void> _open({bool renew = false}) async {
    await showCharacterDetails(
      context,
      widget.role,
      registration: ref.read(registrationFocusProvider),
      renew: renew,
    );
    if (mounted) _more.requestFocus();
  }

  Future<void> _retry() async {
    if (_retrying) return;
    setState(() => _retrying = true);
    final id = widget.item.characterId;
    if (widget.view.local[id]?.phase == LocalPhase.inaccessible) {
      ref.read(memberRosterProvider.notifier).retryLocal(id);
    } else {
      final access = ref.read(characterAccessProvider.notifier);
      await access.open(id);
      if (!mounted) return;
      if (ref.read(characterAccessProvider).character == id) access.close();
    }
    if (mounted) setState(() => _retrying = false);
  }

  @override
  void didUpdateWidget(AccountCharacterCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_fact(oldWidget) == CardReading.unavailable &&
        _fact(widget) != CardReading.unavailable) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _more.requestFocus();
      });
    }
  }

  CardReading _fact(AccountCharacterCard card) =>
      CardReading.of(card.item, card.view.local[card.item.characterId]);
  @override
  Widget build(BuildContext context) {
    final pilot = widget.item;
    final id = pilot.characterId;
    final name = pilot.name;
    final page = widget.view.page;
    final main = page.main?.characterId == id;
    final signed = page.signing?.characterId == id;
    final l = AppLocalizations.of(context);
    final c = EmberColors.of(context);
    final fact = _fact(widget);
    final renewal = widget.view.needsRenewal(id);
    final role = pilot.blocked
        ? l.accountBlocked
        : switch (pilot.state) {
            MemberState.guest => l.esiRosterGuest,
            MemberState.member => l.esiRosterMember,
            MemberState.none => l.esiRosterNone,
          };
    final (permission, active, controller) = switch (fact) {
      CardReading.unavailable => (null, false, null),
      CardReading.other => (l.accountManaged, false, l.characterOther),
      CardReading.server => (l.characterSkills, true, l.characterServer),
      CardReading.local => (l.characterSkills, true, l.characterComputerOnly),
      CardReading.unassigned => (l.accountEmpty, true, l.characterNobody),
      CardReading.blockedNever => (l.accountPaused, false, null),
      CardReading.parking => (l.accountSaved, false, l.characterServer),
      CardReading.parkingEmpty => (l.accountNotSaved, false, l.characterServer),
      CardReading.unfinished => (l.accountWaiting, true, l.characterUnfinished),
      CardReading.taking ||
      CardReading.stopped ||
      CardReading.stopping => (l.accountWaiting, false, l.characterUnconfirmed),
      CardReading.blockedHere ||
      CardReading.localPaused ||
      CardReading.localBlocked ||
      CardReading.localRejected => (
        l.accountPaused,
        false,
        l.characterComputer,
      ),
      CardReading.blocked ||
      CardReading.drift ||
      CardReading.disabled ||
      CardReading.noApproval ||
      CardReading.rejected => (l.accountPaused, false, l.characterServer),
    };
    final note = pilot.blocked
        ? l.accountBlockedHelp(name)
        : switch (fact) {
            CardReading.drift => l.accountDrift,
            CardReading.noApproval => l.accountNeeds(name),
            CardReading.localRejected => l.accountLocalOnly(name),
            CardReading.unfinished => l.characterUnfinishedHere,
            CardReading.parking || CardReading.parkingEmpty => l.accountMoving,
            CardReading.taking => l.accountUnconfirmed,
            CardReading.stopping => l.accountStopFailed(name),
            CardReading.stopped => l.accountStopped(name),
            CardReading.localPaused => l.accountNoSkills,
            _ => null,
          };
    Widget tag(String label, {Color? color}) => Container(
      decoration: BoxDecoration(
        border: Border.all(color: c.hairline),
        borderRadius: BorderRadius.circular(EmberRadius.s),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      child: Text(
        label,
        style: EmberType.label.copyWith(color: color ?? c.inkSecondary),
      ),
    );
    Widget detail(String label, String text) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: EmberType.label.copyWith(color: c.inkTertiary)),
        Text(text, style: EmberType.body.copyWith(color: c.ink)),
      ],
    );
    final content = Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.panel,
        border: Border.all(color: c.hairline),
        borderRadius: BorderRadius.circular(EmberRadius.l),
      ),
      child: Column(
        spacing: 10,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              AccountPortrait(widget.role, size: 56, main: main),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: EmberType.title.copyWith(color: c.ink)),
                    _organisation(context, false),
                    if (pilot.affiliation?.allianceId != null)
                      _organisation(context, true),
                  ],
                ),
              ),
              Semantics(
                button: true,
                label: l.accountMoreFor(name),
                excludeSemantics: true,
                onTap: _open,
                child: IconButton(
                  focusNode: _more,
                  tooltip: l.accountMoreFor(name),
                  icon: const Icon(Icons.more_horiz),
                  onPressed: _open,
                ),
              ),
            ],
          ),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              if (main) tag(l.accountMain),
              tag(
                role,
                color: pilot.blocked
                    ? c.warnInk
                    : pilot.state == MemberState.member
                    ? c.ok
                    : null,
              ),
              if (signed) tag(l.chipSignedIn),
              if (renewal) tag(l.accountRenew, color: c.warnInk),
            ],
          ),
          if (permission != null)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: detail(l.characterMay, permission)),
                if (controller != null) ...[
                  const SizedBox(width: 12),
                  Expanded(
                    child: detail(
                      active ? l.characterReadBy : l.characterControl,
                      controller,
                    ),
                  ),
                ],
              ],
            )
          else if (widget.showFailure) ...[
            Text(l.characterLoadFailed(name)),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Semantics(
                label: l.accountRetryFor(name),
                excludeSemantics: true,
                button: true,
                onTap: _retry,
                child: TextButton(
                  onPressed: _retry,
                  child: Text(l.sessionsTry),
                ),
              ),
            ),
          ],
          if (note != null)
            Text(note, style: EmberType.body.copyWith(color: c.inkSecondary)),
          if (fact.asksAgain ||
              fact == CardReading.unfinished ||
              widget.view.successes.containsKey(id)) ...[
            Divider(height: 1, color: c.hairline),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                if (widget.view.successes[id] case final time?)
                  _ReadAge(time, renewal),
                if (fact == CardReading.unfinished)
                  TextButton(
                    onPressed: () => _open(renew: true),
                    child: Text(l.characterContinueMove),
                  ),
                if (fact.asksAgain)
                  Semantics(
                    label: renewal
                        ? l.accountSignAgain
                        : l.accountAllowFor(name),
                    excludeSemantics: true,
                    button: true,
                    onTap: () => _open(renew: true),
                    child: TextButton(
                      onPressed: () => _open(renew: true),
                      child: Text(
                        renewal ? l.accountSignAgain : l.characterAgain,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
    final phone = MediaQuery.sizeOf(context).width < 600;
    return Focus(
      skipTraversal: true,
      child: Semantics(
        key: widget.entry,
        container: true,
        explicitChildNodes: true,
        child: phone
            ? InkWell(
                excludeFromSemantics: true,
                canRequestFocus: false,
                onTap: _open,
                child: content,
              )
            : content,
      ),
    );
  }

  Widget _organisation(BuildContext context, bool alliance) {
    final l = AppLocalizations.of(context);
    final c = EmberColors.of(context);
    final aff = widget.item.affiliation;
    final subject = alliance ? aff?.allianceId : aff?.corporationId;
    final label = subject == null
        ? null
        : widget.view.labels[(alliance: alliance, subject: subject)];
    return Row(
      children: [
        ExcludeSemantics(
          child: AccountImage(
            picture: alliance
                ? AccountPicture.alliance
                : AccountPicture.corporation,
            id: int.tryParse(subject ?? ''),
            size: 24,
            fallback: label == null
                ? ColoredBox(color: c.raised)
                : FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label.ticker,
                      style: EmberType.label.copyWith(color: c.inkSecondary),
                    ),
                  ),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            label?.name ??
                (alliance
                    ? l.accountUnknownAlliance
                    : l.accountUnknownCorporation),
            style: EmberType.body.copyWith(color: c.inkTertiary),
          ),
        ),
      ],
    );
  }
}

final class _ReadAge extends ConsumerStatefulWidget {
  const _ReadAge(this.at, this.rejected);
  final DateTime at;
  final bool rejected;
  @override
  ConsumerState<_ReadAge> createState() => _AgeState();
}

final class _AgeState extends ConsumerState<_ReadAge> {
  Timer? _timer;
  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final elapsed = ref.watch(characterClockProvider)().difference(widget.at);
    final time = elapsed.inMinutes <= 0
        ? l.characterNow
        : l.characterMinutes('${elapsed.inMinutes}');
    _timer?.cancel();
    _timer = Timer(Duration(minutes: elapsed.inMinutes + 1) - elapsed, () {
      if (mounted) setState(() {});
    });
    return Text(
      widget.rejected ? l.characterLast(time) : l.characterUpdated(time),
      style: EmberType.body.copyWith(
        color: EmberColors.of(context).inkSecondary,
      ),
    );
  }
}
