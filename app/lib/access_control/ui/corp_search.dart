import 'dart:math' show max;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaname_client/kaname_client.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../../settings/ui/settings_screen.dart';
import '../logic/corp_edit.dart';
import '../logic/corp_lookup.dart';
import '../logic/corp_people.dart';
import 'corp_lists.dart';
import 'corp_portrait.dart';

String matchDetail(AppLocalizations l, GroupMatch item, {bool spoken = false}) {
  if (item.state == null) return '';
  final standing = corpStanding(l, item.state!);
  final relationship = switch ((item.isMain, item.main)) {
    (true, _) => spoken ? l.corpMain.toLowerCase() : l.corpMain,
    (_, final String name) => spoken ? l.corpAltSpoken(name) : l.corpAlt(name),
    _ => null,
  };
  return [
    ?relationship,
    spoken ? standing.toLowerCase() : standing,
    if (item.equalNames != null)
      l.corpDuplicate('${item.position}', '${item.equalNames}'),
  ].join(spoken ? ', ' : ' · ');
}

/// The field is independent of its list's loading, failure and paging state.
final class CorpSearch extends ConsumerStatefulWidget {
  const CorpSearch(
    this.role,
    this.group, {
    required this.admin,
    required this.checkOnRow,
    super.key,
  });
  final bool checkOnRow;
  final GroupRole role;
  final AccessGroup group;
  final bool admin;
  @override
  ConsumerState<CorpSearch> createState() => _SearchState();
}

class _SearchState extends ConsumerState<CorpSearch> {
  final _text = TextEditingController();
  final _field = FocusNode(),
      _open = FocusNode(),
      _find = FocusNode(),
      _first = FocusNode(),
      _action = FocusNode();
  final _overlay = OverlayPortalController();
  GroupRole get role => widget.role;
  bool get _manager => role == GroupRole.manager;
  CorpLookup get lookup => ref.read(corpLookupProvider.notifier);
  CorpAssignments get actions => ref.read(corpAssignmentProvider.notifier);
  @override
  void initState() {
    super.initState();
    // Changing column count rebuilds the field, not the protected lookup.
    final active = ref.read(corpLookupProvider);
    if (active != null && active.role == role) _text.text = active.text;
  }

  @override
  void dispose() {
    for (final f in [_field, _open, _find, _first, _action]) {
      f.dispose();
    }
    _text.dispose();
    super.dispose();
  }

