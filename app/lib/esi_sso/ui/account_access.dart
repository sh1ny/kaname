import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaname_client/kaname_client.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../logic/account.dart';
import '../logic/member_roster.dart';

/// The viewer's own clipboard action. No account identifier enters a label.
final class AccountCopy extends ConsumerStatefulWidget {
  const AccountCopy({this.gate = false, super.key});

  /// Only the sign-out and Return gate can copy without opening the account.
  final bool gate;
  @override
  ConsumerState<AccountCopy> createState() => _CopyState();
}

class _CopyState extends ConsumerState<AccountCopy> {
  Timer? _timer;
  int _generation = 0;
  bool? _copied;
  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _clear() {
    _timer?.cancel();
    ++_generation;
    _copied = null;
  }

  Future<void> _copy() async {
    final session = ref.read(connectedAccountSessionProvider);
    final id = session?.pilot.memberId;
    if (id == null) return;
    final turn = ++_generation;
    _timer?.cancel();
    bool success;
    try {
      await Clipboard.setData(ClipboardData(text: id));
      success = true;
    } on PlatformException {
      success = false;
    } on MissingPluginException {
      success = false;
    }
    if (!mounted ||
        turn != _generation ||
        !identical(session, ref.read(connectedAccountSessionProvider))) {
      return;
    }
    setState(() => _copied = success);
    if (success) {
      _timer = Timer(
        const Duration(milliseconds: 2600),
        () => setState(_clear),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final session = ref.watch(connectedAccountSessionProvider);
    ref.listen(connectedAccountSessionProvider, (_, _) => _clear());
    if (session?.pilot.memberId == null) return const SizedBox.shrink();
    final hint = widget.gate ? l.accessGateShared : l.accessShared;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: EmberSpace.sm,
      children: [
        Text(widget.gate ? l.accessGateWhy : l.accessCopyWhy),
        OutlinedButton.icon(
          onPressed: _copy,
          icon: Icon(_copied == true ? Icons.check : Icons.copy),
          label: Text(switch (_copied) {
            null => l.accessCopyId,
            true => l.accessCopied,
            false => l.sessionsTry,
          }),
        ),
        if (_copied != null)
          Semantics(
            liveRegion: true,
            excludeSemantics: true,
            label: _copied! ? l.accessCopySpoken(hint) : l.accessCopyError,
            child: Text(_copied! ? hint : l.accessCopyError),
          ),
      ],
    );
  }
}

/// Member or guest evidence is account-wide, independent of visible cards.
final class AccountAccess extends ConsumerStatefulWidget {
  const AccountAccess({super.key});
  @override
  ConsumerState<AccountAccess> createState() => _AccountAccessState();
}

class _AccountAccessState extends ConsumerState<AccountAccess> {
  final _heading = FocusNode(skipTraversal: true);
  final _retry = FocusNode();
  bool _retrying = false;
  @override
  void dispose() {
    _heading.dispose();
    _retry.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    if (_retrying) return;
    _retrying = true;
    await ref.read(memberRosterProvider.notifier).refresh();
    if (!mounted) return;
    setState(() => _retrying = false);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final node = _retry.context?.mounted == true ? _retry : _heading;
      final target = node.context;
      if (target == null || !target.mounted) return;
      node.requestFocus();
      unawaited(Scrollable.ensureVisible(target));
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final roster = ref.watch(memberRosterProvider);
    final ready = roster is MemberRosterReady ? roster : null;
    final summary = ready?.ordered?.access;
    final access =
        summary != null &&
            summary.contributors.length <= 3 &&
            summary.groups.length <= 6 &&
            summary.groupCount >= summary.groups.length &&
            summary.contributorCount >= summary.contributors.length &&
            (summary.rank == MemberState.none ||
                summary.contributors.isNotEmpty &&
                    summary.contributors.every((who) => !who.blocked))
        ? summary
        : null;
    final labels = ready?.labels ?? const <LabelKey, OrganisationLabel>{};
    final title = access == null ? null : organisationName(access, labels, l);
    final rank = access?.rank;
    final other = access == null ? 0 : access.groupCount - access.groups.length;
    final missing = ready?.ordered != null && access == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: EmberSpace.md,
      children: [
        if (ready != null || _retrying) ...[
          Focus(
            focusNode: _heading,
            child: Semantics(
              header: true,
              child: Text(
                title == null ? l.accessYour : l.accessNamed(title),
                style: EmberType.uiHeading,
              ),
            ),
          ),
          if (missing || _retrying) ...[
            Semantics(liveRegion: true, child: Text(l.accessCannotLoad)),
            OutlinedButton(
              focusNode: _retry,
              onPressed: _reload,
              child: Text(l.sessionsTry),
            ),
          ],
          if (access != null) ...[
            if (rank == MemberState.member || rank == MemberState.guest)
              Wrap(
                spacing: EmberSpace.sm,
                runSpacing: EmberSpace.xs,
                children: [
                  Text(
                    rank == MemberState.member
                        ? l.esiRosterMember
                        : l.esiRosterGuest,
                  ),
                  Text(_through(access, labels, l)),
                ],
              )
            else if (title != null) ...[
              Text(l.accessOutside(title)),
              Text(l.accessAddKnown),
            ],
            if (access.tree == 'unconfigured')
              Text(l.accessNoTree)
            else if (title == null)
              Text(l.accessTreeMissing),
            if (access.groupCount > 0) ...[
              Text(l.accessYourGroups, style: EmberType.uiHeading),
              Wrap(
                spacing: EmberSpace.sm,
                runSpacing: EmberSpace.sm,
                children: [
                  for (final group in access.groups) Chip(label: Text(group)),
                  if (other > 0)
                    Text(
                      other == 1
                          ? l.accessOtherGroup
                          : l.accessOtherGroups('$other'),
                    ),
                ],
              ),
            ],
          ],
        ],
        const AccountCopy(),
      ],
    );
  }
}

