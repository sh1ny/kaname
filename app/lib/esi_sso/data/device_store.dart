import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:kaname_esi_sso/kaname_esi_sso.dart';
import 'package:kaname_esi_vault/kaname_esi_vault.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

/// Access to exact keyring names, without enumerating the keyring.
///
/// C4: Windows rewrites the whole map. Use one [InstallationLease] for all
/// holder and session operations. A caller timeout must never release the
/// queue or file lock while a mutation is still pending.
///
/// A name alone does not prove journal ownership. Cleanup can acknowledge a
/// failed [delete] only if [contains] independently confirms absence.
abstract interface class DeviceSecrets {
  /// Returns a stored secret, or null when it has not been provisioned.
  Future<String?> read(String name);

  /// Saves a new secret. Callers require read-back before relying on it.
  Future<void> write(String name, String secret);

  /// Removes a secret after the journal no longer references it.
  Future<void> delete(String name);

  /// Reports presence without returning the secret, or throws if uncertain.
  Future<bool> contains(String name);
}

/// Owns the installation lock independently of the holder database (ADR 0026).
///
/// A failed holder open leaves the session adapter usable. Callers may abandon
/// their wait, but only completion of the underlying operation advances the queue.
final class InstallationLease {
  InstallationLease._(this._path, this._lock, this._keys);

  static final _opened = <String>{};
  final String _path;
  final RandomAccessFile _lock;
  final DeviceSecrets _keys;
  Completer<void>? _tail;
  Future<void>? _closing;
  DeviceStore? _holder;

  /// Acquires the original holder lock or fails before touching any secret.
  static Future<InstallationLease> acquire(
    Directory directory,
    DeviceSecrets keys,
  ) async {
    await directory.create(recursive: true);
    final path = await directory.resolveSymbolicLinks();
    if (!_opened.add(path)) {
      throw StateError('Device credential store already open');
    }
    RandomAccessFile? lock;
    try {
      lock = await File(p.join(path, 'esi-holder.lock'))
          .open(mode: FileMode.append);
      await lock.lock(FileLock.exclusive);
      return InstallationLease._(path, lock, keys);
    } on Object {
      try {
        await lock?.close();
      } finally {
        _opened.remove(path);
      }
      rethrow;
    }
  }

  /// Runs one complete read/modify/verify sequence. Never retain the adapter.
  Future<T> run<T>(Future<T> Function(DeviceSecrets) action) async {
    if (_closing != null) throw StateError('Installation closed');
    final pending = _tail;
    final done = _tail = Completer<void>();
    try {
      if (pending != null) await pending.future;
      return await action(_keys);
    } finally {
      if (_tail == done) _tail = null;
      done.complete();
    }
  }

  /// Lends the lease to the EVE holder. Closing the holder returns the loan.
  Future<DeviceStore> openHolder({void Function(String)? diagnostic}) =>
      run((keys) async {
        if (_holder != null) {
          throw StateError('Device credential store already open');
        }
        return _holder = await DeviceStore._open(this, keys, diagnostic);
      });

  /// Refuses new work, drains mutations and closes the database before unlock.
  Future<void> close() => _closing ??= _drain();

  Future<void> _drain() async {
    await _tail?.future;
    try {
      _holder?._dispose();
    } finally {
      try {
        await _lock.close();
      } finally {
        _opened.remove(_path);
      }
    }
  }
}

/// Durable phase of a desktop authorization or transition (ADR 0017).
enum DevicePhase {
  /// Signed in with no committed ESI credential.
  identified,

  /// Proof saved locally; source has not confirmed parking.
  taking,

  /// Source has confirmed parking; this device has not yet activated.
  deviceReserved,

  /// Locally active with a matching vault generation.
  solo,

  /// No future native dispatch; finish parking and send the release proof.
  returning,

  /// No future native dispatch; finish parking and ask a new server to join.
  joining,

  /// This device has released the holder.
  returned,

  /// A signed owner mismatch or local trust failure blocks this identity.
  blocked,
}

/// Non-secret desktop credentials metadata and holder journal.
typedef DeviceCharacter = ({
  int characterId,
  String owner,
  String name,
  String registration,
  int optInRevision,
  int? grantRevision,
  DevicePhase phase,
  String? serverOrigin,
  int? assignment,
  String? proofDigest,
  int? vaultGeneration,
  String? ownerFingerprint,
});

