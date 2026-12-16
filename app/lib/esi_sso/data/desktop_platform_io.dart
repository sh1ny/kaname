import 'dart:developer' as developer;
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

import 'account_types.dart';
import 'device_store.dart';
import 'native_account.dart';

/// Returns only a directory the runner has excluded from device transfers.
/// Failure disables saving. Never retry under a backup-eligible directory.
Future<Directory> phoneInstallationDirectory() async {
  const channel = MethodChannel('io.github.sh1ny.kaname/installation');
  final path = await channel.invokeMethod<String>('excludedDirectory');
  if (path == null || !p.isAbsolute(path)) {
    throw StateError('No private directory');
  }
  return Directory(path);
}

/// The supported desktop runtimes have a separate credential-only store.
bool get hasDesktopHolder =>
    Platform.isLinux || Platform.isWindows || Platform.isMacOS;

/// Opens the OS-backed credential runtime and fails closed if it is locked.
Future<DesktopAccount?> openDesktopHolder() async {
  if (!hasDesktopHolder) return null;
  DeviceStore? store;
  http.Client? client;
  try {
    final support = await getApplicationSupportDirectory();
    store = await DeviceStore.open(
      Directory(p.join(support.path, 'esi-credentials')),
      const PlatformKeyring(),
      diagnostic: (message) => developer.log(message, name: 'kaname.esi_sso'),
    );
    client = http.Client();
    return NativeAccount(
      store: store,
      httpClient: client,
      launch: (uri) => launchUrl(uri, mode: LaunchMode.externalApplication),
    );
  } on Object {
    client?.close();
    await store?.close();
    return null;
  }
}

/// Adapts secure storage to exact-name operations for the desktop journal.
///
/// Windows cannot reliably confirm that a key is absent. Its legacy lookup
/// can treat an inaccessible file as missing, so a failed delete stays
/// tracked until a later delete succeeds.
final class PlatformKeyring implements DeviceSecrets {
  /// Keeps the existing desktop vault options and isolates phone entries.
  const PlatformKeyring();
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(
      storageNamespace: 'kaname_connected',
      resetOnError: false,
    ),
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.unlocked_this_device,
    ),
  );

  @override
  Future<String?> read(String name) => _storage.read(key: name);

  @override
  Future<void> write(String name, String secret) =>
      _storage.write(key: name, value: secret);

  @override
  Future<void> delete(String name) => _storage.delete(key: name);

  @override
  Future<bool> contains(String name) async {
    if (Platform.isWindows) {
      throw StateError('Cannot confirm secure storage entry is absent');
    }
    return _storage.containsKey(key: name);
  }
}
