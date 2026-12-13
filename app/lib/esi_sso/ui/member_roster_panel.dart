import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:kaname_client/kaname_client.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../logic/account.dart';
import '../logic/member_roster.dart';
import 'character_details.dart';
import 'character_unlink_dialog.dart';

/// Roster controls for the connected ESI Settings section.
final class MemberRosterPanel extends ConsumerWidget {
  /// [canEdit] is false while another account action owns the UI.
  const MemberRosterPanel({
    required this.canEdit,
    this.registration,
    super.key,
  });

  /// Existing Settings field for a computer with no native registration.
  final FocusNode? registration;

  /// Enables the membership actions, not the read-only roles.
  final bool canEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(memberRosterProvider);
    if (state is MemberRosterHidden) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final page = switch (state) {
      MemberRosterReady(:final page) => page,
      MemberRosterLoading(:final previous) => previous,
      MemberRosterHidden() || MemberRosterFailed() => null,
    };
    final accountState = page?.accountState;
    // No state field means the connected server predates affiliation details.
    final observationFormat = accountState == null
        ? null
        : DateFormat.yMMMd(l10n.localeName).add_jm();
    final loading = state is MemberRosterLoading;
    final roster = ref.read(memberRosterProvider.notifier);
    final member = ref.read(accountProvider.notifier);
    final effect = ref.watch(
      accountProvider.select(
        (state) => state is AccountIdle ? state.removed : null,
      ),
    );
    return Column(
      spacing: EmberSpace.sm,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Focus(
            key: ValueKey(effect),
            skipTraversal: true,
            autofocus: effect != null,
            child: Text(l10n.esiRosterTitle, style: EmberType.uiHeading),
          ),
        ),
        if (effect != null)
          Semantics(
            liveRegion: true,
            child: Text(
              effect.local || effect.server && !effect.independent
                  ? l10n.unlinkDoneWithAccess(effect.name)
                  : l10n.unlinkDone(effect.name),
            ),
          ),
        if (accountState != null)
          Text(
            l10n.esiRosterAccountState(switch (accountState) {
              MemberState.member => l10n.esiRosterMember,
              MemberState.guest => l10n.esiRosterGuest,
              MemberState.none => l10n.esiRosterNone,
            }),
          ),
        if (page?.main case final main?) ...[
          Text(l10n.esiRosterMain(main.name)),
          if (observationFormat != null && !_onPage(page!, main))
            _AffiliationDetails(main.affiliation, observationFormat),
          Text(l10n.esiRosterMainRequired),
        ],
        if (page?.signing case final signing?) ...[
          Text(l10n.esiRosterSigner(signing.name)),
          if (observationFormat != null &&
              signing.characterId != page!.main?.characterId &&
              !_onPage(page, signing))
            _AffiliationDetails(signing.affiliation, observationFormat),
        ],
        if (state case MemberRosterFailed(:final status))
          Semantics(
            liveRegion: true,
            child: Text(switch (status) {
              MemberRosterStatus.denied => l10n.esiSignedOut,
              MemberRosterStatus.busy => l10n.esiRosterBusy,
              MemberRosterStatus.unavailable ||
              MemberRosterStatus.ok => l10n.esiRosterUnavailable,
            }),
          ),
        if (loading) const LinearProgressIndicator(),
        if (page != null)
          for (final character in page.characters)
            _CharacterRow(
              character: character,
              registration: registration,
              isMain: character.characterId == page.main?.characterId,
              observationFormat: observationFormat,
              onMain: canEdit && !character.blocked
                  ? () => member.makeMain(character.characterId)
                  : null,
              onUnlink: canEdit && page.main != null && page.signing != null
                  ? () => confirmUnlink(
                      context,
                      character,
                      main: page.main!,
                      self: character.characterId == page.signing!.characterId,
                    )
                  : null,
            ),
        Wrap(
          spacing: EmberSpace.sm,
          runSpacing: EmberSpace.sm,
          children: [
            OutlinedButton(
              onPressed: loading ? null : roster.refresh,
              child: Text(l10n.esiRosterRefresh),
            ),
            if (page?.next != null)
              OutlinedButton(
                onPressed: loading ? null : roster.next,
                child: Text(l10n.esiRosterNext),
              ),
          ],
        ),
      ],
    );
  }

  static bool _onPage(MemberRosterPage page, MemberCharacter role) => page
      .characters
      .any((character) => character.characterId == role.characterId);
}

final class _CharacterRow extends StatelessWidget {
  const _CharacterRow({
    required this.character,
    required this.isMain,
    required this.observationFormat,
    required this.onMain,
    required this.onUnlink,
    required this.registration,
  });

  final MemberCharacter character;
  final bool isMain;
  final DateFormat? observationFormat;
  final VoidCallback? onMain;
  final VoidCallback? onUnlink;
  final FocusNode? registration;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          character.blocked
              ? l10n.esiRosterBlocked(character.name)
              : character.name,
        ),
        if (observationFormat case final format?)
          _AffiliationDetails(character.affiliation, format),
        Wrap(
          spacing: EmberSpace.sm,
          runSpacing: EmberSpace.sm,
          children: [
            Semantics(
              button: true,
              label: l10n.accessDetailsFor(character.name),
              excludeSemantics: true,
              onTap: () => showCharacterDetails(
                context,
                character,
                registration: registration,
              ),
              child: TextButton(
                onPressed: () => showCharacterDetails(
                  context,
                  character,
                  registration: registration,
                ),
                child: Text(l10n.accessDetails),
              ),
            ),
            if (!isMain) ...[
              TextButton(
                onPressed: onMain,
                child: Text(l10n.esiRosterMakeMain),
              ),
              TextButton(
                onPressed: onUnlink,
                child: Text(l10n.esiRosterUnlink),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

final class _AffiliationDetails extends StatelessWidget {
  const _AffiliationDetails(this.affiliation, this.format);

  final MemberAffiliation? affiliation;
  final DateFormat format;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final style = Theme.of(context).textTheme.bodySmall;
    final observation = affiliation;
    if (observation == null) {
      return Text(l10n.esiRosterAffiliationUnknown, style: style);
    }
    final alliance = observation.allianceId;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.esiRosterCorporation(observation.corporationId),
          style: style,
        ),
        Text(
          alliance == null
              ? l10n.esiRosterNoAlliance
              : l10n.esiRosterAlliance(alliance),
          style: style,
        ),
        Text(
          l10n.esiRosterAffiliationObserved(
            format.format(observation.observedAt.toLocal()),
          ),
          style: style,
        ),
      ],
    );
  }
}
