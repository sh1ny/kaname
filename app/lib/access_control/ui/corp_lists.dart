import 'dart:math' show max;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kaname_client/kaname_client.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../admin/ui/admin_notice.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../settings/ui/settings_screen.dart';
import '../logic/access_visibility.dart';
import '../logic/connected_access.dart';
import '../logic/corp.dart';
import '../logic/corp_edit.dart';
import '../logic/corp_lookup.dart';
import '../logic/corp_people.dart';
import 'corp_confirmation.dart';
import 'corp_edit.dart';
import 'corp_portrait.dart';
import 'corp_rights.dart';
import 'corp_search.dart';

String _members(AppLocalizations l, int n) => switch (n) {
  0 => l.corpNoMembers,
  1 => l.corpOneMember,
  _ => l.corpMembers('$n'),
};
String _managers(AppLocalizations l, int n) => switch (n) {
  0 => l.corpNoManagers,
  1 => l.corpOneManager,
  _ => l.corpManagers('$n'),
};

/// The same account standing appears in results, rows and confirmations.
String corpStanding(AppLocalizations l, MemberState state) => switch (state) {
  MemberState.member => l.esiRosterMember,
  MemberState.guest => l.esiRosterGuest,
  MemberState.none => l.corpNeither,
};

/// Use list-local numbering, never a search rank, in a removal question.
String personDetail(AppLocalizations l, GroupPerson p, bool admin) {
  if (p.name == null) return admin ? l.corpUnknownDetail : l.corpHiddenDetail;
  return [
    if (admin && p.account != null) corpStanding(l, p.account!.state),
    if (p.position != null) l.corpDuplicate('${p.position}', '${p.equalNames}'),
  ].join(' · ');
}

String _spoken(String detail) => detail.toLowerCase().replaceAll(' · ', ', ');

/// The list, or the selected group and its independently paged sections.
final class CorpLists extends ConsumerStatefulWidget {
  const CorpLists({required this.scope, required this.view, super.key});
  final CorpScope scope;
  final CorpView view;
  @override
  ConsumerState<CorpLists> createState() => _CorpListsState();
}

