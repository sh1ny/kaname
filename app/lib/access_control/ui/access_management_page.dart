import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kaname_client/kaname_client.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../../settings/ui/settings_section.dart';
import '../data/access_client.dart';
import '../logic/access_visibility.dart';
import '../logic/connected_access.dart';

/// The connected Settings route for group and assignment management.
final class AccessManagementPage extends ConsumerWidget {
  /// Opens a fresh access check before showing any assignments.
  const AccessManagementPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final current = ref.watch(connectedAccessProvider);
    final client = ref.watch(connectedAccessClientProvider);
    final visible =
        ref.watch(connectedAccessVisibilityProvider) == accessManagementPath;
    return LayoutBuilder(
      builder: (context, constraints) {
        final side = constraints.maxWidth < 600
            ? EmberSpace.lg
            : EmberSpace.xxl;
        return CustomScrollView(
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(side, 44, side, EmberSpace.xxl),
              sliver: SliverConstrainedCrossAxis(
                maxExtent: 640,
                sliver: SliverList.list(
                  children: [
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton.icon(
                        onPressed: () {
                          if (context.canPop()) {
                            context.pop();
                          } else {
                            context.go('/settings');
                          }
                        },
                        icon: const Icon(Icons.arrow_back),
                        label: Text(l10n.accessBackToSettings),
                      ),
                    ),
                    Semantics(
                      header: true,
                      child: Text(
                        l10n.pageAccessManagement,
                        style: EmberType.headline.copyWith(
                          color: EmberColors.of(context).ink,
                        ),
                      ),
                    ),
                    const SizedBox(height: EmberSpace.lg),
                    if (client != null)
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: TextButton(
                          onPressed: () => ref
                              .read(connectedAccessProvider.notifier)
                              .refresh(),
                          child: Text(l10n.accessRefresh),
                        ),
                      ),
                    const SizedBox(height: EmberSpace.md),
                    if (!visible)
                      _notice(l10n.accessChecking)
                    else
                      switch (current) {
                        AccessDisconnected() => Text(l10n.accessNoSession),
                        AccessLoading() => _notice(l10n.accessChecking),
                        AccessUnavailable(:final afterWrite) => Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (afterWrite != null)
                              _notice(_status(l10n, afterWrite)),
                            _notice(l10n.accessUnavailable),
                          ],
                        ),
                        AccessReady(:final summary)
                            when summary.managesGroups && client != null =>
                          _Groups(
                            key: ObjectKey(current),
                            snapshot: current,
                            client: client,
                          ),
                        AccessReady(:final afterWrite) => Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (afterWrite != null)
                              _notice(_status(l10n, afterWrite)),
                            Text(l10n.accessNoGroups),
                          ],
                        ),
                      },
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Groups extends ConsumerStatefulWidget {
  const _Groups({required this.snapshot, required this.client, super.key});
  final AccessReady snapshot;
  final AccessClient client;

  @override
  ConsumerState<_Groups> createState() => _GroupsState();
}

class _GroupsState extends ConsumerState<_Groups> {
  AccessGroupPage? _groups;
  AccessGroup? _selected;
  AccessAssignmentPage? _assignments;
  AccessAssignmentKind _kind = AccessAssignmentKind.member;
  AccessStatus? _actionResult;
  bool _busy = false;
  bool _laterGroups = false;

  bool get _admin => widget.snapshot.allows(accessAdminPermission);
  bool get _current =>
      mounted && identical(ref.read(connectedAccessProvider), widget.snapshot);

  @override
  void initState() {
    super.initState();
    unawaited(_open());
  }

  AccessGroup? _listedGroup(String id) =>
      _groups?.groups.where((group) => group.id == id).firstOrNull;

  Future<void> _open() async {
    await _list();
    if (!_current) return;
    final review = widget.snapshot.assignmentReview;
    if (review == null ||
        !_admin &&
            (review.group.isProtected ||
                review.kind == AccessAssignmentKind.manager)) {
      return;
    }
    // The target may be beyond the first group page. Its assignment read is
    // scoped by the server; display no old assignments or editing defaults.
    await _assignmentsFor(
      _listedGroup(review.group.id) ?? review.group,
      review.kind,
      restore: true,
    );
  }

