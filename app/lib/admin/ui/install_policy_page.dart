import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaname_client/kaname_client.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../esi_sso/data/account_picture.dart';
import '../../esi_sso/ui/account_picture.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../settings/ui/settings_screen.dart';
import '../logic/install_policy.dart';
import 'admin_notice.dart';
import 'admin_read_button.dart';

/// The read-only tree or member-state rules from one server boot.
final class InstallPolicyPage extends ConsumerStatefulWidget {
  /// Opens only [kind] and keeps its continuation within this visit.
  const InstallPolicyPage({required this.kind, super.key});

  /// The installed configuration to display.
  final InstallPolicyKind kind;

  @override
  ConsumerState<InstallPolicyPage> createState() => _InstallPolicyPageState();
}

final class _InstallPolicyPageState extends ConsumerState<InstallPolicyPage> {
  final _listHeading = FocusNode(debugLabel: 'Installed policy');
  final _newRows = FocusNode(debugLabel: 'First new policy row');
  final _restart = FocusNode(debugLabel: 'Installed policy restarted');
  int? _firstNewRow;
  bool _namesLoaded = false;

  @override
  void dispose() {
    _listHeading.dispose();
    _newRows.dispose();
    _restart.dispose();
    super.dispose();
  }

  void _focus(FocusNode node) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || node.context == null) return;
      Scrollable.ensureVisible(node.context!);
      node.requestFocus();
    });
  }

  void _result(InstallPolicyView? before, InstallPolicyView after) {
    _namesLoaded =
        before?.pending == PolicyRead.names &&
        after.pending == null &&
        after.failed == null &&
        !after.hasPendingNames &&
        !after.restarted;
    if (after.restarted && before?.restarted != true) {
      _firstNewRow = null;
      _focus(_restart);
    } else if (before?.pending == PolicyRead.more &&
        after.slices.length > before!.slices.length) {
      _firstNewRow = before.slices.fold<int>(
        0,
        (total, slice) => total + slice.page.rows.length,
      );
      _focus(_newRows);
    } else if (before?.pending == PolicyRead.names &&
        after.failed == null &&
        !after.hasPendingNames) {
      _focus(_listHeading);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final kind = widget.kind;
    final tree = kind == InstallPolicyKind.tree;
    final provider = installPolicyProvider(kind);
    final view = ref.watch(provider);
    final read = ref.read(provider.notifier);
    ref.listen(provider, _result);
    final first = view.first;
    final failure = switch (view.failed) {
      PolicyRead.first =>
        tree ? l10n.installTreeFailed : l10n.installRulesFailed,
      PolicyRead.more => l10n.installMoreFailed,
      PolicyRead.names => l10n.installNamesFailed,
      null => null,
    };
    final busy = view.pending != null;
    return SettingsScreen(
      title: tree ? l10n.installTreeTitle : l10n.installRulesTitle,
      description: tree ? l10n.installTreeSubtitle : l10n.installRulesSubtitle,
      children: [
        AdminNotice(
          title: l10n.installServerSetting,
          detail: l10n.installServerSettingDetail(
            tree ? 'KANAME_ORG_TREE' : 'KANAME_MEMBER_STATE_RULES',
          ),
        ),
        if (_namesLoaded)
          Semantics(
            liveRegion: true,
            label: l10n.installNamesLoaded,
            child: const SizedBox(height: 1),
          ),
        if (view.restarted)
          Focus(
            focusNode: _restart,
            skipTraversal: true,
            child: Semantics(
              liveRegion: true,
              child: Text(l10n.installRestartedList),
            ),
          ),
        if (first != null) ...[
          if (tree)
            ..._tree(l10n, first, view.rows)
          else
            ..._rules(l10n, first, view.rows),
        ],
        if (view.pending == PolicyRead.first || view.pending == PolicyRead.more)
          const _PendingRows(),
        if (failure != null && !busy) AdminNotice(title: failure, alert: true),
        if (view.failed == PolicyRead.first)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AdminReadButton(
              onPressed: busy ? null : read.tryAgain,
              label: l10n.adminAccessRetry,
            ),
          ),
        if (view.hasPendingNames)
          Column(
            key: const ValueKey(PolicyRead.names),
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: EmberSpace.sm,
            children: [
              if (view.failed != PolicyRead.names)
                Semantics(
                  liveRegion: true,
                  child: Text(l10n.installNamesPending),
                ),
              AdminReadButton(
                key: const ValueKey(PolicyRead.names),
                onPressed: busy ? null : read.refreshNames,
                label: switch ((view.pending, view.failed)) {
                  (PolicyRead.names, _) => l10n.installRefreshingNames,
                  (_, PolicyRead.names) => l10n.adminAccessRetry,
                  _ => l10n.installRefreshNames,
                },
              ),
            ],
          ),
        if (view.hasMore)
          Align(
            key: const ValueKey(PolicyRead.more),
            alignment: AlignmentDirectional.centerStart,
            child: AdminReadButton(
              onPressed: busy ? null : read.showMore,
              label: view.failed == PolicyRead.more
                  ? l10n.adminAccessRetry
                  : l10n.installShowMore,
            ),
          ),
      ],
    );
  }

  Widget _heading(String label, {FocusNode? focus}) {
    final text = Semantics(
      header: true,
      child: Text(label, style: EmberType.uiHeading),
    );
    return focus == null
        ? text
        : Focus(focusNode: focus, skipTraversal: true, child: text);
  }

  Widget _row(Widget child, int index, AppLocalizations l10n) =>
      index == _firstNewRow
      ? Focus(
          focusNode: _newRows,
          skipTraversal: true,
          child: Semantics(hint: l10n.installMoreLoaded, child: child),
        )
      : child;

  List<Widget> _tree(
    AppLocalizations l10n,
    InstalledPolicyPage page,
    Iterable<InstalledPolicyRow> rows,
  ) {
    final (title, detail) = switch (page.tree!) {
      InstalledTreeKind.corporation => (
        l10n.installTreeCorporation,
        l10n.installTreeCorporationDetail,
      ),
      InstalledTreeKind.alliance => (
        l10n.installTreeAlliance,
        l10n.installTreeAllianceDetail,
      ),
      InstalledTreeKind.coalition => (
        l10n.installTreeCoalition(page.coalitionSize!),
        l10n.installTreeCoalitionDetail,
      ),
      InstalledTreeKind.unconfigured => (
        l10n.installTreeMissing,
        l10n.installTreeMissingDetail,
      ),
    };
    var index = 0;
    return [
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: EmberSpace.xs,
        children: [
          _heading(title, focus: _listHeading),
          Text(detail),
        ],
      ),
      if (rows.isNotEmpty)
        _PolicyPanel(
          children: [
            for (final row in rows) _row(_PolicyRow(row), index++, l10n),
          ],
        ),
    ];
  }

  List<Widget> _rules(
    AppLocalizations l10n,
    InstalledPolicyPage page,
    Iterable<InstalledPolicyRow> rows,
  ) {
    if (rows.isEmpty) {
      return [
        _heading(l10n.installNoRules, focus: _listHeading),
        Text(l10n.installNoRulesDetail),
      ];
    }
    final unconfigured = page.tree == InstalledTreeKind.unconfigured;
    final groups = <Widget>[];
    var index = 0;
    Iterable<InstalledPolicyRow> getGroup(InstalledPolicySelector selector) =>
        rows.where((row) => row.selector == selector);
    for (final selector in InstalledPolicySelector.values) {
      final declared = getGroup(selector);
      if (declared.isEmpty) continue;
      final title = switch (selector) {
        InstalledPolicySelector.corporation => l10n.installRuleCorporations,
        InstalledPolicySelector.alliance => l10n.installRuleAlliances,
        InstalledPolicySelector.inTree => l10n.installRuleRest,
      };
      groups.add(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: EmberSpace.xs,
          children: [
            _heading(l10n.installRuleNumbered(groups.length + 1, title)),
            _PolicyPanel(
              children: [
                for (final row in declared)
                  _row(
                    _PolicyRow(
                      row,
                      tree: page.tree,
                      coalitionSize: page.coalitionSize,
                      noEffect:
                          unconfigured &&
                          (row.state == MemberState.member ||
                              selector == InstalledPolicySelector.inTree),
                    ),
                    index++,
                    l10n,
                  ),
              ],
            ),
          ],
        ),
      );
    }
    return [
      if (unconfigured)
        AdminNotice(
          title: l10n.installNoTreeNoMembers,
          detail: l10n.installGuestStillWorks,
        ),
      Focus(
        focusNode: _listHeading,
        skipTraversal: true,
        child: Text(l10n.installRulesOrder),
      ),
      ...groups,
      _PolicyPanel(
        children: [
          _PolicyLine(
            title: l10n.installEveryoneElse,
            detail: l10n.installAnyOtherCharacter,
            outcome: l10n.installNoRuleFits,
          ),
        ],
      ),
      Text(l10n.installOnlyInTreeMember),
    ];
  }
}

