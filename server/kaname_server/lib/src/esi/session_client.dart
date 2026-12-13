/// Coarse display hints, never authorization inputs. No request text survives
/// classification, including unrecognized or contradictory identifiers.
final class SessionClient {
  const SessionClient._(this.family, this.system);

  /// Native sign-in describes the app, not the browser that opened EVE.
  factory SessionClient.native(Object? system) =>
      SessionClient._('app', switch (system) {
        'android' ||
        'ios' ||
        'windows' ||
        'macos' ||
        'linux' ||
        'chromeos' => system as String,
        _ => null,
      });

  /// Classifies one bounded User-Agent at web callback time. Specific products
  /// advertise compatibility tokens for other browsers and systems.
  factory SessionClient.browser(String? header) {
    if (header == null ||
        header.length > 1024 ||
        header.contains(', Mozilla/')) {
      return const SessionClient._('browser', null);
    }
    final edge =
        header.contains('Edg/') ||
        header.contains('EdgA/') ||
        header.contains('EdgiOS/') ||
        header.contains('Edge/');
    final opera = header.contains('OPR/') || header.contains('Opera/');
    final firefox = header.contains('Firefox/') || header.contains('FxiOS/');
    final chrome = header.contains('Chrome/') || header.contains('CriOS/');
    final family = switch ((edge, opera, firefox, chrome)) {
      (true, false, false, _) => 'edge',
      (false, true, false, _) => 'opera',
      (false, false, true, false) => 'firefox',
      (false, false, false, true) => 'chrome',
      (false, false, false, false) when header.contains('Safari/') => 'safari',
      _ => 'browser',
    };
    final ios =
        header.contains('iPhone') ||
        header.contains('iPad') ||
        header.contains('iPod');
    final android = header.contains('Android');
    final system = switch ((
      ios,
      android,
      header.contains('Windows'),
      header.contains('CrOS'),
      header.contains('Macintosh') || header.contains('Mac OS X'),
      header.contains('Linux'),
    )) {
      (true, false, false, false, _, false) => 'ios',
      (false, true, false, false, false, _) => 'android',
      (false, false, true, false, false, false) => 'windows',
      (false, false, false, true, false, _) => 'chromeos',
      (false, false, false, false, true, false) => 'macos',
      (false, false, false, false, false, true) => 'linux',
      _ => null,
    };
    return SessionClient._(family, system);
  }

  /// Browser family, `browser` when unknown, or `app` for native clients.
  final String family;

  /// Recognized system family, if any.
  final String? system;
}
