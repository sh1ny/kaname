import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:kaname_esi_sso/kaname_esi_sso.dart';
import 'package:kaname_esi_vault/kaname_esi_vault.dart';
import 'package:kaname_server/src/esi/server_esi_vault.dart';
import 'package:kaname_server/src/esi/server_sso_grants.dart';
import 'package:kaname_server/src/esi/sso_handoff.dart';
import 'package:kaname_server/src/esi/sso_sessions.dart';
import 'package:kaname_server/src/generated/protocol.dart';
import 'package:kaname_server/src/privacy/privacy_scope.dart'
    show CharacterRead, Delivery, LiveViewer;
import 'package:serverpod/serverpod.dart';
import 'package:test/test.dart';

import '../support/character_fixture.dart';
import '../support/in_process_pod.dart';
import '../support/observe_postgres_lock.dart';
import '../support/observed_database_session.dart';
import '../support/opener.dart';

const _one = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
const _two = 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';
const _character = 415;
const _other = 416;
const _owner = 'VEVTVCBPTkxZ';

/// The assignment generation a reservation issued to [session].
int _generation(Session session, SsoDeviceReservation reservation) => int.parse(
  Delivery.issue(session, reservation.credential)['generation']! as String,
);

void main() {
  group('linked character', _linked);
  group('holder', _holder);
}

