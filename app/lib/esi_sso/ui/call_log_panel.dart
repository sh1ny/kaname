import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:kaname_client/kaname_client.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../admin/admin_paths.dart';
import '../../admin/ui/admin_notice.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../server/logic/server_status.dart';
import '../../settings/logic/section_requests.dart';
import '../../settings/settings_sections.dart';
import '../../settings/ui/settings_screen.dart';
import '../data/account_picture.dart';
import '../logic/account.dart';
import '../logic/call_log.dart';
import '../logic/member_roster.dart';
import '../logic/route_totals.dart';
import '../logic/session_platform.dart';
import 'account_picture.dart';
import 'character_monogram.dart';

/// The viewer's last seven days of requests, with no view of server totals.
final class OwnRequestsPage extends StatelessWidget {
  const OwnRequestsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SettingsScreen(
      title: l10n.settingsOwnRequests,
      description: l10n.ownRequestsIntro,
      maxWidth: 840,
      action: const OwnRequestsRefresh(),
      children: const [CallLogPanel()],
    );
  }
}

/// Refreshes private history only when the viewer can request a new page.
final class OwnRequestsRefresh extends ConsumerWidget {
  const OwnRequestsRefresh({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      switch (ref.watch(callLogProvider)) {
        CallLogIdle() || CallLogOwn() => OutlinedButton(
          onPressed: ref.read(callLogProvider.notifier).own,
          child: Text(AppLocalizations.of(context).requestRefresh),
        ),
        _ => const SizedBox.shrink(),
      };
}

/// Displays only private receipts for the current viewer and visit.
final class CallLogPanel extends ConsumerStatefulWidget {
  const CallLogPanel({super.key});

  @override
  ConsumerState<CallLogPanel> createState() => _CallLogPanelState();
}

final class _CallLogPanelState extends ConsumerState<CallLogPanel> {
  final _firstOlder = GlobalKey();
  final _olderFocus = FocusNode(
    debugLabel: 'first older receipt',
    skipTraversal: true,
  );
  final _retryFocus = FocusNode(debugLabel: 'retry private history');
  int? _firstOlderIndex;
  bool _retrying = false;

  @override
  void dispose() {
    _olderFocus.dispose();
    _retryFocus.dispose();
    super.dispose();
  }

  void _changed(CallLogState? before, CallLogState next) {
    if (_retrying) {
      if (next is CallLogFailed) {
        _retrying = false;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && identical(ref.read(callLogProvider), next)) {
            _retryFocus.requestFocus();
          }
        });
      } else if (next is CallLogOwn) {
        _retrying = false;
        if (before is CallLogLoading && before.previous == null) {
          ref
              .read(settingsSectionRequestProvider.notifier)
              .requestFor(ownRequestsPath);
        }
      } else if (next is CallLogHidden || next is CallLogIdle) {
        _retrying = false;
      }
    }
    if (before case CallLogLoading(previous: CallLogOwn(:final page))
        when next is CallLogOwn && next.page.rows.length > page.rows.length) {
      _firstOlderIndex = page.rows.length;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !identical(ref.read(callLogProvider), next)) return;
        if (_firstOlder.currentContext case final row?) {
          Scrollable.ensureVisible(row);
          _olderFocus.requestFocus();
        }
      });
    } else if (next is CallLogHidden ||
        next is CallLogLoading && next.previous == null) {
      _firstOlderIndex = null;
    }
  }

  void _retry({bool older = false}) {
    _retrying = true;
    unawaited(ref.read(callLogProvider.notifier).own(older: older));
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(callLogProvider, _changed);
    final state = ref.watch(callLogProvider);
    final page = switch (state) {
      CallLogOwn(:final page) => page,
      CallLogLoading(previous: CallLogOwn(:final page)) ||
      CallLogFailed(previous: CallLogOwn(:final page)) => page,
      _ => null,
    };
    final l10n = AppLocalizations.of(context);
    final actions = ref.read(callLogProvider.notifier);
    if (page == null) {
      return switch (state) {
        CallLogLoading() => _RequestProgress(
          label: l10n.ownRequestsLoading,
          delayAnnouncement: true,
        ),
        CallLogFailed(:final busy) => _ReadError(
          message: busy ? l10n.requestBusy : l10n.ownRequestsFailed,
          retry: _retry,
          focus: _retryFocus,
        ),
        _ => const SizedBox.shrink(),
      };
    }
    if (page.rows.isEmpty) {
      return AdminNotice(
        title: l10n.ownRequestsEmpty,
        detail: l10n.ownRequestsEmptyDetail,
      );
    }
    final names = ref.watch(loadedRosterNamesProvider);
    final signedIn = ref.watch(connectedAccountSessionProvider)?.pilot;
    final copy = _RequestCopy(l10n, ref.read(serverCheckClockProvider)());
    final colors = EmberColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: EmberSpace.md,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 600;
            return _RequestTable(
              children: [
                if (wide)
                  _TableLine(
                    flex: const [2, 3, 3, 3],
                    children: [
                      _Caption(l10n.ownRequestsWhen),
                      _Caption(l10n.ownRequestsCharacter),
                      _Caption(l10n.ownRequestsPurpose),
                      _Caption(l10n.ownRequestsResult),
                    ],
                  ),
                for (var index = 0; index < page.rows.length; index++)
                  _receipt(
                    context,
                    page.rows[index],
                    names,
                    signedIn?.characterId,
                    signedIn?.name,
                    copy,
                    wide,
                    index,
                  ),
              ],
            );
          },
        ),
        if (page.rows.any((row) => row.outcome == 'notSent'))
          Text(
            l10n.ownRequestsNotSentNote,
            style: EmberType.body.copyWith(color: colors.inkSecondary),
          ),
        switch (state) {
          CallLogLoading() => _RequestProgress(
            label: l10n.ownRequestsLoading,
            delayAnnouncement: true,
          ),
          CallLogFailed(:final busy) => _ReadError(
            message: busy ? l10n.requestBusy : l10n.ownRequestsOlderFailed,
            retry: () => _retry(older: true),
            focus: _retryFocus,
          ),
          _ when page.next != null => Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton(
              onPressed: () => actions.own(older: true),
              child: Text(l10n.ownRequestsOlder),
            ),
          ),
          _ => Text(
            l10n.ownRequestsEnd,
            style: EmberType.body.copyWith(color: colors.inkSecondary),
          ),
        },
      ],
    );
  }

  Widget _receipt(
    BuildContext context,
    EsiCallLogReceipt row,
    Map<String, String> names,
    String? signingId,
    String? signingName,
    _RequestCopy copy,
    bool wide,
    int index,
  ) {
    final l10n = copy.l10n;
    final colors = EmberColors.of(context);
    final available =
        names[row.characterId] ??
        (row.characterId == signingId ? signingName : null);
    final name = available ?? l10n.ownRequestsUnnamed;
    final when = copy.time(row.recordedAt);
    final purpose = _operation(l10n, row.operation, own: true);
    final (label, detail) = switch (row.outcome) {
      'success' => (l10n.ownRequestsAnswered, null),
      'notSent' => (l10n.ownRequestsNotSent, null),
      'error' => (
        l10n.ownRequestsError,
        switch (row.status) {
          final code? => l10n.ownRequestsStatus(code),
          null => l10n.ownRequestsNoAnswer,
        },
      ),
      _ => (l10n.ownRequestsUnknownResult, null),
    };
    final (ink, background, icon) = switch (row.outcome) {
      'success' => (colors.ok, colors.raised, Icons.check),
      'error' => (colors.errInk, colors.errBg, Icons.warning_amber_outlined),
      _ => (colors.inkSecondary, colors.raised, null),
    };
    final avatar = SizedBox.square(
      dimension: 28,
      child: ClipOval(
        child: available == null
            ? ColoredBox(
                color: colors.raised,
                child: Icon(
                  Icons.person_outline,
                  size: 18,
                  color: colors.inkSecondary,
                ),
              )
            : AccountImage(
                picture: AccountPicture.portrait,
                id: int.tryParse(row.characterId),
                size: 28,
                fallback: CharacterMonogram(available, size: 28),
              ),
      ),
    );
    final result = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: EmberSpace.xs,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(EmberRadius.s),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: EmberSpace.xs,
              vertical: 2,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: EmberSpace.xs,
              children: [
                if (icon != null) Icon(icon, size: 13, color: ink),
                Flexible(
                  child: Text(
                    label,
                    style: EmberType.label.copyWith(color: ink),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (detail != null) _Caption(detail),
      ],
    );
    final item = Semantics(
      container: true,
      excludeSemantics: true,
      label: l10n.ownRequestsSpoken(
        when,
        name,
        purpose,
        detail == null ? label : '$label, $detail',
      ),
      child: wide
          ? _TableLine(
              flex: const [2, 3, 3, 3],
              children: [
                _Caption(when),
                Row(
                  spacing: EmberSpace.xs,
                  children: [
                    avatar,
                    Expanded(child: Text(name)),
                  ],
                ),
                Text(purpose),
                result,
              ],
            )
          : Padding(
              padding: const EdgeInsets.all(EmberSpace.sm),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: EmberSpace.sm,
                children: [
                  avatar,
                  Expanded(
                    flex: 4,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(purpose, style: EmberType.uiHeading),
                        _Caption(name),
                        _Caption(when),
                      ],
                    ),
                  ),
                  Flexible(flex: 3, child: result),
                ],
              ),
            ),
    );
    if (_firstOlderIndex != index) return item;
    return Focus(
      key: _firstOlder,
      focusNode: _olderFocus,
      child: ListenableBuilder(
        listenable: _olderFocus,
        builder: (context, child) => DecoratedBox(
          decoration: ShapeDecoration(
            shape: EmberFocusBorder(
              focus: colors.focus,
              radius: EmberRadius.s,
              ring: _olderFocus.hasFocus ? 1 : 0,
            ),
          ),
          child: child,
        ),
        child: item,
      ),
    );
  }
}

