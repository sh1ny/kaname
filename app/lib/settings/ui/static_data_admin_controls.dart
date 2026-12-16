import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaname_client/kaname_client.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../admin/ui/admin_notice.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../static_data/logic/admin_session_notifier.dart';
import '../../static_data/logic/admin_session_state.dart';
import '../../static_data/logic/server_static_data_status_notifier.dart';
import '../logic/section_requests.dart';
import '../settings_sections.dart';
import 'settings_screen.dart';
import 'static_data_public_reason.dart';

typedef _Draft = ({
  int authority,
  int revision,
  int from,
  int to,
  bool? autoUpdate,
});

/// The operation controls and the result for this viewer's press.
class StaticDataAdminControls extends ConsumerStatefulWidget {
  /// Creates controls for the currently displayed status snapshot.
  const StaticDataAdminControls({required this.status, super.key});

  /// The current build snapshot, if the visit has read one.
  final StaticDataStatus? status;

  @override
  ConsumerState<StaticDataAdminControls> createState() =>
      _StaticDataAdminControlsState();
}

class _StaticDataAdminControlsState
    extends ConsumerState<StaticDataAdminControls> {
  final _message = FocusNode(debugLabel: 'Static data result');
  DialogRoute<bool>? _dialog;
  _Draft? _shown;
  bool _buildsChanged = false;

  _Draft? _current() {
    if (!ref.read(staticDataAdminVisibleProvider)) return null;
    final view = ref.read(adminSessionProvider).view;
    if (view.authority case final authority?) {
      if (ref.read(serverStaticDataStatusProvider) case StatusShown(
        status: StaticDataStatus(
          activeBuild: final from?,
          previousBuild: final to?,
          :final buildRevision,
        ),
      )) {
        final setting = view.setting;
        return (
          authority: authority,
          revision: buildRevision,
          from: from,
          to: to,
          autoUpdate: setting == null || setting.saving || setting.notConfirmed
              ? null
              : setting.storedValue,
        );
      }
    }
    return null;
  }

  void _validateDraft() {
    final shown = _shown;
    if (shown == null) return;
    final current = _current();
    if (current == shown) return;
    _dismiss(changed: current != null && current.authority == shown.authority);
  }

  void _dismiss({required bool changed}) {
    final dialog = _dialog;
    _shown = null;
    _dialog = null;
    if (dialog == null) return;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (dialog.isActive) dialog.navigator?.removeRoute(dialog);
        if (mounted && changed) {
          setState(() => _buildsChanged = true);
          _message.requestFocus();
        }
      })
      ..scheduleFrame();
  }

  @override
  void dispose() {
    _dismiss(changed: false);
    _message.dispose();
    super.dispose();
  }

  Future<void> _confirmRollback() async {
    final draft = _current();
    if (draft == null || _dialog != null) return;
    final l10n = AppLocalizations.of(context);
    final (:from, :to, :autoUpdate, :revision, authority: _) = draft;
    final newer = to > from;
    final route = DialogRoute<bool>(
      context: context,
      themes: InheritedTheme.capture(
        from: context,
        to: Navigator.of(context, rootNavigator: true).context,
      ),
      builder: (context) => AlertDialog(
        title: Text(
          newer
              ? l10n.sdAdminSwitchTitle(from, to)
              : l10n.sdAdminRollbackTitle(from, to),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: EmberSpace.md,
            children: [
              Text(
                newer ? l10n.sdAdminSwitchAll(to) : l10n.sdAdminRollbackAll(to),
              ),
              Text(
                newer
                    ? l10n.sdAdminSwitchItems(from, to)
                    : l10n.sdAdminRollbackItems(from),
              ),
              Text(switch (autoUpdate) {
                true =>
                  newer
                      ? l10n.sdAdminSwitchAuto
                      : l10n.sdAdminRollbackAuto(from),
                false => l10n.sdAdminRollbackManual(to),
                null => l10n.sdAdminAutoUnconfirmed,
              }),
            ],
          ),
        ),
        actions: [
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.sdAdminCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(newer ? l10n.sdInstallSwitch : l10n.sdAdminRollback),
          ),
        ],
      ),
    );
    _shown = draft;
    _dialog = route;
    final confirmed = await Navigator.of(
      context,
      rootNavigator: true,
    ).push(route);
    if (!mounted || !identical(_dialog, route)) return;
    _shown = null;
    _dialog = null;
    if (confirmed != true) return;
    final current = _current();
    if (current != draft) {
      if (current?.authority == draft.authority) {
        setState(() => _buildsChanged = true);
      }
      return;
    }
    if (_buildsChanged) setState(() => _buildsChanged = false);
    ref.read(adminSessionProvider.notifier).rollBack(revision);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final session = ref.watch(adminSessionProvider);
    ref.listen(adminSessionProvider, (before, after) {
      _validateDraft();
      if (!identical(before?.view.message, after.view.message) &&
          after.view.message != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _message.context != null) _message.requestFocus();
        });
      }
    });
    ref.listen(serverStaticDataStatusProvider, (_, _) => _validateDraft());
    final controller = ref.read(adminSessionProvider.notifier);
    final view = session.view;
    final status = widget.status;
    final stuck = status != null && staticDataIsStuck(status);
    final job = view.job;
    final message = view.message;
    final feedback = _buildsChanged
        ? _note(l10n.sdAdminBuildsChanged, alert: true)
        : _feedback(l10n, view);
    final resendRefused =
        job != null &&
        message is AdminJobAnswered &&
        message.answer.outcome == AdminAnswerOutcome.adminBusy;
    final mayUpdate =
        session is Admin &&
        status != null &&
        !stuck &&
        !status.busy &&
        job == null &&
        message is! AdminJobUnknown;
    final controls = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: EmberSpace.sm,
      children: [
        if (feedback != null)
          Focus(
            focusNode: _message,
            skipTraversal: true,
            child: AdminNotice(
              title: feedback.title,
              detail: feedback.detail,
              alert: feedback.alert,
            ),
          ),
        if (resendRefused) Text(l10n.sdAdminBusy),
        if (job?.canRetry == true && session is Admin)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton(
              onPressed: controller.retryJob,
              child: Text(l10n.sdAdminRetryJob),
            ),
          ),
        if (message is AdminJobUnknown && session is Admin)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton(
              onPressed: () {
                controller.checkBuildsAfterUnknown();
                ref
                    .read(settingsSectionRequestProvider.notifier)
                    .requestFor('$adminStaticDataPath#builds');
              },
              child: Text(l10n.sdAdminCheckBuilds),
            ),
          ),
        if (stuck)
          AdminNotice(
            title: l10n.sdInstallStuck,
            detail: l10n.sdInstallStuckDetail,
            alert: true,
          )
        else if (status?.busy == true && job == null)
          AdminNotice(
            title: l10n.sdInstallOtherWork,
            detail: l10n.sdInstallOtherWorkDetail,
          ),
        if (!view.secure)
          Text(l10n.sdAdminSecureRequired)
        else if (view.configured == false)
          Text(l10n.sdAdminNotConfigured)
        else if (view.configured == true && session is! Admin)
          Text(l10n.sdAdminSignIn),
        if (mayUpdate)
          _updateActions(context, [
            FilledButton(
              onPressed: () {
                if (_buildsChanged) setState(() => _buildsChanged = false);
                controller.updateNow();
              },
              child: Text(l10n.sdAdminUpdate),
            ),
            if (status.activeBuild != null && status.previousBuild != null)
              OutlinedButton(
                onPressed: _confirmRollback,
                child: Text(l10n.sdAdminRollback),
              ),
          ]),
      ],
    );
    if (status == null || status.activeBuild != null) return controls;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: EmberSpace.lg,
      children: [
        controls,
        AdminNotice(
          title: l10n.sdInstallEmpty,
          detail: mayUpdate
              ? l10n.sdInstallEmptyUpdateDetail
              : l10n.sdInstallEmptyDetail,
        ),
      ],
    );
  }
}