  Future<void> _list([String? after]) async {
    setState(() {
      _busy = true;
      _actionResult = null;
    });
    try {
      final page = await widget.client.groups(after);
      if (!_current || _refused(page.status)) return;
      setState(() {
        if (_retryablePage(page.status) && _groups?.status == AccessStatus.ok) {
          _actionResult = page.status;
        } else {
          _groups = page;
          if (page.status == AccessStatus.ok) _laterGroups = after != null;
        }
      });
    } on Object {
      if (_current) setState(() => _actionResult = AccessStatus.unavailable);
    } finally {
      if (_current) setState(() => _busy = false);
    }
  }

  Future<void> _assignmentsFor(
    AccessGroup group,
    AccessAssignmentKind kind, {
    String? after,
    bool restore = false,
  }) async {
    final samePageScope = _selected?.id == group.id && _kind == kind;
    setState(() {
      _busy = true;
      if (!restore) {
        _selected = group;
        _kind = kind;
      }
      if (!samePageScope) {
        _assignments = null;
      }
      _actionResult = null;
    });
    try {
      final page = await widget.client.assignments(group.id, kind, after);
      if (!_current || _refused(page.status)) return;
      setState(() {
        if (restore) {
          if (page.status != AccessStatus.ok) {
            _actionResult = page.status;
            return;
          }
          _selected = group;
          _kind = kind;
        }
        if (_retryablePage(page.status) &&
            _assignments?.status == AccessStatus.ok) {
          _actionResult = page.status;
        } else {
          _assignments =
              after != null &&
                  page.status == AccessStatus.ok &&
                  _assignments != null
              ? page.copyWith(
                  accountIds: {
                    ..._assignments!.accountIds,
                    ...page.accountIds,
                  }.toList(),
                )
              : page;
        }
      });
    } on Object {
      if (_current) setState(() => _actionResult = AccessStatus.unavailable);
    } finally {
      if (_current) setState(() => _busy = false);
    }
  }

  bool _retryablePage(AccessStatus status) =>
      status == AccessStatus.busy || status == AccessStatus.unavailable;

  bool _refused(AccessStatus status) {
    if (status != AccessStatus.denied) return false;
    ref.read(connectedAccessProvider.notifier).refuse(widget.snapshot);
    return true;
  }

  Future<void> _write(
    Future<AccessMutation> Function() send, {
    AccessAssignmentReview? assignment,
  }) async {
    if (!_current || _busy) return;
    setState(() {
      _busy = true;
      _actionResult = null;
    });
    final status = await ref
        .read(connectedAccessProvider.notifier)
        .write(widget.snapshot, send, assignment: assignment);
    if (!_current) return;
    setState(() {
      _busy = false;
      _actionResult = status;
    });
  }

  Future<void> _assign(
    AccessGroup group,
    AccessAssignmentKind kind,
    String id,
    bool present, {
    int? removedAt,
  }) => _write(
    () => widget.client.assign(group, kind, id, present),
    assignment: (group: group, kind: kind, removedAt: removedAt),
  );