/// Admin's released EVE route counts, without account data or date controls.
final class RouteTotalsPage extends ConsumerStatefulWidget {
  const RouteTotalsPage({super.key});

  @override
  ConsumerState<RouteTotalsPage> createState() => _RouteTotalsPageState();
}

final class _RouteTotalsPageState extends ConsumerState<RouteTotalsPage> {
  final _retryFocus = FocusNode(debugLabel: 'retry released totals');
  bool _retrying = false;

  @override
  void dispose() {
    _retryFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(routeTotalsProvider, (_, next) {
      if (!_retrying || next is RouteTotalsLoading) return;
      _retrying = false;
      if (next is RouteTotalsFailed) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && identical(ref.read(routeTotalsProvider), next)) {
            _retryFocus.requestFocus();
          }
        });
      } else if (next is RouteTotalsReady) {
        ref
            .read(settingsSectionRequestProvider.notifier)
            .requestFor(routeTotalsPath);
      }
    });
    final l10n = AppLocalizations.of(context);
    final body = switch (ref.watch(routeTotalsProvider)) {
      RouteTotalsHidden() => const SizedBox.shrink(),
      RouteTotalsLoading() => _RequestProgress(
        label: l10n.requestTotalsLoading,
      ),
      RouteTotalsReady(:final rows) when rows.isEmpty => AdminNotice(
        title: l10n.requestTotalsEmpty,
        detail: l10n.requestTotalsEmptyDetail,
      ),
      RouteTotalsReady(:final rows) => _TotalsTable(rows),
      RouteTotalsFailed(:final busy) => _ReadError(
        message: busy ? l10n.requestBusy : l10n.requestTotalsFailed,
        focus: _retryFocus,
        retry: () {
          _retrying = true;
          unawaited(ref.read(routeTotalsProvider.notifier).retry());
        },
      ),
    };
    return SettingsScreen(
      title: l10n.requestTotalsTitle,
      description: l10n.requestTotalsIntro,
      maxWidth: 840,
      children: [body],
    );
  }
}

