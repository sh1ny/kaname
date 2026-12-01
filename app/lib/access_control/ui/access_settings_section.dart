import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../../settings/ui/settings_section.dart';
import '../logic/access_visibility.dart';
import '../logic/connected_access.dart';

/// The viewer's live permissions and entry point for delegated or admin access.
final class AccessSettingsSection extends ConsumerWidget {
  /// Displays nothing when there is no secure signed-in connection.
  const AccessSettingsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(connectedAccessProvider);
    if (current is AccessDisconnected) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: EmberSpace.xl),
      child: SettingsSection(
        title: l10n.accessTitle,
        children: [
          Semantics(
            liveRegion: true,
            child: Text(switch (current) {
              AccessDisconnected() => l10n.accessNoSession,
              AccessLoading() => l10n.accessChecking,
              AccessUnavailable() => l10n.accessUnavailable,
              AccessReady(:final summary) when summary.capabilityIds.isEmpty =>
                l10n.accessNoPermissions,
              AccessReady(:final summary) =>
                summary.capabilityIds
                    .map(
                      (id) => switch (id) {
                        staticDataAdminPermission => l10n.accessStaticData,
                        esiRouteTotalsPermission => l10n.esiCallLogTotals,
                        accessAdminPermission => l10n.accessManage,
                        _ => id,
                      },
                    )
                    .join(' · '),
            }),
          ),
          Wrap(
            spacing: EmberSpace.sm,
            runSpacing: EmberSpace.xs,
            children: [
              TextButton(
                onPressed: () =>
                    ref.read(connectedAccessProvider.notifier).refresh(),
                child: Text(l10n.accessRefresh),
              ),
              if (current case AccessReady(:final summary)
                  when summary.managesGroups)
                OutlinedButton(
                  onPressed: () => context.push(accessManagementPath),
                  child: Text(l10n.accessManage),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
