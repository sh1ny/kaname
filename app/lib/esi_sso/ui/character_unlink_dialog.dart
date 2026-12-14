import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaname_client/kaname_client.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../../shell/logic/session_actions.dart';
import '../data/account_types.dart';
import '../data/character_access.dart';
import '../data/desktop_platform.dart';
import '../logic/account.dart';
import '../logic/member_roster.dart';
import 'account_access.dart';
import 'character_monogram.dart';

/// The same checked confirmation serves every entry point for removing an alt.
Future<void> confirmUnlink(
  BuildContext context,
  MemberCharacter character, {
  required MemberCharacter main,
  required bool self,
}) => showDialog<void>(
  context: context,
  barrierDismissible: false,
  builder: (_) => _Dialog(character, main, self),
);

/// A confirmed sign-out without a replacement. A roster read cannot prove
/// which request changed membership, so only describe conditional effects.
final class UnconfirmedRemoval extends StatelessWidget {
  /// [effect] belongs to the old credential, never to the next sign-in.
  const UnconfirmedRemoval(this.effect, {super.key});

  /// What the pilot requested, and whether local deletion was confirmed.
  final RemovalEffect effect;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Semantics(
      liveRegion: true,
      child: Text(
        [
          if (effect.undo)
            l.accountUndoUnknown(effect.name)
          else ...[
            l.unlinkLost(effect.name),
            effect.server
                ? l.unlinkConditionalServer(effect.name)
                : l.unlinkConditional(effect.name),
            if (effect.local) l.unlinkLocalDone,
          ],
        ].join(' '),
      ),
    );
  }
}

final class _Dialog extends ConsumerStatefulWidget {
  const _Dialog(this.character, this.main, this.self);
  final MemberCharacter character, main;
  final bool self;
  @override
  ConsumerState<_Dialog> createState() => _DialogState();
}

enum _Stage {
  checking,
  failed,
  ready,
  sending,
  refused,
  localFailure,
  locallyRemoved,
}

final class _DialogState extends ConsumerState<_Dialog> {
  _Stage _stage = _Stage.checking;
  bool _erase = true;
  bool _announce = false;
  Timer? _timer;
  UnlinkReview? _review;
  late final _actor = ref.read(connectedAccountBindingProvider);
  late int _membership;