  void _focus(FocusNode node) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // A desktop result attaches on the overlay's following layout.
      if (node == _first && ref.read(corpLookupProvider)?.role != role) return;
      node.requestFocus();
    });
  }

  void _dismissResult() {
    if (ref.read(corpAssignmentProvider)?.undo != true) actions.dismiss();
  }

  void _type(String text) {
    _dismissResult();
    lookup.typed(role, text);
  }

  void _reset() {
    if (ref.read(corpAssignmentProvider)?.busy == true) return;
    if (ref.read(corpLookupProvider)?.role == role) lookup.clear();
    _text.clear();
    _focus(_manager ? _open : _field);
  }

  void _submit() {
    _dismissResult();
    if (ref.read(corpLookupProvider)?.role != role) {
      lookup.typed(role, _text.text);
    }
    _focus(_find);
    lookup.find();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final admin = widget.admin;
    final search = ref.watch(corpLookupProvider);
    final active = search?.role == role ? search : null;
    final current = ref.watch(corpAssignmentProvider);
    final action = current?.role == role ? current : null;
    final edit = ref.watch(corpEditProvider);
    final locked =
        current?.blocksChanges == true || edit?.blocksChanges == true;
    final prompt = switch (role) {
      GroupRole.member => l.corpAddMember,
      GroupRole.manager => l.corpAddManager,
      GroupRole.administrator => l.corpAddAdministrator,
    };
    final hint = admin ? l.corpAdminHint : l.corpManagerHint;
    ref.listen(corpLookupProvider, (old, next) {
      if (old?.role == role && next?.role != role) _text.clear();
      if (next != null && next.role == role && _text.text != next.text) {
        _text.text = next.text;
      }
      if (next?.role != role || admin) return;
      switch (next!.stage) {
        case LookupStage.short || LookupStage.ambiguous:
          _focus(_field);
        case LookupStage.ready:
          _focus(next.rows.firstOrNull?.assigned == false ? _first : _field);
        default:
          break;
      }
    });
    ref.listen(corpAssignmentProvider, (before, next) {
      if (before?.role == role &&
          next == null &&
          (before?.add == true || before?.stage == AssignmentStage.last)) {
        _focus(_field);
      }
      if (next?.dialog == true) return;
      if (next?.role != role || next == null || before?.stage == next.stage) {
        return;
      }
      switch (next.stage) {
        case AssignmentStage.added:
          _text.clear();
          _focus(_field);
        case AssignmentStage.failed ||
            AssignmentStage.moved ||
            AssignmentStage.uncertain ||
            AssignmentStage.absent:
          _focus(_action);
        default:
          break;
      }
    });
    final managerClosed = _manager && active == null;
    final panel =
        active != null &&
        action?.dialog != true &&
        active.stage != LookupStage.typing &&
        (action == null ||
            action.stage == AssignmentStage.sending ||
            action.stage == AssignmentStage.added ||
            !action.add);
    final floating = panel && !SettingsPhoneControls.active(context);
    if (floating != _overlay.isShowing) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (floating) {
          _overlay.show();
        } else {
          _overlay.hide();
        }
      });
    }
    final field = TextField(
      controller: _text,
      focusNode: _field,
      readOnly: locked,
      textInputAction: TextInputAction.search,
      enableSuggestions: false,
      autocorrect: false,
      enableIMEPersonalizedLearning: false,
      decoration: const InputDecoration(isDense: true),
      onChanged: _type,
      onSubmitted: admin || locked ? null : (_) => _submit(),
    );
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: EmberSpace.sm,
      children: [
        if (managerClosed)
          OutlinedButton.icon(
            icon: const Icon(Icons.add, size: 16),
            focusNode: _open,
            onPressed: locked
                ? null
                : () {
                    _type('');
                    _focus(_field);
                  },
            label: Text(prompt),
          )
        else ...[
          ExcludeSemantics(child: Text(prompt, style: EmberType.control)),
          Row(
            children: [
              Expanded(
                child: CallbackShortcuts(
                  bindings: {
                    if (panel &&
                        admin &&
                        active.rows.any((row) => !row.assigned))
                      const SingleActivator(LogicalKeyboardKey.tab):
                          _first.requestFocus,
                  },
                  child: Semantics(label: prompt, child: field),
                ),
              ),
              if (!admin)
                TextButton(
                  focusNode: _find,
                  onPressed: locked ? null : _submit,
                  child: Text(
                    active?.stage == LookupStage.finding
                        ? l.corpFinding
                        : l.corpFind,
                  ),
                ),
              if (_manager)
                TextButton(
                  onPressed: action?.busy == true ? null : _reset,
                  child: Text(l.corpCancel),
                ),
            ],
          ),
          if (panel && !floating)
            _choices(context, _results(l, active, action, locked)),
          Text(
            hint,
            style: EmberType.label.copyWith(
              color: EmberColors.of(context).inkSecondary,
            ),
          ),
        ],
        if (action != null &&
            !action.dialog &&
            (!action.busy || action.stage == AssignmentStage.checking) &&
            !widget.checkOnRow)
          _notice(l, action, edit?.blocksChanges == true),
        if (managerClosed && widget.group.managerCount! > 0)
          Text(
            l.corpManagerHelp,
            style: EmberType.label.copyWith(
              color: EmberColors.of(context).inkSecondary,
            ),
          ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: EmberSpace.md),
      child: CallbackShortcuts(
        bindings: {const SingleActivator(LogicalKeyboardKey.escape): _reset},
        child: OverlayPortal.overlayChildLayoutBuilder(
          controller: _overlay,
          overlayChildBuilder: (context, info) {
            if (!floating) return const SizedBox.shrink();
            final offset = MatrixUtils.transformPoint(
              info.childPaintTransform,
              Offset.zero,
            );
            final bottom = offset.dy + info.childSize.height;
            if (bottom < 0 || offset.dy > info.overlaySize.height) {
              return const SizedBox.shrink();
            }
            final below = info.overlaySize.height - bottom;
            final up = below < 200 && offset.dy > below;
            return Positioned(
              left: offset.dx,
              top: up ? null : bottom,
              bottom: up ? info.overlaySize.height - offset.dy : null,
              width: info.childSize.width,
              child: TextFieldTapRegion(
                child: _choices(
                  context,
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: max(0, up ? offset.dy : below),
                    ),
                    child: SingleChildScrollView(
                      primary: false,
                      child: _results(l, active, action, locked),
                    ),
                  ),
                ),
              ),
            );
          },
          child: content,
        ),
      ),
    );
  }

  Widget _choices(BuildContext context, Widget child) => Material(
    color: EmberColors.of(context).raised,
    elevation: 6,
    borderRadius: BorderRadius.circular(EmberRadius.l),
    clipBehavior: Clip.antiAlias,
    child: child,
  );

  Widget _results(
    AppLocalizations l,
    Lookup search,
    Assignment? action,
    bool locked,
  ) {
    final admin = widget.admin;
    final rows = search.rows;
    final shared = <String, String>{
      for (final hit in rows)
        if (hit.equalNames != null) hit.name.toLowerCase(): hit.name,
    };
    final announcement = !admin && rows.isNotEmpty
        ? l.corpExact(rows.first.name)
        : [
            if (search.more)
              l.corpMoreShown('${rows.length}')
            else if (rows.length == 1)
              l.corpOneFound
            else
              l.corpFound('${rows.length}'),
            if (shared.isNotEmpty) l.corpSameSpoken,
          ].join(' ');
    final first = rows.where((m) => !m.assigned).firstOrNull;
    return Padding(
      padding: const EdgeInsets.all(EmberSpace.md),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: EmberSpace.sm,
        children: switch (search.stage) {
          LookupStage.typing => const [],
          LookupStage.short => [_live(admin ? l.corpShort : l.corpFullName)],
          LookupStage.finding => [if (admin) _live(l.corpSearching)],
          LookupStage.failed || LookupStage.limited => [
            _live(
              search.stage == LookupStage.failed
                  ? l.corpSearchFailed
                  : l.corpLimit,
            ),
            if (search.stage == LookupStage.limited) Text(l.corpWait),
            TextButton(
              onPressed: () {
                _focus(admin ? _field : _find);
                lookup.find();
              },
              child: Text(l.requestTryAgain),
            ),
          ],
          LookupStage.ambiguous => [
            _live(l.corpAmbiguous(search.query)),
            Text(l.corpAmbiguousDetail),
          ],
          LookupStage.ready when rows.isEmpty => [
            _live(
              admin
                  ? l.corpNoResult(search.query)
                  : l.corpNoExact(search.query),
            ),
            Text(admin ? l.corpNoResultDetail : l.corpNoExactDetail),
          ],
          LookupStage.ready => [
            Semantics(
              liveRegion: true,
              container: true,
              label: announcement,
              child: const SizedBox.shrink(),
            ),
            for (final hit in rows)
              _row(
                l,
                hit,
                first == hit,
                action?.match == hit && action!.busy,
                locked,
              ),
            for (final name in shared.values) Text(l.corpSame(name)),
            if (search.more) Text(l.corpNarrow),
          ],
        },
      ),
    );
  }

  Widget _row(
    AppLocalizations l,
    GroupMatch hit,
    bool first,
    bool busy,
    bool locked,
  ) {
    final detail = matchDetail(l, hit);
    final spoken = matchDetail(l, hit, spoken: true);
    final assigned = switch (role) {
      GroupRole.member => l.corpAssigned,
      GroupRole.manager => l.corpManages,
      GroupRole.administrator => l.corpIsAdmin,
    };
    final label = [
      hit.name,
      if (spoken.isNotEmpty) spoken,
      if (hit.assigned) assigned.toLowerCase(),
    ].join(', ');
    return Row(
      spacing: EmberSpace.sm,
      children: [
        CorpPortrait(hit.portrait),
        Expanded(
          child: Semantics(
            container: true,
            label: label,
            excludeSemantics: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(hit.name, style: EmberType.control),
                if (detail.isNotEmpty) Text(detail),
                if (hit.assigned) Text(assigned),
              ],
            ),
          ),
        ),
        if (!hit.assigned)
          OutlinedButton(
            focusNode: first ? _first : null,
            onPressed: locked ? null : () => actions.add(role, hit),
            child: Semantics(
              excludeSemantics: true,
              label: busy
                  ? l.corpAddingWho(hit.name)
                  : l.corpAddWho(hit.equalNames == null ? hit.name : label),
              liveRegion: busy,
              child: Text(busy ? l.corpAdding : l.corpAdd),
            ),
          ),
      ],
    );
  }

  Widget _live(String text) =>
      Semantics(liveRegion: true, container: true, child: Text(text));
  Widget _notice(AppLocalizations l, Assignment change, bool editPending) {
    final name =
        change.match?.name ??
        change.row?.name ??
        change.removedName ??
        (widget.admin ? l.corpThisAccountUpper : l.corpThisMemberUpper);
    final group = widget.group.label;
    Widget button(String text, VoidCallback? run) => TextButton(
      focusNode: _action,
      onPressed: editPending ? null : run,
      child: Text(text),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: switch (change.stage) {
        AssignmentStage.added => [
          _live(switch (role) {
            GroupRole.member => l.corpAdded(name, group),
            GroupRole.manager => l.corpNowManages(name, group),
            GroupRole.administrator => l.corpNowAdmin(name),
          }),
          if (change.undo) button(l.corpUndo, () => actions.undo(change)),
        ],
        AssignmentStage.moved => [
          _live(l.corpMoved),
          Text(l.corpMovedDetail(name)),
          button(widget.admin ? l.corpSearchAgain : l.corpFindAgain, () {
            actions.dismiss();
            lookup.find(restart: Lookup(role, name));
            _focus(_field);
          }),
        ],
        AssignmentStage.failed => [
          _live(change.add ? l.corpNotAdded(name) : l.corpRemoveFailed(name)),
          Text(change.add ? l.corpCouldNot : l.corpStill(group)),
          button(l.requestTryAgain, actions.retry),
        ],
        AssignmentStage.uncertain || AssignmentStage.checking => [
          _live(
            change.add ? l.corpAddUnknown(name) : l.corpRemoveUnknown(name),
          ),
          if (!change.add) Text(l.corpMayStill(group)),
          button(l.corpCheck, change.busy ? null : actions.check),
        ],
        AssignmentStage.absent => [
          _live(l.corpAbsent(name, group)),
          button(l.corpAdd, actions.retry),
        ],
        AssignmentStage.present => [_live(l.corpPresent(name, group))],
        AssignmentStage.removed => [
          _live(
            role == GroupRole.manager
                ? l.corpNoLonger(name, group)
                : l.corpRemoved(name, group),
          ),
        ],
        AssignmentStage.asking ||
        AssignmentStage.ineligible ||
        AssignmentStage.last ||
        AssignmentStage.sending => const [],
      },
    );
  }
}