final class _PendingRows extends StatelessWidget {
  const _PendingRows();

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    label: AppLocalizations.of(context).settingsCheckingSpoken,
    child: _PolicyPanel(
      children: [
        for (var index = 0; index < 3; index++)
          Padding(
            padding: const EdgeInsets.all(EmberSpace.md),
            child: FractionallySizedBox(
              alignment: AlignmentDirectional.centerStart,
              widthFactor: .55,
              child: ColoredBox(
                color: EmberColors.of(context).raised,
                child: const SizedBox(height: 12),
              ),
            ),
          ),
      ],
    ),
  );
}

final class _PolicyPanel extends StatelessWidget {
  const _PolicyPanel({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = EmberColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.panel,
        border: Border.all(color: colors.hairline),
        borderRadius: BorderRadius.circular(EmberRadius.l),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var index = 0; index < children.length; index++) ...[
            if (index != 0) Divider(color: colors.hairline, height: 1),
            children[index],
          ],
        ],
      ),
    );
  }
}

final class _PolicyRow extends StatelessWidget {
  const _PolicyRow(
    this.row, {
    this.tree,
    this.coalitionSize,
    this.noEffect = false,
  });

  final InstalledPolicyRow row;
  final InstalledTreeKind? tree;
  final int? coalitionSize;
  final bool noEffect;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = EmberColors.of(context);
    final alliance = row.selector == InstalledPolicySelector.alliance;
    final inTree = row.selector == InstalledPolicySelector.inTree;
    final pending = row.nameState == InstallNameState.pending;
    final name = row.name;
    final kind = alliance ? l10n.installAlliance : l10n.installCorporation;
    final title = inTree
        ? switch ((tree, name)) {
            (InstalledTreeKind.coalition, _) => l10n.installAnyoneElseCoalition,
            (_, final name?) => l10n.installAnyoneElseIn(name),
            _ => l10n.installRuleRest,
          }
        : name ??
              (pending
                  ? (alliance
                        ? l10n.installAlliancePending
                        : l10n.installCorporationPending)
                  : (alliance
                        ? l10n.installUnknownAlliance
                        : l10n.installUnknownCorporation));
    final detail = switch ((inTree, tree, row.nameState, row.ticker)) {
      (true, InstalledTreeKind.coalition, _, _) => l10n.installAnyOfAlliances(
        coalitionSize!,
      ),
      (_, _, InstallNameState.pending, _) => l10n.installNamePendingDetail,
      (_, _, InstallNameState.missing, _) => l10n.installNoName,
      (true, _, _, _) => l10n.installWholeOrganisation,
      (false, _, _, final ticker?) => l10n.installWithTicker(kind, ticker),
      _ => null,
    };
    final state = switch (row.state) {
      MemberState.member => l10n.installRuleMember,
      MemberState.guest => l10n.installRuleGuest,
      MemberState.none => l10n.installRuleNeither,
      null => null,
    };
    return _PolicyLine(
      title: title,
      detail: detail,
      explanation: noEffect ? l10n.installRuleSays(state!) : null,
      outcome: noEffect ? l10n.installRuleNoEffect : state,
      logo: inTree
          ? null
          : ClipRRect(
              borderRadius: BorderRadius.circular(EmberRadius.s),
              child: AccountImage(
                picture: alliance
                    ? AccountPicture.alliance
                    : AccountPicture.corporation,
                id: name == null ? null : int.tryParse(row.subject ?? ''),
                size: 36,
                fallback: ColoredBox(
                  color: colors.raised,
                  child: Center(
                    child: switch (row.ticker) {
                      final ticker? => Text(
                        ticker,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      null => const Icon(Icons.apartment, size: 18),
                    },
                  ),
                ),
              ),
            ),
    );
  }
}

final class _PolicyLine extends StatelessWidget {
  const _PolicyLine({
    required this.title,
    this.detail,
    this.explanation,
    this.outcome,
    this.logo,
  });

  final String title;
  final String? detail;
  final String? explanation;
  final String? outcome;
  final Widget? logo;

  @override
  Widget build(BuildContext context) {
    final colors = EmberColors.of(context);
    final meta = EmberType.body.copyWith(color: colors.inkSecondary);
    return Padding(
      padding: const EdgeInsets.all(EmberSpace.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: EmberSpace.sm,
        children: [
          ?logo,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: EmberSpace.xs,
              children: [
                Text(title, style: EmberType.uiHeading),
                if (detail case final text?) Text(text, style: meta),
                if (explanation case final text?) Text(text, style: meta),
              ],
            ),
          ),
          if (outcome case final value?)
            Flexible(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.raised,
                  border: Border.all(color: colors.hairline),
                  borderRadius: BorderRadius.circular(EmberRadius.m),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: EmberSpace.sm,
                    vertical: EmberSpace.xs,
                  ),
                  child: Text(value, style: meta),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
