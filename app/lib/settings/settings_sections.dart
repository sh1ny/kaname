/// Canonical Settings destinations and the bookmarked addresses they replace.
library;

import '../access_control/logic/access_visibility.dart';

/// The Settings landing page.
const String settingsPath = '/settings/appearance';

/// Own characters and sessions on the connected server.
const String accountPath = '/settings/account';

/// The session list on the account page, never a different route.
const String devicesLocation = '$accountPath#devices';

/// Health and the game data available to this device.
const String serverSectionLocation = '/settings/server';

/// Opens and focuses the device's game-data heading.
const String gameDataSectionLocation = '$serverSectionLocation#game-data';

/// The desktop's own EVE registration and reading controls.
const String thisComputerPath = '/settings/this-computer';

/// The original address of the static data change report.
const String legacyStaticDataReportPath = '/settings/static-data/report';

/// The capability-gated install game data page.
const String adminStaticDataPath = '/admin/static-data';

/// The capability-gated static data change report.
const String adminStaticDataReportPath = '$adminStaticDataPath/report';

/// The desktop and phone app's own executable shortcuts.
const String keyboardPath = '/settings/keyboard';

/// The app, its game data and its licences.
const String aboutPath = '/settings/about';

/// The licence list keeps its original bookmark.
const String licencesPath = '/settings/licences';

/// Internal focus target when returning from the licence list to About.
const String aboutLicencesFocus = '$aboutPath#licences';

/// Own EVE requests for the exact signed-in viewer.
const String ownRequestsPath = '/settings/eve-requests';

/// The canonical address for an old Settings bookmark, or null if unchanged.
///
/// Every query value is preserved. Only the game-data heading still uses a
/// fragment; account and server bookmarks become their own pages.
Uri? canonicalSettingsLocation(Uri uri, {required bool standalone}) {
  if (uri.path == accessManagementPath) return uri.replace(path: corpPath);
  if (uri.path == legacyStaticDataReportPath) {
    return uri.replace(path: adminStaticDataReportPath);
  }
  if (uri.path != '/settings') return null;
  return switch (uri.fragment) {
    'server' => uri.removeFragment().replace(path: serverSectionLocation),
    'game-data' => uri.replace(path: serverSectionLocation),
    'account' => uri.removeFragment().replace(
      path: standalone ? thisComputerPath : accountPath,
    ),
    _ => uri.removeFragment().replace(path: settingsPath),
  };
}
