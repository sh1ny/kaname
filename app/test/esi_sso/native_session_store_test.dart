import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kaname_app/esi_sso/data/desktop_platform_io.dart';
import 'package:kaname_app/esi_sso/data/device_store.dart';
import 'package:kaname_app/esi_sso/data/native_session_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    test(
      'A $platform save uses device-bound storage without destructive reset',
      () async {
        debugDefaultTargetPlatformOverride = platform;
        addTearDown(() {
          debugDefaultTargetPlatformOverride = null;
          messenger.setMockMethodCallHandler(channel, null);
        });
        final calls = <MethodCall>[];
        messenger.setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          return null;
        });
        await const PlatformKeyring().write(
          'kaname/connected/session-v1',
          'synthetic',
        );
        final write = calls.single;
        expect(write.method, 'write');
        expect(
          write.arguments,
          containsPair('key', 'kaname/connected/session-v1'),
        );
        final options = write.arguments as Map<Object?, Object?>;
        if (platform == TargetPlatform.android) {
          expect(
            options['options'],
            containsPair('storageNamespace', 'kaname_connected'),
          );
          expect(options['options'], containsPair('resetOnError', 'false'));
        } else {
          expect(
            options['options'],
            containsPair('accessibility', 'unlocked_this_device'),
          );
          expect(options['options'], containsPair('synchronizable', 'false'));
        }
      },
    );
  }
  test(
    'A refused backup exclusion does not fall back to app support',
    () async {
      const pathChannel = MethodChannel('io.github.sh1ny.kaname/installation');
      messenger.setMockMethodCallHandler(pathChannel, (call) async {
        throw PlatformException(code: 'excluded-directory-unavailable');
      });
      addTearDown(() => messenger.setMockMethodCallHandler(pathChannel, null));
      await expectLater(
        phoneInstallationDirectory(),
        throwsA(isA<PlatformException>()),
      );
    },
  );

  test('A different installation has the storage bytes', () async {
    final dir = await _directory();
    final backend = _Keyring();
    final saved = await NativeSessionStore.open(dir, backend);
    final original = saved.slot(SessionSlot.session);
    await saved.close();
    backend.values[SessionSlot.session.key] = 'surviving value';
    backend.values[SessionSlot.attempt.key] = 'surviving proof';
    final other = await NativeSessionStore.open(await _directory(), backend);
    addTearDown(other.close);
    expect(
      other.slot(SessionSlot.session).generation,
      isNot(original.generation),
    );
    for (final slot in SessionSlot.values) {
      expect(other.slot(slot).state, SlotState.empty);
    }
    expect(backend.reads, isEmpty);
    expect(backend.values[SessionSlot.attempt.key], 'surviving proof');
    expect(backend.values[SessionSlot.session.key], 'surviving value');
  });

  test(
    'Damaged data and a failed holder do not replace surviving keys',
    () async {
      final backend = _Keyring();
      backend.values['kaname/esi-install-key'] = 'damaged';
      backend.values[SessionSlot.session.key] = 'damaged session';
      final store = await NativeSessionStore.open(await _directory(), backend);
      addTearDown(store.close);
      await expectLater(store.lease!.openHolder(), throwsStateError);
      expect(store.slot(SessionSlot.session).state, SlotState.empty);
      expect(backend.values, {
        'kaname/esi-install-key': 'damaged',
        SessionSlot.session.key: 'damaged session',
      });
    },
  );
}

Future<Directory> _directory() async {
  final dir = await Directory.systemTemp.createTemp('kaname-session-');
  addTearDown(() => dir.delete(recursive: true));
  return dir;
}

final class _Keyring implements DeviceSecrets {
  final values = <String, String>{};
  final reads = <String>[];
  @override
  Future<String?> read(String name) async {
    reads.add(name);
    return values[name];
  }

  @override
  Future<void> write(String name, String secret) async => values[name] = secret;
  @override
  Future<bool> contains(String name) async => values.containsKey(name);
  @override
  Future<void> delete(String name) async => values.remove(name);
}
