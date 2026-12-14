import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:kaname_client/kaname_client.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../access_control/logic/connected_access.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../server/logic/server_status.dart';
import '../../settings/settings_sections.dart';
import '../../settings/ui/settings_screen.dart';
import '../../shell/logic/area_visibility.dart';
import '../../static_data/data/rpc_call.dart';
import '../../static_data/logic/server_static_data_status_notifier.dart'
    show staticDataIsStuck;
import '../admin_paths.dart';
import '../logic/install_health.dart';
import 'admin_notice.dart';
import 'admin_read_button.dart';

/// The install's observed status, without starting an update or a sweep.
final class InstallHealthPage extends ConsumerWidget {
  /// Opens a new check for the current authorized visit.
  const InstallHealthPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final snapshot = ref.watch(installHealthProvider);
    final grants = ref.watch(shellCapabilitiesProvider);
    final staticGrant = grants?.contains(staticDataAdminPermission) ?? false;
    final copy = _HealthCopy(l10n, ref.read(serverCheckClockProvider)());
    final report = switch (snapshot.connection) {
      Connected(:final report) => report,
      _ => null,
    };
    final pendingDependencies =
        snapshot.checking && snapshot.connection == null;
    final database = copy.dependency(
      report?.postgres,
      pendingDependencies,
      database: true,
    );
    final cache = copy.dependency(
      report?.redis,
      pendingDependencies,
      database: false,
    );
    final gameData = copy.gameData(snapshot.staticData, snapshot.checking);
    final sweep = copy.sweep(snapshot.sweep, snapshot.checking);
    final problems = [
      database,
      cache,
      gameData,
      sweep,
    ].where((tile) => tile.problem).length;
    final time = switch (snapshot.connection) {
      Connected(:final report, :final checkedAt) => l10n.installVersionChecked(
        report.version,
        copy.age(checkedAt),
      ),
      Unreachable(:final attemptedAt?) => l10n.installLastTried(
        copy.age(attemptedAt),
      ),
      _ => l10n.installNoAnswerYet,
    };
    final noAnswer =
        snapshot.connection is Unreachable &&
        !snapshot.checking &&
        snapshot.staticData is! RpcAnswered &&
        snapshot.sweep is! RpcAnswered;
    return SettingsScreen(
      title: l10n.installHealthTitle,
      description: time,
      maxWidth: 840,
      action: AdminReadButton(
        primary: noAnswer,
        onPressed: snapshot.checking
            ? null
            : ref.read(installHealthProvider.notifier).check,
        label: snapshot.checking ? l10n.serverChecking : l10n.installCheckNow,
      ),
      children: [
        Semantics(
          liveRegion: true,
          label: snapshot.checking
              ? l10n.settingsCheckingSpoken
              : problems == 0
              ? l10n.installCheckedAllFine
              : l10n.installCheckedProblems(problems),
          child: const SizedBox(height: 1),
        ),
        if (noAnswer)
          AdminNotice(
            title: l10n.installNoAnswer,
            detail: l10n.installNoAnswerDetail,
            alert: true,
          ),
        LayoutBuilder(
          builder: (context, constraints) {
            final singleColumn = constraints.maxWidth < 560;
            final width = singleColumn
                ? constraints.maxWidth
                : (constraints.maxWidth - EmberSpace.md) / 2;
            return Wrap(
              spacing: EmberSpace.md,
              runSpacing: EmberSpace.md,
              children: [
                SizedBox(
                  width: width,
                  child: _HealthTile(
                    title: l10n.installDatabase,
                    tile: database,
                  ),
                ),
                SizedBox(
                  width: width,
                  child: _HealthTile(title: l10n.installCache, tile: cache),
                ),
                SizedBox(
                  width: width,
                  child: _HealthTile(
                    title: l10n.sdTitle,
                    tile: gameData,
                    foot: switch ((staticGrant, snapshot.staticData)) {
                      (true, RpcAnswered()) => OutlinedButton(
                        onPressed: () => context.go(adminStaticDataPath),
                        child: Text(l10n.installStaticOpen),
                      ),
                      (false, RpcAnswered()) when gameData.problem => Text(
                        l10n.installAskStaticAdmin,
                      ),
                      _ => null,
                    },
                  ),
                ),
                SizedBox(
                  width: width,
                  child: _HealthTile(
                    title: l10n.installSweepTitle,
                    tile: sweep,
                  ),
                ),
              ],
            );
          },
        ),
        if (grants?.contains(esiRouteTotalsPermission) == true)
          ListTile(
            shape: RoundedRectangleBorder(
              side: BorderSide(color: EmberColors.of(context).hairline),
              borderRadius: BorderRadius.circular(EmberRadius.m),
            ),
            tileColor: EmberColors.of(context).panel,
            title: Text(l10n.requestTotalsTitle),
            subtitle: Text(l10n.installRequestTotalsIntro),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.go(routeTotalsPath),
          ),
      ],
    );
  }
}