class _CorpListsState extends ConsumerState<CorpLists> {
  final _heading = FocusNode(skipTraversal: true);
  final _retry = FocusNode();
  final _newRows = FocusNode(skipTraversal: true);
  final _rename = FocusNode(), _archive = FocusNode(), _new = FocusNode();
  int? _firstNew;
  bool get _admin => widget.scope.access.allows(accessAdminPermission);
  bool get _index => widget.scope.group == null;
  @override
  void dispose() {
    _rename.dispose();
    _archive.dispose();
    _new.dispose();
    _heading.dispose();
    _retry.dispose();
    _newRows.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(CorpLists old) {
    super.didUpdateWidget(old);
    final before = old.view.groups;
    final after = widget.view.groups;
    if ((before.loading ||
            before.failed ||
            before.rows.length < after.rows.length) &&
        !after.loading &&
        !after.failed) {
      _firstNew =
          before.rows.isNotEmpty && after.rows.length > before.rows.length
          ? before.rows.length
          : null;
      _focus(_firstNew == null ? _heading : _newRows);
    }
  }

  void _focus(FocusNode node) =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            node.context != null &&
            ref.read(corpScopeProvider) == widget.scope) {
          node.requestFocus();
          Scrollable.ensureVisible(node.context!);
        }
      });
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final phone = SettingsPhoneControls.active(context);
    final list = widget.view.groups;
    final group = _index ? null : list.rows.firstOrNull;
    final name = _index
        ? l.pageAccessManagement
        : group?.label ?? widget.scope.access.selectedName ?? l.corpGroup;
    final side = phone ? EmberSpace.lg : EmberSpace.xxl;
    final maxWidth = _index || !_admin ? 640.0 : 1120.0;
    final tone = EmberColors.of(context);
    final edit = ref.watch(corpEditProvider);
    final owner = ref.read(corpEditProvider.notifier);
    ref.listen(corpEditProvider, (old, next) {
      if (old?.dialog != true || next?.dialog == true) return;
      if (next?.stage == EditStage.saved && next!.kind != EditKind.rename) {
        context.go(
          next.kind == EditKind.create
              ? '$corpPath?group=${next.name}'
              : corpPath,
        );
      } else {
        _focus(switch (old!.kind) {
          EditKind.create => _new,
          EditKind.archive => _archive,
          _ => _rename,
        });
      }
    });
    final assignment = ref.watch(corpAssignmentProvider);
    final locked =
        edit?.blocksChanges == true || assignment?.blocksChanges == true;
    ref.listen(corpEditProvider, (old, next) {
      if (next?.dialog == true) ref.read(corpLookupProvider.notifier).clear();
    });
    final buttons = [
      OutlinedButton(
        focusNode: _rename,
        onPressed: locked ? null : () => owner.open(EditKind.rename),
        child: Text(l.corpRename),
      ),
      OutlinedButton(
        focusNode: _archive,
        onPressed: locked ? null : () => owner.open(EditKind.archive),
        child: Text(l.accessArchive),
      ),
    ];
    final empty =
        _index &&
        list.rows.length == 1 &&
        list.rows.first.isProtected &&
        list.next == null;
    final create = FilledButton.icon(
      focusNode: _new,
      onPressed: () => owner.open(EditKind.create),
      icon: const Icon(Icons.add, size: 16),
      label: Text(l.corpNew),
    );
    final editable = _admin && group != null && !group.isProtected;
    final action = _admin && _index && !empty && widget.view.revision != null
        ? create
        : editable && !phone
        ? Wrap(spacing: EmberSpace.sm, children: buttons)
        : null;
    final title = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Focus(
          focusNode: _heading,
          autofocus: true,
          child: Semantics(
            header: true,
            label: phone ? name : null,
            child: phone
                ? const SizedBox.shrink()
                : Text(name, style: EmberType.display),
          ),
        ),
        if (_index)
          Text(
            _admin ? l.corpAdminIntro : l.corpDelegateIntro,
            style: EmberType.body.copyWith(color: tone.inkSecondary),
          ),
        if (group != null) _summary(l, group),
      ],
    );
    final body = <Widget>[
      SliverToBoxAdapter(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (phone && !_index)
              TextButton.icon(
                onPressed: () => context.go(corpPath),
                icon: const Icon(Icons.arrow_back),
                label: Text(l.corpBack),
              ),
            if (action == null)
              title
            else if (!phone && MediaQuery.textScalerOf(context).scale(14) <= 18)
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                spacing: EmberSpace.md,
                children: [
                  Expanded(child: title),
                  action,
                ],
              )
            else ...[
              title,
              const SizedBox(height: EmberSpace.md),
              action,
            ],
            if (edit?.kind == EditKind.rename &&
                edit?.stage == EditStage.saved &&
                group != null)
              Semantics(
                liveRegion: true,
                child: Text(l.corpRenamed(group.label)),
              ),
            if (_index)
              if (widget.scope.access.archivedName case final String name)
                Semantics(liveRegion: true, child: Text(l.corpArchived(name))),
            const SizedBox(height: EmberSpace.lg),
          ],
        ),
      ),
      if (_index && list.rows.isNotEmpty) ...[
        _panel(
          context,
          SliverList.builder(
            itemCount: list.rows.length,
            itemBuilder: (_, i) {
              final first = i == _firstNew;
              final row = _row(
                l,
                list.rows[i],
                tone,
                first ? _newRows : null,
                i > 0,
              );
              return first
                  ? Semantics(
                      liveRegion: true,
                      label: l.corpMoreGroups('${list.rows.length - i}'),
                      child: row,
                    )
                  : row;
            },
          ),
        ),
        if (empty)
          SliverPadding(
            padding: const EdgeInsets.only(top: EmberSpace.lg),
            sliver: _panel(
              context,
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(EmberSpace.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: EmberSpace.sm,
                    children: [
                      Text(l.corpNoGroups, style: EmberType.uiHeading),
                      Text(l.corpNoGroupsDetail),
                      create,
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
      if (group == null)
        _progress(
          l,
          list,
          loading: _index ? l.corpLoading : l.corpLoadingGroup,
          failure: list.rows.isNotEmpty
              ? l.corpLoadMoreFailed
              : _index
              ? l.corpLoadFailed
              : l.corpFailedGroup,
          button: _retry,
          retry: ref.read(corpProvider.notifier).groups,
        ),
    ];
    return CorpModal(
      dialog: edit?.dialog == true
          ? CorpEditDialog(edit!)
          : assignment?.dialog == true && group != null
          ? CorpConfirmation(group, assignment!, admin: _admin)
          : null,
      child: SettingsPhoneControls(
        child: LayoutBuilder(
          builder: (_, box) {
            final width = box.maxWidth - side * 2;
            final twoColumns =
                width >= 800 &&
                MediaQuery.textScalerOf(context).scale(14) <= 18;
            return CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: EdgeInsetsDirectional.fromSTEB(
                    side,
                    phone ? 12 : 28,
                    max(side, box.maxWidth - side - maxWidth),
                    48,
                  ),
                  sliver: SliverMainAxisGroup(
                    slivers: [
                      ...body,
                      if (group != null) ..._detail(group, l, twoColumns),
                      if (editable && phone)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.only(top: EmberSpace.lg),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              spacing: EmberSpace.sm,
                              children: buttons,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _summary(AppLocalizations l, AccessGroup group) {
    if (group.isProtected) return Text(l.corpAdminIntroDetail);
    final role = _admin ? _managers(l, group.managerCount!) : l.corpYouManage;
    final members = _members(l, group.memberCount);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          label: '$role, ${members.toLowerCase()}.',
          excludeSemantics: true,
          child: Text(
            '$role · $members',
            style: EmberType.body.copyWith(
              color: EmberColors.of(context).inkSecondary,
            ),
          ),
        ),
        if (!_admin) Text(l.corpAdminDecides),
      ],
    );
  }

  Widget _row(
    AppLocalizations l,
    AccessGroup group,
    EmberColors colors,
    FocusNode? focus,
    bool divider,
  ) {
    final right = !_admin
        ? null
        : group.isProtected
        ? l.corpAll
        : group.grants!.contains(staticDataAdminPermission)
        ? l.accessStaticData
        : l.corpNoRights;
    final count = _members(l, group.memberCount);
    void open() {
      if (ref.read(corpScopeProvider) != widget.scope) return;
      ref
          .read(connectedAccessProvider.notifier)
          .opening(widget.scope.access, group);
      context.go('$corpPath?group=${group.id}');
    }

    final secondary = EmberType.label.copyWith(color: colors.inkTertiary);
    return Semantics(
      link: true,
      label: [
        group.label,
        if (right != null) right.toLowerCase(),
        count.toLowerCase(),
      ].join(', '),
      excludeSemantics: true,
      onTap: open,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: open,
          focusNode: focus,
          child: Container(
            constraints: const BoxConstraints(minHeight: 56),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: divider
                ? BoxDecoration(
                    border: Border(top: BorderSide(color: colors.hairline)),
                  )
                : null,
            child: Row(
              spacing: 14,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(group.label, style: EmberType.control),
                      if (right != null) Text(right, style: secondary),
                    ],
                  ),
                ),
                Text(count, style: secondary),
                Icon(Icons.chevron_right, size: 16, color: colors.inkTertiary),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _detail(AccessGroup group, AppLocalizations l, bool wide) {
    Widget section(GroupRole role) => _Section(
      key: ValueKey(role),
      role: role,
      group: group,
      scope: widget.scope,
      list: widget.view.people[role] ?? const CorpList(loading: true),
    );
    final left = section(
      group.isProtected ? GroupRole.administrator : GroupRole.member,
    );
    if (!_admin) return [left];
    final right = [
      if (group.isProtected) ...[
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Semantics(
              header: true,
              child: Text(l.corpAdminRights, style: EmberType.uiHeading),
            ),
          ),
        ),
        _panel(context, const SliverToBoxAdapter(child: AdministratorRights())),
      ] else ...[
        SliverToBoxAdapter(child: CorpRights(group)),
        const SliverToBoxAdapter(child: SizedBox(height: EmberSpace.xl)),
        section(GroupRole.manager),
      ],
    ];
    if (!wide) {
      return [
        left,
        const SliverToBoxAdapter(child: SizedBox(height: EmberSpace.xl)),
        ...right,
      ];
    }
    return [
      SliverCrossAxisGroup(
        slivers: [
          SliverPadding(
            padding: const EdgeInsetsDirectional.only(end: 10),
            sliver: left,
          ),
          SliverPadding(
            padding: const EdgeInsetsDirectional.only(start: 10),
            sliver: SliverMainAxisGroup(slivers: right),
          ),
        ],
      ),
    ];
  }
}

Widget _panel(BuildContext context, Widget sliver) {
  final colors = EmberColors.of(context);
  return DecoratedSliver(
    decoration: BoxDecoration(
      color: colors.panel,
      borderRadius: BorderRadius.circular(EmberRadius.l),
      border: Border.all(color: colors.hairline),
    ),
    sliver: sliver,
  );
}

Widget _progress(
  AppLocalizations l,
  CorpList<Object> list, {
  required String loading,
  required String failure,
  required VoidCallback retry,
  required FocusNode button,
}) => SliverToBoxAdapter(
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (list.loading)
        Semantics(
          container: true,
          liveRegion: true,
          label: loading,
          child: const SizedBox(height: EmberSpace.sm),
        ),
      if (list.failed && !list.loading)
        AdminNotice(title: failure, alert: true),
      if (list.failed || list.next != null)
        TextButton(
          key: ObjectKey(button),
          focusNode: button,
          onPressed: () {
            button.requestFocus();
            if (!list.loading) retry();
          },
          child: Text(list.failed ? l.adminAccessRetry : l.installShowMore),
        ),
    ],
  ),
);

class _Section extends ConsumerStatefulWidget {
  const _Section({
    required this.scope,
    required this.group,
    required this.list,
    required this.role,
    super.key,
  });
  final CorpScope scope;
  final AccessGroup group;
  final CorpList<GroupPerson> list;
  final GroupRole role;
  @override
  ConsumerState<_Section> createState() => _SectionState();
}

class _SectionState extends ConsumerState<_Section> {
  final _rowFocus = FocusNode();
  String? _focusKey;
  final _heading = FocusNode(skipTraversal: true);
  final _retry = FocusNode();
  final _newRows = FocusNode(skipTraversal: true);
  int? _firstNew;
  bool get _admin => widget.scope.access.allows(accessAdminPermission);
  @override
  void dispose() {
    _rowFocus.dispose();
    _heading.dispose();
    _retry.dispose();
    _newRows.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(_Section old) {
    super.didUpdateWidget(old);
    final before = old.list;
    final after = widget.list;
    if (after.loading || after.failed) return;
    if (before.failed && before.rows.isEmpty ||
        after.shown > before.shown && before.rows.isNotEmpty) {
      _firstNew = before.rows.isEmpty ? null : before.shown;
      final node = _firstNew == null ? _heading : _newRows;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            node.context != null &&
            ref.read(corpScopeProvider) == widget.scope) {
          node.requestFocus();
          Scrollable.ensureVisible(node.context!);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final role = widget.role;
    final list = widget.list;
    final assignment = ref.watch(corpAssignmentProvider);
    final edit = ref.watch(corpEditProvider);
    final locked =
        assignment?.blocksChanges == true || edit?.blocksChanges == true;
    ref.listen(corpAssignmentProvider, (old, next) {
      if (!mounted ||
          old?.role != role ||
          old?.row == null ||
          old!.add ||
          old.stage == AssignmentStage.last) {
        return;
      }
      if (next != null && (next.role != role || next.dialog || next.busy)) {
        return;
      }
      final rows = widget.list.rows;
      final index = rows.indexWhere((p) => p.key == old.row!.key);
      final target = next?.stage == AssignmentStage.removed ? index + 1 : index;
      _focusKey = next?.stage == AssignmentStage.present
          ? next!.row!.key
          : index >= 0 && target < widget.list.shown
          ? rows[target].key
          : null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted ||
            ref.read(corpScopeProvider) != widget.scope ||
            ref.read(corpAssignmentProvider) != next) {
          return;
        }
        final node = _focusKey != null && _rowFocus.context != null
            ? _rowFocus
            : _heading;
        node.requestFocus();
        if (node.context != null) {
          Scrollable.ensureVisible(
            node.context!,
            alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
          );
        }
      });
    });
    final (label, loading, failure) = switch (role) {
      GroupRole.member => (
        l.accessMembers,
        l.corpLoadingMembers,
        l.corpFailedMembers,
      ),
      GroupRole.manager => (
        l.accessManagers,
        l.corpLoadingManagers,
        l.corpFailedManagers,
      ),
      GroupRole.administrator => (
        l.accessAdministrators,
        l.corpLoadingAdministrators,
        l.corpFailedAdministrators,
      ),
    };
    final count = role == GroupRole.manager
        ? widget.group.managerCount!
        : widget.group.memberCount;
    final owner = ref.read(corpProvider.notifier);
    final manager = role == GroupRole.manager;
    // A restart can replace the page that held the only Check button.
    final checkOnRow =
        assignment != null &&
        assignment.role == role &&
        assignment.closed &&
        assignment.uncertain &&
        list.rows.take(list.shown).any((row) => row.key == assignment.row!.key);
    final search = CorpSearch(
      role,
      widget.group,
      admin: _admin,
      checkOnRow: checkOnRow,
    );
    final rows = SliverMainAxisGroup(
      slivers: [
        if (!manager)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 16, 0),
              child: search,
            ),
          ),
        if (list.rows.isNotEmpty)
          SliverList.builder(
            itemCount: list.shown,
            itemBuilder: (_, i) {
              final p = list.rows[i];
              final row = _person(l, p, i, count, locked, assignment);
              return i == _firstNew
                  ? Focus(
                      focusNode: _newRows,
                      child: Semantics(
                        liveRegion: true,
                        label: l.corpMorePeople('${list.shown - i}'),
                        child: row,
                      ),
                    )
                  : row;
            },
          ),
        if (role == GroupRole.administrator)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 16),
              child: Text(
                l.corpKeepSecond,
                style: EmberType.label.copyWith(
                  color: EmberColors.of(context).inkSecondary,
                ),
              ),
            ),
          ),
      ],
    );
    return SliverMainAxisGroup(
      slivers: [
        if (role == GroupRole.administrator && widget.group.activeAdmins == 1)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(bottom: EmberSpace.lg),
              child: AdminNotice.warning(
                title: l.corpOnlyOne,
                detail: l.corpOnlyOneDetail,
              ),
            ),
          ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Focus(
              focusNode: _heading,
              child: Semantics(
                header: true,
                child: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: EmberSpace.sm,
                  children: [
                    Text(label, style: EmberType.uiHeading),
                    if (list.received) Text('$count', style: EmberType.label),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (!manager || list.rows.isNotEmpty) _panel(context, rows),
        if (list.received &&
            list.rows.isEmpty &&
            role != GroupRole.administrator)
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.only(top: manager ? 0 : EmberSpace.md),
              child: Text(manager ? l.corpEmptyManagers : l.corpEmptyMembers),
            ),
          ),
        if (list.shown < list.rows.length)
          SliverToBoxAdapter(
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: () => owner.expand(role),
                child: Text(l.corpShowAll('$count')),
              ),
            ),
          ),
        if (list.shown == list.rows.length || list.failed || list.loading)
          _progress(
            l,
            list,
            loading: loading,
            failure: list.next == null ? failure : l.corpPeopleFailed,
            button: _retry,
            retry: () => owner.people(role),
          ),
        if (manager)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(top: EmberSpace.md),
              child: search,
            ),
          ),
      ],
    );
  }

  Widget _person(
    AppLocalizations l,
    GroupPerson p,
    int index,
    int count,
    bool locked,
    Assignment? assignment,
  ) {
    final closed =
        assignment?.role == widget.role &&
        assignment?.closed == true &&
        assignment?.row?.key == p.key &&
        assignment!.uncertain;
    final actions = ref.read(corpAssignmentProvider.notifier);
    final colors = EmberColors.of(context);
    final detail = personDetail(l, p, _admin);
    final title = p.name ?? (_admin ? l.corpUnknown : l.corpHidden);
    final button = closed
        ? l.corpCheck
        : p.name == null
        ? (_admin ? l.corpRemoveUnknownAccount : l.corpRemoveHidden)
        : l.corpRemoveLabel(
            p.equalNames == null ? title : '$title, ${_spoken(detail)}',
          );
    final description = [
      p.name ?? (_admin ? l.corpUnknownSpoken : l.corpHiddenSpoken),
      if (p.name != null && detail.isNotEmpty) _spoken(detail),
      l.corpPosition('${index + 1}', '$count'),
      if (widget.role == GroupRole.administrator &&
          p.account?.eligible == false)
        l.corpNoSignIn,
      if (p.own) l.accessYou,
      if (closed) l.corpNotResolved,
    ].join(', ');
    final label =
        '$description.${p.name == null && !_admin ? ' ${l.corpHiddenDetail}' : ''}';
    return Container(
      key: ValueKey(p.key),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: widget.role == GroupRole.manager && index == 0
          ? null
          : BoxDecoration(
              border: Border(top: BorderSide(color: colors.hairline)),
            ),
      child: Row(
        spacing: EmberSpace.md,
        children: [
          CorpPortrait(p.portrait),
          Expanded(
            child: Semantics(
              container: true,
              excludeSemantics: true,
              label: label,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: EmberSpace.sm,
                    children: [
                      Text(title, style: EmberType.control),
                      if (p.own)
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: colors.raised,
                            borderRadius: BorderRadius.circular(EmberRadius.m),
                            border: Border.all(color: colors.hairline),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Text(l.accessYou, style: EmberType.label),
                          ),
                        ),
                      if (widget.role == GroupRole.administrator &&
                          p.account?.eligible == false)
                        Text(l.corpNoSignIn),
                    ],
                  ),
                  if (closed) Text(l.corpNotResolved),
                  if (detail.isNotEmpty)
                    Text(
                      detail,
                      style: EmberType.label.copyWith(
                        color: colors.inkSecondary,
                      ),
                    ),
                ],
              ),
            ),
          ),
          TextButton(
            focusNode: _focusKey == p.key ? _rowFocus : null,
            onPressed: closed
                ? (assignment.busy ? null : actions.check)
                : locked
                ? null
                : () => actions.askRemove(widget.role, p),
            child: Semantics(
              excludeSemantics: true,
              label: button,
              child: Text(closed ? l.corpCheck : l.accessRemove),
            ),
          ),
        ],
      ),
    );
  }
}
