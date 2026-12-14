import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:kaname_client/kaname_client.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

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
final class StaticDataAdminSection extends ConsumerWidget {
  /// Builds the install's static data page.
  const StaticDataAdminSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final status = ref.watch(serverStaticDataStatusProvider);
    final snapshot = switch (status) {
      StatusShown(:final status) => status,
      _ => null,
    };
    final copy = _StatusCopy(l10n);
    return SettingsSection(
      title: l10n.sdServer,
      children: [
        ...switch (status) {
          StatusLoading() => [Text(l10n.sdStatusLoading)],
          StatusUnavailable() => [Text(l10n.sdStatusUnavailable)],
          StatusShown(:final status) => copy.serverRows(status),
        },
        Wrap(
          spacing: EmberSpace.sm,
          runSpacing: EmberSpace.xs,
          children: [
            OutlinedButton(
              onPressed: ref
                  .read(serverStaticDataStatusProvider.notifier)
                  .refresh,
              child: Text(l10n.sdRefresh),
            ),
            TextButton(
              onPressed: () => context.go(adminStaticDataReportPath),
              child: Text(l10n.sdOpenReport),
            ),
          ],
        ),
        StaticDataAdminControls(status: snapshot),
        if (snapshot?.latestImport case final imported?
            when (imported.fileCounts?.isNotEmpty ?? false) ||
                imported.fileCountsCutOff) ...[
          const Divider(height: 1),
          _Group(
            title: l10n.sdImportFileCounts,
            children: copy.importCounts(imported),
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
  _StatusCopy(this.l10n);
  final AppLocalizations l10n;

  late final _shortTime = DateFormat.Hm(l10n.localeName);
  late final _dateTime = DateFormat.yMMMd(l10n.localeName).add_Hms();

  String build(int? value) => value == null ? l10n.sdNone : l10n.sdBuild(value);
  String at(DateTime value) => _dateTime.format(value.toLocal());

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

  List<Widget> serverRows(StaticDataStatus value) => [
    if (value.workerStuck) Text(l10n.sdWorkerStuck),
    if (value.recoveryStuck) Text(l10n.sdRecoveryStuck),
    if (value.startupStuck) Text(l10n.sdStartupStuck),
    if (value.settlementStuck) Text(l10n.sdSettlementStuck),
    SettingsRow(
      label: l10n.sdWork,
      value: value.busy ? l10n.sdRunning : l10n.sdIdle,
    ),
    SettingsRow(label: l10n.sdActive, value: build(value.activeBuild)),
    SettingsRow(label: l10n.sdPrevious, value: build(value.previousBuild)),
    SettingsRow(
      label: l10n.sdStaged,
      value: switch (value.stagedBuild) {
        final int staged => l10n.sdWaitingToSwitch(staged),
        null => l10n.sdNone,
      },
    ),
    SettingsRow(label: l10n.sdHeld, value: build(value.heldBuild)),
    SettingsRow(
      label: l10n.sdAutoUpdate,
      value: value.autoUpdate ? l10n.sdOn : l10n.sdOff,
    ),
    SettingsRow(
      label: l10n.sdCcpLatest,
      value: switch (value.ccpLatest) {
        StaticDataCcpLatest(build: final latest, :final checkedAt) => l10n.sdAt(
          build(latest),
          at(checkedAt),
        ),
        null => l10n.sdNoneYet,
      },
    ),
    SettingsRow(label: l10n.sdLastCheck, value: check(value.latestCheck)),
    SettingsRow(label: l10n.sdLastImport, value: imported(value.latestImport)),
    SettingsRow(label: l10n.sdLastSwitch, value: switched(value.latestSwitch)),
  ];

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
