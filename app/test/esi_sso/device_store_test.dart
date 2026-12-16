import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kaname_app/esi_sso/data/device_store.dart';
import 'package:path/path.dart' as p;

Future<String> _probe(Directory dir) async {
  final sdk = Platform.environment['FLUTTER_ROOT'];
  final process = await Process.run(
    sdk == null
        ? 'dart'
        : p.join(
            sdk,
            'bin',
            'cache',
            'dart-sdk',
            'bin',
            Platform.isWindows ? 'dart.exe' : 'dart',
          ),
    [
      p.absolute('test', 'esi_sso', 'support', 'lock_probe.dart'),
      p.join(dir.path, 'esi-holder.lock'),
    ],
    workingDirectory: dir.path,
  );
  expect(process.exitCode, 0, reason: process.stderr.toString());
  return process.stdout.toString().trim();
}

void main() {
  late Directory dir;
  late _WholeMap backend;
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('kaname-lease-');
    addTearDown(() => dir.delete(recursive: true));
    backend = _WholeMap();
  });

  test('The desktop also holds EVE access', () async {
    final store = await DeviceStore.open(dir, backend);
    addTearDown(store.close);
    final first = store.newProof(17);
    await backend.entered.future;
    final second = store.newProof(18);
    final held = await _probe(dir);
    backend.resume.complete();
    final proofs = await Future.wait([first, second]);
    expect(held, 'held');
    for (final digest in proofs) {
      expect(backend.map.keys, contains(endsWith('/$digest')));
    }
    expect(backend.map['kaname/esi-install-key'], store.installKey);
  });

  test(
    'The holder and connected session share one writer through failure',
    () async {
      final lease = await InstallationLease.acquire(dir, backend);
      addTearDown(lease.close);
      final store = await lease.openHolder();
      final first = store.newProof(19);
      await backend.entered.future;
      await expectLater(DeviceStore.open(dir, backend), throwsStateError);
      const key = 'kaname/connected/session-v1';
      final save = lease.run((keys) => keys.write(key, 'new'));
      backend.resume.complete();
      await save;
      final digest = await first;
      expect(backend.map[key], 'new');
      backend.failRead = key;
      await expectLater(lease.run((keys) => keys.read(key)), throwsStateError);
      await lease.run((keys) => keys.delete(key));
      await store.close();
      expect(await _probe(dir), 'held');
      expect(backend.map.keys, contains(endsWith('/$digest')));
      expect(backend.map[key], isNull);
      expect(backend.map['kaname/esi-install-key'], store.installKey);
      await lease.close();
      expect(await _probe(dir), 'free');
      await expectLater(
        lease.run((keys) => keys.write(key, 'late')),
        throwsStateError,
      );
      expect(backend.map[key], isNull);
    },
  );

  test('A caller giving up does not release a pending mutation', () async {
    final store = await DeviceStore.open(dir, backend);
    final deadline = Completer<String>();
    final proof = store.newProof(22);
    await backend.entered.future;
    final reply = Future.any([proof, deadline.future]);
    deadline.complete('unavailable');
    expect(await reply, 'unavailable');
    final closed = store.close();
    final held = await _probe(dir);
    backend.resume.complete();
    final digest = await proof;
    await closed;
    expect(held, 'held');
    expect(await _probe(dir), 'free');
    expect(backend.map.keys, contains(endsWith('/$digest')));
  });
}

// Models a backend which replaces the entire file even for an exact write.
final class _WholeMap implements DeviceSecrets {
  Map<String, String> map = {};
  final entered = Completer<void>();
  final resume = Completer<void>();
  String? failRead;
  @override
  Future<String?> read(String name) async {
    if (failRead == name) throw StateError('unreadable');
    return map[name];
  }

  @override
  Future<void> write(String name, String secret) async {
    final snapshot = {...map, name: secret};
    if (name.startsWith('kaname/esi-proof/') && !entered.isCompleted) {
      entered.complete();
      await resume.future;
    }
    map = snapshot;
  }

  @override
  Future<bool> contains(String name) async => map.containsKey(name);
  @override
  Future<void> delete(String name) async => map.remove(name);
}