enum _Tone { plain, good, warning, error }

typedef _TileCopy = ({
  String tag,
  String? detail,
  _Tone tone,
  bool problem,
  String? extra,
});

final class _HealthTile extends StatelessWidget {
  const _HealthTile({required this.title, required this.tile, this.foot});

  final String title;
  final _TileCopy tile;
  final Widget? foot;

  @override
  Widget build(BuildContext context) {
    final colors = EmberColors.of(context);
    final (ink, background, line) = switch (tile.tone) {
      _Tone.plain => (colors.inkSecondary, colors.raised, colors.hairline),
      _Tone.good => (colors.ok, colors.panel, colors.hairlineStrong),
      _Tone.warning => (colors.warnInk, colors.warnBg, colors.warnLine),
      _Tone.error => (colors.errInk, colors.errBg, colors.errLine),
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.panel,
        border: Border.all(color: colors.hairline),
        borderRadius: BorderRadius.circular(EmberRadius.l),
      ),
      child: Padding(
        padding: const EdgeInsets.all(EmberSpace.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: EmberSpace.sm,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              spacing: EmberSpace.sm,
              children: [
                Flexible(
                  child: Semantics(
                    header: true,
                    child: Text(title, style: EmberType.uiHeading),
                  ),
                ),
                Flexible(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: background,
                      border: Border.all(color: line),
                      borderRadius: BorderRadius.circular(EmberRadius.m),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: EmberSpace.sm,
                        vertical: EmberSpace.xs,
                      ),
                      child: Text(
                        tile.tag,
                        style: EmberType.body.copyWith(color: ink),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (tile.detail case final detail?)
              Text(
                detail,
                style: EmberType.body.copyWith(color: colors.inkSecondary),
              )
            else
              FractionallySizedBox(
                widthFactor: .7,
                child: ColoredBox(
                  color: colors.raised,
                  child: const SizedBox(height: 12),
                ),
              ),
            if (tile.extra case final extra?)
              Text(
                extra,
                style: EmberType.body.copyWith(color: colors.inkSecondary),
              ),
            ?foot,
          ],
        ),
      ),
    );
  }
}

final class _HealthCopy {
  const _HealthCopy(this.l10n, this.now);
  final AppLocalizations l10n;
  final DateTime now;

  String age(DateTime value) {
    final minutes = now.difference(value).inMinutes;
    return minutes < 60
        ? l10n.installTimeAgo(minutes < 0 ? 0 : minutes)
        : absolute(value);
  }

  String absolute(DateTime value) {
    final local = value.toLocal();
    final today = now.toLocal();
    if (today.year == local.year &&
        today.month == local.month &&
        today.day == local.day) {
      return l10n.installTodayAt(DateFormat.Hm(l10n.localeName).format(local));
    }
    return DateFormat.yMMMd(l10n.localeName).add_Hm().format(local);
  }

  _TileCopy _tile(
    String tag,
    String? detail,
    _Tone tone, {
    bool problem = false,
    String? extra,
  }) => (tag: tag, detail: detail, tone: tone, problem: problem, extra: extra);

  _TileCopy _unknown(bool pending) => pending
      ? _tile(l10n.settingsCheckingSpoken, null, _Tone.plain)
      : _tile(
          l10n.installNotKnown,
          l10n.installTileMissing,
          _Tone.plain,
          problem: true,
        );

  _TileCopy dependency(
    DependencyStatus? status,
    bool pending, {
    required bool database,
  }) => switch (status) {
    DependencyStatus.up => _tile(
      l10n.serverDependencyUp,
      database ? l10n.installDatabaseUp : l10n.installCacheUp,
      _Tone.good,
    ),
    DependencyStatus.down => _tile(
      l10n.serverDependencyDown,
      database ? l10n.installDatabaseDown : l10n.installCacheDown,
      _Tone.error,
      problem: true,
    ),
    _ => _unknown(pending),
  };