  Widget _dialog(Widget Function(BuildContext) child) {
    final snapshot = widget.snapshot;
    return Consumer(
      builder: (context, ref, _) {
        if (identical(ref.watch(connectedAccessProvider), snapshot)) {
          return child(context);
        }
        final l10n = AppLocalizations.of(context);
        return AlertDialog(
          title: Text(l10n.accessUnavailable),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(l10n.sdAdminCancel),
            ),
          ],
        );
      },
    );
  }

  Future<void> _edit([AccessGroup? group]) async {
    final available = widget.snapshot.summary.ordinaryCapabilities;
    final editor = _dialog(
      (_) => _GroupEditor(group: group, available: available),
    );
    final result = await showDialog<({String label, List<String> grants})>(
      context: context,
      builder: (_) => editor,
    );
    if (result != null) {
      await _write(
        () => widget.client.save(group?.id, result.label, result.grants),
      );
    }
  }

  Future<void> _archive(AccessGroup group) async {
    final l10n = AppLocalizations.of(context);
    if (await _confirm(
      l10n.accessArchive,
      l10n.accessArchiveWarning(group.label),
    )) {
      await _write(() => widget.client.archive(group.id));
    }
  }

  Future<void> _remove(
    AccessGroup group,
    AccessAssignmentKind kind,
    String id,
    bool matched,
    int index,
  ) async {
    final l = AppLocalizations.of(context);
    final name = group.isProtected ? l.accessAdministrators : group.label;
    final members = _assignments;
    final ok = await _confirm(
      matched ? l.accessRemoveMatched : l.accessRemoveUnmatched,
      matched
          ? '${l.accessMatches}\n\n${l.accessLoss(name)}'
          : '${l.accessWarning}\n\n${l.accessMistake}',
      title: l.accessRemoveWarning(name),
    );
    if (ok &&
        _current &&
        _kind == kind &&
        _selected?.id == group.id &&
        identical(_assignments, members)) {
      await _assign(group, kind, id, false, removedAt: index);
    }
  }

  Future<bool> _confirm(String action, String warning, {String? title}) async {
    final l10n = AppLocalizations.of(context);
    final dialog = _dialog(
      (context) => AlertDialog(
        title: Text(title ?? action),
        content: Text(warning),
        actions: [
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.sdAdminCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    );
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => dialog,
    );
    return confirmed == true;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final selection = _selected;
    final definition = selection == null ? null : _listedGroup(selection.id);
    final groups = _groups;
    final assignments = _assignments;
    final result = _actionResult ?? widget.snapshot.afterWrite;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (result != null) ...[
          if (widget.snapshot.assignmentReview case final review?
              when result == AccessStatus.ok && review.removedAt != null)
            _notice(
              l10n.accessRemoved(
                review.group.isProtected
                    ? l10n.accessAdministrators
                    : review.group.label,
              ),
            )
          else
            _notice(_status(l10n, result)),
          const SizedBox(height: EmberSpace.md),
        ],
        if (_busy) _notice(l10n.accessChecking),
        if (selection == null)
          SettingsSection(
            title: l10n.accessGroups,
            children: [
              if (_admin)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: FilledButton(
                    onPressed: _busy ? null : () => _edit(),
                    child: Text(l10n.accessCreate),
                  ),
                ),
              if (groups != null && groups.status != AccessStatus.ok)
                _notice(_status(l10n, groups.status))
              else if (groups != null) ...[
                if (groups.groups.isEmpty)
                  Text(
                    _laterGroups
                        ? l10n.accessEmptyGroupPage
                        : l10n.accessNoGroups,
                  )
                else
                  Material(
                    type: MaterialType.transparency,
                    child: Column(
                      children: [
                        for (final group in groups.groups)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            enabled: !_busy,
                            title: Text(
                              group.isProtected
                                  ? l10n.accessAdministrators
                                  : group.label,
                            ),
                            subtitle: switch (group.grants) {
                              final grants?
                                  when !group.isProtected &&
                                      _admin &&
                                      grants.isNotEmpty =>
                                Text(
                                  grants
                                      .map((id) => _permission(l10n, id))
                                      .join(', '),
                                ),
                              _ => null,
                            },
                            trailing: const Icon(Icons.chevron_right),
                            onTap: _busy
                                ? null
                                : () => _assignmentsFor(
                                    group,
                                    AccessAssignmentKind.member,
                                  ),
                          ),
                      ],
                    ),
                  ),
                if (groups.next case final after?)
                  _more(l10n, _busy ? null : () => _list(after)),
                if (_laterGroups)
                  _pageButton(
                    l10n.accessFirstPage,
                    _busy ? null : () => _list(),
                  ),
              ],
            ],
          )
        else
          SettingsSection(
            title: selection.isProtected
                ? l10n.accessAdministrators
                : selection.label,
            children: [
              Wrap(
                spacing: EmberSpace.sm,
                runSpacing: EmberSpace.xs,
                children: [
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => setState(() {
                            _selected = null;
                            _actionResult = null;
                          }),
                    child: Text(l10n.accessBackToGroups),
                  ),
                  if (_admin &&
                      definition != null &&
                      !definition.isProtected) ...[
                    TextButton(
                      onPressed: _busy ? null : () => _edit(definition),
                      child: Text(l10n.accessEdit),
                    ),
                    TextButton(
                      onPressed: _busy ? null : () => _archive(definition),
                      child: Text(l10n.accessArchive),
                    ),
                  ],
                ],
              ),
              if (_admin && !selection.isProtected)
                Wrap(
                  spacing: EmberSpace.sm,
                  children: [
                    for (final kind in AccessAssignmentKind.values)
                      ChoiceChip(
                        label: Text(_kindName(l10n, kind)),
                        selected: kind == _kind,
                        onSelected: _busy
                            ? null
                            : (selected) {
                                if (selected && kind != _kind) {
                                  unawaited(_assignmentsFor(selection, kind));
                                }
                              },
                      ),
                  ],
                ),
              if (selection.isProtected) Text(l10n.accessKeepSecondAdmin),
              if (assignments case final page?)
                if (page.status != AccessStatus.ok)
                  _notice(_status(l10n, page.status))
                else ...[
                  _AssignmentEditor(
                    key: ValueKey((selection.id, _kind)),
                    page: page,
                    self: widget.snapshot.summary.accountId!,
                    busy: _busy,
                    heading: _kindName(l10n, _kind),
                    afterRemoval:
                        widget.snapshot.afterWrite == AccessStatus.ok &&
                            widget.snapshot.assignmentReview?.group.id ==
                                selection.id &&
                            widget.snapshot.assignmentReview?.kind == _kind
                        ? widget.snapshot.assignmentReview?.removedAt
                        : null,
                    more: () =>
                        _assignmentsFor(selection, _kind, after: page.next),
                    remove: (id, matched, index) =>
                        _remove(selection, _kind, id, matched, index),
                    label: selection.isProtected
                        ? l10n.accessAppoint
                        : switch (_kind) {
                            AccessAssignmentKind.member => l10n.accessAddMember,
                            AccessAssignmentKind.manager =>
                              l10n.accessAddManager,
                          },
                    add: (id) => _assign(selection, _kind, id, true),
                  ),
                ],
            ],
          ),
      ],
    );
  }
}

