import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../esi_sso/logic/account.dart';
import '../logic/access_visibility.dart';
import '../logic/connected_access.dart';
import 'corp_notice.dart';
import 'sharing_policy_view.dart';

/// What members are asked to share, for people who may change it.
///
/// Until the server confirms that right, the page shows no title and no data.
final class SharingPolicyScreen extends ConsumerStatefulWidget {
  /// Creates the page.
  const SharingPolicyScreen({super.key});

  @override
  ConsumerState<SharingPolicyScreen> createState() =>
      _SharingPolicyScreenState();
}

class _SharingPolicyScreenState extends ConsumerState<SharingPolicyScreen> {
  Object? _openedFor;

  @override
  Widget build(BuildContext context) {
    final path = ref.watch(connectedAccessVisibilityProvider);
    final access = ref.watch(connectedAccessProvider);
    final viewer = ref.watch(connectedAccountSessionProvider);
    final binding = viewer == null ? null : (viewer.origin, viewer.credential);
    if (binding != _openedFor) _openedFor = null;
    if (path != null && path != sharingPolicyPath) {
      _openedFor = null;
      return const SizedBox.shrink();
    }
    if (path == null || !access.allows(sharingPolicyPermission)) {
      return CorpRefusal(opened: _openedFor != null);
    }
    _openedFor = binding;
    return const SharingPolicyView();
  }
}
