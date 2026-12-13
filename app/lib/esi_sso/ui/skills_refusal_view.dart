import 'package:intl/intl.dart';
import 'package:kaname_esi/kaname_esi.dart' show EsiRefusalReason;
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../data/account_types.dart';

/// The same scheduler explanation in solo and connected Skills views.
final class SkillsRefusalView extends StatelessWidget {
  /// Uses the same instant as the retry button.
  const SkillsRefusalView(this.refusal, {required this.now, super.key});

  /// Typed reason from the scheduler, without raw response text.
  final SkillsRefusal refusal;

  /// Display time supplied by the owning view.
  final DateTime now;
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Semantics(
      liveRegion: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(switch (refusal.reason) {
            EsiRefusalReason.budget => l10n.esiRefusedBudget,
            EsiRefusalReason.stopped => l10n.esiRefusedStopped,
            EsiRefusalReason.queueFull => l10n.esiRefusedQueueFull,
            EsiRefusalReason.waitExpired => l10n.esiRefusedWaitExpired,
            EsiRefusalReason.negativeCached => l10n.esiRefusedNegativeCached,
            EsiRefusalReason.notDue => l10n.esiRefusedNotDue,
            EsiRefusalReason.outage => l10n.esiRefusedOutage,
            EsiRefusalReason.stateUnavailable =>
              l10n.esiRefusedStateUnavailable,
            EsiRefusalReason.corpBusy => l10n.esiRefusedCorpBusy,
            EsiRefusalReason.scopeCapacity => l10n.esiRefusedScopeCapacity,
            EsiRefusalReason.routeConflict => l10n.esiRefusedRouteConflict,
            EsiRefusalReason.invalidContext => l10n.esiRefusedInvalidContext,
            EsiRefusalReason.stateRecovering => l10n.esiRefusedStateRecovering,
          }),
          if (refusal.retryAt case final retry?)
            Text(_retryText(context, l10n, retry)),
        ],
      ),
    );
  }

  String _retryText(
    BuildContext context,
    AppLocalizations l10n,
    DateTime retry,
  ) {
    if (!retry.isAfter(now)) return l10n.esiRetryNow;
    final local = retry.toLocal();
    final format = MaterialLocalizations.of(context);
    return l10n.esiRetryAfter(
      format.formatShortDate(local),
      (MediaQuery.alwaysUse24HourFormatOf(context)
              ? DateFormat.Hms(l10n.localeName)
              : DateFormat.jms(l10n.localeName))
          .format(local),
    );
  }
}