// C4: names are not available. Only a local match can identify a row.
class _AssignmentEditor extends StatefulWidget {
  const _AssignmentEditor({
    required this.label,
    required this.page,
    required this.self,
    required this.busy,
    required this.add,
    required this.remove,
    required this.more,
    required this.heading,
    required this.afterRemoval,
    super.key,
  });
  final String heading;
  final String label;
  final AccessAssignmentPage page;
  final String self;
  final bool busy;
  final ValueChanged<String> add;
  final Future<void> Function(String id, bool matched, int index) remove;
  final VoidCallback more;
  final int? afterRemoval;
  @override
  State<_AssignmentEditor> createState() => _AssignmentEditorState();
}

// Even on phones which briefly reveal the last password digit, the text
// controller, selection overlay and accessibility tree only receive bullets.
final class _AccountMask extends TextInputFormatter {
  _AccountMask(this.onEdit);
  final VoidCallback onEdit;
  String _digits = '';
  String? get account {
    final value = _digits.trim();
    if (!RegExp(r'^[1-9][0-9]{0,18}$').hasMatch(value) ||
        value.length == 19 && value.compareTo('9223372036854775807') > 0) {
      return null;
    }
    return value;
  }

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final input = newValue.text;
    var from = 0, to = 0;
    while (from < input.length && input[from] == '•') {
      from++;
    }
    while (to < input.length - from && input[input.length - to - 1] == '•') {
      to++;
    }
    // Deleting in a run of identical bullets has no visible common boundary.
    // Use the resulting caret for that operation, not the end of the run.
    if (from == input.length && input.length < _digits.length) {
      from = newValue.selection.extentOffset.clamp(0, input.length);
      to = input.length - from;
    }
    final inserted = input.substring(from, input.length - to);
    onEdit();
    if (input.length > 19 ||
        from + to > _digits.length ||
        inserted.contains('•')) {
      _digits = '';
      return TextEditingValue.empty;
    }
    _digits =
        _digits.substring(0, from) +
        inserted +
        _digits.substring(_digits.length - to);
    return newValue.copyWith(
      text: '•' * input.length,
      composing: TextRange.empty,
    );
  }
}

