import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The access administration page under Settings.
const accessManagementPath = '/settings/access';

/// The Settings route currently displaying presentation grants, if foreground.
final connectedAccessVisibilityProvider =
    NotifierProvider<ConnectedAccessVisibility, String?>(
      ConnectedAccessVisibility.new,
    );

/// Records route changes without coupling access refresh to widget lifetimes.
final class ConnectedAccessVisibility extends Notifier<String?> {
  @override
  String? build() => null;

  /// Sets the foreground path, or clears it when Settings is not visible.
  void show(String? path) => state = path;
}
