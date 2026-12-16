import 'dart:developer' as developer;
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

import 'account_types.dart';
import 'desktop_return.dart';
import 'device_store.dart';
import 'native_account.dart';
import 'native_installation.dart';
import 'native_return.dart';
import 'native_session_store.dart';

/// Creates the process listener when a desktop request needs one.
DesktopListener? desktopListener() => DesktopReturn();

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

/// Open the installation once, before either credential owner starts work.
Future<NativeInstallation> openNativeInstallation() async {
  NativeSessionStore? opened;
  Future<Directory> location() async => hasDesktopHolder
      ? Directory(
          p.join(
            (await getApplicationSupportDirectory()).path,
            'esi-credentials',
          ),
        )
      : await phoneInstallationDirectory();
  Future<NativeSessionStore> open() async {
    return opened = await NativeSessionStore.open(
      await location(),
      const PlatformKeyring(),
    );
  }

  try {
    await open();
  } on Object {
    // The account can still be used in memory. An explicit retry reopens it.
  }
  return NativeInstallation(
    store: opened,
    phone: !hasDesktopHolder,
    localTest: const bool.fromEnvironment('KANAME_LOCAL_SESSION_TEST'),
    reopen: open,
    sessionAbsent: () async {
      const keys = PlatformKeyring();
      final key = SessionSlot.session.key;
      if (!hasDesktopHolder) return !await keys.contains(key);
      final lease = await InstallationLease.acquire(await location(), keys);
      try {
        return !await lease.run((keys) => keys.contains(key));
      } finally {
        await lease.close();
      }
    },
    openHolder: hasDesktopHolder ? () => _holder(opened) : null,
  );
}

Future<DesktopAccount?> _holder(NativeSessionStore? installation) async {
  DeviceStore? store;
  http.Client? client;
  void diagnostic(String message) =>
      developer.log(message, name: 'kaname.esi_sso');
  try {
    if (installation == null) {
      final support = await getApplicationSupportDirectory();
      store = await DeviceStore.open(
        Directory(p.join(support.path, 'esi-credentials')),
        const PlatformKeyring(),
        diagnostic: diagnostic,
      );
    } else {
      store = await installation.lease?.openHolder(diagnostic: diagnostic);
      if (store == null) return null;
    }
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