  @override
  void initState() {
    super.initState();
    unawaited(_check());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _check() async {
    _membership = ref.read(membershipEpochProvider);
    setState(() {
      _stage = _Stage.checking;
      _review = null;
      _announce = false;
    });
    _timer = Timer(
      const Duration(seconds: 1),
      () => setState(() => _announce = true),
    );
    final review = await ref
        .read(accountProvider.notifier)
        .checkUnlink(widget.character, expectedMain: widget.main.characterId);
    if (!mounted) return;
    _timer?.cancel();
    setState(() {
      _review = review;
      _erase = review?.canRemove ?? false;
      _stage = review == null ? _Stage.failed : _Stage.ready;
    });
  }

  Future<void> _send() async {
    if (_stage != _Stage.ready || ref.read(accountBusyProvider)) return;
    setState(() => _stage = _Stage.sending);
    final result = await ref
        .read(accountProvider.notifier)
        .unlink(_review!, removePermissions: _erase);
    if (!mounted) return;
    _membership = ref.read(membershipEpochProvider);
    switch (result) {
      case UnlinkOutcome.closed || UnlinkOutcome.removed:
        _close();
      case UnlinkOutcome.refused:
        setState(() => _stage = _Stage.refused);
      case UnlinkOutcome.localFailure:
        setState(() => _stage = _Stage.localFailure);
      case UnlinkOutcome.locallyRemoved:
        setState(() => _stage = _Stage.locallyRemoved);
    }
  }

  void _close() {
    final route = ModalRoute.of(context);
    if (route == null || !route.isActive) return;
    if (route.isCurrent) {
      Navigator.of(context).pop();
    } else {
      Navigator.of(context).removeRoute(route);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sending = _stage == _Stage.sending;
    if (_actor == null ||
        ref.watch(connectedAccountBindingProvider) != _actor ||
        !sending && ref.watch(membershipEpochProvider) != _membership) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _close();
      });
      return const SizedBox.shrink();
    }
    final l = AppLocalizations.of(context);
    final name = _review?.character.name ?? widget.character.name;
    final error = switch (_stage) {
      _Stage.failed => l.unlinkCheckFailed(name),
      _Stage.refused => l.unlinkFailed(name),
      _Stage.localFailure => l.unlinkStopFailed,
      _Stage.locallyRemoved => l.unlinkPartial(name),
      _ => null,
    };
    return PopScope(
      canPop: !sending,
      child: AlertDialog(
        scrollable: true,
        title: Row(
          children: [
            CharacterMonogram(name, size: 36),
            const SizedBox(width: EmberSpace.md),
            Expanded(child: Text(l.unlinkTitle(name))),
          ],
        ),
        content: switch (_stage) {
          _Stage.checking => Semantics(
            liveRegion: _announce,
            child: Text(l.unlinkChecking),
          ),
          _Stage.sending => Semantics(
            liveRegion: true,
            excludeSemantics: true,
            label: l.unlinkAnnounce(name),
            child: Text(l.unlinkBusy),
          ),
          _Stage.ready => _confirmation(l, _review!),
          _ => Focus(
            autofocus: true,
            skipTraversal: true,
            child: Semantics(liveRegion: true, child: Text(error!)),
          ),
        },
        actions: [
          if (!sending)
            TextButton(
              autofocus: error == null,
              onPressed: _close,
              child: Text(error == null ? l.esiCancel : l.unlinkClose),
            ),
          if (error != null)
            FilledButton(onPressed: _check, child: Text(l.gateTryAgain)),
          if (_stage == _Stage.ready)
            FilledButton(
              onPressed: ref.watch(accountBusyProvider) ? null : _send,
              child: Text(
                widget.self ? l.unlinkSelfAction : l.unlinkAction(name),
              ),
            ),
        ],
      ),
    );
  }

  Widget _confirmation(AppLocalizations l, UnlinkReview review) {
    final name = review.character.name;
    final info = review.details;
    final effect = info?.consequence;
    final org = effect?.rank == 'member' && effect?.remaining != 'member'
        ? switch (ref.watch(memberRosterProvider)) {
            MemberRosterReady(
              ordered: OrderedRosterPage(access: final access?),
              :final labels,
            ) =>
              organisationName(access, labels, l),
            _ => null,
          }
        : null;
    final remote =
        !review.here &&
        !review.unresolved &&
        info?.phase == ReadingPhase.deviceReserved;
    final parking = info?.phase == ReadingPhase.toDevice;
    final blocked = review.character.blocked;
    final local = review.local;
    final solo = local?.standalone == true;
    final independent = local?.independent == true;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      spacing: EmberSpace.sm,
      children: [
        if (widget.self) Text(l.unlinkSelf(name, widget.main.name)),
        if (blocked) Text(l.unlinkBlocked(name)),
        if (review.unresolved)
          Text(switch (review.local!.phase) {
            LocalPhase.taking => l.unlinkTaking,
            LocalPhase.stopped when local!.joining =>
              '${l.characterJoinUnknown} ${l.unlinkJoin(name)}',
            LocalPhase.stopped => l.unlinkStopped(name),
            _ => l.unlinkStopping(name),
          })
        else if (remote)
          Text(l.unlinkRemote(name))
        else if (parking)
          Text(l.unlinkParking(name)),
        if (independent)
          Text(
            '${solo ? l.characterSoloReads(name) : l.characterOtherServer(name)} ${l.unlinkIndependent}',
          ),
        Text(widget.self ? l.unlinkOtherSignOut(name) : l.unlinkSignOut(name)),
        if (!blocked) Text(l.unlinkNew(name)),
        if (effect != null && effect.remaining != effect.rank)
          Text(
            [
              if (effect.rank == 'guest')
                l.accountOnlyGuest(name)
              else if (org != null)
                l.accountOnlyMember(name, org)
              else
                l.accountMemberEnds,
              if (effect.name != null) l.accountStaysGuest(effect.name!),
            ].join(' '),
          ),
        if (info == null)
          Text(l.unlinkOld(name))
        else if (review.unresolved)
          Text(l.unlinkSettle(name))
        else if (remote)
          Text(l.unlinkRemoteHelp)
        else if (review.here)
          Text(l.unlinkHere(name)),
        if (solo &&
            hasDesktopHolder &&
            ref
                    .watch(desktopAccountProvider)
                    .value
                    ?.canDisableSoloFor(review.character.characterId) ==
                true)
          Text(l.characterSoloStop),
        if (review.canRemove)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _erase,
            onChanged: (value) => setState(() => _erase = value!),
            title: Text(l.unlinkChoice),
            subtitle: Semantics(
              liveRegion: true,
              child: Text(switch ((_erase, review.here)) {
                (false, true) => l.unlinkKeepHere(name),
                (false, false) => l.unlinkKeep(name),
                (true, true) => l.unlinkHereDelete(name),
                _ when parking => l.unlinkParkingDelete,
                _ when info?.permission == ServerPermission.consent =>
                  l.unlinkConsent,
                _ when independent => l.unlinkParkingDelete,
                _ when blocked => l.unlinkBlockedDelete,
                _ => l.unlinkDelete(name),
              }),
            ),
          ),
      ],
    );
  }
}