  _TileCopy gameData(RpcResult<StaticDataStatus>? read, bool checking) {
    if (read is! RpcAnswered<StaticDataStatus>) {
      return _unknown(checking && read == null);
    }
    final value = read.value;
    if (staticDataIsStuck(value)) {
      return _tile(
        l10n.installRestartNeeded,
        l10n.installStaticStuck,
        _Tone.error,
        problem: true,
      );
    }
    final active = value.activeBuild;
    if (active == null) {
      return _tile(
        l10n.installNotImported,
        l10n.installNotImportedDetail,
        _Tone.warning,
        problem: true,
      );
    }
    if (_latestUpdateFailure(value) case final failedAt?) {
      return _tile(
        l10n.installLastUpdateFailed,
        l10n.installLastUpdateFailedDetail(active, absolute(failedAt)),
        _Tone.warning,
        problem: true,
      );
    }
    if (value.stagedBuild case final waiting?
        when waiting > active && !value.autoUpdate) {
      return _tile(
        l10n.installNewerWaiting,
        l10n.installNewerWaitingDetail(active, waiting),
        _Tone.plain,
        problem: true,
      );
    }
    return _tile(
      value.latestCheck?.latestBuild == active
          ? l10n.sdUpToDate
          : l10n.sdActive,
      value.autoUpdate
          ? l10n.installBuildAutoOn(active)
          : l10n.installBuildAutoOff(active),
      _Tone.good,
    );
  }

  DateTime? _latestUpdateFailure(StaticDataStatus value) {
    final check = value.latestCheck;
    final imported = value.latestImport;
    final switched = value.latestSwitch;
    final events = [
      if (check != null)
        (check.checkedAt, check.outcome == SdeCheckOutcome.failed),
      if (imported != null)
        (
          imported.finishedAt ?? imported.startedAt,
          imported.outcome == SdeImportOutcome.failed,
        ),
      if (switched != null)
        (switched.at, switched.outcome == SdeSwitchOutcome.failed),
    ];
    if (events.isEmpty) return null;
    final (time, failed) = events.reduce(
      (first, second) => first.$1.isAfter(second.$1) ? first : second,
    );
    return failed ? time : null;
  }

  _TileCopy sweep(RpcResult<AffiliationSweepReport>? read, bool checking) =>
      switch (read) {
        RpcAnswered(
          value: AffiliationSweepReport(
            status: AccessStatus.ok,
            phase: AffiliationSweepPhase.disabled,
          ),
        ) =>
          _tile(
            l10n.installSweepDisabled,
            l10n.installSweepDisabledDetail,
            _Tone.warning,
            problem: true,
            extra: l10n.installSweepNeeds,
          ),
        RpcAnswered(
          value: AffiliationSweepReport(
            status: AccessStatus.ok,
            phase: AffiliationSweepPhase.notYetRun,
          ),
        ) =>
          _tile(
            l10n.installSweepNotRun,
            l10n.installSweepNotRunDetail,
            _Tone.plain,
          ),
        RpcAnswered(
          value: AffiliationSweepReport(
            status: AccessStatus.ok,
            phase: AffiliationSweepPhase.running,
            :final startedAt?,
          ),
        ) =>
          _tile(
            l10n.installSweepRunning,
            l10n.installSweepRunningDetail(age(startedAt)),
            _Tone.plain,
          ),
        RpcAnswered(
          value: AffiliationSweepReport(
            status: AccessStatus.ok,
            phase: AffiliationSweepPhase.completed,
            :final finishedAt?,
          ),
        ) =>
          _tile(
            l10n.installSweepFinished,
            l10n.installSweepFinishedDetail(age(finishedAt)),
            _Tone.good,
          ),
        RpcAnswered(
          value: AffiliationSweepReport(
            status: AccessStatus.ok,
            phase: AffiliationSweepPhase.completedWithIssues,
            :final finishedAt?,
          ),
        ) =>
          _tile(
            l10n.installSweepSkipped,
            l10n.installSweepSkippedDetail(age(finishedAt)),
            _Tone.warning,
            problem: true,
          ),
        RpcAnswered(
          value: AffiliationSweepReport(
            status: AccessStatus.ok,
            phase: AffiliationSweepPhase.failed ||
                AffiliationSweepPhase.interrupted,
            :final finishedAt?,
          ),
        ) =>
          _tile(
            l10n.installSweepFailed,
            l10n.installSweepFailedDetail(age(finishedAt)),
            _Tone.error,
            problem: true,
          ),
        _ => _unknown(checking && read == null),
      };
}