/// The installation's exclusive credential database and device journal.
///
/// Tracks proof identities before keyring writes. Under the exclusive owner,
/// cleanup deletes only after the last journal reference commits away and
/// forgets the identity only after confirmed deletion. Cleanup errors do not
/// change the journal outcome, and diagnostics contain no keyring data.
final class DeviceStore implements VaultStore {
  DeviceStore._(this._db, this._lease, this.installKey, this._diagnostic);

  /// The setting that names the selected native character.
  static const selectedCharacterSetting = 'selected-character';

  static final _random = Random.secure();
  final Database _db;
  final InstallationLease _lease;
  bool _ownsLease = false;
  final void Function(String)? _diagnostic;
  bool _writing = false;
  Future<void>? _closing;

  // A null owner means no prior row; a present row may have an empty owner.
  static const _takeRecoverySchema = '''
CREATE TABLE take_recovery(
 character INTEGER PRIMARY KEY, pending_digest TEXT NOT NULL,
 source_epoch INTEGER, prior_selection TEXT,
 owner TEXT, name TEXT, registration TEXT, opt_in INTEGER, grant_revision INTEGER,
 phase TEXT, origin TEXT, assignment INTEGER, proof_digest TEXT,
 vault_generation INTEGER, owner_fingerprint TEXT);
''';

  static const _proofSchema = '''
CREATE TABLE handoff_proof(
 character INTEGER NOT NULL, digest TEXT NOT NULL,
 PRIMARY KEY(character, digest));
''';

  static const _seedProofs = '''
INSERT INTO handoff_proof(character, digest)
SELECT character, proof_digest FROM character WHERE proof_digest IS NOT NULL
UNION
SELECT character, pending_digest FROM take_recovery
UNION
SELECT character, proof_digest FROM take_recovery WHERE proof_digest IS NOT NULL;
''';

  static const _unusedProofs = '''
SELECT p.character, p.digest FROM handoff_proof p
WHERE NOT EXISTS (
 SELECT 1 FROM character c
 WHERE c.character=p.character AND c.proof_digest=p.digest
)
AND NOT EXISTS (
 SELECT 1 FROM take_recovery r
 WHERE r.character=p.character AND (r.pending_digest=p.digest OR r.proof_digest=p.digest)
)
''';
  static final _proofDigest = RegExp(r'^[0-9a-f]{64}$');

  /// The dedicated install key read from OS secure storage.
  final String installKey;

  /// Opens with an OS lock for the life of the vault and a verified keyring.
  ///
  /// Missing keys for an existing database, unavailable storage, and a second
  /// process fail closed. A partially initialized database is never reset.
  /// Only a verified, supported journal can authorize cleanup. Older
  /// executables reject schema v3 without changing pending moves. Cleanup
  /// awaits the keyring under the lock rather than timing out an active delete.
  static Future<DeviceStore> open(
    Directory directory,
    DeviceSecrets secrets, {
    void Function(String)? diagnostic,
  }) async {
    final lease = await InstallationLease.acquire(directory, secrets);
    try {
      return (await lease.openHolder(diagnostic: diagnostic))
        .._ownsLease = true;
    } on Object {
      await lease.close();
      rethrow;
    }
  }

  static Future<DeviceStore> _open(
    InstallationLease lease,
    DeviceSecrets secrets,
    void Function(String)? diagnostic,
  ) async {
    Database? db;
    try {
      final file = p.join(lease._path, 'esi-credentials.sqlite');
      final existing = await File(file).exists();
      var key = await secrets.read('kaname/esi-install-key');
      if (key == null && !existing) {
        final created = base64Encode(
          List.generate(32, (_) => _random.nextInt(256)),
        );
        await secrets.write('kaname/esi-install-key', created);
        key = await secrets.read('kaname/esi-install-key');
        if (key != created) throw StateError('Cannot verify secure storage');
      }
      if (key == null || !_validKey(key)) {
        throw StateError('Device credential key unavailable');
      }
      db = sqlite3.open(file);
      db.execute('PRAGMA synchronous=FULL');
      db.execute('PRAGMA fullfsync=ON');
      final digest = sha256.convert(utf8.encode(key)).toString();
      if (!existing) {
        db.execute('BEGIN IMMEDIATE');
        db.execute('''
CREATE TABLE setting(name TEXT PRIMARY KEY NOT NULL, value TEXT NOT NULL);
CREATE TABLE character(character INTEGER PRIMARY KEY, owner TEXT NOT NULL,
 name TEXT NOT NULL, registration TEXT NOT NULL, opt_in INTEGER NOT NULL,
 grant_revision INTEGER, phase TEXT NOT NULL, origin TEXT, assignment INTEGER,
 proof_digest TEXT, vault_generation INTEGER, owner_fingerprint TEXT);
CREATE TABLE vault(character INTEGER PRIMARY KEY, holder TEXT NOT NULL,
 generation INTEGER NOT NULL, status TEXT NOT NULL, ciphertext TEXT,
 fence INTEGER NOT NULL, lease_ms INTEGER);
$_takeRecoverySchema
$_proofSchema
PRAGMA user_version=3;
''');
        db.execute('INSERT INTO setting VALUES (?,?)', [
          'key-verifier',
          digest,
        ]);
        db.execute('COMMIT');
      }
      final version = db.select('PRAGMA user_version').single.values.single;
      if ((version != 1 && version != 2 && version != 3) ||
          db
                  .select("SELECT value FROM setting WHERE name='key-verifier'")
                  .single['value'] !=
              digest) {
        throw StateError('Device credential store does not match this key');
      }
      if (version != 3) {
        final opened = db;
        _transaction(opened, () {
          if (version == 1) opened.execute(_takeRecoverySchema);
          opened.execute(_proofSchema);
          opened.execute(_seedProofs);
          opened.execute('PRAGMA user_version=3');
        });
      }
      final store = DeviceStore._(db, lease, key, diagnostic);
      if (existing) await store._removeUnusedProofs(secrets);
      return store;
    } on Object {
      db?.close();
      rethrow;
    }
  }

