import 'dart:async';
import 'dart:convert';

import 'package:kaname_esi_sso/kaname_esi_sso.dart';
import 'package:kaname_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../support/character_fixture.dart';
import '../support/native_attempt.dart';

void main() {
  late CharacterFixture f;
  setUp(() async {
    f = CharacterFixture();
    await f.start(policy: ScopePolicy.personalSkills);
  });
  Future<void> release(Approval a, {String? proof}) async {
    final r = await f.cancelNative(a, proof: proof);
    expect(r.statusCode, 200);
    expect(jsonDecode(r.body), {'status': 'ok'});
    expect(r.headers['set-cookie'], isNull);
    expect(r.headers['location'], isNull);
  }

  test('Only the initiating app releases a pending attempt', () async {
    final web = await f.begin();
    await release(web);
    await f.callback(web);
    expect(await f.outcome(web), 'granted');
    f.skills = false;
    final a = await f.native();
    final body = f.request(a);
    for (final invalid in [
      jsonEncode(body).replaceFirst('{', r'{"\u0070roof":"x",'),
      {'attemptId': a.attempt},
      {...body, 'code': 'x' * 22},
      {...body, 'proof': 'short'},
    ]) {
      expect(
        (await f.post(
          'native-cancel',
          invalid,
          custom: f.anonymous(),
        )).statusCode,
        400,
      );
    }
    for (final h in [f.headers(), f.cookie(f.main)]) {
      expect((await f.post('native-cancel', body, custom: h)).statusCode, 400);
    }
    await release(a, proof: newOAuthProof());
    final answer = await f.answer(a);
    await release(a);
    await release(a);
    expect(jsonDecode((await f.redeem(a, answer)).body), {'status': 'ended'});
    final refused = await f.native();
    final code = await f.answer(refused, cancel: true);
    await release(refused);
    expect(jsonDecode((await f.redeem(refused, code)).body), {
      'status': 'ended',
    });
    expect(await f.use((s) => SsoSessionRow.db.count(s)), 2);
  });
  test('Repeated cancellations free capacity', () async {
    for (var i = 0; i < 4; i++) {
      final a = await f.native();
      await release(a);
      await release(a);
    }
    await f.native(delivery: 'code');
    for (var i = 0; i < 3; i++) {
      await f.native();
    }
    expect((await f.beginNative(newOAuthProof())).statusCode, 429);
  });
  test(
    'Only the initiating app releases a pending attempt: exchange in progress',
    () async {
      f.skills = false;
      final a = await f.native();
      final entered = Completer<void>();
      final resume = Completer<void>();
      f.beforeExchange = () async {
        entered.complete();
        await resume.future;
      };
      final pending = f.callback(a);
      await Future.any([
        entered.future,
        pending.then((_) => fail('Did not exchange')),
      ]);
      try {
        await release(a);
        for (var i = 0; i < 4; i++) {
          await f.native();
        }
      } finally {
        resume.complete();
      }
      final r = await pending;
      expect(r.body, contains('already finished or ended'));
      expect(r.body, isNot(contains('href=')));
      expect(r.headers['location'], isNull);
      expect(f.exchanges, 1);
    },
  );
  for (final refusal in [false, true]) {
    test('Release races completion: refusal=$refusal', () async {
      if (refusal) f.approvedCharacter = 409;
      final a = await f.begin(native: true);
      final code = await f.answer(a);
      for (var i = 0; i < 3; i++) {
        await f.native();
      }
      final entered = Completer<void>();
      final resume = Completer<void>();
      Future<void> barrier() async {
        f.beforeSession = null;
        entered.complete();
        await resume.future;
      }

      if (refusal) {
        f.beforeSession = barrier;
      } else {
        f.beforeGrantCommit = barrier;
      }
      final pending = f.complete(a, code: code);
      await Future.any([
        entered.future,
        pending.then((_) => fail('No admission')),
      ]);
      try {
        await release(a);
        expect((await f.beginNative(newOAuthProof())).statusCode, 429);
        expect((await f.complete(a, code: code)).statusCode, 400);
      } finally {
        resume.complete();
      }
      final r = await pending;
      expect(
        jsonDecode(r.body),
        containsPair('status', refusal ? 'wrongCharacter' : 'authorized'),
      );
      expect(await f.use((s) => EsiTokenVaultRow.db.count(s)), refusal ? 0 : 1);
      await f.native();
    });
  }
}
