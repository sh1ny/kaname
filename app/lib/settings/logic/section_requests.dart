import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../admin/admin_paths.dart';
import '../settings_sections.dart';

/// Moves focus to a Settings destination even when its address is unchanged.
final settingsSectionRequestProvider = NotifierProvider<SectionRequests, Uri?>(
  SectionRequests.new,
);

/// Owns the current Settings focus request, not a browser history entry.
final class SectionRequests extends Notifier<Uri?> {
  @override
  Uri? build() => null;

  @override
  bool updateShouldNotify(Uri? previous, Uri? next) => true;

  /// Requests the heading at [location] if the split Settings pages own it.
  bool requestFor(String location) {
    final uri = Uri.parse(location);
    if (!const {
      settingsPath,
      keyboardPath,
      serverSectionLocation,
      aboutPath,
      ownRequestsPath,
      thisComputerPath,
      adminStaticDataPath,
      routeTotalsPath,
    }.contains(uri.path)) {
      return false;
    }
    state = uri;
    return true;
  }
}
