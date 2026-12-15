import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The access administration page under Settings.
const accessManagementPath = '/settings/access';

/// The Admin area landing, which waits for the current viewer's grants.
const adminLandingPath = '/admin';

/// Whether visiting [path] requires fresh access confirmation.
bool isAccessDestination(String path) =>
    path == accessManagementPath ||
    path == adminLandingPath ||
    path.startsWith('$adminLandingPath/');

/// The current visible route, or null when the app or the gate hides it.
final connectedAccessVisibilityProvider =
    NotifierProvider<ConnectedAccessVisibility, String?>(
      ConnectedAccessVisibility.new,
    );

/// Records route changes without coupling access refresh to widget lifetimes.
final class ConnectedAccessVisibility extends Notifier<String?> {
  @override
  String? build() => null;

  /// Sets the visible route's path, dropping query and fragment changes.
  void show(String? path) {
    if (path != state) state = path;
  }
}
