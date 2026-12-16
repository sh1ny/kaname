import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kaname_app/esi_sso/data/desktop_platform_io.dart';
import 'package:kaname_app/esi_sso/data/device_store.dart';
import 'package:kaname_app/esi_sso/data/native_installation.dart';
import 'package:kaname_app/esi_sso/data/native_records.dart';
import 'package:kaname_app/esi_sso/data/native_session_store.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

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
  test(
    'The holder and a repaired journal share the original installation lock',
    () async {
      final directory = await _directory();
      final path = p.join(directory.path, 'connected.sqlite');
      sqlite3.open(path)
        ..userVersion = 99
        ..close();
      final keys = _Keyring();
      final native = await openNativeInstallation(
        directory: directory,
        keys: keys,
      );
      expect(native.store, isNull);
      final holder = await native.openHolder!();
      expect(holder, isNotNull);
      addTearDown(holder!.close);
      expect(await native.sessionAbsent!(), isTrue);
      sqlite3.open(path)
        ..userVersion = 0
        ..close();
      final repaired = await native.reopen!() as NativeSessionStore;
      addTearDown(repaired.close);
      const slot = SessionSlot.session;
      final base = Uri.parse('https://kaname.test/api/');
      await repaired.save(repaired.slot(slot), SavedSession(base, 'b' * 43));
      expect(await native.sessionAbsent!(), isFalse);
      expect(await repaired.restore(slot, base), isA<SavedSession>());
    },
  );

  test('Malformed metadata cannot name an eligible generation', () async {
    final directory = await _directory();
    final keys = _Keyring();
    final store = await NativeSessionStore.open(directory, keys);
    addTearDown(store.close);
    final db = sqlite3.open(p.join(directory.path, 'connected.sqlite'));
    addTearDown(db.close);
    db.execute(
      "UPDATE installation SET session_state='eligible', session_generation='x', session_target='not a digest'",
    );
    expect(() => store.slot(SessionSlot.session), throwsFormatException);
    expect(keys.reads, isEmpty);
  });
  group('Connected installation', () {
    final base = Uri.parse('https://kaname.test/api/');
    final old = 'a' * 43;
    final fresh = 'b' * 43;
    const session = SessionSlot.session;
    const attempt = SessionSlot.attempt;
    late NativeSessionStore store;
    late _Keyring keys;
    late Directory directory;
    Future<void> restart() async {
      await store.close();
      store = await NativeSessionStore.open(directory, keys);
    }

    Future<SlotEntry?> save(String bearer) =>
        store.save(store.slot(session), SavedSession(base, bearer));
    Future<String?> read() async =>
        switch (await store.restore(session, base)) {
          SavedSession(:final bearer) => bearer,
          null => null,
          _ => fail('A phone attempt was read as a bearer'),
        };
    setUp(() async {
      directory = await _directory();
      keys = _Keyring();
      store = await NativeSessionStore.open(directory, keys);
      addTearDown(() => store.close());
    });

    test('An old keyring snapshot cannot replace a newer session at the same address', () async {
      await save(old);
      final stale = keys.values[session.key]!;
      await save(fresh);
      keys.values[session.key] = stale;
      await restart();
      await expectLater(read(), throwsFormatException);
      expect(keys.values[session.key], stale);
    });

    test('Storage unlocks after replacement', () async {
      final saved = (await save(old))!;
      final refused = await store.fence(session, saved);
      expect(refused!.rollback(), isTrue);
      expect(await read(), old);
      keys.locked = true;
      final submitted = await store.fence(session, saved);
      expect(submitted, isNotNull);
      await expectLater(save(fresh), throwsStateError);
      expect(submitted!.rollback(), isFalse);
      expect(keys.values[session.key], contains(old));
      await restart();
      keys.locked = false;
      expect(await read(), isNull);
      expect(keys.values, isEmpty);
      final replacement = await save(fresh);
      await restart();
      expect(await read(), fresh);
      expect(store.slot(session), replacement);
    });

    for (final saving in [true, false]) {
      test(
        'A contended restore leaves the live owner free to ${saving ? "save" : "roll back"}',
        () async {
          final original = (await save(old))!;
          final other = await NativeSessionStore.open(directory, keys);
          addTearDown(other.close);
          if (saving) {
            keys.pauseWrite();
            final pending = save(fresh);
            await keys.entered!.future;
            try {
              await expectLater(other.restore(session, base), throwsStateError);
            } finally {
              keys.release!.complete();
            }
            expect(await pending, isNotNull);
            expect(await read(), fresh);
          } else {
            final fence = await store.fence(session, original);
            await expectLater(other.restore(session, base), throwsStateError);
            expect(fence!.rollback(), isTrue);
            expect(await read(), old);
          }
        },
      );
    }

    test('An old save finishes last', () async {
      final initial = (await save(old))!;
      keys.pauseWrite();
      final slow = save(fresh);
      await keys.entered!.future;
      final winner = save('c' * 43);
      final newest = save('d' * 43);
      keys.release!.complete();
      expect(await slow, isNull);
      expect(await winner, isNull);
      expect(await newest, isNotNull);
      expect(await store.retire(session, initial), isFalse);
      expect(await read(), 'd' * 43);
      expect(keys.writes, 3);
      await restart();
      expect(await read(), 'd' * 43);
    });

    test(
      'Another process may retire but cannot publish or touch bytes',
      () async {
        final first = (await save(old))!;
        final other = await NativeSessionStore.open(directory, keys);
        addTearDown(other.close);
        expect(other.lease, isNull);
        final before = keys.reads.length;
        await expectLater(other.restore(session, base), throwsStateError);
        await expectLater(
          other.save(first, SavedSession(base, fresh)),
          throwsStateError,
        );
        expect(await other.retire(session, first), isTrue);
        expect(keys.reads.length, before);
        expect(keys.values[session.key], contains(old));
        expect(await read(), isNull);
        expect(keys.values, isEmpty);
      },
    );

    test(
      'A withheld read cannot cross retirement or a server change',
      () async {
        final first = (await save(old))!;
        keys.pauseRead();
        final pending = read();
        await keys.entered!.future;
        final retired = store.retire(session, first);
        keys.release!.complete();
        expect(await pending, isNull);
        expect(await retired, isTrue);
        await save(fresh);
        final count = keys.reads.length;
        store.matchTarget(Uri.parse('https://kaname.test/other/'));
        expect(keys.reads.length, count);
        store.matchTarget(base);
        expect(await read(), isNull);
      },
    );

    test('An in-flight save cannot publish after A to B to A', () async {
      keys.pauseWrite();
      final oldWrite = save(old);
      await keys.entered!.future;
      store.matchTarget(base.replace(path: '/changed/'));
      store.matchTarget(base);
      keys.release!.complete();
      expect(await oldWrite, isNull);
      await restart();
      expect(await read(), isNull);
    });

    test('A delayed exact delete cannot erase a newer credential', () async {
      final first = (await save(old))!;
      keys.pauseDelete();
      final removed = store.retire(session, first);
      await keys.entered!.future;
      final next = save(fresh);
      keys.release!.complete();
      expect(await removed, isTrue);
      expect(await next, isNotNull);
      expect(await read(), fresh);
    });

    test(
      'Death while suspended does not roll back; revocation stays separate',
      () async {
        final saved = (await save(old))!;
        await store.fence(session, saved);
        await restart();
        expect(await read(), isNull);
        final next = (await save(fresh))!;
        await store.fence(session, next, state: SlotState.revokeOnly);
        await restart();
        expect(await read(), isNull);
        final value = await store.restore(
          session,
          base,
          state: SlotState.revokeOnly,
        );
        expect((value as SavedSession).bearer, fresh);
        expect(
          await store.restore(
            session,
            base.replace(path: '/other/'),
            state: SlotState.revokeOnly,
          ),
          isNull,
        );
      },
    );

    test('Inability to invalidate either copy blocks a replacement', () async {
      final current = (await save(old))!;
      final db = sqlite3.open(p.join(directory.path, 'connected.sqlite'));
      addTearDown(db.close);
      db.execute(
        "CREATE TRIGGER blocked BEFORE UPDATE ON installation BEGIN SELECT RAISE(FAIL,'blocked'); END",
      );
      keys.locked = true;
      await expectLater(store.fence(session, current), throwsStateError);
      expect(store.slot(session), current);
      keys.locked = false;
      expect(await store.fence(session, current), isNotNull);
      expect(keys.values, isEmpty);
    });

    for (final fault in [
      'before',
      'after',
      'readback',
      'publication',
      'delete',
    ]) {
      test('No failed $fault can expose an orphan', () async {
        final first = (await save(old))!;
        keys.fault = fault;
        if (fault == 'publication') {
          final db = sqlite3.open(p.join(directory.path, 'connected.sqlite'));
          addTearDown(db.close);
          db.execute(
            "CREATE TRIGGER blocked BEFORE UPDATE ON installation WHEN NEW.session_state='eligible' BEGIN SELECT RAISE(FAIL,'blocked'); END",
          );
        }
        if (fault == 'delete') {
          await expectLater(store.retire(session, first), throwsStateError);
        } else {
          await expectLater(
            save(fresh),
            throwsA(anyOf(isA<StateError>(), isA<SqliteException>())),
          );
        }
        keys.fault = null;
        await restart();
        expect(await read(), isNull);
        expect(keys.values, isEmpty);
      });
    }

    test('A different installation has the storage bytes', () async {
      await save(old);
      final imported = await NativeSessionStore.open(await _directory(), keys);
      addTearDown(imported.close);
      expect(await imported.restore(session, base), isNull);
      expect(keys.values, isEmpty);
    });

    test(
      'Tampering, excess fields and damaged records never authorize overwrite',
      () async {
        await save(old);
        final json =
            jsonDecode(keys.values[session.key]!) as Map<String, Object?>;
        for (final corrupt in [
          '{',
          'a' * 16385,
          jsonEncode({...json, 'extra': true}),
          jsonEncode({...json, 'version': 2}),
          jsonEncode({...json, 'bearer': 'short'}),
          jsonEncode({...json, 'base': 'https://example.test/data/'}),
          jsonEncode({...json, 'generation': false}),
        ]) {
          keys.values[session.key] = corrupt;
          await expectLater(read(), throwsFormatException);
          expect(keys.values[session.key], corrupt);
        }
        await expectLater(save(fresh), throwsFormatException);
        expect(keys.writes, 1);
      },
    );

    test('Phone approval is bound to the exact actor, action and original deadline', () async {
      final current = (await save(old))!;
      final now = DateTime.utc(2026, 12, 16);
      final wait = SavedApproval(
        base,
        id: 'i' * 43,
        proof: 'p' * 43,
        launch: Uri.parse(
          'https://login.eveonline.com/v2/oauth/authorize/?state=state',
        ),
        action: NativeAction.permission,
        typed: true,
        started: now,
        deadline: now.add(const Duration(minutes: 5)),
        sessionGeneration: current.generation,
        character: '234',
        revision: '7',
        destination: '/account',
      );
      final saved = (await store.save(store.slot(attempt), wait))!;
      await restart();
      final result = await store.restore(attempt, base) as SavedApproval;
      expect(result.proof, wait.proof);
      expect(result.sessionGeneration, current.generation);
      expect(result.destination, wait.destination);
      expect(result.deadline, wait.deadline);
      final bytes = await File(p.join(directory.path, 'connected.sqlite'))
          .readAsBytes();
      for (final text in [
        old,
        wait.id,
        wait.proof,
        base.host,
        wait.launch.host,
      ]) {
        expect(latin1.decode(bytes), isNot(contains(text)));
      }
      final raw = jsonDecode(keys.values[attempt.key]!) as Map<String, Object?>;
      expect(raw.keys, isNot(contains('code')));
      expect(raw.keys, isNot(contains('bearer')));
      for (final change in <String, Object?>{
        'launch': 'https://login.eveonline.com@example.org/',
        'destination': '//example.org/',
        'deadline': now.add(const Duration(hours: 1)).millisecondsSinceEpoch,
        'sessionGeneration': null,
        'revision': false,
        'answer': 'secret',
        'typed': 'true',
        'action': 'redirect',
        'id': 'x',
        'proof': old.substring(1),
      }.entries) {
        keys.values[attempt.key] = jsonEncode({
          ...raw,
          change.key: change.value,
        });
        await expectLater(
          store.restore(attempt, base),
          throwsFormatException,
          reason: change.key,
        );
      }
      keys.values[attempt.key] = jsonEncode(raw);
      final claimed = await store.fence(
        attempt,
        saved,
        state: SlotState.submitted,
      );
      expect(await store.restore(attempt, base), isNull);
      expect(claimed!.rollback(), isTrue);
      expect(await store.retire(attempt, saved, completedId: wait.id), isTrue);
      await restart();
      expect(store.alreadyHandled(wait.id), isTrue);
      expect(store.alreadyHandled('z' * 43), isFalse);
      expect(await read(), old);
    });
  });
}