Widget _updateActions(BuildContext context, List<Widget> buttons) =>
    SettingsPhoneControls.active(context)
    ? Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: EmberSpace.sm,
        children: buttons,
      )
    : Wrap(
        spacing: EmberSpace.sm,
        runSpacing: EmberSpace.sm,
        children: buttons,
      );

/// Auto-update is independent of the current update or rollback job.
final class StaticDataAutoUpdate extends ConsumerWidget {
  /// Displays the latest confirmed setting and any unresolved write.
  const StaticDataAutoUpdate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(adminSessionProvider);
    final setting = state.view.setting;
    if (setting == null) return const SizedBox.shrink();
    final control = ref.read(adminSessionProvider.notifier);
    final mayWrite = state is Admin;
    final enabled = mayWrite && !setting.saving && !setting.notConfirmed;
    final feedback = switch ((
      setting.saving,
      setting.notConfirmed,
      setting.notice,
    )) {
      (true, _, _) => _note(l10n.sdAdminSettingSaving),
      (_, true, _) => _note(l10n.sdAdminSettingUnknownText, alert: true),
      (_, _, AdminAnswerOutcome.settingConfirmed) => _note(
        l10n.sdAdminSettingSaved,
      ),
      (_, _, AdminAnswerOutcome.settingChanged) => _note(
        setting.storedValue
            ? l10n.sdAdminSettingChangedOn
            : l10n.sdAdminSettingChangedOff,
        alert: true,
      ),
      (_, _, AdminAnswerOutcome.settingNotSaved) => _note(
        setting.storedValue
            ? l10n.sdAdminSettingStillOn
            : l10n.sdAdminSettingStillOff,
        detail: l10n.sdAdminSettingRetryMoment,
        alert: true,
      ),
      (_, _, AdminAnswerOutcome.adminBusy) => _note(
        l10n.sdAdminBusy,
        alert: true,
      ),
      _ => null,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: EmberSpace.sm,
      children: [
        const Divider(height: 1),
        Row(
          spacing: EmberSpace.sm,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.sdAdminAutoUpdate, style: EmberType.uiHeading),
                  Text(l10n.sdAdminAutoUpdateDetail),
                ],
              ),
            ),
            Flexible(
              child: Text(
                setting.notConfirmed
                    ? l10n.sdAdminSettingUnconfirmed
                    : setting.value
                    ? l10n.sdOn
                    : l10n.sdOff,
              ),
            ),
            if (mayWrite)
              ExcludeSemantics(
                excluding: setting.notConfirmed,
                child: Semantics(
                  label: l10n.sdAdminAutoUpdate,
                  child: Switch(
                    value: setting.value,
                    onChanged: enabled ? control.setAutoUpdate : null,
                  ),
                ),
              ),
          ],
        ),
        if (feedback != null)
          Semantics(
            liveRegion: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(feedback.title),
                if (feedback.detail case final detail?) Text(detail),
              ],
            ),
          ),
        if (setting.notConfirmed &&
            setting.notice == AdminAnswerOutcome.adminBusy)
          Text(l10n.sdAdminBusy),
        if (mayWrite && setting.canRetry)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton(
              onPressed: control.retryAutoUpdate,
              child: Text(l10n.sdAdminRetryJob),
            ),
          ),
      ],
    );
  }
}

