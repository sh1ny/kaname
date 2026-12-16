import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:kaname_esi_sso/kaname_esi_sso.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

import 'device_store.dart';
import 'native_installation.dart';
import 'native_records.dart';

/// One private eligibility row per installation. The OS keyring alone never
/// authorizes a restore, including after a phone reinstall or backup transfer.
final class NativeSessionStore implements SessionJournal {
  NativeSessionStore._(this._db, this._acquire);
  final Database _db;
  final Future<InstallationLease> Function() _acquire;
  Future<void>? _acquiring;
  InstallationLease? _lease;

  /// Null under contention. Invalidation remains available without the lock.
  InstallationLease? get lease => _lease;

  @override
  Future<void> retryLease() {
    if (_closed) throw StateError('Installation closed');
    if (_lease != null) return Future.value();
    return _acquiring ??= _acquire()
        .then((value) {
          _lease = value;
        })
        .whenComplete(() {
          _acquiring = null;
        });
  }

  /// Opens only in the platform's verified private directory. New installations
  /// receive independent random generations before any secrets can be saved.
  static Future<NativeSessionStore> open(
    Directory directory,
    DeviceSecrets secrets, {
    Future<InstallationLease> Function()? acquire,
  }) async {
    await directory.create(recursive: true);
    final db = sqlite3.open(p.join(directory.path, 'connected.sqlite'));
    try {
      db.execute('PRAGMA synchronous=FULL');
      db.execute('PRAGMA fullfsync=ON');
      db.execute('BEGIN IMMEDIATE');
      if (db.userVersion == 0) {
        db.execute('''
CREATE TABLE installation(
 id INTEGER PRIMARY KEY CHECK(id=1),
 session_generation TEXT NOT NULL, session_target TEXT, session_state TEXT NOT NULL,
 attempt_generation TEXT NOT NULL, attempt_target TEXT, attempt_state TEXT NOT NULL,
 last_attempt TEXT);
PRAGMA user_version=1;
''');
        db.execute(
          "INSERT INTO installation VALUES(1,?,NULL,'empty',?,NULL,'empty',NULL)",
          [newOAuthProof(), newOAuthProof()],
        );
      } else if (db.userVersion != 1) {
        throw StateError('Unknown installation format');
      }
      db.execute('COMMIT');
      final store = NativeSessionStore._(
        db,
        acquire ?? () => InstallationLease.acquire(directory, secrets),
      );
      try {
        await store.retryLease();
      } on FileSystemException {
        // Another process may hold the installation lock.
      } on StateError {
        // Another owner in this process holds the lease.
      }
      return store;
    } on Object {
      db.close();
      rethrow;
    }
  }

  static final _digestShape = RegExp(r'^[0-9a-f]{64}$');
  static String _digest(String value) =>
      sha256.convert(utf8.encode(value)).toString();
  static SlotEntry _empty() =>
      (generation: newOAuthProof(), state: SlotState.empty, target: null);

  /// Reads the current generation, including invalidation by another process.
  @override
  SlotEntry slot(SessionSlot slot) {
    final row = _db.select('SELECT * FROM installation WHERE id=1').single;
    final name = slot.name;
    final generation = row['${name}_generation'];
    final target = row['${name}_target'];
    final state = SlotState.values.asNameMap()[row['${name}_state']];
    if (generation is! String ||
        !SavedEntry.validGeneration(generation) ||
        state == null ||
        state == SlotState.submitted && slot != SessionSlot.attempt ||
        state == SlotState.revokeOnly && slot != SessionSlot.session ||
        (state == SlotState.empty
            ? target != null
            : target is! String || !_digestShape.hasMatch(target))) {
      throw const FormatException('Invalid installation metadata');
    }
    return (generation: generation, state: state, target: target as String?);
  }

  bool _replace(
    SessionSlot slot,
    SlotEntry old,
    SlotEntry next, {
    String? completedId,
  }) {
    final name = slot.name;
    _db.execute(
      '''UPDATE installation SET ${name}_generation=?, ${name}_state=?, ${name}_target=?,
    last_attempt=COALESCE(?,last_attempt) WHERE id=1 AND ${name}_generation=? AND ${name}_state=? AND ${name}_target IS ?''',
      [
        next.generation,
        next.state.name,
        next.target,
        completedId == null ? null : _digest(completedId),
        old.generation,
        old.state.name,
        old.target,
      ],
    );
    return _db.updatedRows == 1;
  }

  /// The single last handled ID suppresses duplicate launches, not requests.
  @override
  bool alreadyHandled(String id) =>
      _db
          .select('SELECT last_attempt FROM installation WHERE id=1')
          .single['last_attempt'] ==
      _digest(id);

  /// Disarms a previous target before touching the keyring, even when locked.
  @override
  void matchTarget(Uri? base) {
    final target = base == null ? null : _digest(base.toString());
    _db.execute('BEGIN IMMEDIATE');
    try {
      for (final key in SessionSlot.values) {
        final current = slot(key);
        if (current.target != null && current.target != target) {
          _replace(key, current, _empty());
        }
      }
      _db.execute('COMMIT');
    } on Object {
      _db.execute('ROLLBACK');
      rethrow;
    }
  }

  bool _closed = false;
  InstallationLease get _writer {
    if (_closed) throw StateError('Installation closed');
    return lease ?? (throw StateError('Secure store busy'));
  }

  Future<(String, SavedEntry)?> _existing(
    DeviceSecrets keys,
    SessionSlot key,
  ) async {
    final raw = await keys.read(key.key);
    if (raw == null) return null;
    return SavedEntry.decode(raw, approval: key == SessionSlot.attempt);
  }

