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
    f = CharacterFixture()..skills = false;
    await f.start(policy: ScopePolicy.personalSkills);
  });
  Future<int> sessions() => f.use((s) => SsoSessionRow.db.count(s));
  test('Intercept or substitute an answer', () async {
    final a = await f.native();
    final other = await f.native();
    final code = await f.answer(a);
    final wrong = await f.answer(other);
    for (final extra in [
      {'link': true},
      {'scoped': true},
      {'system': 'sensitive-device'},
      {'other': 'x'},
      {'proof': other.proof},
      {'attemptId': other.attempt},
    ]) {
      final r = await f.redeem(a, code, extra: extra);
      expect(r.statusCode, 400);
      expect(r.body, isNot(contains('session')));
    }
    final raw = jsonEncode({...f.request(a), 'code': code});
    for (final body in [
      raw.replaceFirst('{', r'{"pr\u006fof":"fake",'),
      {'attemptId': a.attempt, 'code': code},
      f.request(a),
    ]) {
      expect(
        (await f.post('complete', body, custom: f.anonymous())).statusCode,
        400,
      );
    }
    expect((await f.redeem(a, code, custom: f.headers())).statusCode, 400);
    expect(
      (await f.redeem(
        a,
        code,
        custom: f.anonymous()..['cookie'] = 'other=1',
      )).statusCode,
      400,
    );
    expect(jsonDecode((await f.redeem(a, wrong)).body), {
      'status': 'invalidCode',
    });
    expect(await sessions(), 2);
    expect((await f.redeem(a, code)).statusCode, 200);
    expect(await sessions(), 3);
  });
  test('Redeem at most once', () async {
    final a = await f.native();
    final code = await f.answer(a);
    final admitted = Completer<void>();
    final settle = Completer<void>();
    f.beforeSession = () async {
      f.beforeSession = null;
      admitted.complete();
      await settle.future;
    };
    final first = f.redeem(a, code);
    await Future.any([
      admitted.future,
      first.then((_) => fail('Did not reach admission')),
    ]);
    try {
      final competing = await f.redeem(a, code);
      expect(competing.statusCode, 400);
      expect(competing.body, isNot(contains('session')));
    } finally {
      settle.complete();
    }
    expect((await first).statusCode, 200);
    expect(jsonDecode((await f.redeem(a, code)).body), {'status': 'ended'});
    expect(await sessions(), 3);
  });
  for (final mode in ['phone', 'code']) {
    test('Correctable entry versus gone: $mode', () async {
      final a = await f.native(delivery: mode);
      final wrong = 'x' * 22;
      expect(jsonDecode((await f.redeem(a, wrong)).body), {
        'status': 'invalidCode',
      });
      final code = await f.answer(a);
      final bad = await f.redeem(a, code.startsWith('a') ? 'b' * 22 : 'a' * 22);
      expect(jsonDecode(bad.body), {'status': 'invalidCode'});
      expect((await f.redeem(a, code)).statusCode, 200);
      expect(jsonDecode((await f.redeem(a, code)).body), {'status': 'ended'});
      final expired = await f.native(delivery: mode);
      f.now = f.now.add(const Duration(minutes: 5));
      expect(jsonDecode((await f.redeem(expired, wrong)).body), {
        'status': 'ended',
      });
    });
  }
  test('The refusal reaches the app', () async {
    for (final kind in ['cancelled', 'unavailable', 'refused']) {
      final a = await f.native();
      f.skills = kind == 'refused';
      f.beforeExchange = kind == 'unavailable'
          ? () async => throw StateError('sensitive')
          : null;
      final code = await f.answer(a, cancel: kind == 'cancelled');
      expect(jsonDecode((await f.redeem(a, code)).body), {'status': kind});
      expect(jsonDecode((await f.redeem(a, code)).body), {'status': 'ended'});
    }
    expect(await sessions(), 2);
    expect(await f.use((s) => EsiTokenVaultRow.db.count(s)), 0);
  });
  test('The refusal reaches the app: exchange pool full', () async {
    final attempts = [for (var i = 1; i <= 9; i++) await f.native(ip: i)];
    final full = Completer<void>();
    final release = Completer<void>();
    f.beforeExchange = () async {
      if (f.exchanges == 8) full.complete();
      await release.future;
    };
    final pending = Future.wait(attempts.take(8).map(f.callback));
    await Future.any([
      full.future,
      pending.then((_) => fail('Expected eight held exchanges')),
    ]);
    try {
      final a = attempts.last;
      final code = await f.answer(a);
      expect(f.exchanges, 8);
      expect((await f.callback(a)).statusCode, 400);
      expect(jsonDecode((await f.redeem(a, code)).body), {'status': 'busy'});
    } finally {
      release.complete();
      await pending;
    }
    expect(await sessions(), 2);
  });
}
