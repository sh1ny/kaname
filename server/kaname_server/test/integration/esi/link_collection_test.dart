import 'dart:convert';

import 'package:kaname_esi_sso/kaname_esi_sso.dart';
import 'package:kaname_server/src/esi/sso_sessions.dart';
import 'package:test/test.dart';

import '../support/account_link.dart';
import '../support/character_fixture.dart';
import '../support/ordered_account.dart';

void main() {
  late CharacterFixture f;
  setUp(() async {
    f = CharacterFixture();
    await f.start(policy: ScopePolicy.personalSkills);
    f.skills = false;
  });
  test('An exact link outcome reaches its starting tab', () async {
    f.approvedCharacter = 411;
    final a = await f.beginLink();
    final page = await f.callback(a);
    final public = await f.post('complete', {
      'attemptId': a.attempt,
      'proof': a.proof,
    }, custom: f.headers()..remove('authorization'));
    expect(jsonDecode(public.body), {
      'status': 'settled',
      'outcome': 'linked',
      'characterName': 'Name in JWT',
    });
    final wrong = await f.post('link-result', {
      'attemptId': a.attempt,
      'proof': '${a.proof.startsWith('A') ? 'B' : 'A'}${a.proof.substring(1)}',
    }, custom: f.cookie(f.main));
    expect(wrong.statusCode, 403);
    expect(wrong.body, isNot(contains('undoProof')));
    final result = await f.collect(a);
    expect(result.statusCode, 200);
    final body = jsonDecode(result.body) as Map<String, Object?>;
    expect(body['characterId'], '411');
    expect(body['status'], 'added');
    expect(body['undoProof'], isA<String>());
    for (final source in [public.body, page.body, page.headers.toString()]) {
      expect(source, isNot(contains(body['undoProof']! as String)));
      expect(source, isNot(contains('undoProof')));
    }
    f.now = f.now.add(const Duration(seconds: 60));
    expect(jsonDecode((await f.collect(a)).body), body);
    expect(await f.undo(body), 'undone');
    expect((await f.collect(a)).body, isNot(contains('undoProof')));
  });
  test('Another sign-in replaces the cookie before collection', () async {
    f.approvedCharacter = 411;
    final a = await f.beginLink();
    await f.callback(a);
    for (final headers in [
      f.cookie(f.alt),
      f.cookie(f.main)..remove('origin'),
      f.cookie(f.main)..remove('x-kaname-session'),
      f.cookie(f.main)..['authorization'] = 'Bearer ${f.main}',
      f.headers(),
    ]) {
      final r = await f.collect(a, custom: headers);
      expect(r.statusCode, isNot(200));
      expect(r.body, isNot(contains('undoProof')));
    }
    await f.sql('DELETE FROM esi_session');
    expect((await f.collect(a)).statusCode, 401);
  });
  test('Uncertain Undo while the browser changes sessions', () async {
    f.approvedCharacter = 411;
    final a = await f.beginLink();
    await f.callback(a);
    final body = jsonDecode((await f.collect(a)).body) as Map<String, Object?>;
    final ref = ssoSessionRef(ssoDigest(f.main));
    await f.sql(
      "UPDATE esi_session SET ref='$ref' WHERE digest='${ssoDigest(f.main)}'",
    );
    final cookie = f.cookie(f.main);
    final changed = await f.post('undo-link', {
      'characterId': '411',
      'proof': body['undoProof'],
    }, custom: cookie);
    expect(changed.statusCode, 200);
    final end = await f.post('session/end', {
      'sessionRef': ref,
    }, custom: f.cookie(f.alt));
    expect(end.statusCode, 200);
    expect(end.headers, isNot(contains('set-cookie')));
    expect((await f.ordered(bearer: f.alt)).ids, ['409', '410']);
    expect((await f.requestRoster()).statusCode, 401);
  });
  test('Repeating an existing link', () async {
    final a = await f.beginLink();
    final page = await f.callback(a);
    expect(page.body, contains('already on this account'));
    expect(page.body, isNot(contains('was added')));
    final generic = await f.post('complete', {
      'attemptId': a.attempt,
      'proof': a.proof,
    }, custom: f.headers()..remove('authorization'));
    expect(
      (jsonDecode(generic.body) as Map<String, Object?>)['outcome'],
      'linked',
    );
    expect(jsonDecode((await f.collect(a)).body), {
      'status': 'alreadyLinked',
      'characterId': '410',
      'characterName': 'Name in JWT',
    });
    final legacy = await f.beginLink(current: false);
    await f.callback(legacy);
    expect((await f.collect(legacy)).body, isNot(contains('alreadyLinked')));
  });
}