  /// Startup uses the exact local disposition. Suspended operations lost their
  /// live owner on exit. Only decodable, disqualified orphans can be removed.
  @override
  Future<SavedEntry?> restore(
    SessionSlot key,
    Uri base, {
    SlotState state = SlotState.eligible,
  }) async {
    // Only the lease owner can infer that a suspension outlived its writer.
    final writer = _writer;
    var current = slot(key);
    if (current.state == SlotState.suspended) {
      final empty = _empty();
      if (!_replace(key, current, empty)) return null;
      current = empty;
    }
    if (current.state != SlotState.empty &&
        (current.state != state ||
            current.target != _digest(base.toString()))) {
      return null;
    }
    return writer.run((keys) async {
      if (slot(key) != current) return null;
      final value = await _existing(keys, key);
      if (slot(key) != current) return null;
      if (current.state == SlotState.empty) {
        if (value != null) await keys.delete(key.key);
        return null;
      }
      if (value == null) {
        _replace(key, current, _empty());
        return null;
      }
      if (value.$1 != current.generation || value.$2.base != base) {
        throw const FormatException('Saved entry does not match installation');
      }
      return value.$2;
    });
  }

  // One running and at most one waiting secure update per slot. Superseding a
  // pending save resolves its caller immediately, without queueing another I/O.
  final _pending = <SessionSlot, _Save>{};
  final _active = <SessionSlot>{};

  /// Invalidates the previous generation synchronously, then writes and reads
  /// back the whole value. A stale operation cannot publish a success.
  @override
  Future<SlotEntry?> save(SlotEntry expected, SavedEntry value) async {
    final writer = _writer;
    final key = value is SavedSession
        ? SessionSlot.session
        : SessionSlot.attempt;
    final reserved = (
      generation: newOAuthProof(),
      state: SlotState.suspended,
      target: _digest(value.base.toString()),
    );
    final raw = value.encode(reserved.generation);
    if (!_replace(key, expected, reserved)) return null;
    final update = _Save(reserved, raw);
    _pending[key]?.reply.complete(null);
    _pending[key] = update;
    if (_active.add(key)) {
      unawaited(
        writer.run((keys) async {
          try {
            while (_pending.containsKey(key)) {
              final save = _pending.remove(key)!;
              try {
                save.reply.complete(await _publish(keys, key, save));
              } on Object catch (error, stack) {
                save.reply.completeError(error, stack);
              }
            }
          } finally {
            _active.remove(key);
          }
        }),
      );
    }
    return update.reply.future;
  }

  Future<SlotEntry?> _publish(
    DeviceSecrets keys,
    SessionSlot key,
    _Save update,
  ) async {
    if (slot(key) != update.reserved) return null;
    await _existing(keys, key);
    if (slot(key) != update.reserved) return null;
    await keys.write(key.key, update.raw);
    if (await keys.read(key.key) != update.raw) {
      throw StateError('Save verification failed');
    }
    final saved = (
      generation: update.reserved.generation,
      state: SlotState.eligible,
      target: update.reserved.target,
    );
    return _replace(key, update.reserved, saved) ? saved : null;
  }

  /// Fences a replacement, unlink or submitted phone write before dispatch.
  /// Only a live, definitive non-write may roll this exact change back. If
  /// SQLite fails, require verified deletion before letting the request out.
  @override
  Future<SlotFence?> fence(
    SessionSlot key,
    SlotEntry current, {
    SlotState state = SlotState.suspended,
  }) async {
    if (current.state != SlotState.eligible ||
        !(state == SlotState.suspended ||
            (key == SessionSlot.session
                ? state == SlotState.revokeOnly
                : state == SlotState.submitted))) {
      throw StateError('Invalid suspension');
    }
    final fenced = (
      generation: current.generation,
      state: state,
      target: current.target,
    );
    try {
      if (!_replace(key, current, fenced)) return null;
      return SlotFence(fenced, () => _replace(key, fenced, current));
    } on SqliteException {
      if (!await _erase(key, current, exact: true)) return null;
      return SlotFence(current, () => false);
    }
  }

  /// Disqualifies before deletion. A late cleanup never deletes a successor.
  /// If the metadata write fails, still try deleting the matching bytes.
  @override
  Future<bool> retire(
    SessionSlot key,
    SlotEntry current, {
    String? completedId,
  }) async {
    final empty = _empty();
    try {
      if (!_replace(key, current, empty, completedId: completedId)) {
        return false;
      }
    } on SqliteException {
      return _erase(key, current, exact: true);
    }
    if (lease != null) await _erase(key, empty, exact: false);
    return true;
  }

  Future<bool> _erase(
    SessionSlot key,
    SlotEntry expected, {
    required bool exact,
  }) => _writer.run((keys) async {
    if (slot(key) != expected) return false;
    final stored = await _existing(keys, key);
    if (slot(key) != expected) return false;
    if (stored == null) return true;
    if (exact && stored.$1 != expected.generation) return false;
    await keys.delete(key.key);
    if (await keys.read(key.key) != null) throw StateError('Removal failed');
    return true;
  });

  /// Waits for queued secure operations before closing their local metadata.
  Future<void> close() async {
    _closed = true;
    try {
      await _acquiring;
      await lease?.close();
    } finally {
      _db.close();
    }
  }
}

final class _Save {
  _Save(this.reserved, this.raw);
  final SlotEntry reserved;
  final String raw;
  final reply = Completer<SlotEntry?>();
}
