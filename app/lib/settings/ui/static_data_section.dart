import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:kaname_client/kaname_client.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../admin/ui/admin_notice.dart';
import '../../admin/ui/admin_read_button.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../server/data/server_address.dart';
import '../../server/logic/server_status.dart';
import '../../static_data/logic/server_static_data_status_notifier.dart';
import '../../static_data/logic/static_data_notifier.dart';
import '../../static_data/logic/static_data_state.dart' as local;
import '../logic/section_requests.dart';
import '../settings_sections.dart';
import 'settings_keys.dart';
import 'settings_row.dart';
import 'settings_screen.dart';
import 'settings_section.dart';
import 'static_data_admin_controls.dart';
import 'static_data_public_reason.dart';

/// Bundle, server status, report link and session controls (design D11).
final class StaticDataSection extends ConsumerWidget {
  /// Creates the Static data panel inside Settings.
  const StaticDataSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final configured = ref.watch(serverTargetProvider) is ConfiguredServer;
    final bundle = ref.watch(staticDataProvider);
    final copy = _StatusCopy(l10n);
    final held = switch (bundle) {
      local.BundleReady(:final identity) => identity.build,
      local.NoBundle() => null,
    };
    final offered = bundle.announced?.build;
    final lost =
        bundle.connection is local.StreamDown ||
        bundle.connection is local.Reconnecting;
    final status = switch (bundle.download) {
      local.WaitingForFirstBundle() when !lost => l10n.settingsBundleWaiting,
      local.UpToDate() when !lost => l10n.sdUpToDate,
      local.DownloadInProgress() when offered != null =>
        l10n.settingsBundleDownloading(offered),
      local.Stopped(reason: local.DownloadStopReason.noBundle) when !lost =>
        l10n.settingsBundleNone,
      _ => null,
    };
    return SettingsSection(
      key: SettingsKeys.staticData,
      fragment: 'game-data',
      title: l10n.settingsDeviceGameData,
      children: [
        if (status != null) Semantics(liveRegion: true, child: Text(status)),
        if (bundle.connection case local.StreamDown(:final nextReconnect)) ...[
          Text(l10n.settingsBundleLost),
          Semantics(
            liveRegion: true,
            child: Text(
              l10n.settingsBundleRetryConnection(copy.time(nextReconnect)),
            ),
          ),
        ],
        if (bundle.connection is local.Reconnecting)
          Text(l10n.settingsBundleReconnecting),
        if (bundle.download
            case local.WaitingToRetry(:final reason, :final nextTry)
            when offered != null) ...[
          Semantics(
            liveRegion: true,
            child: Text(switch (reason) {
              local.DownloadFailure.refused =>
                '${l10n.settingsBundleRefused(offered)}\n'
                    '${l10n.settingsBundleDamaged} '
                    '${held == null ? l10n.settingsBundleSearchEmpty : l10n.settingsBundleKeeps(held)} '
                    '${l10n.settingsBundleRetries(copy.time(nextTry))}',
              _ =>
                '${l10n.settingsBundleDownloadFailed(offered)}\n'
                    '${l10n.settingsBundleDownloadFailedBody(copy.time(nextTry))}',
            }),
          ),
          _Action(
            label: l10n.sdDownloadNow,
            run: () {
              ref.read(staticDataProvider.notifier).downloadNow();
              ref
                  .read(settingsSectionRequestProvider.notifier)
                  .requestFor(gameDataSectionLocation);
            },
          ),
        ],
        if (bundle.download is local.DownloadInProgress)
          Text(l10n.settingsBundleKeepUsing),
        if (bundle.download
            case local.Stopped(reason: local.DownloadStopReason.noBundle)
            when held == null)
          Text(l10n.settingsBundleServerEmpty),
        if (bundle.download case local.Stopped(
          reason: local.DownloadStopReason.appUpdateNeeded,
        ))
          Semantics(
            liveRegion: true,
            child: Text(
              '${l10n.settingsBundleIncompatible}\n'
              '${held == null ? '' : '${l10n.settingsBundleKeeps(held)} '}'
              '${kIsWeb ? l10n.settingsBundleReload : l10n.settingsBundleUpdate}',
            ),
          ),
        if (bundle.lastDownload case local.DownloadNotSaved(:final build))
          Semantics(
            liveRegion: true,
            child: Text(
              '${l10n.settingsBundleUnsaved(build)}\n${l10n.settingsBundleUnsavedBody}',
            ),
          ),
        SettingsRow(label: l10n.sdInUse, value: copy.build(held)),
        SettingsRow(
          label: l10n.settingsBuildOnServer,
          value: switch (bundle.download) {
            _ when !configured => l10n.settingsNoServer,
            local.Stopped(reason: local.DownloadStopReason.appUpdateNeeded) =>
              l10n.settingsBundleNewer,
            _ when lost && offered != null => l10n.settingsBundleLastOffered(
              offered,
            ),
            local.WaitingForFirstBundle() => l10n.settingsBuildUnknown,
            _ => copy.build(offered),
          },
        ),
        SettingsRow(
          label: l10n.sdLastDownload,
          value: copy.last(bundle.lastDownload),
        ),
      ],
    );
  }
}

