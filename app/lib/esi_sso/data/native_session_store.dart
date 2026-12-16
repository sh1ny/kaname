import 'dart:io';

import 'package:kaname_esi_sso/kaname_esi_sso.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

import 'device_store.dart';

/// The only connected credentials managed by this installation (ADR 0026).
enum SessionSlot {
  /// One connected Kaname bearer, independent of EVE vault material.
  session('kaname/connected/session-v1'),

  /// One interrupted phone approval, never the returned answer.
  attempt('kaname/connected/attempt-v1');

  const SessionSlot(this.key);

  /// Exact secure entry name. Never enumerate or clear the backend.
  final String key;
}

/// What a matching generation may be used for after process death.
enum SlotState {
  /// No secure entry can be used.
  empty,

  /// May be checked against the configured server.
  eligible,

  /// Only the operation which suspended the slot can roll it back.
  suspended,

  /// An interrupted removal permits revocation only.
  revokeOnly,

  /// A phone write may have committed. Reconcile without replay.
  submitted,
}

/// Non-secret metadata. The digest compares a target but cannot select one.
typedef SlotEntry = ({String generation, String? target, SlotState state});

/// One private eligibility row per installation. The OS keyring alone never
/// authorizes a restore, including after a phone reinstall or backup transfer.
final class NativeSessionStore {
  NativeSessionStore._(this._db, this.lease);
  final Database _db;

  /// Null under contention. Invalidation remains available without the lock.
  final InstallationLease? lease;

  /// Opens only in the platform's verified private directory. New installations
  /// receive independent random generations before any secrets can be saved.
  static Future<NativeSessionStore> open(
    Directory directory,
    DeviceSecrets secrets,
  ) async {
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
      InstallationLease? lease;
      try {
        lease = await InstallationLease.acquire(directory, secrets);
      } on FileSystemException {
        // Another process may hold the installation lock.
      } on StateError {
        // Another owner in this process holds the lease.
      }
      return NativeSessionStore._(db, lease);
    } on Object {
      db.close();
      rethrow;
    }
  }

  /// Reads the current generation, including invalidation by another process.
  SlotEntry slot(SessionSlot slot) {
    final row = _db.select('SELECT * FROM installation WHERE id=1').single;
    final name = slot.name;
    return (
      generation: row['${name}_generation'] as String,
      state: SlotState.values.byName(row['${name}_state'] as String),
      target: row['${name}_target'] as String?,
    );
  }

  /// Waits for queued secure operations before closing their local metadata.
  Future<void> close() async {
    try {
      await lease?.close();
    } finally {
      _db.close();
    }
  }
}
