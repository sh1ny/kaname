/// The addresses of Settings' sections (design D10).
///
/// A control that leads to where something is fixed opens one of these: the
/// character chip while signed out, and each status-bar problem.
library;

/// The path of the Settings page.
const String _settingsPath = '/settings';

/// Whether [location] is the Settings page itself, whatever its fragment,
/// and not a page above it such as the licences.
bool isSettingsPage(Uri location) => location.path == _settingsPath;

/// The sections that have an address, by fragment.
enum SettingsSectionId {
  /// The server section.
  server('server'),

  /// The account section.
  account('account'),

  /// The game data section.
  gameData('game-data');

  const SettingsSectionId(this.fragment);

  /// The fragment that names the section in an address.
  final String fragment;

  /// The section's address.
  String get location => '$_settingsPath#$fragment';

  /// The section [location] names, or null when it names none: another
  /// page, no fragment or an unknown one.
  static SettingsSectionId? of(Uri location) {
    if (location.path != _settingsPath || !location.hasFragment) return null;
    for (final section in values) {
      if (section.fragment == location.fragment) return section;
    }
    return null;
  }
}

/// The server section of Settings.
const String serverSectionLocation = '/settings#server';

/// The account section of Settings.
const String accountSectionLocation = '/settings#account';

/// The game data section of Settings.
const String gameDataSectionLocation = '/settings#game-data';