/// Installed build status and actions, shown only through the Admin gate.
final class StaticDataAdminSection extends ConsumerStatefulWidget {
  /// Builds the install's static data page.
  const StaticDataAdminSection({super.key});

  @override
  ConsumerState<StaticDataAdminSection> createState() =>
      _StaticDataAdminSectionState();
}

final class _StaticDataAdminSectionState
    extends ConsumerState<StaticDataAdminSection> {
  bool _returnToBuilds = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final status = ref.watch(serverStaticDataStatusProvider);
    ref.listen(serverStaticDataStatusProvider, (_, next) {
      if (_returnToBuilds && next is StatusShown) {
        setState(() => _returnToBuilds = false);
        ref
            .read(settingsSectionRequestProvider.notifier)
            .requestFor('$adminStaticDataPath#builds');
      }
    });
    final snapshot = switch (status) {
      StatusShown(:final status) => status,
      _ => null,
    };
    final color = EmberColors.of(context);
    final copy = _StatusCopy(l10n, now: ref.read(serverCheckClockProvider)());
    return SettingsScreen(
      title: l10n.sdTitle,
      description: l10n.sdInstallSubtitle,
      children: [
        StaticDataAdminControls(status: snapshot),
        if (snapshot != null && snapshot.activeBuild == null)
          AdminNotice(
            title: l10n.sdInstallEmpty,
            detail: l10n.sdInstallEmptyDetail,
          ),
        SettingsSection(
          title: l10n.sdInstallBuilds,
          fragment: 'builds',
          children: [
            if (status is StatusLoading)
              Semantics(
                liveRegion: true,
                label: l10n.sdInstallLoading,
                child: FractionallySizedBox(
                  alignment: AlignmentDirectional.centerStart,
                  widthFactor: .6,
                  child: ColoredBox(
                    color: color.raised,
                    child: const SizedBox(height: 14),
                  ),
                ),
              )
            else if (status is StatusUnavailable)
              AdminNotice(title: l10n.sdInstallLoadFailed, alert: true)
            else if (snapshot != null) ...[
              ...copy.installBuilds(snapshot),
              const StaticDataAutoUpdate(),
            ],
            if (status is StatusUnavailable || _returnToBuilds)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: AdminReadButton(
                  label: l10n.sdRefresh,
                  onPressed: status is StatusLoading
                      ? null
                      : () {
                          setState(() => _returnToBuilds = true);
                          ref
                              .read(serverStaticDataStatusProvider.notifier)
                              .refresh();
                        },
                ),
              ),
          ],
        ),
        if (snapshot case final ready?) ...[
          SettingsSection(
            title: l10n.sdInstallLastWork,
            children: [
              SettingsRow(
                label: l10n.sdInstallCheck,
                value: copy.check(ready.latestCheck),
              ),
              SettingsRow(
                label: l10n.sdInstallImport,
                value: copy.imported(ready.latestImport),
              ),
              SettingsRow(
                label: l10n.sdInstallSwitch,
                value: copy.switched(ready.latestSwitch),
              ),
              if (ready.latestImport case final imported?
                  when (imported.fileCounts?.isNotEmpty ?? false) ||
                      imported.fileCountsCutOff)
                ExpansionTile(
                  title: Text(l10n.sdInstallFileCounts),
                  expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
                  children: copy.importCounts(imported),
                ),
            ],
          ),
          if (ready.activeBuild != null && ready.previousBuild != null)
            SettingsSection(
              title: l10n.sdReportTitle,
              children: [
                if (ready.latestDiff case StaticDataDiffStatus(
                  :final fromBuild,
                  :final toBuild,
                ))
                  Text(l10n.sdInstallCompare(fromBuild, toBuild)),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton(
                    onPressed: () => context.go(adminStaticDataReportPath),
                    child: Text(l10n.sdOpenReport),
                  ),
                ),
              ],
            ),
        ],
      ],
    );
  }
}

