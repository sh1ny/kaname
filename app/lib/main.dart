import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';

import 'app.dart';
import 'esi_sso/data/desktop_platform.dart';
import 'esi_sso/logic/native_installation.dart';
import 'server/data/server_address.dart';
import 'server/data/server_address_store.dart';
import 'server/logic/server_status.dart';
import 'settings/data/app_version_source.dart';
import 'settings/data/theme_preference_store.dart';
import 'settings/logic/app_version.dart';
import 'settings/logic/theme_choice_notifier.dart';
import 'static_data/data/bundle_store.dart';
import 'static_data/data/platform_bundle_store.dart';
import 'static_data/data/unavailable_bundle_store.dart';
import 'static_data/logic/static_data_notifier.dart';
import 'url_strategy.dart';

/// Starts the app.
///
/// Everything the first frame needs is ready before [runApp]: the bundled font
/// licences are registered (a missing asset fails startup instead of shipping
/// unlicensed fonts), the URL strategy is set to plain paths that keep the
/// fragment, the stored theme choice is opened (falling back to a store whose
/// saves fail when platform storage cannot be opened), the app version is
/// read, the server address inputs and stored address are opened and the bundle
/// store is opened.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await EmberFonts.registerLicences();
  setUrlStrategy(kanameUrlStrategy());

  final ThemePreferenceStore store = await _openThemeStore();
  final version = await PackageInfoAppVersionSource().read();
  final addressInputs = ServerAddress(
    isWeb: kIsWeb,
    isDebug: kDebugMode,
    define: const String.fromEnvironment('KANAME_SERVER_URL'),
    base: Uri.base,
  );
  final addressStore = await _openAddressStore();
  final installation = await openNativeInstallation();

  final bundleOpener = createPlatformBundleOpener();
  final bundleStore = await _openBundleStore(bundleOpener);

  runApp(
    ProviderScope(
      overrides: [
        nativeInstallationProvider.overrideWithValue(installation),
        serverAddressInputsProvider.overrideWithValue(addressInputs),
        serverAddressStoreProvider.overrideWithValue(addressStore),
        themePreferenceStoreProvider.overrideWithValue(store),
        appVersionProvider.overrideWithValue(version),
        bundleOpenerProvider.overrideWithValue(bundleOpener),
        bundleStoreProvider.overrideWithValue(bundleStore),
      ],
      child: const KanameApp(),
    ),
  );
}

Future<ThemePreferenceStore> _openThemeStore() async {
  try {
    return await SharedPreferencesThemePreferenceStore.create();
  } on Object {
    return const FallbackThemePreferenceStore();
  }
}

/// The store for the address chosen with Change, or one that keeps nothing
/// when platform storage cannot be opened.
Future<ServerAddressStore> _openAddressStore() async {
  try {
    return await SharedPreferencesServerAddressStore.create();
  } on Object {
    return const UnavailableServerAddressStore();
  }
}

/// The device's bundle store, or one that keeps nothing when the platform's
/// cannot be opened; the bundle is then used from memory and downloaded
/// again at the next start.
Future<BundleStore> _openBundleStore(BundleOpener opener) async {
  try {
    return await createPlatformBundleStore(opener);
  } on Object {
    return const UnavailableBundleStore();
  }
}