typedef _Feedback = ({String title, String? detail, bool alert});

_Feedback _note(String title, {String? detail, bool alert = false}) =>
    (title: title, detail: detail, alert: alert);

_Feedback? _feedback(AppLocalizations l10n, AdminSessionView view) {
  if (view.job case final job?) {
    if (job.noRecord) {
      return _note(
        l10n.sdAdminNoRecord,
        detail: l10n.sdAdminRetrySafe,
        alert: true,
      );
    }
    if (!job.following) return _note(l10n.sdAdminSending);
    if (!job.admitted) {
      return _note(
        l10n.sdAdminWatching,
        detail: l10n.sdAdminWatchDetail,
        alert: true,
      );
    }
    final progress = switch (job.builds) {
      (from: final from, to: final to) when to > from => l10n.sdAdminSwitching(
        from,
        to,
      ),
      (from: final from, to: final to) => l10n.sdAdminRollingBack(from, to),
      null => l10n.sdAdminStarted,
    };
    return _note(progress, detail: l10n.sdAdminMayLeave);
  }
  return switch (view.message) {
    AdminJobUnknown() => _note(
      l10n.sdAdminUnknown,
      detail: l10n.sdAdminCheckBuildsDetail,
      alert: true,
    ),
    AdminJobAnswered(:final answer, :final builds) => switch (answer.outcome) {
      AdminAnswerOutcome.rolledBack => _rolledBack(
        l10n,
        builds,
        answer.activeBuild,
      ),
      AdminAnswerOutcome.rollbackFailed || AdminAnswerOutcome.updateFailed =>
        _failed(l10n, builds, answer.reason, view.buildConfirmedAfterFailure),
      AdminAnswerOutcome.buildsChanged => _note(
        l10n.sdAdminBuildsChanged,
        alert: true,
      ),
      AdminAnswerOutcome.noPrevious => _note(
        l10n.sdAdminNoPrevious,
        alert: true,
      ),
      AdminAnswerOutcome.importRunning => _note(
        l10n.sdAdminImportRunning,
        alert: true,
      ),
      AdminAnswerOutcome.workerNotRunning => _note(
        l10n.sdAdminWorkerDown,
        alert: true,
      ),
      AdminAnswerOutcome.adminBusy => _note(l10n.sdAdminBusy, alert: true),
      AdminAnswerOutcome.notAuthorized => null,
      _ => _note(l10n.sdAdminMalformed, alert: true),
    },
    AdminJobEnded(:final operation, :final builds) =>
      switch (operation.outcome) {
        SdeAdminOperationOutcome.switched => _note(
          switch (operation.activeBuild) {
            final active? => l10n.sdAdminActiveResult(active),
            _ => l10n.sdAdminSwitched,
          },
        ),
        SdeAdminOperationOutcome.upToDate => _note(
          switch (operation.activeBuild) {
            final active? => l10n.sdAdminNewestResult(active),
            _ => l10n.sdAdminUpToDate,
          },
        ),
        SdeAdminOperationOutcome.older => _note(switch (operation.activeBuild) {
          final active? => l10n.sdAdminOlderResult(active),
          _ => l10n.sdAdminOlder,
        }),
        SdeAdminOperationOutcome.held => _note(l10n.sdAdminHeld),
        SdeAdminOperationOutcome.staged => _note(l10n.sdAdminStaged),
        SdeAdminOperationOutcome.failed ||
        SdeAdminOperationOutcome.rollbackFailed => _failed(
          l10n,
          builds,
          operation.reason,
          view.buildConfirmedAfterFailure,
        ),
        SdeAdminOperationOutcome.buildsChanged => _note(
          l10n.sdAdminBuildsChanged,
          alert: true,
        ),
        SdeAdminOperationOutcome.noPrevious => _note(
          l10n.sdAdminNoPrevious,
          alert: true,
        ),
        SdeAdminOperationOutcome.importRunning => _note(
          l10n.sdAdminImportRunning,
          alert: true,
        ),
        SdeAdminOperationOutcome.rolledBack => _rolledBack(
          l10n,
          builds,
          operation.activeBuild,
        ),
      },
    AdminJobSending() || null => null,
  };
}

_Feedback _rolledBack(
  AppLocalizations l10n,
  RollbackBuilds? builds,
  int? active,
) => _note(switch ((builds, active)) {
  ((from: final from, to: final to), final build?) when to > from =>
    l10n.sdAdminSwitchedResult(from, build),
  ((from: final from, to: _), final build?) => l10n.sdAdminRolledBackResult(
    from,
    build,
  ),
  _ => l10n.sdAdminRolledBack,
});

_Feedback _failed(
  AppLocalizations l10n,
  RollbackBuilds? builds,
  PublicReason? reason,
  int? confirmed,
) {
  final title = switch (builds) {
    null => l10n.sdAdminUpdateFailed,
    (from: final from, to: final to) when to > from => l10n.sdAdminSwitchFailed,
    _ => l10n.sdAdminRollbackFailed,
  };
  final detail = staticDataPublicReason(l10n, reason ?? PublicReason.other);
  return _note(
    title,
    detail: confirmed == null
        ? detail
        : '$detail ${l10n.sdAdminStillActive(confirmed)}',
    alert: true,
  );
}