class _AssignmentEditorState extends State<_AssignmentEditor> {
  final _form = GlobalKey<FormState>();
  late final _mask = _AccountMask(_clear);
  final _id = TextEditingController();
  final _field = FocusNode();
  final _heading = FocusNode(skipTraversal: true);
  final _buttons = <String, FocusNode>{};
  String? _match;
  String? _removing;
  bool _miss = false;
  @override
  void initState() {
    super.initState();
    final index = widget.afterRemoval;
    if (index != null) {
      final ids = widget.page.accountIds;
      _focus(index < ids.length ? ids[index] : null);
    }
  }

  void _focus(String? id) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final node = _buttons[id] ?? _heading;
      node.requestFocus();
      if (node.context case final target?) Scrollable.ensureVisible(target);
    });
  }

  @override
  void dispose() {
    for (final node in _buttons.values) {
      node.dispose();
    }
    _heading.dispose();
    _field.dispose();
    _id.dispose();
    super.dispose();
  }

  void _clear() {
    if (_miss || _match != null) {
      setState(() {
        _match = null;
        _miss = false;
      });
    }
  }

  void _submit({bool find = false}) {
    if (widget.busy || !(_form.currentState?.validate() ?? false)) return;
    final id = _mask.account!;
    if (!find) {
      widget.add(id);
      return;
    }
    setState(() {
      _miss = !widget.page.accountIds.contains(id);
      _match = _miss ? null : id;
    });
    if (_miss) {
      _field.requestFocus();
      _id.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _id.text.length,
      );
    } else {
      _focus(id);
    }
  }

  Future<void> _remove(String id, int index) async {
    setState(() => _removing = id);
    await widget.remove(id, _match == id, index);
    if (!mounted) return;
    setState(() => _removing = null);
    _focus(id);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final ids = widget.page.accountIds;
    final rows = _match == null
        ? ids
        : [_match!, ...ids.where((id) => id != _match)];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: EmberSpace.sm,
      children: [
        Form(
          key: _form,
          child: TextFormField(
            controller: _id,
            focusNode: _field,
            keyboardType: TextInputType.number,
            enableSuggestions: false,
            autocorrect: false,
            obscureText: true,
            autofillHints: null,
            inputFormatters: [_mask],
            decoration: InputDecoration(labelText: l.accessAccountId),
            enabled: !widget.busy,
            validator: (_) =>
                _mask.account == null ? l.accessInvalidAccountId : null,
            onFieldSubmitted: (_) => _submit(),
          ),
        ),
        Text(l.accessIdHint),
        Wrap(
          spacing: EmberSpace.sm,
          runSpacing: EmberSpace.xs,
          children: [
            FilledButton(
              onPressed: widget.busy ? null : _submit,
              child: Text(widget.label),
            ),
            OutlinedButton(
              onPressed: widget.busy ? null : () => _submit(find: true),
              child: Text(l.accessFind),
            ),
          ],
        ),
        if (_miss) _notice(l.accessMiss),
        Focus(
          focusNode: _heading,
          child: Semantics(
            header: true,
            child: Text(rows.isEmpty ? l.accessNoAssignments : widget.heading),
          ),
        ),
        Material(
          type: MaterialType.transparency,
          child: Column(
            children: [
              for (final (index, id) in rows.indexed)
                ListTile(
                  key: ObjectKey(_buttons[id] ??= FocusNode()),
                  contentPadding: EdgeInsets.zero,
                  title: Semantics(
                    excludeSemantics: true,
                    label: l.accessPosition(
                      id == widget.self
                          ? l.accessYou
                          : '${l.accessAnonymous}, ${l.accessAnonymousHint}',
                      '${index + 1}',
                      '${rows.length}',
                    ),
                    child: Text(
                      id == widget.self ? l.accessYou : l.accessAnonymous,
                    ),
                  ),
                  subtitle: _match == id
                      ? Semantics(
                          liveRegion: true,
                          excludeSemantics: true,
                          label: l.accessMatchSpoken,
                          child: Text(l.accessMatched),
                        )
                      : id == widget.self
                      ? null
                      : ExcludeSemantics(child: Text(l.accessAnonymousHint)),
                  trailing: TextButton(
                    focusNode: _buttons[id],
                    onPressed: widget.busy ? null : () => _remove(id, index),
                    child: Text(
                      widget.busy && _removing == id
                          ? l.accessRemoving
                          : l.accessRemove,
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (widget.page.next != null)
          Align(
            alignment: AlignmentDirectional.topStart,
            child: TextButton(
              onPressed: widget.busy ? null : widget.more,
              child: Text(l.sessionsMore),
            ),
          ),
      ],
    );
  }
}

class _GroupEditor extends StatefulWidget {
  const _GroupEditor({required this.group, required this.available});
  final AccessGroup? group;
  final List<String> available;

  @override
  State<_GroupEditor> createState() => _GroupEditorState();
}

class _GroupEditorState extends State<_GroupEditor> {
  late final _name = TextEditingController(text: widget.group?.label);
  late final _grants = {...?widget.group?.grants};
  final _form = GlobalKey<FormState>();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(widget.group == null ? l10n.accessCreate : l10n.accessEdit),
      scrollable: true,
      content: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _name,
              autofocus: true,
              maxLength: 80,
              decoration: InputDecoration(labelText: l10n.accessGroupName),
              validator: (text) =>
                  (text ?? '').trim().isEmpty ? l10n.accessRequiredName : null,
            ),
            for (final id in widget.available)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(_permission(l10n, id)),
                value: _grants.contains(id),
                onChanged: (enabled) => setState(() {
                  if (enabled == true) {
                    _grants.add(id);
                  } else {
                    _grants.remove(id);
                  }
                }),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.sdAdminCancel),
        ),
        FilledButton(
          onPressed: () {
            if (_form.currentState?.validate() ?? false) {
              Navigator.pop(context, (
                label: _name.text.trim(),
                grants: _grants.toList(),
              ));
            }
          },
          child: Text(l10n.accessSave),
        ),
      ],
    );
  }
}

