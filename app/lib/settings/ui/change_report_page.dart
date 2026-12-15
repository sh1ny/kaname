import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:kaname_client/kaname_client.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../access_control/logic/access_visibility.dart';
import '../../admin/ui/admin_notice.dart';
import '../../admin/ui/admin_read_button.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../static_data/data/report_client.dart';
import '../../static_data/logic/admin_session_notifier.dart';
import '../logic/change_report_source.dart';
import '../settings_sections.dart';
import 'settings_row.dart';
import 'settings_screen.dart';
import 'static_data_public_reason.dart';

/// The comparison for this authorized visit, in the server's supplied order.
class ChangeReportPage extends ConsumerStatefulWidget {
  /// Reads report data independently from the status and operation pollers.
  const ChangeReportPage({super.key});

  @override
  ConsumerState<ChangeReportPage> createState() => _ChangeReportPageState();
}

class _ChangeReportPageState extends ConsumerState<ChangeReportPage> {
  ReportRead? _result;
  StaticDataReportFile? _selected;
  FocusNode? _origin;
  final _fileFocus = FocusNode(debugLabel: 'Report file heading');
  bool _retrying = false;
  int _readEpoch = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_read());
  }

  @override
  void dispose() {
    _fileFocus.dispose();
    super.dispose();
  }

  bool _current(StaticDataAdminAuthority authority) =>
      mounted &&
      ref.read(connectedAccessVisibilityProvider) ==
          adminStaticDataReportPath &&
      ref.read(staticDataAdminAuthorityProvider) == authority;

  Future<void> _read() async {
    final authority = ref.read(staticDataAdminAuthorityProvider);
    if (authority == null || !_current(authority)) return;
    final client = ref.read(changeReportClientProvider);
    final request = ++_readEpoch;
    setState(() {
      _retrying = _result != null;
      _result = null;
      _selected = null;
      _origin = null;
    });
    ReportRead reply;
    try {
      reply = client == null ? const ReportUnavailable() : await client.read();
    } on Object {
      reply = const ReportUnavailable();
    }
    if (_current(authority) &&
        request == _readEpoch &&
        identical(ref.read(changeReportClientProvider), client)) {
      setState(() {
        _retrying = false;
        _result = reply;
      });
    }
  }

  void _open(StaticDataReportFile file, FocusNode row) {
    setState(() {
      _selected = file;
      _origin = row;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && identical(_selected, file)) _fileFocus.requestFocus();
    });
  }

  void _close() {
    final row = _origin;
    setState(() {
      _selected = null;
      _origin = null;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _selected == null && row?.context != null) {
        row!.requestFocus();
      }
    });
  }

  Widget _back(AppLocalizations l10n) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: TextButton.icon(
      onPressed: () => context.go(adminStaticDataPath),
      icon: const Icon(Icons.arrow_back),
      label: Text(l10n.sdReportBack),
    ),
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      final l10n = AppLocalizations.of(context);
      final compact = bounds.maxWidth < 740;
      final result = _result;
      final report = result is ReportReceived ? result.report : null;
      final unavailable =
          result is ReportUnavailable ||
          report?.outcome == StaticDataReportOutcome.reportBusy ||
          (report?.outcome == StaticDataReportOutcome.reportReady &&
              (report?.fromBuild == null ||
                  report?.toBuild == null ||
                  report?.files == null));
      if (report case StaticDataChangeReport(
        outcome: StaticDataReportOutcome.reportReady,
        :final fromBuild?,
        :final toBuild?,
        :final files?,
        :final activeBuild,
      )) {
        final compared = switch (activeBuild) {
          final active when active == toBuild => l10n.sdReportComparedActiveTo(
            fromBuild,
            toBuild,
          ),
          final active when active == fromBuild =>
            l10n.sdReportComparedActiveFrom(fromBuild, toBuild),
          _ => l10n.sdReportCompared(fromBuild, toBuild),
        };
        if (files.isEmpty) {
          return SettingsScreen(
            title: l10n.sdReportTitle,
            description: compared,
            children: [
              if (compact) _back(l10n),
              AdminNotice(
                title: l10n.sdReportNoFiles,
                detail: l10n.sdReportSameFiles(fromBuild, toBuild),
              ),
            ],
          );
        }
        return SettingsPhoneControls(
          child: _table(l10n, files, compared, compact: compact),
        );
      }
      return SettingsScreen(
        title: l10n.sdReportTitle,
        children: [
          if (compact) _back(l10n),
          if (result == null)
            Semantics(liveRegion: true, child: Text(l10n.sdReportLoading))
          else if (unavailable)
            AdminNotice(title: l10n.sdReportUnavailable, alert: true)
          else if (report != null)
            _noReport(l10n, report),
          if (unavailable || _retrying)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: AdminReadButton(
                label: l10n.sdReportRetry,
                onPressed: _retrying ? null : _read,
              ),
            ),
        ],
      );
    },
  );

  Widget _noReport(AppLocalizations l10n, StaticDataChangeReport report) {
    final title = switch (report.outcome) {
      StaticDataReportOutcome.noPreviousBuild => l10n.sdReportNoPrevious,
      StaticDataReportOutcome.reportMissing => l10n.sdReportMissing,
      StaticDataReportOutcome.comparisonFailed => l10n.sdReportComparisonFailed,
      StaticDataReportOutcome.reportTooLarge => l10n.sdReportTooLarge,
      StaticDataReportOutcome.reportReady ||
      StaticDataReportOutcome.reportBusy => l10n.sdReportUnavailable,
    };
    final detail = switch (report) {
      StaticDataChangeReport(
        outcome: StaticDataReportOutcome.noPreviousBuild,
      ) =>
        l10n.sdReportNextBuild,
      StaticDataChangeReport(
        outcome: StaticDataReportOutcome.comparisonFailed,
        :final reason?,
      ) =>
        '${staticDataPublicReason(l10n, reason)} ${l10n.sdReportBuildsWork}',
      _ => l10n.sdReportBuildsWork,
    };
    return AdminNotice(title: title, detail: detail);
  }

  Widget _table(
    AppLocalizations l10n,
    List<StaticDataReportFile> files,
    String compared, {
    required bool compact,
  }) {
    final colors = EmberColors.of(context);
    final side = compact ? EmberSpace.lg : EmberSpace.xxl;
    final inBar = SettingsPhoneControls.active(context);
    final selected = _selected;
    final covered = compact && selected != null;
    final format = NumberFormat.decimalPattern(l10n.localeName);
    final detail = selected == null
        ? null
        : _ReportFileDetails(
            file: selected,
            heading: _fileFocus,
            close: _close,
            format: format,
          );
    return Padding(
      padding: EdgeInsets.fromLTRB(
        side,
        inBar ? EmberSpace.lg : 40,
        side,
        EmberSpace.xl,
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          ExcludeFocus(
            excluding: covered,
            child: Offstage(
              offstage: covered,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: EmberSpace.md,
                children: [
                  if (compact) _back(l10n),
                  if (!inBar)
                    SettingsHeading(
                      child: Text(
                        l10n.sdReportTitle,
                        style: EmberType.headline,
                      ),
                    ),
                  Text(
                    compared,
                    style: EmberType.body.copyWith(color: colors.inkSecondary),
                  ),
                  Expanded(
                    child: Row(
                      spacing: EmberSpace.lg,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          flex: 3,
                          child: _ReportCard(
                            child: Column(
                              children: [
                                Semantics(
                                  header: true,
                                  child: _FileColumns(
                                    name: l10n.sdReportFileType,
                                    added: l10n.sdReportAdded,
                                    removed: l10n.sdReportRemoved,
                                    changed: l10n.sdReportChanged,
                                  ),
                                ),
                                const Divider(height: 1),
                                Expanded(
                                  child: ListView.builder(
                                    itemCount: files.length,
                                    itemBuilder: (_, index) => _ReportFileRow(
                                      key: ValueKey(files[index].file),
                                      file: files[index],
                                      format: format,
                                      selected: identical(
                                        files[index],
                                        selected,
                                      ),
                                      open: _open,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (!compact && detail != null)
                          Expanded(flex: 2, child: detail),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (covered) detail!,
        ],
      ),
    );
  }
}

String _fileLabel(String file) =>
    p.posix.extension(file) == '.jsonl' ? p.posix.withoutExtension(file) : file;

final class _ReportCard extends StatelessWidget {
  const _ReportCard({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = EmberColors.of(context);
    return Material(
      color: colors.panel,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: colors.hairline),
        borderRadius: BorderRadius.circular(EmberRadius.l),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
}

final class _FileColumns extends StatelessWidget {
  const _FileColumns({
    required this.name,
    required this.added,
    required this.removed,
    required this.changed,
  });
  final String name;
  final String added;
  final String removed;
  final String changed;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(EmberSpace.sm),
    child: Row(
      spacing: EmberSpace.xs,
      children: [
        Expanded(flex: 5, child: Text(name)),
        for (final value in [added, removed, changed])
          Expanded(flex: 2, child: Text(value, textAlign: TextAlign.end)),
      ],
    ),
  );
}

final class _ReportFileRow extends StatefulWidget {
  const _ReportFileRow({
    required this.file,
    required this.format,
    required this.selected,
    required this.open,
    super.key,
  });
  final StaticDataReportFile file;
  final NumberFormat format;
  final bool selected;
  final void Function(StaticDataReportFile, FocusNode) open;

  @override
  State<_ReportFileRow> createState() => _ReportFileRowState();
}

final class _ReportFileRowState extends State<_ReportFileRow> {
  final _focus = FocusNode(debugLabel: 'Report file row');

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = EmberColors.of(context);
    final l10n = AppLocalizations.of(context);
    final file = widget.file;
    final name = _fileLabel(file.file);
    final added = widget.format.format(file.added.count);
    final removed = widget.format.format(file.removed.count);
    final changed = widget.format.format(file.changed.count);
    void open() => widget.open(file, _focus);
    return Semantics(
      button: true,
      selected: widget.selected,
      label: l10n.sdReportFileSpoken(name, added, removed, changed),
      onTap: open,
      excludeSemantics: true,
      child: InkWell(
        focusNode: _focus,
        onTap: open,
        child: ColoredBox(
          color: widget.selected ? colors.accentSoft : Colors.transparent,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: SettingsPhoneControls.active(context)
                  ? SettingsPhoneControls.touchHeight
                  : 0,
            ),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              heightFactor: 1,
              child: _FileColumns(
                name: name,
                added: added,
                removed: removed,
                changed: changed,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

final class _ReportFileDetails extends StatelessWidget {
  const _ReportFileDetails({
    required this.file,
    required this.heading,
    required this.close,
    required this.format,
  });
  final StaticDataReportFile file;
  final FocusNode heading;
  final VoidCallback close;
  final NumberFormat format;

  bool get _omitRecordKeys => switch (_fileLabel(file.file)) {
    'npcCorporations' || 'corporations' || 'alliances' => true,
    _ => false,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final fields = file.changedFields.entries.toList(growable: false);
    final changes = [
      (l10n.sdReportAdded, file.added),
      (l10n.sdReportRemoved, file.removed),
      (l10n.sdReportChanged, file.changed),
    ];
    return _ReportCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              EmberSpace.md,
              EmberSpace.sm,
              EmberSpace.sm,
              EmberSpace.sm,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Focus(
                    focusNode: heading,
                    skipTraversal: true,
                    child: Semantics(
                      header: true,
                      child: Text(
                        _fileLabel(file.file),
                        style: EmberType.uiHeading,
                      ),
                    ),
                  ),
                ),
                IconButton(
                  onPressed: close,
                  tooltip: l10n.sdReportClose,
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.all(EmberSpace.md),
                  sliver: SliverList.list(
                    children: [
                      if (file.status == StaticDataReportFileStatus.newFile)
                        Text(l10n.sdReportFileNew),
                      if (file.status == StaticDataReportFileStatus.removedFile)
                        Text(l10n.sdReportFileRemoved),
                      for (final (label, change) in changes)
                        SettingsRow(
                          label: label,
                          value: format.format(change.count),
                        ),
                      if (fields.isNotEmpty || file.changedFieldsCutOff) ...[
                        const SizedBox(height: EmberSpace.md),
                        _detailHeading(l10n.sdReportFields),
                        for (final field in fields)
                          SettingsRow(
                            label: field.key,
                            value: l10n.sdReportRecordCount(field.value),
                          ),
                        if (file.changedFieldsCutOff)
                          Text(l10n.sdReportFieldsLimited),
                      ],
                      if (_omitRecordKeys) ...[
                        const SizedBox(height: EmberSpace.md),
                        _detailHeading(l10n.sdReportRecords),
                        Text(l10n.sdReportOrganisationRecords),
                      ],
                    ],
                  ),
                ),
                if (!_omitRecordKeys)
                  for (final (label, change) in changes)
                    if (change.keys.isNotEmpty || change.cutOff) ...[
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(
                          EmberSpace.md,
                          EmberSpace.sm,
                          EmberSpace.md,
                          EmberSpace.sm,
                        ),
                        sliver: SliverList.list(
                          children: [
                            _detailHeading(
                              l10n.sdReportKeys(label, change.count),
                            ),
                            if (change.cutOff)
                              Text(
                                change.keys.length == 1000
                                    ? l10n.sdReportKeysLimited
                                    : l10n.sdReportSomeKeys,
                              ),
                          ],
                        ),
                      ),
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: EmberSpace.md,
                        ),
                        sliver: SliverList.builder(
                          itemCount: change.keys.length,
                          itemBuilder: (_, index) => Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: EmberSpace.xs,
                            ),
                            child: Text(change.keys[index]),
                          ),
                        ),
                      ),
                    ],
                const SliverToBoxAdapter(
                  child: SizedBox(height: EmberSpace.lg),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _detailHeading(String text) =>
      Semantics(header: true, child: Text(text, style: EmberType.uiHeading));
}
