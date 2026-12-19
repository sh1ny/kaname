import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:kaname_esi/kaname_esi.dart';
import 'package:kaname_esi_scheduler/kaname_esi_scheduler.dart';
import 'package:kaname_esi_sso/kaname_esi_sso.dart';
import 'package:kaname_esi_vault/kaname_esi_vault.dart';
import 'package:kaname_server/src/esi/server_esi_vault.dart';
import 'package:kaname_server/src/esi/sso_sessions.dart';
import 'package:kaname_server/src/esi/sso_skills.dart';
import 'package:kaname_server/src/privacy/privacy_scope.dart';
import 'package:test/test.dart';

import '../support/character_fixture.dart';
import '../support/in_process_pod.dart';
import '../support/test_access.dart';

void main() {
  group('vault', _vault);
  group('target', _target);
}

void _target() {
  late CharacterFixture f;
  setUp(() async {
    f = CharacterFixture();
    await f.start(policy: ScopePolicy.personalSkills);
    await f.seed();
  });

  test("Read a linked alt's skills", () async {
    final reply = await f.readSkills();
    expect(jsonDecode(reply.body), {
      'characterId': '410',
      'skillCount': 0,
      'totalSp': 1200,
    });
    expect(f.wires, [('/characters/410/skills', 'test-access-410')]);
    await f.drainReceipts();
    expect(f.receipts.single.character, 410);
    expect(f.receipts.single.member, f.account);
    expect((await f.readSkills(id: 409)).statusCode, 403);
    expect(f.wires, hasLength(1));
  });

  for (final change in [
    'unlink',
    'blocked',
    'transfer',
    'revision',
    'revoke',
    'grant',
  ]) {
    test('Authority changes before dispatch admission: $change', () async {
      var calls = 0;
      f.beforeSession = () async {
        if (++calls != 2) return;
        await f.sql(switch (change) {
          'unlink' =>
            'UPDATE esi_identity SET "accountId"=NULL WHERE "characterId"=410',
          'blocked' =>
            'UPDATE esi_identity SET blocked=TRUE WHERE "characterId"=410',
          'transfer' => 'UPDATE esi_identity SET "accountId"=NULL,"ownershipGeneration"=1, "awaitingSignIn"=TRUE WHERE "characterId"=410',
          'revision' => 'UPDATE esi_identity SET "authorityRevision"=1 WHERE "characterId"=410',
          'revoke' => 'DELETE FROM esi_session',
          _ => 'DELETE FROM esi_scope_opt_in',
        });
      };
      final response = await f.readSkills();
      expect(response.statusCode, change == 'revoke' ? 401 : 403);
      if (change == 'revision') expect(response.body, contains('staleTarget'));
      expect(f.wires, isEmpty);
      await f.drainReceipts();
      expect(f.receipts, isEmpty);
    });
  }

  test('Foreign targets never enter the dispatch gate', () async {
    final other = newOAuthProof();
    await f.use(
      (s) => addTestSigner(s, character: 411, digest: ssoDigest(other)),
    );
    // Observe the gate while the session is resolved, including the second
    // check inside a real dispatch. A foreign read must never hold it.
    var held = false;
    f.onSessionRead = () {
      held |= f.sessions.gate.isBusy(410);
    };
    final idle = await f.readSkills(bearer: other);
    expect(idle.statusCode, 403);
    expect(jsonDecode(idle.body), {'status': 'notAuthorized'});
    expect(held, isFalse);
    final admitted = Completer<void>();
    final release = Completer<void>();
    f.beforeWireReply = () async {
      admitted.complete();
      await release.future;
    };
    final read = f.readSkills();
    try {
      await Future.any([
        admitted.future,
        read.then((_) => fail('Did not reach EVE')),
      ]);
      expect(held, isTrue);
      final busy = await f.readSkills(bearer: other);
      expect(busy.statusCode, idle.statusCode);
      expect(busy.body, idle.body);
      expect((await f.readSkills(bearer: f.alt)).statusCode, 429);
    } finally {
      release.complete();
    }
    expect((await read).statusCode, 200);
    expect(f.wires, hasLength(1));
    await f.drainReceipts();
    expect(f.receipts.single.member, f.account);
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('Removal overtakes an admitted read', () async {
    final admitted = Completer<void>();
    final release = Completer<void>();
    f.beforeWireReply = () async {
      admitted.complete();
      await release.future;
    };
    final read = f.readSkills();
    try {
      await Future.any([
        admitted.future,
        read.then((_) => fail('Did not reach EVE')),
      ]);
      expect((await f.readSkills(bearer: f.alt)).statusCode, 429);
      expect((await f.remove()).statusCode, 200);
      expect((await f.details())['permission'], 'none');
    } finally {
      release.complete();
    }
    expect((await read).statusCode, 200);
    expect((await f.readSkills(revision: '1')).statusCode, 403);
    expect(f.wires, hasLength(1));
    await f.drainReceipts();
    expect(f.receipts.single.character, 410);
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('sixteen Skills starts leave a removal slot', () async {
    final started = Completer<void>();
    final release = Completer<void>();
    var calls = 0;
    f.beforeSession = () async {
      if (++calls == 16) started.complete();
      if (calls <= 16) await release.future;
    };
    final reads = [for (var i = 0; i < 16; i++) f.readSkills(id: 410 + i)];
    try {
      await started.future;
      expect((await f.readSkills()).statusCode, 429);
      expect(calls, 16);
      expect((await f.remove()).statusCode, 200);
    } finally {
      release.complete();
      await Future.wait(reads);
    }
    expect(f.wires, isEmpty);
  }, timeout: const Timeout(Duration(minutes: 3)));
}

void _vault() {
  late InProcessPod pod;
  late EsiTokenVault vault;
  late _Wire wire;
  late EsiScheduler scheduler;
  late VaultAuthorization auth;

  setUp(() async {
    final now = DateTime.utc(2026, 11, 25);
    pod = await InProcessPod.start();
    addTearDown(pod.stop);
    vault = createServerEsiVault(
      pod.pod,
      now: () => now,
      readKey: () => base64Encode(List.filled(32, 47)),
      refresh: (_, _) async => fail('unexpected refresh'),
    ).vault;
    const holder = (kind: VaultHolderKind.server, id: 'fixture');
    auth = (await _admitted(
      415,
      () => vault.activate(
        character: 415,
        holder: holder,
        expectedGeneration: 0,
        refreshToken: 'fake-refresh',
        bearer: VaultBearer(
          'synthetic-access',
          now.add(const Duration(hours: 1)),
        ),
      ),
    ) as VaultSuccess<VaultAuthorization>).value;
    wire = _Wire();
    scheduler = EsiScheduler(
      state: MemorySchedulerState(),
      send: wire.send,
      key: List.filled(32, 11),
      now: () => now,
    );
  });

  test('Scoped read in both modes', () async {
    final (reply, failure) = await readScheduledSkills(
      read: CharacterRead.forTest(1, auth.character),
      vault: vault,
      authorization: auth,
      application: 'client',
      member: 7,
      ownershipGeneration: 0,
      client: (principal) =>
          scheduler.client(EsiPriority.interactive, principal: principal),
    );
    expect((reply as EsiSuccess<CharactersSkills>).body.totalSp, 1200);
    expect(failure, isNull);
    expect(wire.last?.target.path, '/characters/415/skills');
    expect(wire.bearer, 'synthetic-access');
  });

  test('No authority or no scope', () async {
    await _admitted(415, () => vault.park(auth));
    final (reply, failure) = await readScheduledSkills(
      read: CharacterRead.forTest(1, auth.character),
      vault: vault,
      authorization: auth,
      application: 'client',
      member: 7,
      ownershipGeneration: 0,
      client: (principal) =>
          scheduler.client(EsiPriority.interactive, principal: principal),
    );
    expect(reply, isNull);
    expect(failure, VaultFailureReason.notHolder);
    expect(wire.last, isNull);
  });
}

final class _Wire {
  EsiRequest? last;
  String? bearer;

  Future<WireOutcome> send(
    EsiRequest request,
    String? token,
    String? validator,
  ) async {
    last = request;
    bearer = token;
    return WireResponse(
      EsiResponse(
        status: 200,
        body: Uint8List.fromList(utf8.encode('{"skills":[],"total_sp":1200}')),
      ),
    );
  }
}

/// Runs [operation] as a vault operation an admitted read opened for
/// [character] (design D8).
Future<R> _admitted<R extends VaultResult<Object?>>(
  int character,
  Future<R> Function() operation,
) => CharacterRead.forTest(1, character).vault(operation);
