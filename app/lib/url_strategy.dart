import 'package:flutter_web_plugins/url_strategy.dart';

/// Builds a [PathUrlStrategy] from where it reads the address and whether
/// it keeps the fragment: the signature of [PathUrlStrategy.new].
typedef PathStrategyFactory = UrlStrategy Function(
  PlatformLocation location,
  bool includeHash,
);

/// The app's URL strategy: plain paths that keep the fragment, so a Settings
/// section address such as `/settings#server` reaches the router whole
/// (design D10; `PathUrlStrategy` drops the fragment unless asked).
///
/// [create] stands in for [PathUrlStrategy.new] in tests.
UrlStrategy kanameUrlStrategy({
  PathStrategyFactory create = PathUrlStrategy.new,
}) => create(BrowserPlatformLocation(), true);
