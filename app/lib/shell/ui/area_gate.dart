import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../access_control/data/access_client.dart';
import '../../access_control/logic/access_visibility.dart';
import '../../access_control/logic/connected_access.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../server/data/secure_for_admin.dart';
import '../../server/data/server_address.dart';
import '../../server/logic/server_status.dart';
import '../../settings/settings_sections.dart';
import '../../settings/ui/settings_screen.dart';
import '../../static_data/logic/admin_session_notifier.dart';
import '../logic/area_registry.dart';
import '../logic/area_visibility.dart';
import 'not_found_screen.dart';

/// Shows [child], a page of the area [areaId], while the area is visible,
/// and the not-found state in its place while it is not (design D13).
///
/// The address is left as it is either way, so the page appears without
/// moving once access confirms the area, and turns into the not-found state
/// without moving when access is lost.
class AreaGate extends ConsumerWidget {
  /// Creates the gate.
  const AreaGate({required this.areaId, required this.child, super.key});

  /// The id of the area [child] belongs to.
  final String areaId;

  /// The page.
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final visible = ref.watch(
      visibleAreasProvider.select(
        (areas) => areas.any((area) => area.id == areaId),
      ),
    );
    return visible ? child : const NotFoundScreen();
  }
}

/// Opens only the selected Admin page once its live grant is confirmed.
/// Until then the route stays at its address without mounting the page.
class AdminPageGate extends ConsumerStatefulWidget {
  /// [page] is absent for the landing URL, pending a confirmed destination.
  const AdminPageGate({
    required this.area,
    required this.location,
    this.page,
    super.key,
  });

  /// The registered Admin area.
  final RegisteredArea area;

  /// The route address, without query or fragment.
  final String location;

  /// The requested page, if not the Admin landing.
  final ShellPage? page;

  @override
  ConsumerState<AdminPageGate> createState() => _AdminPageGateState();
}

class _AdminPageGateState extends ConsumerState<AdminPageGate> {
  bool _opened = false;
  AccessClient? _openedFor;
  final _messageFocus = FocusNode(debugLabel: 'Admin access status');

  @override
  void dispose() {
    _messageFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final path = ref.watch(connectedAccessVisibilityProvider);
    final location = widget.location;
    final page = widget.page;
    // A cached branch or the parent of a report is not an active page.
    if ((page?.path ?? adminLandingPath) != location ||
        path != null && path != location) {
      _opened = false;
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context);
    final target = ref.watch(serverTargetProvider);
    final insecure = switch (target) {
      ConfiguredServer(:final uri) => !isSecureForAdmin(uri),
      _ => false,
    };
    final grants = ref.watch(shellCapabilitiesProvider);
    final access = ref.watch(connectedAccessProvider);
    final client = ref.watch(connectedAccessClientProvider);
    if (!identical(_openedFor, client)) _opened = false;
    if (path == location &&
        page != null &&
        !insecure &&
        widget.area.allows(page, grants)) {
      _opened = true;
      _openedFor = client;
      return Builder(key: ObjectKey(access), builder: page.builder);
    }
    final waiting =
        !insecure &&
        (access is AccessLoading ||
            grants != null &&
                (path != location ||
                    page == null && widget.area.firstAllowed(grants) != null));
    final unavailable =
        insecure ||
        grants == null &&
            (access is AccessUnavailable && !access.refused ||
                access is AccessDisconnected);
    final workContinues =
        _opened &&
        !waiting &&
        !unavailable &&
        location == adminStaticDataPath &&
        ref.watch(
          adminSessionProvider.select(
            (session) => session.view.job?.admitted == true,
          ),
        );
    final heading = waiting
        ? l10n.adminAccessChecking
        : unavailable
        ? l10n.adminAccessUnavailable
        : _opened
        ? l10n.adminAccessRevoked
        : l10n.adminAccessDenied;
    final detail = waiting
        ? l10n.adminAccessCheckingDetail
        : insecure
        ? l10n.adminAccessNeedsHttps
        : unavailable
        ? l10n.adminAccessUnavailableDetail
        : _opened
        ? l10n.adminAccessRevokedDetail
        : l10n.adminAccessDeniedDetail;
    return SettingsPhoneControls(
      child: Padding(
        padding: const EdgeInsets.all(EmberSpace.xl),
        child: Focus(
          key: ValueKey(heading),
          focusNode: _messageFocus,
          autofocus: true,
          child: Semantics(
            liveRegion: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(heading, style: EmberType.headline),
                ),
                const SizedBox(height: EmberSpace.sm),
                Text(detail),
                if (workContinues) Text(l10n.adminAccessWorkContinues),
                if (!waiting && !insecure)
                  TextButton(
                    onPressed: unavailable
                        ? ref.read(connectedAccessProvider.notifier).refresh
                        : () => context.go(shellRootPath),
                    child: Text(
                      unavailable ? l10n.adminAccessRetry : l10n.notFoundHome,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