  static bool _validKey(String key) {
    try {
      final bytes = base64Decode(key);
      return bytes.length == 32 && base64Encode(bytes) == key;
    } on FormatException {
      return false;
    }
  }

  /// Reads a non-secret setting such as the public client ID.
  String? setting(String name) =>
      _db.select('SELECT value FROM setting WHERE name=?', [
            name,
          ]).firstOrNull?['value']
          as String?;

  /// Commits a non-secret setting. Do not use this for tokens or device proof.
  void setSetting(String name, String value) => _db.execute(
    '''
INSERT INTO setting VALUES (?,?) ON CONFLICT(name) DO UPDATE SET value=excluded.value
''',
    [name, value],
  );

  /// Store and verify the registration in one transaction. An unreadable or
  /// different value rolls back the write. Returns false if the ID is in use.
  bool configureRegistration(String clientId) {
    var saved = false;
    _transaction(_db, () {
      if (!canConfigure(clientId)) return;
      setSetting(registrationSetting, clientId);
      if (setting(registrationSetting) != clientId) {
        throw StateError('The desktop registration could not be verified.');
      }
      saved = true;
    });
    return saved;
  }

  /// The one public client ID used by all characters on this computer.
  static const registrationSetting = 'ccp-native-client-id';

  /// All journals share the registration, including nonselected characters.
  bool canConfigure(String registration) => _db.select(
    "SELECT 1 FROM character WHERE registration<>? AND phase NOT IN ('identified','returned') LIMIT 1",
    [registration],
  ).isEmpty;

  /// Reads durable state before any local dispatch or transition.
  DeviceCharacter? character(int id) {
    final row = _db.select('SELECT * FROM character WHERE character=?', [
      id,
    ]).firstOrNull;
    if (row == null) return null;
    return (
      characterId: id,
      owner: row['owner'] as String,
      name: row['name'] as String,
      registration: row['registration'] as String,
      optInRevision: row['opt_in'] as int,
      grantRevision: row['grant_revision'] as int?,
      phase: DevicePhase.values.byName(row['phase'] as String),
      serverOrigin: row['origin'] as String?,
      assignment: row['assignment'] as int?,
      proofDigest: row['proof_digest'] as String?,
      vaultGeneration: row['vault_generation'] as int?,
      ownerFingerprint: row['owner_fingerprint'] as String?,
    );
  }

  /// Commits a journal transition before network work can observe it.
  void save(DeviceCharacter row) => _db.execute(
    '''
INSERT INTO character VALUES(?,?,?,?,?,?,?,?,?,?,?,?) ON CONFLICT(character) DO UPDATE SET
 owner=excluded.owner, name=excluded.name, registration=excluded.registration,
 opt_in=excluded.opt_in, grant_revision=excluded.grant_revision, phase=excluded.phase,
 origin=excluded.origin, assignment=excluded.assignment, proof_digest=excluded.proof_digest,
 vault_generation=excluded.vault_generation, owner_fingerprint=excluded.owner_fingerprint
''',
    [
      row.characterId,
      row.owner,
      row.name,
      row.registration,
      row.optInRevision,
      row.grantRevision,
      row.phase.name,
      row.serverOrigin,
      row.assignment,
      row.proofDigest,
      row.vaultGeneration,
      row.ownerFingerprint,
    ],
  );

