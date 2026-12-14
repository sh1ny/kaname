/// What the search field's Pages and Commands groups offer (design D7, D12).
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../access_control/logic/connected_access.dart';
import '../../esi_sso/logic/member_roster.dart';
import '../../l10n/generated/app_localizations.dart';
import 'area_registry.dart';
import 'area_visibility.dart';
import 'palette_matcher.dart';
import 'session_actions.dart';

/// A row the Pages or Commands group lists.
sealed class PaletteItem {
  const PaletteItem();

  /// What the search's highlight follows: the same for as long as the row
  /// would act on the same thing.
  PaletteIdentity get identity;

  /// The row's name.
  String label(AppLocalizations l10n);
}

/// A page of a visible area.
final class PalettePage extends PaletteItem {
  /// Creates the row for [page] in [area].
  const PalettePage(this.area, this.page);

  /// The page's area.
  final RegisteredArea area;

  /// The page.
  final ShellPage page;

  @override
  PaletteIdentity get identity => PageIdentity(page.id);

  @override
  String label(AppLocalizations l10n) => page.label(l10n);
}

/// A command that applies now, with what it would do.
final class PaletteCommand extends PaletteItem {
  /// Creates the row for [command], which would do [action]; [area] is the
  /// area whose module brings it, or null for the shell's own commands.
  const PaletteCommand(this.command, this.action, {this.area});

  /// The command.
  final ShellCommand command;

  /// The area whose module brings the command, or null for a shell command.
  final RegisteredArea? area;

  /// What choosing it does now.
  final CommandAction action;

  @override
  PaletteIdentity get identity => CommandIdentity(command.id, switch (action) {
    OpenLocation(:final location, :final target) => target ?? location,
    RunNow(:final target) || AccountPrompt(:final target) => target,
  });

  @override
  String label(AppLocalizations l10n) => command.label(l10n);
}

/// What a palette row stands for.
sealed class PaletteIdentity {
  const PaletteIdentity();
}

/// The page with [id].
final class PageIdentity extends PaletteIdentity {
  /// Names the page.
  const PageIdentity(this.id);

  /// The page's id.
  final String id;

  @override
  bool operator ==(Object other) => other is PageIdentity && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// The command with [id], acting on [target].
///
/// Targets compare by identity: a new session of the same character is
/// another target, so a highlighted Sign out does not carry over to it.
final class CommandIdentity extends PaletteIdentity {
  /// Names the command and its target.
  const CommandIdentity(this.id, this.target);

  /// The command's id.
  final String id;

  /// What the command acts on; never shown.
  final Object target;

  @override
  bool operator ==(Object other) =>
      other is CommandIdentity &&
      other.id == id &&
      (identical(other.target, target) ||
          (other.target is String && other.target == target));

  @override
  int get hashCode => Object.hash(id, target is String ? target : null);
}

/// Every page and command the search may list now, before matching.
final class PaletteOffer {
  /// Creates the offer.
  const PaletteOffer({required this.pages, required this.commands});

  /// The pages of the visible areas that the person may open, in rail and
  /// registration order.
  final List<PalettePage> pages;

  /// The commands that apply now.
  final List<PaletteCommand> commands;

  /// Whether a row with [identity] is offered now.
  bool offers(PaletteIdentity identity) =>
      pages.any((item) => item.identity == identity) ||
      commands.any((item) => item.identity == identity);

  /// The rows that match [query], Pages first, each group best first.
  List<PaletteItem> match(String query, AppLocalizations l10n) => [
    ...matchPalette(query, [
      for (final item in pages)
        PaletteCandidate(
          name: item.page.label(l10n),
          area: item.area.label(l10n),
          synonyms: item.page.synonyms?.call(l10n) ?? const [],
          value: item,
        ),
    ]),
    ...matchPalette(query, [
      for (final item in commands)
        PaletteCandidate(
          name: item.command.label(l10n),
          area: item.area?.label(l10n),
          synonyms: item.command.synonyms?.call(l10n) ?? const [],
          value: item,
        ),
    ]),
  ];
}

/// What the search offers now: it follows the visible areas, the confirmed
/// access and each command's state.
///
/// A retained Admin label is not an offer. Check confirmed grants separately
/// from the rail and apply any extra [ShellPage.visibleWhen] filter.
final paletteOfferProvider = Provider<PaletteOffer>((ref) {
  final visible = ref.watch(visibleAreasProvider);
  final capabilities = visible.any((area) => area.id == BuiltInArea.admin.id)
      ? ref.watch(shellCapabilitiesProvider)
      : null;
  final areas = visible.where(
    (area) =>
        area.id != BuiltInArea.admin.id ||
        area.firstAllowed(capabilities) != null,
  );
  final checked = areas.any(
    (area) => area.pages.any((page) => page.visibleWhen != null),
  );
  final access = checked ? ref.watch(connectedAccessProvider) : null;
  // The shell's own commands, then those of the visible areas' modules: a
  // hidden area's commands leave the search with its pages.
  final commands = <(ShellCommand, RegisteredArea?)>[
    for (final command in ref.watch(areaRegistryProvider).shellCommands)
      (command, null),
    for (final area in areas)
      for (final command in area.commands) (command, area),
  ];
  // Character commands are per loaded row. The row instance changes when
  // the roster, credential or grant changes, dropping the old highlight.
  final roster = ref.watch(memberRosterProvider);
  if (roster is MemberRosterReady &&
      roster.renewals > 0 &&
      !ref.watch(accountBusyProvider)) {
    for (final row in roster.ordered!.characters) {
      if (row.reading?.needsRenewal != true &&
          roster.local[row.characterId]?.needsApproval != true) {
        continue;
      }
      commands.add((
        ShellCommand(
          id: 'account.renew.${row.characterId}',
          label: (l) => l.commandSignAgain(row.name),
          offer: (_) => AccountPrompt(row),
        ),
        null,
      ));
    }
  }
  return PaletteOffer(
    pages: [
      for (final area in areas)
        for (final page in area.pages)
          if ((area.id != BuiltInArea.admin.id ||
                  area.allows(page, capabilities)) &&
              (page.visibleWhen == null ||
                  (access != null && page.visibleWhen!(access))) &&
              (page.listedWhen == null || ref.watch(page.listedWhen!)))
            PalettePage(area, page),
    ],
    commands: [
      for (final (command, area) in commands)
        if (command.offer(ref) case final action?)
          PaletteCommand(command, action, area: area),
    ],
  );
});
