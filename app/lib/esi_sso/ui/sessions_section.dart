import 'dart:async';
import 'dart:ui' show SemanticsRole;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../../shell/logic/session_actions.dart';
import '../data/connected_account.dart';
import '../data/session_credential.dart';
import '../logic/account.dart';
import '../logic/sessions.dart';
import '../logic/sign_in.dart';

/// The connected account's live sessions. Only mount on visible Settings.
final class SessionsSection extends ConsumerStatefulWidget {
  /// Uses the device's own clock and time zone, not EVE time.
  const SessionsSection({super.key, this.now = DateTime.now});

  /// Local clock for approximate activity.
  final DateTime Function() now;
  @override
  ConsumerState<SessionsSection> createState() => _SessionsSectionState();
}

final class _SessionsSectionState extends ConsumerState<SessionsSection> {
  final _heading = FocusNode(skipTraversal: true);
  final _area = FocusNode(canRequestFocus: false);
  final _retry = FocusNode();
  final _more = FocusNode();
  final _buttons = <String, FocusNode>{};
  final _notice = OverlayPortalController();
  Timer? _timer;
  String? _result;
  String? _announcement;
  late final SignInReplacement _replacement;

  @override
  void initState() {
    super.initState();
    _replacement = ref.read(listReplacementProvider.notifier);
  }

  @override
  void dispose() {
    _replacement.showingList = false;
    _timer?.cancel();
    _heading.dispose();
    _area.dispose();
    _more.dispose();
    _retry.dispose();
    for (final button in _buttons.values) {
      button.dispose();
    }
    super.dispose();
  }

