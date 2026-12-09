/// Keeps the server address a pilot chose with Change on this device.
library;

import 'package:shared_preferences/shared_preferences.dart';

/// The only key the server address uses in `shared_preferences`.
const String serverAddressKey = 'kaname.server_url';

/// The allow-list handed to [SharedPreferencesWithCache].
const Set<String> serverAddressAllowList = {serverAddressKey};

/// Thrown by a [ServerAddressStore] that cannot persist an address.
final class ServerAddressUnavailableException implements Exception {
  /// Creates the exception.
  const ServerAddressUnavailableException();

  @override
  String toString() =>
      'ServerAddressUnavailableException: address storage is unavailable';
}

/// Reads and persists the chosen server address.
///
/// Plain Dart with no Riverpod (ADR 0010), so `main()` can open it before
/// `runApp`. Carried constraint C8: `shared_preferences` holds UI preferences
/// only; the address is a device setting, never member or organisation data.
abstract interface class ServerAddressStore {
  /// Returns the stored address, or `null` when none was stored.
  ///
  /// Never throws.
  String? read();

  /// Persists [address], which the caller has already validated.
  ///
  /// Throws if it could not be saved.
  Future<void> save(String address);
}

/// A [ServerAddressStore] backed by [SharedPreferencesWithCache].
final class SharedPreferencesServerAddressStore implements ServerAddressStore {
  /// Wraps an already created [preferences] cache, created with
  /// [serverAddressAllowList].
  const SharedPreferencesServerAddressStore(this._preferences);

  /// Creates the cache, allow-listing only [serverAddressKey], and wraps it.
  ///
  /// Throws if the platform storage cannot be opened; callers fall back to
  /// [UnavailableServerAddressStore].
  static Future<SharedPreferencesServerAddressStore> create() async {
    final preferences = await SharedPreferencesWithCache.create(
      cacheOptions: const SharedPreferencesWithCacheOptions(
        allowList: serverAddressAllowList,
      ),
    );
    return SharedPreferencesServerAddressStore(preferences);
  }

  final SharedPreferencesWithCache _preferences;

  @override
  String? read() {
    try {
      return _preferences.getString(serverAddressKey);
    } on Object {
      // A value of an unexpected type reads as no stored address.
      return null;
    }
  }

  @override
  Future<void> save(String address) =>
      _preferences.setString(serverAddressKey, address);
}

/// A [ServerAddressStore] used when platform storage could not be opened.
///
/// Reads nothing and fails every save with
/// [ServerAddressUnavailableException].
final class UnavailableServerAddressStore implements ServerAddressStore {
  /// Creates the unavailable store.
  const UnavailableServerAddressStore();

  @override
  String? read() => null;

  @override
  Future<void> save(String address) =>
      Future.error(const ServerAddressUnavailableException());
}