void _holder() {
  late InProcessPod pod;
  late Session session;
  late SsoViewer pilot;
  late EsiTokenVault vault;
  late SsoCharacterGate gate;
  late SsoHandoff handoff;
  late DateTime clock;

  Future<SsoViewer> signViewer(int character) async {
    final identity = await SsoIdentityRow.db.insertRow(
      session,
      SsoIdentityRow(
        characterId: character,
        characterName: 'Pilot',
        owner: _owner,
        blocked: false,
      ),
    );
    final account = await MemberAccountRow.db.insertRow(
      session,
      MemberAccountRow(mainIdentityId: identity.id!),
    );
    final linked = await SsoIdentityRow.db.updateRow(
      session,
      identity.copyWith(accountId: account.id),
    );
    final login = await SsoSessionRow.db.insertRow(
      session,
      SsoSessionRow(
        digest: 'fixture-$character',
        identityId: linked.id!,
        accountId: account.id!,
        expiresAt: clock.add(const Duration(days: 1)),
      ),
    );
    return (
      accountId: account.id!,
      accountExcluded: null,
      identity: linked,
      sessionId: login.id!,
      live: LiveViewer.forTest(account.id!, login.id!),
    );
  }

  setUp(() async {
    pod = await InProcessPod.start();
    addTearDown(pod.stop);
    session = await pod.pod.createSession(enableLogging: false);
    addTearDown(session.close);
    clock = DateTime.utc(2026, 11, 25, 10);
    pilot = await signViewer(_character);
    vault = createServerEsiVault(
      pod.pod,
      readKey: () => base64Encode(List.filled(32, 19)),
      refresh: (_, _) async => fail('handoff must not send refresh'),
    ).vault;
    final sessions = SsoSessions(now: () => clock);
    gate = sessions.gate;
    handoff = SsoHandoff(sessions: sessions, vault: vault, now: () => clock);
  });

  Future<VaultAuthorization> holdOnServer({int character = _character}) async {
    final value = await _admitted(
      character,
      () => vault.activate(
        character: character,
        holder: ServerSsoGrants.holder,
        expectedGeneration: 0,
        refreshToken: 'synthetic-refresh',
      ),
    );
    final auth = (value as VaultSuccess<VaultAuthorization>).value;
    await SsoHolderRow.db.insertRow(
      session,
      SsoHolderRow(
        characterId: character,
        phase: 'serverHeld',
        generation: 1,
        vaultGeneration: auth.generation,
      ),
    );
    return auth;
  }

  Future<SsoHolderRow?> assigned() =>
      inOpener(session, (open) => ServerSsoGrants.assignment(open, _character));

  /// The holder fields a closure may or may not change.
  Future<Object> closure([int character = _character]) async {
    final row = (await inOpener(
      session,
      (open) => ServerSsoGrants.assignment(open, character),
    ))!;
    return (
      row.phase,
      row.generation,
      row.proofDigest,
      row.takeClosures,
      row.lastTakeClosureAt,
    );
  }

  Future<SsoHandoffResult> reconcile(String proof, int epoch) =>
      handoff.takeIntent(session, pilot, proof, epoch, reconcile: true);

  test('revocation before holder admission starts no holder action', () async {
    await holdOnServer();
    await SsoSessionRow.db.deleteWhere(
      session,
      where: (t) => t.id.equals(pilot.sessionId),
    );
    expect(await handoff.take(session, pilot, _one), SsoHandoffStatus.blocked);
    expect((await assigned())?.phase, 'serverHeld');
    expect(await handoff.prepareTake(session, pilot), isNull);
  });

  for (final returning in [true, false]) {
    final action = returning ? 'release' : 'standalone join';
    test('exact-session revocation blocks holder $action', () async {
      final sessions = SsoSessions(now: () => clock);
      final oldBearer = 'r' * 43;
      final currentBearer = 'k' * 43;
      final old = (await SsoSessionRow.db.findById(session, pilot.sessionId))!;
      await SsoSessionRow.db.updateRow(
        session,
        old.copyWith(digest: ssoDigest(oldBearer)),
        columns: (t) => [t.digest],
      );
      await SsoSessionRow.db.insertRow(
        session,
        SsoSessionRow(
          digest: ssoDigest(currentBearer),
          accountId: old.accountId,
          identityId: old.identityId,
          expiresAt: old.expiresAt,
        ),
      );
      SsoDeviceReservation? reservation;
      if (returning) {
        await holdOnServer();
        reservation =
            await handoff.take(session, pilot, _one) as SsoDeviceReservation;
      }
      final before = (await assigned())?.toJson();
      Future<SsoHandoffStatus> attempt(SsoViewer viewer) => returning
          ? handoff.release(
              session,
              viewer,
              _one,
              _generation(session, reservation!),
            )
          : handoff.joinStandalone(
              session,
              viewer,
              _one,
              ssoDigest('$_character:$_owner'),
            );

      final captured = await sessions.viewerForRefresh(session, oldBearer);
      expect(captured?.sessionId, pilot.sessionId);
      final revoked = Completer<void>();
      final pending = revoked.future.then((_) => attempt(captured!));
      try {
        await pod.pod.withSession(
          (s) => sessions.signOut(s, oldBearer),
          enableLogging: false,
        );
      } finally {
        revoked.complete();
      }
      expect(await pending, SsoHandoffStatus.blocked);
      expect((await assigned())?.toJson(), before);

      final live = (await sessions.viewerForRefresh(session, currentBearer))!;
      expect(await attempt(live), SsoHandoffStatus.released);
      final released = (await assigned())!.toJson();
      expect(released['phase'], 'serverReserved');
      expect(await attempt(captured!), SsoHandoffStatus.blocked);
      expect((await assigned())?.toJson(), released);
    }, timeout: const Timeout(Duration(minutes: 3)));
  }

  test('Take a server-held character solo', () async {
    final original = await holdOnServer();
    final answer = await handoff.take(session, pilot, _one);
    expect(answer, isA<SsoDeviceReservation>());
    expect((await assigned())?.phase, 'deviceReserved');
    expect(
      (await _admitted(
        _character,
        () => vault.readBearer(original),
      ) as VaultFailure).reason,
      VaultFailureReason.notHolder,
    );
    expect(
      Delivery.issue(
        session,
        (answer as SsoDeviceReservation).credential,
      )['ownerFingerprint'],
      ssoDigest('$_character:$_owner'),
    );
  });

  test(
    'A newer vault generation leaves server reauthorization possible',
    () async {
      final original = await holdOnServer();
      // Vault commit succeeded, but the server stopped before updating the assignment.
      final renewed = await _admitted(
        _character,
        () => vault.activate(
          character: _character,
          holder: ServerSsoGrants.holder,
          expectedGeneration: original.generation,
          refreshToken: 'fresh-synthetic-grant',
        ),
      ) as VaultSuccess<VaultAuthorization>;
      expect(
        await handoff.take(session, pilot, _one),
        SsoHandoffStatus.blocked,
      );
      final stale = (await assigned())!;
      expect(
        (
          stale.phase,
          stale.generation,
          stale.vaultGeneration,
          stale.proofDigest,
        ),
        ('serverHeld', 1, original.generation, null),
      );
      // A fresh server authorization can replace the stale generation.
      await SsoHolderRow.db.updateRow(
        session,
        stale.copyWith(vaultGeneration: renewed.value.generation),
      );
      expect(
        await handoff.take(session, pilot, _one),
        isA<SsoDeviceReservation>(),
      );
    },
  );

  test('a reservation reaches only the request that proved the take', () async {
    await holdOnServer();
    final reservation =
        await handoff.take(session, pilot, _one) as SsoDeviceReservation;
    // The reply keeps its shape: the generation and the owner fingerprint.
    expect(Delivery.issue(session, reservation.credential), {
      'generation': '${_generation(session, reservation)}',
      'ownerFingerprint': ssoDigest('$_character:$_owner'),
    });
    final other = await pod.pod.createSession(enableLogging: false);
    addTearDown(other.close);
    expect(
      () => Delivery.issue(other, reservation.credential),
      throwsArgumentError,
    );
  });

  test('Return a device-held character to the server', () async {
    await holdOnServer();
    final reservation =
        await handoff.take(session, pilot, _one) as SsoDeviceReservation;
    expect(
      await handoff.release(
        session,
        pilot,
        _one,
        _generation(session, reservation),
      ),
      SsoHandoffStatus.released,
    );
    expect((await assigned())?.phase, 'serverReserved');
    expect(
      await handoff.release(
        session,
        pilot,
        _one,
        _generation(session, reservation),
      ),
      SsoHandoffStatus.released,
    );
    expect(await handoff.take(session, pilot, _two), SsoHandoffStatus.blocked);
  });

  test(
    'A device can retry a lost release reply after server activation',
    () async {
      await holdOnServer();
      final reservation =
          await handoff.take(session, pilot, _one) as SsoDeviceReservation;
      await handoff.release(
        session,
        pilot,
        _one,
        _generation(session, reservation),
      );
      final parked = await _admitted(
        _character,
        () => vault.inspect(_character),
      );
      if (parked
          is! VaultSuccess<
            ({VaultAuthorization authorization, VaultStatus status})?
          >) {
        fail('the previous generation could not be read');
      }
      final renewed = await _admitted(
        _character,
        () => vault.activate(
          character: _character,
          holder: ServerSsoGrants.holder,
          expectedGeneration: parked.value!.authorization.generation,
          refreshToken: 'fresh-synthetic-grant',
        ),
      );
      final authorization = (renewed as VaultSuccess<VaultAuthorization>).value;
      final row = (await assigned())!;
      await SsoHolderRow.db.updateRow(
        session,
        row.copyWith(
          phase: 'serverHeld',
          vaultGeneration: authorization.generation,
        ),
      );

      expect(
        await handoff.release(
          session,
          pilot,
          _one,
          _generation(session, reservation),
        ),
        SsoHandoffStatus.released,
      );
      expect(
        await handoff.release(
          session,
          pilot,
          _two,
          _generation(session, reservation),
        ),
        SsoHandoffStatus.blocked,
      );
      expect(
        await handoff.release(
          session,
          pilot,
          _one,
          _generation(session, reservation) - 1,
        ),
        SsoHandoffStatus.blocked,
      );
      expect((await assigned())?.phase, 'serverHeld');
    },
  );

  test('Mismatch, replay or competing destination', () async {
    await holdOnServer();
    final reservation =
        await handoff.take(session, pilot, _one) as SsoDeviceReservation;
    expect(await handoff.take(session, pilot, _two), SsoHandoffStatus.blocked);
    expect(
      await handoff.release(
        session,
        pilot,
        _one,
        _generation(session, reservation) - 1,
      ),
      SsoHandoffStatus.blocked,
    );
    expect(
      await handoff.release(
        session,
        pilot,
        _two,
        _generation(session, reservation),
      ),
      SsoHandoffStatus.blocked,
    );
    expect((await assigned())?.phase, 'deviceReserved');
  });

  test('Interruption at handoff', () async {
    await holdOnServer();
    final reached = Completer<void>();
    final finish = Completer<void>();
    addTearDown(() {
      if (!finish.isCompleted) finish.complete();
    });
    final admitted = gate.runDispatch(_character, () async {
      reached.complete();
      await finish.future;
      return true;
    });
    await reached.future;
    expect(await handoff.take(session, pilot, _one), SsoHandoffStatus.pending);
    expect((await assigned())?.phase, 'toDevice');
    expect(
      await gate.run(_character, () async => fail('new call must not enter')),
      isNull,
    );
    finish.complete();
    await admitted;
    final reconstructed = SsoHandoff(
      sessions: SsoSessions(now: () => clock),
      vault: vault,
      now: () => clock,
    );
    expect(
      await reconstructed.take(session, pilot, _one),
      isA<SsoDeviceReservation>(),
    );
    expect(
      await reconstructed.take(session, pilot, _two),
      SsoHandoffStatus.blocked,
    );
  });

  test(
    'A recorded take stays pending if its source generation changed',
    () async {
      final original = await holdOnServer();
      final source = (await assigned())!;
      // Reconstruct the durable state after the take wrote its proof but before
      // parking completed. Then simulate a vault generation that no longer matches.
      await SsoHolderRow.db.updateRow(
        session,
        source.copyWith(
          phase: 'toDevice',
          generation: source.generation + 1,
          proofDigest: ssoDigest(_one),
        ),
      );
      final newer = await _admitted(
        _character,
        () => vault.activate(
          character: _character,
          holder: ServerSsoGrants.holder,
          expectedGeneration: original.generation,
          refreshToken: 'fresh-synthetic-grant',
        ),
      );
      expect(newer, isA<VaultSuccess<VaultAuthorization>>());

      expect(
        await handoff.take(session, pilot, _one),
        SsoHandoffStatus.pending,
      );
      final pending = (await assigned())!;
      expect(pending.phase, 'toDevice');
      expect(pending.proofDigest == ssoDigest(_one), isTrue);
    },
  );

  test('Original device cannot prove it parked', () async {
    await holdOnServer();
    final reservation =
        await handoff.take(session, pilot, _one) as SsoDeviceReservation;
    expect(
      await handoff.release(
        session,
        pilot,
        _two,
        _generation(session, reservation),
      ),
      SsoHandoffStatus.blocked,
    );
    expect(
      await handoff.joinStandalone(
        session,
        pilot,
        _two,
        ssoDigest('$_character:$_owner'),
      ),
      SsoHandoffStatus.blocked,
    );
    expect((await assigned())?.phase, 'deviceReserved');
  });

  test('A standalone device joins the server', () async {
    final owner = ssoDigest('$_character:$_owner');
    expect(
      await handoff.joinStandalone(session, pilot, _one, ssoDigest('other')),
      SsoHandoffStatus.blocked,
    );
    expect(await assigned(), isNull);
    expect(
      await handoff.joinStandalone(session, pilot, _one, owner),
      SsoHandoffStatus.released,
    );
    expect((await assigned())?.phase, 'serverReserved');
    expect(
      await handoff.joinStandalone(session, pilot, _two, owner),
      SsoHandoffStatus.blocked,
    );
  });

  test('A joining device can retry after the server activates', () async {
    final owner = ssoDigest('$_character:$_owner');
    expect(
      await handoff.joinStandalone(session, pilot, _one, owner),
      SsoHandoffStatus.released,
    );
    final row = (await assigned())!;
    await SsoHolderRow.db.updateRow(
      session,
      row.copyWith(phase: 'serverHeld', vaultGeneration: 1),
    );
    expect(
      await handoff.joinStandalone(session, pilot, _one, owner),
      SsoHandoffStatus.released,
    );
    expect(
      await handoff.joinStandalone(session, pilot, _two, owner),
      SsoHandoffStatus.blocked,
    );
    expect((await assigned())?.phase, 'serverHeld');
  });

  test('A new closure can commit at the cooldown boundary', () async {
    await holdOnServer();
    final start = clock;
    expect(await reconcile(_one, 1), SsoHandoffStatus.notAccepted);
    final first = await closure();
    expect(first, ('serverHeld', 1, null, 1, start));

    clock = start.add(
      const Duration(seconds: 60) - const Duration(microseconds: 1),
    );
    expect(await reconcile(_two, 2), SsoHandoffStatus.pending);
    expect(await closure(), first);

    clock = start.add(const Duration(seconds: 60));
    expect(await reconcile(_two, 2), SsoHandoffStatus.notAccepted);
    expect(await closure(), ('serverHeld', 1, null, 2, clock));
  });

  test('Repeated closures stay pending after restart and do not limit another character', () async {
    await holdOnServer();
    final other = await signViewer(_other);
    await holdOnServer(character: _other);
    final start = clock;
    expect(await reconcile(_one, 1), SsoHandoffStatus.notAccepted);
    final closed = await closure();

    clock = start.add(const Duration(seconds: 30));
    final restarted = SsoHandoff(
      sessions: SsoSessions(now: () => clock),
      vault: vault,
      now: () => clock,
    );
    for (final proof in [_one, _two, _two]) {
      expect(
        await restarted.takeIntent(session, pilot, proof, 2, reconcile: true),
        SsoHandoffStatus.pending,
      );
    }
    // A start the source would refuse cannot confirm non-acceptance either.
    await SsoHolderRow.db.updateRow(
      session,
      (await assigned())!.copyWith(vaultGeneration: null),
    );
    expect(
      await restarted.takeIntent(session, pilot, _two, 2, reconcile: false),
      SsoHandoffStatus.pending,
    );
    expect(await closure(), closed);

    expect(
      await restarted.takeIntent(session, other, _one, 1, reconcile: true),
      SsoHandoffStatus.notAccepted,
    );
    expect(await closure(_other), ('serverHeld', 1, null, 1, clock));
  });

  test(
    'Waiting for the holder row does not consume the cooldown',
    timeout: const Timeout(Duration(minutes: 5)),
    () async {
      await holdOnServer();
      final start = clock;
      final locked = Completer<int>();
      final unlock = Completer<void>();
      addTearDown(() {
        if (!unlock.isCompleted) unlock.complete();
      });
      final holder = pod.pod.withSession(
        (db) => db.db.transaction((transaction) async {
          await db.db.unsafeQuery(
            'SELECT id FROM esi_holder_assignment '
            'WHERE "characterId" = @character FOR UPDATE',
            parameters: QueryParameters.named({'character': _character}),
            transaction: transaction,
          );
          final pid = await db.db.unsafeQuery(
            'SELECT pg_backend_pid()',
            transaction: transaction,
          );
          locked.complete(pid.single.single as int);
          await unlock.future;
        }),
        enableLogging: false,
      );
      final pid = await Future.any<int>([
        locked.future,
        holder.then((_) => fail('The holder did not lock the assignment.')),
      ]);
      final unbounded = ObservedDatabaseSession(
        session,
        unboundedFirstLock: true,
      );
      addTearDown(unbounded.close);
      final closing = withPostgresWaitBarrier(
        () => handoff.takeIntent(unbounded, pilot, _one, 1, reconcile: true),
      );
      final lockedAt = start.add(const Duration(minutes: 2));
      try {
        await observePostgresLock(session, pid, closing);
        clock = lockedAt;
      } finally {
        unlock.complete();
        await holder;
      }
      expect(await closing, SsoHandoffStatus.notAccepted);
      final first = await closure();
      expect(first, ('serverHeld', 1, null, 1, lockedAt));

      // The request began at start, but the cooldown runs from the lock.
      clock = lockedAt.add(const Duration(seconds: 59));
      expect(await reconcile(_two, 2), SsoHandoffStatus.pending);
      // An exact replay is answered from the committed row.
      expect(await reconcile(_one, 1), SsoHandoffStatus.notAccepted);
      expect(await closure(), first);

      clock = lockedAt.add(const Duration(seconds: 60));
      expect(await reconcile(_two, 2), SsoHandoffStatus.notAccepted);
    },
  );

  test('The cooldown does not block an eligible start', () async {
    await holdOnServer();
    final start = clock;
    expect(await reconcile(_two, 1), SsoHandoffStatus.notAccepted);

    clock = start.add(const Duration(seconds: 1));
    expect((await handoff.prepareTake(session, pilot))?.epoch, 2);
    final started = await handoff.takeIntent(
      session,
      pilot,
      _one,
      2,
      reconcile: false,
    );
    expect(started, isA<SsoDeviceReservation>());
    final reserved = await closure();
    expect(reserved, ('deviceReserved', 2, ssoDigest(_one), 1, start));

    // A later reconcile replays the accepted take and cannot close it.
    final replayed = await reconcile(_one, 2);
    expect(
      _generation(session, replayed as SsoDeviceReservation),
      _generation(session, started as SsoDeviceReservation),
    );
    expect(await reconcile(_two, 2), SsoHandoffStatus.notAccepted);
    expect(await closure(), reserved);
  });
}