  void _focus(FocusNode focus) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          focus.context == null ||
          ModalRoute.isCurrentOf(context) == false) {
        return;
      }
      focus.requestFocus();
      unawaited(Scrollable.ensureVisible(focus.context!, alignment: 0.45));
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  void _show(String text) {
    setState(() => _result = text);
    _notice.show();
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 2600), _notice.hide);
  }

  Future<void> _page({bool more = false, String? check}) async {
    final old = ref.read(sessionsProvider);
    final notifier = ref.read(sessionsProvider.notifier);
    final binding = ref.read(connectedAccountBindingProvider);
    final epoch = ref.read(membershipEpochProvider);
    setState(() => _announcement = null);
    if (more) {
      _more.requestFocus();
      await notifier.more();
    } else {
      await notifier.refresh();
    }
    if (!mounted ||
        binding != ref.read(connectedAccountBindingProvider) ||
        epoch != ref.read(membershipEpochProvider)) {
      return;
    }
    final page = ref.read(sessionsProvider);
    if (page is SessionsReady) {
      if (more) {
        if (page.moreFailed) {
          _focus(_more);
          return;
        }
        setState(
          () => _announcement = AppLocalizations.of(context).sessionsAdded,
        );
        final added = page.rows
            .where((e) => !old.rows.any((x) => e.key == x.key))
            .firstOrNull;
        _focusEntry(added?.key);
      } else if (check != null) {
        _afterAction(old.rows, check, page.rows);
      } else {
        _focus(_heading);
      }
    } else if (page is SessionsUnavailable) {
      _focus(_retry);
    }
  }

  void _afterAction(
    List<SessionEntry> before,
    String target,
    List<SessionEntry> rows,
  ) {
    final index = before.indexWhere((e) => e.key == target);
    final remaining = rows.map((e) => e.key).toSet();
    final key = before
        .skip(index)
        .followedBy(before.take(index).toList().reversed)
        .map((e) => e.key)
        .where(remaining.contains)
        .firstOrNull;
    _focusEntry(key);
  }

  void _focusEntry(String? key) {
    if (key == null) {
      _focus(_heading);
      return;
    }
    _focus(_buttons.putIfAbsent(key, FocusNode.new));
  }

  Future<void> _end(SessionEntry row, SessionsReady page) async {
    if (!identical(page, ref.read(sessionsProvider))) return;
    final key = row.key;
    if (row.current) {
      if (ref.read(signOutHereBusyProvider)) return;
      final session = ref.read(connectedAccountSessionProvider);
      if (session != null) {
        ref.read(sessionActionsProvider).signOutSession(session);
      }
      return;
    }
    _buttons[key]?.requestFocus();
    if (page.actions[key] == RowAction.check) {
      await _page(check: key);
      return;
    }
    final result = await ref.read(sessionsProvider.notifier).remove(key);
    if (!mounted || result == null) return;
    final l = AppLocalizations.of(context);
    if (result == SignOutResult.confirmed || result == SignOutResult.absent) {
      _show(
        result == SignOutResult.absent
            ? l.sessionsAlreadyEnded
            : l.sessionsEnded(_name(l, row)),
      );
      _afterAction(page.rows, key, ref.read(sessionsProvider).rows);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(connectedAccountBindingProvider, (_, _) {
      _timer?.cancel();
      if (_notice.isShowing) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _notice.isShowing && _result == null) _notice.hide();
        });
      }
      _announcement = null;
      _result = null;
      if (_area.hasFocus) _focus(_heading);
    });
    final replacement = ref.watch(listReplacementProvider);
    final state = ref.watch(sessionsProvider);
    _replacement.showingList = state is SessionsReady;
    final keys = state.rows.map((r) => r.key).toSet();
    _buttons.removeWhere((k, node) {
      if (keys.contains(k)) return false;
      node.dispose();
      return true;
    });
    if (state is SessionsHidden) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);
    final c = EmberColors.of(context);
    return OverlayPortal(
      controller: _notice,
      overlayChildBuilder: (context) => _result == null
          ? const SizedBox.shrink()
          : SafeArea(
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.all(EmberSpace.lg),
                  child: Material(
                    color: c.raised,
                    elevation: 4,
                    borderRadius: BorderRadius.circular(EmberRadius.l),
                    child: Padding(
                      padding: const EdgeInsets.all(EmberSpace.md),
                      child: Semantics(
                        liveRegion: true,
                        child: Text(
                          _result!,
                          style: EmberType.body.copyWith(color: c.ink),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
      child: Padding(
        key: const ValueKey('sessions'),
        padding: const EdgeInsets.only(top: EmberSpace.xl),
        child: Focus(
          focusNode: _area,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: EmberSpace.sm,
            children: [
              Focus(
                focusNode: _heading,
                child: Semantics(
                  header: true,
                  child: Text(
                    l.sessionsTitle,
                    style: EmberType.uiHeading.copyWith(color: c.ink),
                  ),
                ),
              ),
              if (replacement)
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Semantics(
                      liveRegion: true,
                      child: Text(l.sessionsReplaced),
                    ),
                    TextButton(
                      onPressed: _replacement.dismiss,
                      child: Text(l.gateNoticeDismiss),
                    ),
                  ],
                ),
              if (_announcement case final message?)
                Semantics(
                  liveRegion: true,
                  label: message,
                  child: const SizedBox.shrink(),
                ),
              ...switch (state) {
                SessionsHidden() => const <Widget>[],
                SessionsLoading() => [const _Loading()],
                SessionsUnsupported() => [
                  Text(l.sessionsUnsupported),
                  Text(l.sessionsUpdate),
                ],
                SessionsUnavailable(:final reading) => [
                  _error(l.sessionsFailed),
                  Wrap(
                    children: [
                      TextButton(
                        focusNode: _retry,
                        onPressed: () {
                          if (!reading) unawaited(_page());
                        },
                        child: Text(l.sessionsTry),
                      ),
                    ],
                  ),
                ],
                SessionsReady() => _list(l, c, state),
              },
            ],
          ),
        ),
      ),
    );
  }

  Widget _error(String message) => Semantics(
    liveRegion: true,
    child: Text(
      message,
      style: EmberType.body.copyWith(
        color: Theme.of(context).colorScheme.error,
      ),
    ),
  );

  List<Widget> _list(AppLocalizations l, EmberColors c, SessionsReady page) {
    final alone = page.rows.length == 1 && page.next == null;
    final duplicates = <String, bool>{};
    final browser =
        ref.watch(connectedAccountBindingProvider)?.credential
            is BrowserCookieCredential;
    final busy = ref.watch(signOutHereBusyProvider);
    final now = widget.now();
    final format = DateFormat('d MMM', l.localeName);
    final labels = [for (final entry in page.rows) _name(l, entry)];
    String group(int i) => '${labels[i]}:${page.rows[i].characterName}';
    for (var i = 0; i < page.rows.length; i++) {
      final key = group(i);
      duplicates[key] = duplicates.containsKey(key);
    }
    final help = EmberType.body.copyWith(color: c.inkSecondary);
    return [
      Text(alone ? l.sessionsAlone : l.sessionsHelp, style: help),
      if (duplicates.containsValue(true))
        Text(l.sessionsDuplicates, style: help),
      DecoratedBox(
        decoration: BoxDecoration(
          color: c.panel,
          border: Border.all(color: c.hairline),
          borderRadius: BorderRadius.circular(EmberRadius.l),
        ),
        child: Semantics(
          container: true,
          explicitChildNodes: true,
          role: SemanticsRole.list,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < page.rows.length; i++) ...[
                if (i > 0) Divider(height: 1, color: c.hairline),
                _entry(
                  l,
                  c,
                  page,
                  page.rows[i],
                  labels[i],
                  duplicates[group(i)]!,
                  browser,
                  busy,
                  now,
                  format,
                ),
              ],
              if (page.next != null) ...[
                Divider(height: 1, color: c.hairline),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      TextButton(
                        focusNode: _more,
                        onPressed: () {
                          if (!page.reading) unawaited(_page(more: true));
                        },
                        child: Text(
                          page.moreFailed ? l.sessionsTry : l.sessionsMore,
                        ),
                      ),
                      if (page.moreFailed) _error(l.sessionsMoreFailed),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    ];
  }

  Widget _entry(
    AppLocalizations l,
    EmberColors c,
    SessionsReady page,
    SessionEntry row,
    String name,
    bool duplicate,
    bool browser,
    bool busy,
    DateTime now,
    DateFormat format,
  ) {
    final current = row.current;
    final marker = browser ? l.sessionsBrowser : l.sessionsApp;
    final signer = l.sessionsAs(row.characterName);
    final last = current
        ? l.sessionsUsing
        : _activity(l, row.lastUsedAt, now, format);
    final until = row.expiresAt;
    final ends = until == null
        ? null
        : l.sessionsEnds(
            format.format(ref.watch(sessionLocalTimeProvider)(until)),
          );
    final action = page.actions[row.key];
    final blocked = current && busy;
    final spoken = current
        ? (blocked ? l.sessionsBlocked : l.sessionsHere)
        : [
            l.sessionsEnd(name, row.characterName),
            if (duplicate) last,
          ].join(', ');
    final button = switch (action) {
      RowAction.sending => l.sessionsEnding,
      RowAction.retry => l.sessionsTry,
      RowAction.check => l.sessionsCheck,
      null => l.chipSignOut,
    };
    final error = switch (action) {
      RowAction.retry => l.sessionsRefused,
      RowAction.check => l.sessionsUnconfirmed,
      _ => blocked ? l.sessionsWait : null,
    };
    final secondary = EmberType.body.copyWith(
      fontSize: 12.5,
      color: c.inkTertiary,
    );
    final compact =
        MediaQuery.textScalerOf(context).scale(14) > 17 ||
        MediaQuery.sizeOf(context).width < 600;
    final time = Wrap(
      direction: compact ? Axis.horizontal : Axis.vertical,
      spacing: compact ? 12 : 0,
      crossAxisAlignment: WrapCrossAlignment.end,
      children: [
        Text(last, style: secondary.copyWith(color: c.inkSecondary)),
        if (ends != null) Text(ends, style: secondary),
      ],
    );
    final phone =
        row.system == SessionSystem.android || row.system == SessionSystem.ios;
    return Semantics(
      key: ValueKey(row.key),
      container: true,
      explicitChildNodes: true,
      role: SemanticsRole.listItem,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: compact
                  ? CrossAxisAlignment.start
                  : CrossAxisAlignment.center,
              spacing: 12,
              children: [
                Icon(
                  phone
                      ? Icons.smartphone_outlined
                      : Icons.desktop_windows_outlined,
                  size: 16,
                  color: c.inkSecondary,
                ),
                Expanded(
                  child: Semantics(
                    excludeSemantics: true,
                    label: [
                      name,
                      if (current) marker,
                      signer,
                      last,
                      ?ends,
                    ].join(', '),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              name,
                              style: EmberType.body.copyWith(
                                fontWeight: FontWeight.w500,
                                color: c.ink,
                              ),
                            ),
                            if (current)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  border: Border.all(color: c.hairlineStrong),
                                  color: c.raised,
                                  borderRadius: BorderRadius.circular(
                                    EmberRadius.s,
                                  ),
                                ),
                                child: Text(
                                  marker,
                                  style: EmberType.label.copyWith(
                                    color: c.inkSecondary,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        Text(signer, style: secondary),
                        if (compact) time,
                      ],
                    ),
                  ),
                ),
                if (!compact) ExcludeSemantics(child: time),
                Semantics(
                  label: action == null
                      ? spoken
                      : action == RowAction.sending
                      ? l.sessionsEndingDevice(name)
                      : '$button, $name, $signer',
                  liveRegion: action == RowAction.sending,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: compact ? 124 : 160),
                    child: TextButton(
                      key: ValueKey('end-${row.key}'),
                      focusNode: _buttons.putIfAbsent(row.key, FocusNode.new),
                      style: TextButton.styleFrom(
                        minimumSize: Size(72, compact ? 44 : 32),
                      ),
                      onPressed: blocked
                          ? null
                          : () {
                              if (action != RowAction.sending) {
                                unawaited(_end(row, page));
                              }
                            },
                      child: ExcludeSemantics(child: Text(button)),
                    ),
                  ),
                ),
              ],
            ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(left: 28, top: 4),
                child: blocked ? Text(error, style: secondary) : _error(error),
              ),
          ],
        ),
      ),
    );
  }
}

