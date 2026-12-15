import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:cryptography/cryptography.dart' hide Hmac;
import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import 'access_capabilities.dart';
import 'capability_gate.dart';

/// Authenticated references for an exact live session, never authority.
///
/// The result snapshot must admit the operation again after [prepare].
final class GroupReferences {
  GroupReferences._(this._session, ByteData bytes)
    : _key = SecretKey(Uint8List.sublistView(bytes)),
      _digest = Hmac(
        sha256,
        Hmac(
          sha256,
          Uint8List.sublistView(bytes),
        ).convert(utf8.encode('group-digest-v1')).bytes,
      );

  final Hmac _digest;

  /// A stable, session-private identifier. Never accepted as a command.
  String digest(String purpose) => _digest.convert(_scope(purpose)).toString();

  /// Reads the command revision from the same snapshot as the displayed data.
  Future<String> revision(Session s, Transaction tx) async {
    final row = await s.db.unsafeQuery(
      'SELECT revision FROM access_group_session WHERE "sessionId"=@session',
      parameters: QueryParameters.named({'session': _session}),
      transaction: tx,
    );
    return row.single.single.toString();
  }

  static final _cipher = AesGcm.with256bits();
  final int _session;
  final SecretKey _key;

  /// Creates at most one context per session. A concurrent insert can win
  /// after the first statement's snapshot, so read back under read committed.
  static Future<CapabilityResult<GroupReferences>> prepare(
    Session s,
    CapabilityGate gate, {
    int? group,
    bool adminOnly = false,
  }) => s.db.transaction((tx) async {
    await CapabilityGate.bound(s, tx);
    final capability = adminOnly
        ? accessAdminCapability
        : groupMembershipCapability;
    return gate.authorize(
      s,
      s.authenticated,
      capability,
      groupId: group,
      transaction: tx,
      run: (permit) async {
        permit.require(capability, groupId: group);
        final id = int.parse(s.authenticated!.authId);
        Future<GroupSessionRow?> read() => GroupSessionRow.db.findFirstRow(
          s,
          transaction: tx,
          where: (t) => t.sessionId.equals(id),
        );
        var row = await read();
        if (row == null) {
          final key = await _cipher.newSecretKey();
          await s.db.unsafeExecute(
            '''
            INSERT INTO access_group_session ("sessionId", secret)
            VALUES (@id, decode(@secret, 'base64'))
            ON CONFLICT ("sessionId") DO NOTHING
          ''',
            parameters: QueryParameters.named({
              'id': id,
              'secret': base64Encode(await key.extractBytes()),
            }),
            transaction: tx,
          );
          row = await read();
        }
        if (row == null) throw const FormatException('Session ended');
        return GroupReferences._(id, row.secret);
      },
    );
  });

  List<int> _scope(String purpose) => utf8.encode('1:$_session:$purpose');

  /// Encrypts the server's canonical fields with a fresh nonce per reply.
  Future<String> seal(String purpose, String fields) async {
    final box = await _cipher.encrypt(
      utf8.encode(fields),
      secretKey: _key,
      aad: _scope(purpose),
    );
    return base64UrlEncode(box.concatenation());
  }

  /// Rejects oversized, noncanonical, tampered and cross-purpose references.
  Future<String?> open(String purpose, String encoded) async {
    if (encoded.length > 1024) return null;
    try {
      final bytes = base64Url.decode(encoded);
      final nonce = _cipher.nonceLength;
      final mac = _cipher.macAlgorithm.macLength;
      if (bytes.length <= nonce + mac || base64UrlEncode(bytes) != encoded) {
        return null;
      }
      return utf8.decode(
        await _cipher.decrypt(
          SecretBox.fromConcatenation(
            bytes,
            nonceLength: nonce,
            macLength: mac,
            copy: false,
          ),
          secretKey: _key,
          aad: _scope(purpose),
        ),
      );
    } on FormatException {
      return null;
    } on SecretBoxAuthenticationError {
      return null;
    }
  }
}