final class _Group extends StatelessWidget {
  const _Group({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Semantics(
        header: true,
        child: Text(
          title,
          style: EmberType.uiHeading.copyWith(
            color: EmberColors.of(context).ink,
          ),
        ),
      ),
      const SizedBox(height: EmberSpace.xs),
      ...children,
    ],
  );
}

final class _Action extends StatelessWidget {
  const _Action({required this.label, required this.run});
  final String label;
  final VoidCallback run;

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: OutlinedButton(onPressed: run, child: Text(label)),
  );
}

final class _StatusCopy {
  _StatusCopy(this.l10n, {this.now});
  final AppLocalizations l10n;
  final DateTime? now;

  late final _shortTime = DateFormat.Hm(l10n.localeName);
  late final _dateTime = DateFormat.yMMMd(l10n.localeName).add_Hms();

  String build(int? value) => value == null ? l10n.sdNone : l10n.sdBuild(value);
  String at(DateTime value) {
    final date = value.toLocal();
    final today = now?.toLocal();
    if (today != null &&
        date.year == today.year &&
        date.month == today.month &&
        date.day == today.day) {
      return l10n.installTodayAt(time(value));
    }
    return _dateTime.format(date);
  }

  String time(DateTime value) => _shortTime.format(value.toLocal());

  String last(local.LastDownload value) => switch (value) {
    local.NoDownloadYet() => l10n.settingsBundleNoDownload,
    local.DownloadSaving(:final build) => l10n.sdSaving(build),
    local.DownloadSucceeded(:final build, :final at) =>
      l10n.settingsBundleSavedAt(build, atLocal(at)),
    local.DownloadNotSaved(:final build) => l10n.settingsBundleNotSaved(build),
    local.DownloadFailed(:final build, :final at, :final reason) =>
      reason == local.DownloadFailure.refused
          ? l10n.settingsBundleRefusedAt(build, atLocal(at))
          : l10n.settingsBundleFailedAt(build, atLocal(at)),
  };

  String atLocal(DateTime value) =>
      DateFormat.yMMMd(l10n.localeName).add_Hm().format(value.toLocal());

  String reasonText(String text, PublicReason? reason) => reason == null
      ? text
      : l10n.sdWithReason(text, staticDataPublicReason(l10n, reason));

