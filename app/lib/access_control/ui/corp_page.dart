import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../esi_sso/logic/account.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../server/data/secure_for_admin.dart';
import '../../server/data/server_address.dart';
import '../../server/logic/server_status.dart';
import '../../settings/ui/settings_screen.dart';
import '../logic/access_visibility.dart';
import '../logic/connected_access.dart';
import '../logic/corp.dart';
import 'corp_lists.dart';

/// A direct address reveals no group data or page title until admission.
final class CorpPage extends ConsumerStatefulWidget {
  const CorpPage({required this.location, super.key});
  final Uri location;
  @override
  ConsumerState<CorpPage> createState() => _CorpPageState();
}

class _CorpPageState extends ConsumerState<CorpPage> {
  Object? _openedFor;
  String? _protected;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final path = ref.watch(connectedAccessVisibilityProvider);
    final access = ref.watch(connectedAccessProvider);
    final viewer = ref.watch(connectedAccountSessionProvider);
    final binding = viewer == null ? null : (viewer.origin, viewer.credential);
    if (binding != _openedFor) {
      _openedFor = null;
      _protected = null;
    }
    final opened = _openedFor != null;
    if (path != null && path != accessDestination(widget.location)) {
      _openedFor = null;
      return const SizedBox.shrink();
    }
    if (path == null || access is AccessLoading) {
      return _notice(
        l.gateCheckingAccess,
        l.corpCheckingDetail,
        announce: true,
      );
    }
    if (access is AccessDisconnected) {
      final target = ref.watch(serverTargetProvider);
      return _notice(
        l.corpUnavailable,
        target is ConfiguredServer && !isSecureForAdmin(target.uri)
            ? l.gateAddressInsecure
            : l.accessNoSession,
      );
    }
    if (access is AccessReady && access.summary.managesGroups) {
      if (access.summary.groupProtocol != 1) {
        return _notice(l.corpOldServer, l.corpOldServerDetail);
      }
      final scope = ref.watch(corpScopeProvider);
      if (scope != null) {
        if (scope.group != null &&
            _protected == scope.group &&
            !access.allows(accessAdminPermission)) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && ref.read(corpScopeProvider) == scope) {
              context.go(corpPath);
            }
          });
          return _notice(l.gateCheckingAccess, l.corpCheckingDetail);
        }
        final view = ref.watch(corpProvider);
        if (!view.groups.loading) {
          _protected = view.groups.rows.firstOrNull?.isProtected == true
              ? scope.group
              : null;
        }
        if (view.missing) {
          final admin = access.allows(accessAdminPermission);
          return _notice(
            admin ? l.corpGone : l.corpNotManaged,
            admin ? l.corpGoneDetail : l.corpNotManagedDetail,
            announce: opened,
            action: l.corpReturn,
            run: () => context.go(corpPath),
          );
        }
        _openedFor = binding;
        return CorpLists(
          key: ObjectKey(scope.access),
          scope: scope,
          view: view,
        );
      }
    }
    if (access is AccessReady ||
        access is AccessUnavailable && access.refused) {
      return _notice(
        opened ? l.adminAccessRevoked : l.adminAccessDenied,
        opened ? l.adminAccessRevokedDetail : l.adminAccessDeniedDetail,
        announce: opened,
        action: l.notFoundHome,
        run: () => context.go('/'),
      );
    }
    return _notice(
      l.corpUnavailable,
      l.corpUnavailableDetail,
      announce: true,
      action: l.adminAccessRetry,
      run: ref.read(connectedAccessProvider.notifier).refresh,
    );
  }

  Widget _notice(
    String heading,
    String detail, {
    bool announce = false,
    String? action,
    VoidCallback? run,
  }) => SettingsPhoneControls(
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
        if (action != null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(onPressed: run, child: Text(action)),
          ),
      ],
    ),
  );
}
