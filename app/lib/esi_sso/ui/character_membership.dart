import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaname_client/kaname_client.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../data/character_access.dart';
import '../logic/account.dart';
import '../logic/member_roster.dart';
import 'account_access.dart';
import 'character_unlink_dialog.dart';

/// Membership changes are independent of who reads this character.
final class CharacterMembership extends ConsumerStatefulWidget {
  const CharacterMembership({
    required this.character,
    required this.info,
    required this.idle,
    super.key,
  });
  final MemberCharacter character;
  final CharacterInfo? info;
  final bool idle;
  @override
  ConsumerState<CharacterMembership> createState() => _MembershipState();
}

class _MembershipState extends ConsumerState<CharacterMembership> {
  bool _pending = false;
  MemberAccountStatus? _answer;
  String? _expected;
  final _focus = FocusNode();
  Timer? _timer;
  @override
  void dispose() {
    _focus.dispose();
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _make(CharacterInfo info, String main) async {
    if (_pending) return;
    _timer?.cancel();
    setState(() {
      _pending = true;
      _expected = main;
      _answer = null;
    });
    final status = await ref
        .read(accountProvider.notifier)
        .chooseMain(info.target, main);
    if (!mounted) return;
    setState(() {
      _pending = false;
      _answer = status ?? MemberAccountStatus.unavailable;
    });
    if (status == MemberAccountStatus.mainChanged) {
      _timer = Timer(const Duration(milliseconds: 2600), () {
        if (mounted) setState(() => _answer = null);
      });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(connectedAccountSessionProvider)?.pilot.orderedAccount !=
        true) {
      return const SizedBox.shrink();
    }
    final l = AppLocalizations.of(context);
    final roster = ref.watch(memberRosterProvider);
    final ready = roster is MemberRosterReady ? roster : null;
    final main = ready?.page.main;
    final all = ready?.ordered;
    final info = widget.info;
    final name = info?.pilot.name ?? widget.character.name;
    final id = widget.character.characterId;
    final isMain = main?.characterId == id;
    final enabled =
        widget.idle && !_pending && ref.watch(accountProvider) is AccountIdle;
    final org = all?.access == null
        ? null
        : organisationName(all!.access!, ready!.labels, l);
    final failed = roster is MemberRosterFailed;
    final requestFailed =
        _answer != null && _answer != MemberAccountStatus.mainChanged;
    final missing =
        ready != null &&
        ready.page.next == null &&
        !ready.page.characters.any((c) => c.characterId == id);
    final result = switch (_answer) {
      null => null,
      _ when isMain => l.accountNewMain(name),
      _ when failed => '${l.accountMainOther(name)} ${l.accountMainUnknown}',
      _ when main == null => null,
      _ when missing =>
        '${l.accountMainOther(name)} ${l.accountMainGone} ${l.accountMainStill(main.name)}',
      _ when main.characterId != _expected =>
        '${l.accountMainOther(name)} ${l.accountMainChanged(main.name)}',
      MemberAccountStatus.unavailable =>
        '${l.accountMainUncertain} ${l.accountMainStill(main.name)}',
      _ => l.accountMainRefused(main.name),
    };
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: EmberSpace.sm,
      children: [
        if (result != null)
          Focus(
            focusNode: _focus,
            skipTraversal: true,
            child: Semantics(liveRegion: true, child: Text(result)),
          ),
        if (failed && _answer != null)
          TextButton(
            onPressed: ref.read(memberRosterProvider.notifier).refresh,
            child: Text(l.characterCheck),
          )
        else if (_pending)
          FilledButton.tonal(onPressed: null, child: Text(l.accountMaking))
        else if (main != null && !missing) ...[
          if (isMain) ...[
            Text(l.accountMain),
            Text(
              all?.total == 1
                  ? l.accountOnly(name)
                  : l.accountMainBlocked(name),
            ),
          ] else if (!widget.character.blocked) ...[
            Text(
              org == null
                  ? l.accountMainEffect(name)
                  : l.accountMainWhy(org, name),
            ),
            FilledButton.tonal(
              onPressed: enabled && info != null
                  ? () => _make(info, main.characterId)
                  : null,
              child: Text(requestFailed ? l.gateTryAgain : l.esiRosterMakeMain),
            ),
          ],
          if (all?.total != 1)
            TextButton(
              onPressed: isMain || !enabled
                  ? null
                  : () => confirmUnlink(
                      context,
                      widget.character,
                      main: main,
                      self: ready!.page.signing?.characterId == id,
                    ),
              child: Text(l.accountRemove),
            ),
        ],
      ],
    );
  }
}