  /// Commits a take and its rollback snapshot before the caller sends it.
  ///
  /// `taking` references the new proof; the snapshot may also reference the
  /// prior proof until reservation or rollback commits. No proof is in SQLite.
  void beginTake(
    DeviceCharacter taking,
    int? sourceEpoch, {
    required bool select,
  }) {
    _transaction(_db, () {
      _db.execute(
        '''
INSERT INTO take_recovery
SELECT ?, ?, ?, ?, owner, name, registration, opt_in, grant_revision,
 phase, origin, assignment, proof_digest, vault_generation, owner_fingerprint
FROM (SELECT 1)
LEFT JOIN character ON character.character = ?
''',
        [
          taking.characterId,
          taking.proofDigest!,
          sourceEpoch,
          setting(selectedCharacterSetting),
          taking.characterId,
        ],
      );
      _saveTake(taking, select: select);
    });
  }

  /// Returns the rollback snapshot's identity, not the prior row.
  ///
  /// No row means the take predates recovery. A null epoch in a present row
  /// means the source supported only the legacy take route.
  ({String digest, int? epoch})? takeRecovery(int id) {
    final row = _db.select(
      'SELECT pending_digest, source_epoch FROM take_recovery WHERE character=?',
      [id],
    ).firstOrNull;
    return row == null
        ? null
        : (
            digest: row['pending_digest'] as String,
            epoch: row['source_epoch'] as int?,
          );
  }

  /// Commits the reservation and drops only the rollback snapshot.
  void finishTake(
    DeviceCharacter taking,
    DeviceCharacter reserved, {
    required bool select,
  }) {
    _transaction(_db, () {
      if (character(taking.characterId) != taking) {
        throw StateError('Pending take changed');
      }
      _saveTake(reserved, select: select);
      _deleteTakeRecovery(taking.characterId);
    });
  }

  /// Restores a definitively refused take after proof of non-acceptance.
  ///
  /// Commit before removing the rejected proof. Neither an unsuccessful
  /// transaction nor a reservation may delete the proof of a pending holder.
  Future<void> restoreRefusedTake(DeviceCharacter taking) async {
    final id = taking.characterId;
    final digest = taking.proofDigest!;
    _transaction(_db, () {
      final snapshot = _db.select(
        'SELECT pending_digest, prior_selection, owner FROM take_recovery WHERE character=?',
        [id],
      ).single;
      if (character(id) != taking ||
          taking.phase != DevicePhase.taking ||
          snapshot['pending_digest'] != digest) {
        throw StateError('Pending take changed');
      }
      if (snapshot['owner'] == null) {
        _db.execute('DELETE FROM character WHERE character=?', [id]);
      } else {
        _db.execute(
          '''
INSERT OR REPLACE INTO character
SELECT character, owner, name, registration, opt_in, grant_revision,
 phase, origin, assignment, proof_digest, vault_generation, owner_fingerprint
FROM take_recovery WHERE character=?
''',
          [id],
        );
      }
      if (setting(selectedCharacterSetting) == id.toString()) {
        final selection = snapshot['prior_selection'] as String?;
        final selectedId = selection == null ? null : int.tryParse(selection);
        if (selection != null &&
            selectedId != null &&
            character(selectedId) != null) {
          setSetting(selectedCharacterSetting, selection);
        } else {
          _db.execute('DELETE FROM setting WHERE name=?', [
            selectedCharacterSetting,
          ]);
        }
      }
      _deleteTakeRecovery(id);
    });

    await _lease.run(
      (keys) =>
          _removeUnusedProofs(keys, only: (character: id, digest: digest)),
    );
  }

  Future<void> _removeUnusedProofs(
    DeviceSecrets keys, {
    ({int character, String digest})? only,
  }) async {
    var failed = false;
    try {
      final candidates = only == null
          ? _db.select('$_unusedProofs ORDER BY p.character, p.digest')
          : _db.select('$_unusedProofs AND p.character=? AND p.digest=?', [
              only.character,
              only.digest,
            ]);
      for (final row in candidates) {
        try {
          final id = row['character'];
          final digest = row['digest'];
          if (id is! int ||
              id <= 0 ||
              digest is! String ||
              !_proofDigest.hasMatch(digest)) {
            failed = true;
            continue;
          }
          final key = _proofKey(id, digest);
          try {
            await keys.delete(key);
          } on Object {
            if (await keys.contains(key)) {
              failed = true;
              continue;
            }
          }
          _db.execute(
            'DELETE FROM handoff_proof WHERE character=? AND digest=?',
            [id, digest],
          );
        } on Object {
          failed = true;
        }
      }
    } on Object {
      failed = true;
    }
    if (!failed) return;
    try {
      _diagnostic?.call('Desktop handoff proof cleanup did not finish.');
    } on Object {
      // Diagnostics must not make a verified store or committed rollback fail.
    }
  }