Future<Directory> _directory() async {
  final dir = await Directory.systemTemp.createTemp('kaname-session-');
  addTearDown(() => dir.delete(recursive: true));
  return dir;
}

final class _Keyring implements DeviceSecrets {
  final values = <String, String>{};
  final reads = <String>[];
  bool locked = false;
  int writes = 0;
  String? fault;
  Completer<void>? entered, release;
  String? _pause;
  void pauseRead() => _hold('read');
  void pauseWrite() => _hold('write');
  void pauseDelete() => _hold('delete');
  void _hold(String action) {
    entered = Completer();
    release = Completer();
    _pause = action;
  }

  Future<void> _check(String action) async {
    if (locked) throw StateError('locked');
    if (_pause == action) {
      _pause = null;
      entered!.complete();
      await release!.future;
    }
  }

  @override
  Future<String?> read(String name) async {
    reads.add(name);
    final snapshot = values[name];
    await _check('read');
    if (fault == 'readback' && writes > 1) return 'different';
    return snapshot;
  }

  @override
  Future<void> write(String name, String secret) async {
    await _check('write');
    if (fault == 'before') throw StateError('before');
    values[name] = secret;
    writes++;
    if (fault == 'after') throw StateError('after');
  }

  @override
  Future<bool> contains(String name) async => values.containsKey(name);
  @override
  Future<void> delete(String name) async {
    await _check('delete');
    if (fault == 'delete') throw StateError('delete');
    values.remove(name);
  }
}