String _name(AppLocalizations l, SessionEntry row) {
  final family = row.client;
  final system = row.system;
  if (system == SessionSystem.unknown) {
    return family == SessionFamily.unknown
        ? l.sessionsUnknown
        : l.sessionsUnknownSystem(l.sessionsClient(family.name));
  }
  final platform = l.sessionsSystem(system.name);
  return family == SessionFamily.unknown
      ? l.sessionsUnknownClient(platform)
      : l.sessionsDescription(l.sessionsClient(family.name), platform);
}

String _activity(
  AppLocalizations l,
  DateTime? used,
  DateTime now,
  DateFormat format,
) {
  if (used == null) return l.sessionsLastUnknown;
  final local = used.toLocal();
  final elapsed = now.difference(local);
  if (elapsed.inMinutes < 1) return l.sessionsRecent;
  if (elapsed.inHours < 1) return l.sessionsMinutes(elapsed.inMinutes);
  if (DateUtils.isSameDay(now, local)) return l.sessionsHours(elapsed.inHours);
  if (DateUtils.isSameDay(DateTime(now.year, now.month, now.day - 1), local)) {
    return l.sessionsYesterday;
  }
  return l.sessionsDate(format.format(local));
}

class _Loading extends StatefulWidget {
  const _Loading();
  @override
  State<_Loading> createState() => _LoadingState();
}

class _LoadingState extends State<_Loading> {
  late final Timer _timer;
  bool _slow = false;
  @override
  void initState() {
    super.initState();
    _timer = Timer(
      const Duration(seconds: 1),
      () => setState(() => _slow = true),
    );
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    liveRegion: _slow,
    label: _slow ? AppLocalizations.of(context).sessionsLoading : null,
    child: Container(
      height: 66,
      decoration: BoxDecoration(
        color: EmberColors.of(context).panel,
        borderRadius: BorderRadius.circular(EmberRadius.l),
      ),
    ),
  );
}
