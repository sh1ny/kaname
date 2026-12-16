import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:kaname_client/kaname_client.dart';
import 'package:material_ui/material_ui.dart';

import '../../admin/admin_paths.dart';
import '../../admin/logic/install_access.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../settings/ui/settings_keys.dart';
import '../../settings/ui/settings_section.dart';
import '../data/server_address.dart';
import '../logic/server_status.dart';
import 'server_keys.dart';

/// The public connection result, without the install's dependency details.
class ServerSection extends ConsumerWidget {
  /// Creates the connection summary.
  const ServerSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final status = ref.watch(serverStatusProvider);
    final canOpenHealth = ref.watch(installAccessProvider) != null;
    final target = ref.watch(serverTargetProvider);
    final accepted = switch (status) {
      Connected() => status,
      Checking(:final previous) => previous,
      _ => null,
    };
    final at = switch (status) {
      Unreachable(:final attemptedAt) => attemptedAt,
      _ => accepted?.checkedAt,
    };
    final degraded =
        accepted != null &&
        (accepted.report.postgres == DependencyStatus.down ||
            accepted.report.redis == DependencyStatus.down);
    final checking = status is Checking;
    return SettingsSection(
      key: SettingsKeys.server,
      title: switch (status) {
        NotConfigured() => l10n.settingsStandalone,
        InvalidAddress() => l10n.settingsAddressInvalid,
        Checking() when accepted == null => l10n.settingsConnectionChecking,
        Unreachable() => l10n.settingsConnectionUnreachable,
        _ => l10n.settingsConnectionConnected,
      },
      children: [
        if (target case ConfiguredServer(:final uri)) Text(uri.host),
        if (accepted != null)
          Text(
            kIsWeb ? l10n.settingsConnectionWeb : l10n.settingsConnectionChange,
          ),
        if (degraded)
          Semantics(
            liveRegion: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.settingsConnectionDegraded),
                Text(l10n.settingsConnectionDegradedBody),
              ],
            ),
          ),
        if (status is NotConfigured) ...[
          Text(l10n.settingsNoConnection),
          Text(l10n.settingsStandaloneHelp),
        ],
        if (status is InvalidAddress)
          Semantics(
            liveRegion: true,
            child: Text(l10n.settingsAddressInvalidBody),
          ),
        if (status is Unreachable)
          Semantics(
            liveRegion: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.settingsConnectionFailed),
                Text(l10n.settingsConnectionFailedBody),
              ],
            ),
          ),
        if (at != null)
          Text(
            l10n.settingsCheckedAt(
              DateFormat.yMMMd(l10n.localeName).add_Hm().format(at.toLocal()),
            ),
          ),
        if (checking && accepted == null)
          Semantics(label: l10n.settingsCheckingSpoken, liveRegion: true),
        if (canOpenHealth)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              onPressed: () {
                if (ref.read(installAccessProvider) != null) {
                  context.go(installHealthPath);
                }
              },
              child: Text(l10n.installHealthOpen),
            ),
          ),
        if (status is! NotConfigured && status is! InvalidAddress)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton(
              key: ServerKeys.checkAgain,
              onPressed: checking
                  ? null
                  : () => unawaited(
                      ref.read(serverStatusProvider.notifier).check(),
                    ),
              child: Text(
                checking ? l10n.serverChecking : l10n.serverCheckAgain,
              ),
            ),
          ),
      ],
    );
  }
}