  String check(StaticDataCheckStatus? value) {
    if (value == null) return l10n.sdNoneYet;
    final outcome = switch (value.outcome) {
      SdeCheckOutcome.upToDate => l10n.sdUpToDate,
      SdeCheckOutcome.switched => l10n.sdSwitched,
      SdeCheckOutcome.held => l10n.sdHeld,
      SdeCheckOutcome.older => l10n.sdOlder,
      SdeCheckOutcome.staged => l10n.sdStaged,
      SdeCheckOutcome.failed => l10n.sdFailed,
    };
    return l10n.sdAt(reasonText(outcome, value.reason), at(value.checkedAt));
  }

  String imported(StaticDataImportStatus? value) {
    if (value == null) return l10n.sdNoneYet;
    final outcome = switch (value.outcome) {
      SdeImportOutcome.running => l10n.sdRunning,
      SdeImportOutcome.succeeded => l10n.sdSucceeded,
      SdeImportOutcome.failed => l10n.sdFailed,
      SdeImportOutcome.skipped => l10n.sdSkipped,
    };
    return l10n.sdAt(
      reasonText(outcome, value.reason),
      at(value.finishedAt ?? value.startedAt),
    );
  }

  String switched(StaticDataSwitchStatus? value) {
    if (value == null) return l10n.sdNoneYet;
    final outcome = switch ((value.kind, value.outcome)) {
      (SdeSwitchKind.forward, SdeSwitchOutcome.succeeded) => l10n.sdSwitched,
      (SdeSwitchKind.forward, SdeSwitchOutcome.failed) => l10n.sdSwitchFailed,
      (SdeSwitchKind.rollback, SdeSwitchOutcome.succeeded) => l10n.sdRolledBack,
      (SdeSwitchKind.rollback, SdeSwitchOutcome.failed) =>
        l10n.sdRollbackFailed,
    };
    return l10n.sdAt(
      reasonText(
        l10n.sdTransition(
          outcome,
          build(value.fromBuild),
          build(value.toBuild),
        ),
        value.reason,
      ),
      at(value.at),
    );
  }

  List<Widget> installBuilds(StaticDataStatus value) {
    final active = value.activeBuild;
    final previous = value.previousBuild;
    final held = value.heldBuild;
    return [
      SettingsRow(
        label: l10n.sdInstallActive,
        value: switch (value.latestSwitch) {
          StaticDataSwitchStatus(
            outcome: SdeSwitchOutcome.succeeded,
            :final toBuild,
            :final at,
          )
              when toBuild == active =>
            l10n.sdInstallActiveSince(toBuild, this.at(at)),
          _ => build(active),
        },
      ),
      if (previous != null)
        SettingsRow(
          label: l10n.sdPrevious,
          value: held == previous
              ? l10n.sdInstallPriorHeld(previous)
              : build(previous),
        ),
      if (value.stagedBuild case final waiting?)
        SettingsRow(
          label: l10n.sdInstallWaiting,
          value: l10n.sdInstallWaitingBuild(waiting),
        ),
      if (held != null && held != previous)
        SettingsRow(label: l10n.sdHeld, value: build(held)),
      if (held != null &&
          active != null &&
          held > active &&
          (value.ccpLatest?.build ?? held) <= held) ...[
        Text(l10n.sdInstallHeldDetail(held)),
        Text(
          value.autoUpdate
              ? l10n.sdInstallNewerAuto
              : l10n.sdInstallNewerManual,
        ),
      ],
      if (value.ccpLatest case StaticDataCcpLatest(
        :final build,
        :final checkedAt,
      ))
        SettingsRow(
          label: l10n.sdInstallEveLatest,
          value: l10n.sdInstallEveChecked(build, at(checkedAt)),
        ),
    ];
  }

  List<Widget> importCounts(StaticDataImportStatus value) {
    final counts = value.fileCounts;
    final format = NumberFormat.decimalPattern(l10n.localeName);
    return [
      if (counts != null)
        for (final entry in counts.entries)
          SettingsRow(label: entry.key, value: format.format(entry.value)),
      if (value.fileCountsCutOff)
        Text(l10n.sdImportCountsCutOff(value.fileCount)),
    ];
  }
}