final class _TotalsTable extends StatelessWidget {
  const _TotalsTable(this.rows);
  final List<EsiRouteCount> rows;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final number = NumberFormat.decimalPattern(l10n.localeName);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: EmberSpace.md,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 520;
            return _RequestTable(
              children: [
                if (wide)
                  _TableLine(
                    flex: const [4, 1, 1],
                    children: [
                      _Caption(l10n.requestTotalsType),
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: _Caption(l10n.requestTotalsRequests),
                      ),
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: _Caption(l10n.ownRequestsError),
                      ),
                    ],
                  ),
                for (final row in rows) _total(row, l10n, number, wide),
              ],
            );
          },
        ),
        _Caption(l10n.requestTotalsExplanation),
      ],
    );
  }

  Widget _total(
    EsiRouteCount row,
    AppLocalizations l10n,
    NumberFormat number,
    bool wide,
  ) {
    final name = _operation(l10n, row.operation, own: false);
    final label = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(name, style: EmberType.uiHeading),
        if (name != row.operation) _Caption(row.operation),
      ],
    );
    final requests = l10n.requestTotalsCount(row.total);
    final failed = row.errors == 0
        ? l10n.requestTotalsNoneFailed
        : l10n.requestTotalsErrors(number.format(row.errors));
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: l10n.requestTotalsSpoken(name, requests, failed),
      hint: name == row.operation ? null : row.operation,
      child: wide
          ? _TableLine(
              flex: const [4, 1, 1],
              children: [
                label,
                Align(
                  alignment: AlignmentDirectional.topEnd,
                  child: Text(number.format(row.total)),
                ),
                Align(
                  alignment: AlignmentDirectional.topEnd,
                  child: Text(number.format(row.errors)),
                ),
              ],
            )
          : _TableLine(
              flex: const [5, 2],
              children: [
                label,
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [Text(requests), _Caption(failed)],
                ),
              ],
            ),
    );
  }
}

