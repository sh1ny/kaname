import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../esi_sso/logic/account.dart';
import '../../l10n/generated/app_localizations.dart';
import '../logic/access_visibility.dart';
import '../logic/connected_access.dart';
import '../logic/corp.dart';
import 'corp_lists.dart';
import 'corp_notice.dart';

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
    if (path != null && access is AccessReady && access.summary.managesGroups) {
      if (access.summary.groupProtocol != 1) {
        return CorpNotice(l.corpOldServer, l.corpOldServerDetail);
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
          return CorpNotice(l.gateCheckingAccess, l.corpCheckingDetail);
        }
        final view = ref.watch(corpProvider);
        if (!view.groups.loading) {
          _protected = view.groups.rows.firstOrNull?.isProtected == true
              ? scope.group
              : null;
        }
        if (view.missing) {
          final admin = access.allows(accessAdminPermission);
          return CorpNotice(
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
    return CorpRefusal(opened: opened);
  }
}