void _linked() {
  late CharacterFixture f;
  setUp(() async {
    f = CharacterFixture();
    await f.start(policy: ScopePolicy.personalSkills);
    await f.seed();
  });
  final fingerprint = ssoDigest('410:alt-owner');
  Future<http.Response> move(
    String action, {
    String? revision,
    String proof = _one,
    String? bearer,
    String generation = '8',
    String? owner,
    int id = 410,
  }) => f.post('character-move', {
    'action': action,
    'characterId': '$id',
    'revision': ?revision,
    if (action != 'prepare' && action != 'checkJoin') 'proof': proof,
    if (action == 'start' || action == 'reconcile') 'sourceEpoch': '10',
    if (action == 'confirm' || action == 'release') 'generation': generation,
    if (action == 'confirm' || action == 'join' || action == 'checkJoin')
      'ownerFingerprint': owner ?? fingerprint,
  }, bearer: bearer);
  Future<void> start() async {
    final prep = await move('prepare', revision: '0');
    expect(jsonDecode(prep.body), {'sourceEpoch': '10'});
    final result = await move('start', revision: '0');
    expect(jsonDecode(result.body), {
      'sourceEpoch': '10',
      'generation': '8',
      'ownerFingerprint': fingerprint,
    });
  }

  Future<int> consent() => f.use((s) => SsoOptInRow.db.count(s));
  Future<SsoHolderRow> assigned() =>
      f.use((s) async => (await SsoHolderRow.db.findFirstRow(s))!);

  test('Solo eligibility checks owner and revision but cannot reserve an assignment', () async {
    final owner = await f.use(
      (s) async => (await SsoIdentityRow.db.findFirstRow(
        s,
        where: (t) => t.characterId.equals(409),
      ))!.owner,
    );
    final hash = ssoDigest('409:$owner');
    Future<http.Response> check({String? owner, String revision = '0'}) => move(
      'checkJoin',
      revision: revision,
      id: 409,
      owner: owner ?? hash,
      bearer: f.alt,
    );
    expect((await move('checkJoin', revision: '0')).statusCode, 403);
    expect((await check(owner: fingerprint)).statusCode, 403);
    expect((await check(revision: '1')).statusCode, 403);
    expect(jsonDecode((await check()).body), {'status': 'eligible'});
    expect((await f.details(id: 409))['phase'], 'unassigned');
    expect(
      (await move('join', id: 409, owner: hash, proof: _two)).statusCode,
      200,
    );
    expect((await check(revision: '1')).statusCode, 403);
    expect((await move('join', id: 409, owner: hash)).statusCode, 403);
    expect(
      (await move('join', id: 409, owner: hash, proof: _two)).statusCode,
      200,
    );
  });
  test('Take an alt to this computer', () async {
    await start();
    expect((await f.details())['phase'], 'deviceReserved');
    expect((await f.details(id: 409))['phase'], 'unassigned');
    expect((await move('confirm', revision: '2')).statusCode, 200);
    expect(
      (await move(
        'confirm',
        revision: '2',
        owner: ssoDigest('409:alt-owner'),
      )).statusCode,
      403,
    );
    expect((await f.readSkills(revision: '2')).statusCode, 403);
    expect(f.wires, isEmpty);
  });

  test('Remove while a move is still parking', () async {
    f.beforeWireReply = () async {
      final moving = await move('start', revision: '0');
      expect(moving.statusCode, 202);
      final old = await assigned();
      expect(old.phase, 'toDevice');
      expect((await f.details())['canRemove'], true);
      expect((await f.remove(revision: '1')).statusCode, 200);
      final row = await assigned();
      expect(row.proofDigest, old.proofDigest);
      expect(row.generation, old.generation);
      expect(row.vaultGeneration, isNull);
      expect(await consent(), 0);
    };
    expect((await f.readSkills()).statusCode, 200);
    expect((await move('reconcile')).statusCode, 200);
    expect((await assigned()).phase, 'deviceReserved');
    expect((await move('confirm', revision: '3')).statusCode, 200);
  });

  test('The move finishes before removal', () async {
    await start();
    final before = await assigned();
    expect(jsonDecode((await f.remove()).body), {'status': 'staleTarget'});
    expect((await assigned()).toJson(), before.toJson());
    expect((await f.details())['canRemove'], false);
  });

  test('Reservation confirmation loses authority', () async {
    await start();
    await f.sql(
      'UPDATE esi_identity SET "authorityRevision"=4 WHERE "characterId"=410',
    );
    expect((await move('confirm', revision: '2')).statusCode, 403);
    await f.sql('DELETE FROM esi_session');
    expect((await move('confirm', revision: '4')).statusCode, 401);
    expect((await assigned()).proofDigest, ssoDigest(_one));
  });

  test('Move back under a different signer', () async {
    await start();
    expect((await move('release', bearer: f.alt)).statusCode, 200);
    expect((await move('release')).statusCode, 200);
    expect((await f.details())['phase'], 'serverReserved');
    expect((await f.details())['canRead'], false);
    expect((await f.details())['revision'], '3');
  });

  test('Wrong computer or server', () async {
    await start();
    expect((await move('release', proof: _two)).statusCode, 403);
    expect((await move('release', id: 409)).statusCode, 403);
    expect((await move('release', generation: '9')).statusCode, 403);
    final web = await f.post('character-move', {
      'characterId': '410',
      'action': 'release',
      'generation': '8',
      'proof': _one,
    }, custom: f.cookie(f.main));
    expect(web.statusCode, 400);
    expect((await assigned()).phase, 'deviceReserved');
  });

  test('Lost move response and restart', () async {
    await start();
    final retry = await move('reconcile', bearer: f.alt);
    expect(jsonDecode(retry.body), {
      'sourceEpoch': '10',
      'generation': '8',
      'ownerFingerprint': fingerprint,
    });
    expect(
      (await move('reconcile', proof: _two)).body,
      contains('notAccepted'),
    );
    expect((await assigned()).proofDigest, ssoDigest(_one));
  });

  test(
    'An older client records consent while a computer controls the character',
    () async {
      await start();
      final before = await assigned();
      expect(
        (await f.post('opt-in', {'enabled': true}, bearer: f.alt)).statusCode,
        403,
      );
      expect(
        (await f.post('character-allow', {
          'characterId': '410',
          'revision': '2',
          'permission': 'skills',
          'native': true,
          'nativeReturn': 1,
          'delivery': 'code',
          'proofDigest': ssoDigest(_one),
        })).statusCode,
        403,
      );
      expect(await consent(), 0);
      expect((await assigned()).toJson(), before.toJson());
      expect((await f.details())['revision'], '2');
    },
  );

  test('Confirmed handover ends server consent', () async {
    f.beforeReservation = () async {
      expect(await consent(), 1);
    };
    await start();
    expect(await consent(), 0);
    final device = await assigned();
    expect(device.generation, 8);
    expect(device.proofDigest, ssoDigest(_one));
    expect(device.takeClosures, 3);
    expect((await f.details())['permission'], 'none');
    expect((await move('reconcile')).statusCode, 200);
    expect((await f.details())['revision'], '2');
  });

  test('A handover fails to commit', () async {
    await f.sql(
      'ALTER TABLE esi_identity ADD CONSTRAINT fixture_revision CHECK ("authorityRevision" < 2)',
    );
    expect((await move('start', revision: '0')).statusCode, 503);
    expect((await assigned()).phase, 'toDevice');
    expect(await consent(), 1);
    expect((await f.readSkills(revision: '1')).statusCode, 403);
    await f.sql('ALTER TABLE esi_identity DROP CONSTRAINT fixture_revision');
    expect((await move('reconcile')).statusCode, 200);
    expect(await consent(), 0);
  });

  test('Return wins before an old confirmation arrives', () async {
    await start();
    expect((await move('release')).statusCode, 200);
    final approval = await f.begin(revision: '3');
    expect((await f.callback(approval)).statusCode, 200);
    expect((await move('confirm', revision: '2')).statusCode, 403);
    expect((await move('reconcile')).statusCode, 202);
    expect((await f.details())['canRead'], true);
    expect(await consent(), 1);
  });

  test(
    'The original device completes ordinary Return after transfer',
    () async {
      await start();
      await f.sql(
        "UPDATE esi_identity SET owner='second', \"ownershipGeneration\"=1, \"authorityRevision\"=4 WHERE \"characterId\"=410",
      );
      expect(
        (await move(
          'confirm',
          revision: '4',
          owner: ssoDigest('410:second'),
        )).statusCode,
        403,
      );
      expect((await move('release')).statusCode, 200);
      expect((await f.details())['canRead'], false);
    },
  );

  test('Local grant blocked but connected target eligible', () async {
    await start();
    await f.sql('UPDATE esi_identity SET blocked=TRUE WHERE "characterId"=410');
    expect((await move('release')).statusCode, 403);
    await f.sql(
      'UPDATE esi_identity SET blocked=FALSE WHERE "characterId"=410',
    );
    expect((await move('release')).statusCode, 200);
    expect(await consent(), 0);
  });

  test('a removed grant cannot start a prepared move', () async {
    expect((await move('prepare', revision: '0')).statusCode, 200);
    expect((await f.remove()).statusCode, 200);
    expect(jsonDecode((await move('start', revision: '0')).body), {
      'status': 'staleTarget',
    });
    expect((await assigned()).phase, 'serverHeld');
    expect((await move('prepare', revision: '1')).statusCode, 403);
  });

  test(
    'losing a cleared source row cannot prove that the server parked',
    () async {
      f.beforeWireReply = () async {
        expect((await move('start', revision: '0')).statusCode, 202);
        expect((await f.remove(revision: '1')).statusCode, 200);
        await f.sql('DELETE FROM esi_token_vault');
      };
      expect((await f.readSkills()).statusCode, 200);
      expect((await move('reconcile')).statusCode, 202);
      expect((await assigned()).phase, 'toDevice');
    },
  );
}

/// Runs [operation] as a vault operation an admitted read opened for
/// [character] (design D8).
Future<R> _admitted<R extends VaultResult<Object?>>(
  int character,
  Future<R> Function() operation,
) => CharacterRead.forTest(1, character).vault(operation);
