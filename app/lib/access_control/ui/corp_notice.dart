import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../../server/data/secure_for_admin.dart';
import '../../server/data/server_address.dart';
import '../../server/logic/server_status.dart';
import '../../settings/ui/settings_screen.dart';
import '../logic/access_visibility.dart';
import '../logic/connected_access.dart';

/// Why a Corp page doesn't show, without naming the page.
final class CorpRefusal extends ConsumerWidget {
  /// Creates the notice. [opened] says this viewer saw the page before.
  const CorpRefusal({required this.opened, super.key});

  /// Whether the page was open for this viewer before the refusal.
  final bool opened;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    if (ref.watch(connectedAccessVisibilityProvider) == null) {
      return _checking(l);
    }
    return switch (ref.watch(connectedAccessProvider)) {
      AccessLoading() => _checking(l),
      AccessDisconnected() => CorpNotice(l.corpUnavailable, switch (ref.watch(
        serverTargetProvider,
      )) {
        ConfiguredServer(:final uri) when !isSecureForAdmin(uri) =>
          l.gateAddressInsecure,
        _ => l.accessNoSession,
      }),
      AccessReady() || AccessUnavailable(refused: true) => CorpNotice(
        opened ? l.adminAccessRevoked : l.adminAccessDenied,
        opened ? l.adminAccessRevokedDetail : l.adminAccessDeniedDetail,
        announce: opened,
        action: l.notFoundHome,
        run: () => context.go('/'),
      ),
      AccessUnavailable() => CorpNotice(
        l.corpUnavailable,
        l.corpUnavailableDetail,
        announce: true,
        action: l.adminAccessRetry,
        run: ref.read(connectedAccessProvider.notifier).refresh,
      ),
    };
  }

  Widget _checking(AppLocalizations l) =>
      CorpNotice(l.gateCheckingAccess, l.corpCheckingDetail, announce: true);
}

/// A focused heading and sentence in place of a Corp page.
final class CorpNotice extends StatelessWidget {
  /// Creates the notice.
  const CorpNotice(
    this.heading,
    this.detail, {
    this.announce = false,
    this.action,
    this.run,
    super.key,
  });

  /// What happened.
  final String heading;

  /// What it means, or what helps.
  final String detail;

  /// Whether a screen reader says the notice when it appears.
  final bool announce;

  /// The button's text, or null for no button.
  final String? action;

  /// What the button does.
  final VoidCallback? run;

  @override
  Widget build(BuildContext context) => SettingsPhoneControls(
    child: ListView(
      padding: const EdgeInsets.all(EmberSpace.xl),
      children: [
        Focus(
          key: ValueKey(heading),
          skipTraversal: true,
          autofocus: true,
          child: Semantics(
            liveRegion: announce,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(heading, style: EmberType.headline),
                ),
                const SizedBox(height: EmberSpace.sm),
                Text(detail),
              ],
            ),
          ),
        ),
        if (action case final action?)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(onPressed: run, child: Text(action)),
          ),
      ],
    ),
  );
}