final class _RequestCopy {
  _RequestCopy(this.l10n, this.now);
  final AppLocalizations l10n;
  final DateTime now;
  late final _clock = DateFormat.Hm(l10n.localeName);
  late final _day = DateFormat('d MMM', l10n.localeName);

  String time(DateTime recorded) {
    final today = now.toLocal();
    final local = recorded.toLocal();
    final time = _clock.format(local);
    bool on(DateTime day) =>
        (day.year, day.month, day.day) == (local.year, local.month, local.day);
    if (on(today)) return l10n.requestToday(time);
    if (on(DateTime(today.year, today.month, today.day - 1))) {
      return l10n.requestYesterday(time);
    }
    return l10n.requestOnDate(_day.format(local), time);
  }
}

String _operation(AppLocalizations l10n, String id, {required bool own}) =>
    switch (id) {
      'GetCharactersCharacterIdSkills' =>
        own ? l10n.ownRequestsSkills : l10n.requestTotalsSkills,
      'PostCharactersAffiliation' => l10n.requestAffiliation,
      'GetCorporationsCorporationId' => l10n.requestCorporation,
      'GetAlliancesAllianceId' => l10n.requestAlliance,
      _ => id,
    };

final class _RequestTable extends StatelessWidget {
  const _RequestTable({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = EmberColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.panel,
        border: Border.all(color: colors.hairline),
        borderRadius: BorderRadius.circular(EmberRadius.m),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var index = 0; index < children.length; index++) ...[
            if (index != 0) Divider(height: 1, color: colors.hairline),
            children[index],
          ],
        ],
      ),
    );
  }
}

final class _TableLine extends StatelessWidget {
  const _TableLine({required this.flex, required this.children});
  final List<int> flex;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(EmberSpace.sm),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: EmberSpace.sm,
      children: [
        for (var index = 0; index < children.length; index++)
          Expanded(flex: flex[index], child: children[index]),
      ],
    ),
  );
}

final class _Caption extends StatelessWidget {
  const _Caption(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: EmberType.label.copyWith(
      color: EmberColors.of(context).inkSecondary,
    ),
  );
}

final class _ReadError extends StatelessWidget {
  const _ReadError({
    required this.message,
    required this.retry,
    required this.focus,
  });
  final String message;
  final VoidCallback retry;
  final FocusNode focus;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: EmberSpace.sm,
    children: [
      AdminNotice(title: message, alert: true),
      OutlinedButton(
        focusNode: focus,
        onPressed: retry,
        child: Text(AppLocalizations.of(context).requestTryAgain),
      ),
    ],
  );
}

final class _RequestProgress extends ConsumerStatefulWidget {
  const _RequestProgress({required this.label, this.delayAnnouncement = false});
  final String label;
  final bool delayAnnouncement;

  @override
  ConsumerState<_RequestProgress> createState() => _RequestProgressState();
}

final class _RequestProgressState extends ConsumerState<_RequestProgress> {
  Timer? _timer;
  late bool _announce;

  @override
  void initState() {
    super.initState();
    _announce = !widget.delayAnnouncement;
    if (!_announce) {
      _timer = ref.read(accountTimersProvider)(const Duration(seconds: 1), () {
        if (mounted) setState(() => _announce = true);
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: _announce ? widget.label : null,
    liveRegion: _announce,
    excludeSemantics: true,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: EmberColors.of(context).raised,
        borderRadius: BorderRadius.circular(EmberRadius.s),
      ),
      child: const SizedBox(height: 10, width: double.infinity),
    ),
  );
}