  void _saveTake(DeviceCharacter row, {required bool select}) {
    save(row);
    if (select) {
      setSetting(selectedCharacterSetting, row.characterId.toString());
    }
  }

  void _deleteTakeRecovery(int character) =>
      _db.execute('DELETE FROM take_recovery WHERE character=?', [character]);

  static void _transaction(Database db, void Function() write) {
    db.execute('BEGIN IMMEDIATE');
    try {
      write();
      db.execute('COMMIT');
    } on Object {
      db.execute('ROLLBACK');
      rethrow;
    }
  }

  /// Stores a new random transition proof in the keyring and returns its digest.
  Future<String> newProof(int character) => _lease.run((keys) async {
    final proof = newOAuthProof();
    final digest = sha256.convert(utf8.encode(proof)).toString();
    final key = _proofKey(character, digest);
    _db.execute('INSERT INTO handoff_proof VALUES (?,?)', [character, digest]);
    await keys.write(key, proof);
    if (await keys.read(key) != proof) {
      throw StateError('Cannot verify device proof');
    }
    return digest;
  });

  /// Reads a saved proof only when it still matches the journal. No fallback.
  Future<String?> proof(DeviceCharacter row) async {
    final expected = row.proofDigest;
    if (expected == null) return null;
    final value = await _lease.run(
      (keys) => keys.read(_proofKey(row.characterId, expected)),
    );
    return value != null &&
            sha256.convert(utf8.encode(value)).toString() == expected
        ? value
        : null;
  }

  static String _proofKey(int character, String digest) =>
      'kaname/esi-proof/$character/$digest';

  /// Whether this generation needs fresh approval, without loading credentials.
  bool needsSkillsApproval(int character, int generation) => _db.select(
    "SELECT 1 FROM vault WHERE character=? AND generation=? AND status='dead'",
    [character, generation],
  ).isNotEmpty;

  @override
  Future<VaultRecord?> read(int character) async => _read(character);

  VaultRecord? _read(int character) {
    final row = _db.select('SELECT * FROM vault WHERE character=?', [
      character,
    ]).firstOrNull;
    if (row == null) return null;
    final lease = row['lease_ms'] as int?;
    return VaultRecord(
      authorization: (
        character: character,
        holder: (kind: VaultHolderKind.device, id: row['holder'] as String),
        generation: row['generation'] as int,
      ),
      status: VaultStatus.values.byName(row['status'] as String),
      sealedCredential: row['ciphertext'] as String?,
      fence: row['fence'] as int,
      leaseUntil: lease == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(lease, isUtc: true),
    );
  }

  @override
  Future<T?> withCharacter<T extends Object>(
    int character, {
    required bool wait,
    required Future<VaultWrite<T>> Function(VaultRecord?) update,
  }) async {
    if (_writing) return null;
    _writing = true;
    try {
      _db.execute('BEGIN IMMEDIATE');
      try {
        final result = await update(_read(character));
        if (result.next case final next?) {
          _db.execute(
            '''
INSERT INTO vault VALUES (?,?,?,?,?,?,?) ON CONFLICT(character) DO UPDATE SET
 holder=excluded.holder, generation=excluded.generation, status=excluded.status,
 ciphertext=excluded.ciphertext, fence=excluded.fence, lease_ms=excluded.lease_ms
''',
            [
              character,
              next.authorization.holder.id,
              next.authorization.generation,
              next.status.name,
              next.sealedCredential,
              next.fence,
              next.leaseUntil?.millisecondsSinceEpoch,
            ],
          );
        }
        _db.execute('COMMIT');
        return result.value;
      } on Object {
        _db.execute('ROLLBACK');
        rethrow;
      }
    } finally {
      _writing = false;
    }
  }

  /// Closes the store after the owning runtime drains its last operation.
  Future<void> close() => _closing ??= _ownsLease || _lease._closing != null
      ? _lease.close()
      : _lease.run((_) async => _dispose());

  void _dispose() {
    _lease._holder = null;
    _db.close();
  }
}
