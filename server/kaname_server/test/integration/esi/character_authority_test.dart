import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:kaname_esi_sso/kaname_esi_sso.dart';
import 'package:kaname_server/src/esi/character_permission.dart';
import 'package:kaname_server/src/esi/sso_sessions.dart';
import 'package:kaname_server/src/generated/protocol.dart';
import 'package:kaname_server/src/privacy/privacy_scope.dart';
import 'package:test/test.dart';

import '../support/character_fixture.dart';
import '../support/test_access.dart';

void main() {
  late CharacterFixture f;
  setUp(() => f = CharacterFixture());
  const target = {'characterId': '410'};

  test('an own read finds a foreign and a missing character alike, and '
      'opens only for its own request (design D14)', () async {
    await f.start(policy: ScopePolicy.personalSkills);
    await f.use(
      (s) =>
          addTestSigner(s, character: 411, digest: ssoDigest(newOAuthProof())),
    );
    await f.seed();
    await f.seed(id: 411);
    final digest = ssoDigest('saved proof');
    await f.use(
      (s) => s.db.transaction((tx) async {
        final scope = (await PrivacyScopes.resolve(
          s,
          tx,
          (open) async => LiveViewer.forTest(f.account, 1, transaction: tx),
        ))!;
        final sealed = await OwnRead.run(
          s,
          scope.readKey(),
          (key) async => [
            for (final (id, proof) in [
              (410, digest),
              (410, ssoDigest('another proof')),
              (411, digest),
              (412, digest),
            ])
              await CharacterPermission.ownHolder(key, id, proof: proof),
          ],
        );
        await f.use(
          (other) async =>
              expect(() => OwnRead.open(other, sealed), throwsArgumentError),
        );
        final [matched, mismatched, foreign, missing] = OwnRead.open(s, sealed);
        expect(matched?.characterId, 410);
        expect(matched?.proofDigest, digest);
        expect(mismatched?.characterId, 410);
        expect(mismatched?.proofDigest, isNull);
        expect(foreign, isNull);
        expect(missing, isNull);
      }),
    );
  });

  test("A client supplies a different account's character", () async {
    await f.start(policy: ScopePolicy.personalSkills);
    await f.use(
      (s) =>
          addTestSigner(s, character: 411, digest: ssoDigest(newOAuthProof())),
    );
    await f.seed(id: 411);
    final absent = await f.post('character-access', {'characterId': '412'});
    final foreign = await f.post('character-access', {'characterId': '411'});
    expect(absent.statusCode, 403);
    expect(foreign.body, absent.body);
    expect(foreign.statusCode, 403);
    expect((await f.remove(id: 411)).statusCode, 403);
    expect((await f.remove(id: 412)).statusCode, 403);
    expect((await f.remove(bearer: newOAuthProof())).statusCode, 401);
    await f.sql('UPDATE esi_identity SET blocked=TRUE WHERE "characterId"=410');
    for (final id in ['410', '411', '412']) {
      final allow = await f.post('character-allow', {
        'characterId': id,
        'revision': '0',
        'permission': 'skills',
        'native': true,
        'nativeReturn': 1,
        'delivery': 'code',
        'proofDigest': ssoDigest(newOAuthProof()),
      });
      expect(allow.statusCode, 403);
      expect(allow.body, absent.body);
      final move = await f.post('character-move', {
        'characterId': id,
        'action': 'prepare',
        'revision': '0',
      });
      expect(move.statusCode, 403);
      expect(move.body, absent.body);
      final read = await f.readSkills(id: int.parse(id));
      expect(read.statusCode, 403);
      expect(read.body, absent.body);
      expect(f.wires, isEmpty);
    }
    expect(f.exchanges, 0);
    expect(await f.use((s) => SsoOptInRow.db.count(s)), 1);
  });

  test('lock waits use only the remaining transaction budget', () async {
    await f.start();
    final budget = CharacterBudget(() => f.now);
    await f.use(
      (s) => s.db.transaction((tx) async {
        Future<void> bound(int lock, int statement) async {
          await budget.limit(Opener.forTest(s, tx));
          final configured = await s.db.unsafeQuery('''
          SELECT setting::int FROM pg_settings
          WHERE name IN ('lock_timeout','statement_timeout') ORDER BY name
        ''', transaction: tx);
          expect(configured.map((row) => row.single), [lock, statement]);
        }

        await bound(1000, 8000);
        f.now = f.now.add(const Duration(milliseconds: 7550));
        await bound(450, 450);
        f.now = f.now.add(const Duration(milliseconds: 450));
        await expectLater(
          budget.limit(Opener.forTest(s, tx)),
          throwsA(isA<SsoProofExpired>()),
        );
      }),
    );
  });

  test('session revocation after standing refuses the write', () async {
    await f.start(policy: ScopePolicy.personalSkills);
    await f.seed();
    var calls = 0;
    f.beforeSession = () async {
      if (++calls == 2) await f.sql('DELETE FROM esi_session');
    };
    expect((await f.remove()).statusCode, 401);
    expect(await f.use((s) => SsoOptInRow.db.count(s)), 1);
  });

  test('A solo preflight checks the current approval rules', () async {
    await f.start();
    final result = await f.post('character-move', {
      ...target,
      'action': 'checkJoin',
      'revision': '0',
      'ownerFingerprint': ssoDigest('410:alt-owner'),
    });
    expect(result.statusCode, 403);
    expect((await f.details())['phase'], 'unassigned');
  });

  test(
    'a proof that lapses while the move waits is the same refusal',
    () async {
      await f.start();
      final move = {
        ...target,
        'action': 'join',
        'ownerFingerprint': ssoDigest('410:alt-owner'),
        'proof': newOAuthProof(),
      };
      // The clock passes the eight-second budget once the lock is held: the
      // move answers 503 and reserves nothing.
      f.afterCharacterLock = (_) async {
        f.now = f.now.add(const Duration(seconds: 9));
      };
      final lapsed = await f.post('character-move', move);
      f.afterCharacterLock = null;
      expect(lapsed.statusCode, 503, reason: lapsed.body);
      expect((await f.details())['phase'], 'unassigned');
      // The same move on time reserves.
      final fresh = await f.post('character-move', move);
      expect(fresh.statusCode, 200, reason: fresh.body);
      expect(jsonDecode(fresh.body), {'status': 'released'});
    },
  );

  test('Rules missing on a server with no saved permission', () async {
    await f.start();
    final detail = await f.details();
    expect(detail['policy'], 'unavailable');
    expect(detail['permission'], 'none');
    expect(detail['canAllow'], false);
    expect(detail['canRemove'], false);
    expect(detail['characterName'], 'Linked pilot');
    expect(detail['revision'], '0');
    expect(
      jsonEncode(detail),
      isNot(matches('accountId|alt-owner|proof|esi-skills|token|fingerprint')),
    );
  });

  test('A computer controls the character instead', () async {
    await f.start();
    await f.use(
      (s) => SsoHolderRow.db.insertRow(
        s,
        SsoHolderRow(
          characterId: 410,
          generation: 3,
          phase: 'deviceReserved',
          proofDigest: ssoDigest('not a public value'),
        ),
      ),
    );
    final detail = await f.details();
    expect(detail['phase'], 'deviceReserved');
    expect(detail['generation'], '3');
    expect(detail['canRemove'], false);
    expect(detail['canAllow'], false);
    expect((await f.remove()).statusCode, 403);
    expect(
      (await f.use((s) => SsoHolderRow.db.findFirstRow(s)))!.proofDigest,
      ssoDigest('not a public value'),
    );
  });

  test('A new owner opens a transferred character', () async {
    await f.start(policy: ScopePolicy.personalSkills);
    await f.seed();
    await f.sql('DELETE FROM esi_scope_opt_in');
    await f.sql(
      "UPDATE esi_identity SET owner='new', \"ownershipGeneration\"=1, \"authorityRevision\"=1 WHERE \"characterId\"=410",
    );
    await f.sql(
      "UPDATE esi_token_vault SET status='parked', generation=2, \"sealedCredential\"=NULL",
    );
    final detail = await f.details();
    expect(detail['permission'], 'none');
    expect(detail['canAllow'], true);
    expect(detail['canRead'], false);
    expect(detail['canRemove'], false);
  });

  test(
    'strict target shapes and exact credential precede any mutation',
    () async {
      await f.start(policy: ScopePolicy.personalSkills);
      await f.seed();
      for (final body in <Object>[
        {},
        {...target, 'unexpected': true},
        {'characterId': 410},
        {'characterId': '0'},
        {'characterId': '0410'},
        {'characterId': '9223372036854775808'},
        r'{"characterId":"409","character\u0049d":"410"}',
        '{"characterId":"410","characterId":"410"}',
        {'characterId': '1' * 2048},
      ]) {
        expect((await f.post('character-access', body)).statusCode, 400);
      }
      for (final rev in ['-1', '00', '1e2', '9223372036854775808']) {
        expect((await f.remove(revision: rev)).statusCode, 400);
      }
      for (final action in [
        'skills',
        'opt-in',
        'begin',
        'take',
        'take-intent',
        'release',
        'join',
      ]) {
        expect(
          (await f.post(action, {...target, 'enabled': false})).statusCode,
          400,
        );
      }
      final cookie = f.headers()
        ..remove('authorization')
        ..addAll({
          'cookie': '__Host-kaname-session=${f.main}',
          'x-serverpod-auth-mode': 'cookie',
          'x-kaname-session': ssoSessionRef(ssoDigest(f.main)),
        });
      expect(
        (await f.post('character-access', target, custom: cookie)).statusCode,
        200,
      );
      expect(
        (await f.post(
          'character-access',
          target,
          custom: {
            ...cookie,
            'x-kaname-session': ssoSessionRef(ssoDigest(f.alt)),
          },
        )).statusCode,
        409,
      );
      expect(
        (await f.post(
          'character-access',
          target,
          custom: {...cookie, 'authorization': 'Bearer ${f.alt}'},
        )).statusCode,
        400,
      );
      expect(
        (await f.post(
          'character-access',
          target,
          custom: {...cookie, 'origin': 'https://elsewhere.test'},
        )).statusCode,
        400,
      );
      expect((await f.details())['canRead'], true);
    },
  );

  test('no-access standing does not expose a linked target', () async {
    await f.start(admin: false);
    await f.seed();
    expect(
      (await f.post('character-access', {'characterId': '409'})).statusCode,
      403,
    );
    expect((await f.post('character-access', target)).statusCode, 403);
    expect((await f.remove()).statusCode, 403);
    expect(await f.use((s) => SsoOptInRow.db.count(s)), 1);
  });

  test(
    'twelve details leave four writes, including across a disconnected request',
    () async {
      await f.start();
      final release = Completer<void>();
      final reads = Completer<void>();
      final full = Completer<void>();
      var calls = 0;
      var expectingRefusal = false;
      f.beforeSession = () async {
        calls++;
        // If a capped request enters the service, let it complete rather than
        // waiting for a release that depends on its own refusal.
        if (expectingRefusal) return;
        if (calls == 12) reads.complete();
        if (calls == 16) full.complete();
        await release.future;
      };
      final disconnect = Completer<void>();
      final request =
          http.AbortableRequest(
              'POST',
              f.uri('character-access'),
              abortTrigger: disconnect.future,
            )
            ..headers.addAll(f.headers())
            ..body = jsonEncode(target);
      final aborted = expectLater(
        f.client.send(request),
        throwsA(isA<http.RequestAbortedException>()),
      );
      final pending = [
        for (var i = 0; i < 11; i++) f.post('character-access', target),
      ];
      try {
        await reads.future;
        disconnect.complete();
        await aborted;
        expectingRefusal = true;
        expect((await f.post('character-access', target)).statusCode, 429);
        expectingRefusal = false;
        pending.addAll([for (var i = 0; i < 4; i++) f.remove()]);
        await full.future;
        expectingRefusal = true;
        expect((await f.remove()).statusCode, 429);
        expect(calls, 16);
      } finally {
        f.beforeSession = null;
        release.complete();
        await Future.wait(pending);
      }
      expect((await f.details())['characterId'], '410');
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
