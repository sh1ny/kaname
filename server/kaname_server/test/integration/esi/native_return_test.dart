import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:kaname_esi_sso/kaname_esi_sso.dart';
import 'package:kaname_server/src/esi/sso_sessions.dart';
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
  Map<String, String> anonymous() => f.headers()..remove('authorization');
  Future<http.Response> post(
    Object body, {
    String path = 'begin',
    Map<String, String>? headers,
  }) => f.post(path, body, custom: headers ?? anonymous());
  Map<String, Object> fields(String mode, {int port = 1024, String? proof}) => {
    'native': true,
    'nativeReturn': 1,
    'delivery': mode,
    if (mode == 'desktop') 'port': port,
    'proofDigest': ssoDigest(proof ?? newOAuthProof()),
  };
  Future<Approval> start(
    String mode, {
    String kind = 'signIn',
    int port = 1024,
  }) async {
    final proof = newOAuthProof();
    final body = {
      ...fields(mode, port: port, proof: proof),
      if (kind == 'permission') ...{
        'characterId': '410',
        'permission': 'skills',
        'revision': '0',
      },
      if (kind == 'link') ...{'link': true, 'accountVersion': 1},
    };
    final r = await post(
      body,
      path: kind == 'permission' ? 'character-allow' : 'begin',
      headers: kind == 'signIn' ? null : f.headers(),
    );
    expect(r.statusCode, 200, reason: r.body);
    final map = jsonDecode(r.body) as Map<String, Object?>;
    expect(map['delivery'], mode);
    expect(map['nativeReturn'], 1);
    expect(r.headers['set-cookie'], isNull);
    final id = map['attemptId']! as String;
    final state = Uri.parse(map['authorizationUrl']! as String)
        .queryParameters['state']!;
    expect(state, matches(r'^n1_[A-Za-z0-9_-]{43}$'));
    expect(state.substring(3), isNot(id));
    expect(id, isNot(proof));
    return (attempt: id, proof: proof, state: state, cookie: null);
  }

  Future<http.Response> callback(
    Approval a, {
    String query = 'code=fixture',
  }) async {
    final req = http.Request('GET', f.uri('callback?state=${a.state}&$query'))
      ..headers.addAll(anonymous())
      ..followRedirects = false;
    final r = await http.Response.fromStream(await f.client.send(req));
    expect(r.headers['set-cookie'], isNull);
    expect(r.headers['cache-control'], 'no-store');
    expect(r.headers['referrer-policy'], 'no-referrer');
    expect(r.headers['x-content-type-options'], 'nosniff');
    expect(r.body, isNot(contains(a.proof)));
    expect(r.body, isNot(contains(a.state)));
    return r;
  }

  Future<void> ended(Approval a) async {
    final r = await callback(a);
    expect(r.statusCode, 400);
    expect(r.headers['location'], isNull);
    expect(r.body, contains('already finished or ended'));
    expect(r.body, isNot(contains('<code>')));
    expect(r.body, isNot(contains('href=')));
  }

  test('A new client reaches an older server', () async {
    final probe = await post({}, path: 'native-return');
    expect(jsonDecode(probe.body), {'nativeReturn': 1});
    for (final path in ['begin', 'character-allow']) {
      final r = await post(
        {
          'native': true,
          'proofDigest': 'a' * 64,
          if (path != 'begin') ...{
            'characterId': '410',
            'permission': 'skills',
            'revision': '0',
          },
        },
        path: path,
        headers: path == 'begin' ? null : f.headers(),
      );
      expect(r.statusCode, 400);
      expect(jsonDecode(r.body), {'status': 'updateRequired'});
    }
    expect(
      (await post({'delivery': 'code'}, path: 'native-return')).statusCode,
      400,
    );
    expect(
      (await post({}, path: 'native-return', headers: f.headers())).statusCode,
      400,
    );
  });
  test('Start fails', () async {
    f.disabled = true;
    expect((await post({}, path: 'native-return')).statusCode, 503);
    expect((await post({}, path: 'begin')).statusCode, 404);
    expect((await post({}, path: 'native-return/extra')).statusCode, 404);
    expect(f.exchanges, 0);
  });
  test('The return is ambiguous or unsafe', () async {
    final phone = fields('phone');
    final encoded = jsonEncode(phone);
    final selector = {
      'characterId': '410',
      'revision': '0',
      'permission': 'skills',
    };
    for (final entry in <Object>[
      {...phone, 'delivery': 'other'},
      {...phone, 'nativeReturn': 2},
      {...phone, 'nativeReturn': 1.0},
      {...phone, 'port': 1024},
      {...phone, 'returnTo': '/x'},
      {...phone, 'url': 'https://invalid.test'},
      {...phone, 'link': true, 'scoped': true},
      {...phone, 'accountVersion': 1},
      {...phone, 'link': false},
      {...phone, 'native': false},
      {...phone, 'delivery': 'desktop'},
      fields('desktop', port: 1023),
      fields('desktop', port: 65536),
      {...fields('desktop'), 'port': '1024'},
      encoded.replaceFirst('{', '{"delivery":"code",'),
      encoded.replaceFirst('{', r'{"deliv\u0065ry":"phone",'),
    ]) {
      final bad = await post(entry);
      expect(bad.statusCode, 400, reason: '$entry');
      expect(bad.headers['location'], isNull);
      final scoped = entry is Map<String, Object>
          ? {...entry, ...selector}
          : (entry as String).replaceFirst(
              '{',
              jsonEncode(selector).replaceFirst('}', ','),
            );
      final rejected = await post(
        scoped,
        path: 'character-allow',
        headers: f.headers(),
      );
      expect(rejected.statusCode, 400, reason: '$scoped');
    }
    for (final h in [
      {'cookie': 'other=1'},
      {'x-kaname-session': 'invalid'},
      {'x-serverpod-auth-mode': 'cookie'},
    ]) {
      expect(
        (await post(phone, headers: {...anonymous(), ...h})).statusCode,
        400,
      );
      expect(
        (await post(
          {...phone, ...selector},
          path: 'character-allow',
          headers: {...f.headers(), ...h},
        )).statusCode,
        400,
      );
    }
    expect((await post(phone, headers: f.headers())).statusCode, 400);
    expect(f.exchanges, 0);
    for (final port in [1024, 65535, 1025, 65534]) {
      await start('desktop', port: port);
    }
    expect((await post(phone)).statusCode, 429);
  });
  for (final mode in ['desktop', 'phone', 'code']) {
    test('An app names a return: $mode', () async {
      for (final kind in ['signIn', 'link', 'permission']) {
        f.skills = kind == 'permission';
        final a = await start(mode, kind: kind, port: 65535);
        final r = await callback(a);
        if (mode == 'desktop') {
          expect(r.statusCode, 303);
          expect(
            r.headers['location'],
            matches(
              '^http://127[.]0[.]0[.]1:65535/kaname/return[?]attempt=${a.attempt}&code=[A-Za-z0-9_-]{22}\$',
            ),
          );
          expect(r.body, isEmpty);
        } else {
          expect(r.statusCode, 200);
          expect(r.headers['location'], isNull);
          expect(r.body, contains('Approved as Name in JWT.'));
          expect(r.body.contains('<code>'), mode == 'code');
          expect(
            r.body.contains(
              'href="io.github.sh1ny.kaname://signin/return?attempt=${a.attempt}&amp;code=',
            ),
            mode == 'phone',
          );
        }
        await ended(a);
      }
      expect(await f.use((s) => SsoSessionRow.db.count(s)), 2);
      expect(await f.use((s) => SsoIdentityRow.db.count(s)), 2);
      expect(await f.use((s) => SsoOptInRow.db.count(s)), 0);
      expect(await f.use((s) => EsiTokenVaultRow.db.count(s)), 0);
    });
  }
  test('A callback asks for another target', () async {
    final a = await start('phone');
    for (final query in [
      'code=fixture&returnTo=outside',
      'code=fixture&state=outside',
      'code=fixture&error=access_denied',
      'code=fixture&error_uri=outside',
      'code=fixture&code=outside',
      'error=access_denied&error_description=outside&error_description=bad',
    ]) {
      final r = await callback(a, query: query);
      expect(r.statusCode, 400);
      expect(r.headers['location'], isNull);
      expect(r.body, isNot(contains('outside')));
      expect(r.body, isNot(contains('href')));
    }
    expect(f.exchanges, 0);
    await callback(a, query: 'error=access_denied');
    await ended(a);
    expect(f.exchanges, 0);
  });
  test('No live return remains', () async {
    final a = await start('desktop');
    f.now = f.now.add(const Duration(minutes: 5));
    await ended(a);
    final b = await start('phone');
    f.restart();
    await ended(b);
    final released = await start('desktop');
    await f.cancelNative(released);
    await ended(released);
    expect(f.exchanges, 0);
  });
  test('Unsafe content reaches the callback', () async {
    f.skills = false;
    f.approvedName = '<img src=x onerror=alert(1)>';
    final r = await callback(await start('phone'));
    expect(r.body, contains('&lt;img src=x onerror=alert(1)&gt;'));
    expect(r.body, isNot(contains('<img')));
    expect(r.headers['content-security-policy'], contains("script-src 'none'"));
    expect(
      r.headers['content-security-policy'],
      contains("style-src 'sha256-"),
    );
    expect(r.headers['content-type'], contains('text/html; charset=utf-8'));
    f.beforeExchange = () async => throw StateError('sensitive-exchange');
    final failure = await callback(await start('desktop'));
    expect(failure.statusCode, 303);
    expect(failure.headers.toString(), isNot(contains('sensitive-exchange')));
    expect(failure.body, isEmpty);
    final rows = await f.use(
      (s) =>
          s.db.unsafeQuery('SELECT to_jsonb(l)::text FROM serverpod_log AS l'),
    );
    expect(rows.toString(), isNot(contains('sensitive-exchange')));
  });
  test('The phone browser stays open', () async {
    f.skills = false;
    final page = await callback(await start('phone'));
    expect(page.body, contains('Open Kaname'));
    expect(page.body, contains('http-equiv="refresh"'));
    for (final query in ['code=fixture', 'error=access_denied']) {
      f.approvedCharacter = 409;
      final r = await callback(
        await start('phone', kind: 'permission'),
        query: query,
      );
      expect(r.body, contains('Open Kaname'));
      expect(r.body, isNot(contains('http-equiv="refresh"')));
      expect(r.body, isNot(contains('Name in JWT')));
      expect(
        r.body,
        contains(
          query.startsWith('error') ? 'Sign-in cancelled' : 'another character',
        ),
      );
    }
  });
  test('A requested code is shown once', () async {
    f.skills = false;
    final a = await start('code');
    final first = await callback(a);
    expect(first.body, contains('<code>'));
    expect(first.body, contains('Do not share it.'));
    await ended(a);
    f.beforeExchange = () async =>
        throw StateError('synthetic-upstream-failure');
    for (final query in ['code=fixture', 'error=access_denied']) {
      final b = await start('code');
      final r = await callback(b, query: query);
      expect(r.body, contains('press Cancel'));
      expect(r.body, isNot(contains('<code>')));
      expect(r.body, isNot(contains('href=')));
      await ended(b);
    }
  });
}