Widget _notice(String text) => Semantics(liveRegion: true, child: Text(text));
Widget _more(AppLocalizations l10n, VoidCallback? action) =>
    _pageButton(l10n.accessNextPage, action);
Widget _pageButton(String label, VoidCallback? action) => Align(
  alignment: AlignmentDirectional.centerStart,
  child: TextButton(onPressed: action, child: Text(label)),
);
String _kindName(AppLocalizations l10n, AccessAssignmentKind kind) =>
    switch (kind) {
      AccessAssignmentKind.member => l10n.accessMembers,
      AccessAssignmentKind.manager => l10n.accessManagers,
    };
String _permission(AppLocalizations l10n, String id) => switch (id) {
  staticDataAdminPermission => l10n.accessStaticData,
  _ => id,
};
String _status(AppLocalizations l10n, AccessStatus status) => switch (status) {
  AccessStatus.ok => l10n.accessSaved,
  AccessStatus.denied => l10n.accessNoGroups,
  AccessStatus.unavailable => l10n.accessUnavailable,
  AccessStatus.busy => l10n.accessBusy,
  AccessStatus.invalid => l10n.accessInvalid,
  AccessStatus.notFound => l10n.accessNotFound,
  AccessStatus.lastAdministrator => l10n.accessLastAdmin,
  AccessStatus.notConfirmed => l10n.accessUnconfirmed,
};