/// The server knows which organisation counts; only resolved names reach UI.
String? organisationName(
  RosterAccess access,
  Map<LabelKey, OrganisationLabel> labels,
  AppLocalizations l,
) {
  final id = access.treeId;
  if (access.tree == 'coalition') return l.accessCoalition;
  return id == null
      ? null
      : labels[(alliance: access.tree == 'alliance', subject: id)]?.name;
}

String _through(
  RosterAccess access,
  Map<LabelKey, OrganisationLabel> labels,
  AppLocalizations l,
) {
  String join(List<String> values) => values.length < 2
      ? values.single
      : l.accessJoinNames(
          values.take(values.length - 1).join(', '),
          values.last,
        );
  final names = <String>[];
  final companies = <String, List<String>>{};
  final unknown = <String>[];
  for (final who in access.contributors) {
    names.add(who.name);
    final id = who.affiliation?.corporationId;
    if (id == null || !labels.containsKey((alliance: false, subject: id))) {
      unknown.add(who.name);
    } else {
      (companies[id] ??= []).add(who.name);
    }
  }
  final other = access.contributorCount - names.length;
  if (other > 0) {
    names.add(
      other == 1 ? l.accessOtherCharacter : l.accessOtherCharacters('$other'),
    );
  }
  if (other > 0 && access.corporationCount > 1) {
    return l.accessThrough(
      l.accessOtherCorporations(join(names), '${access.corporationCount}'),
    );
  }
  String company(String id) => labels[(alliance: false, subject: id)]!.name;
  if (companies.length == 1 && unknown.isEmpty) {
    final corp = company(companies.keys.single);
    return l.accessThrough(switch (access.contributorCount) {
      1 => l.accessSole(join(names), corp),
      2 => l.accessBoth(join(names), corp),
      _ => l.accessAll(join(names), corp),
    });
  }
  if (companies.isEmpty || other > 0) return l.accessThrough(join(names));
  return l.accessThrough(
    join([
      for (final e in companies.entries)
        l.accessInCompany(join(e.value), company(e.key)),
      if (unknown.isNotEmpty) join(unknown),
    ]),
  );
}
