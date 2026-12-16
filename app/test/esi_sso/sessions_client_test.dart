import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kaname_app/esi_sso/data/connected_account.dart';
import 'package:kaname_app/esi_sso/data/session_credential.dart';

import 'support/session_entries.dart';
import 'support/web_session_support.dart';

void main() {
  late FakeBrowserServer server;
  late ConnectedSession session;
  setUp(() async {
    server = FakeBrowserServer()..signIn(refOf('a'));
    session = (await WebTab.open(server)).session!;
  });

  test(
    'Cookie calls use the signed-in origin, marker and shown reference',
    () async {
      final current = signInRow(0, expiry: DateTime.utc(2027, 1, 3));
      final first = [current, for (var i = 7; i > 2; i--) signInRow(i)];
      server.routes['/auth/esi/sessions'] = (req) => json(
        req.body == '{}' ? signIns(first, more: true) : signIns([signInRow(2)]),
      );
      final page = await session.sessions() as SessionsPage;
      expect(page.entries.first.expiresAt, DateTime.utc(2027, 1, 3));
      final next = await session.sessions(after: page.next) as SessionsPage;
      expect(next.entries.single.key, sessionKey(2));
      expect(next.next, isNull);
      expect(jsonDecode(server.requests.last.body), {
        'after': 'unknown:${sessionKey(3)}',
      });
      server.routes['/auth/esi/revoke-session'] = (_) =>
          json({'status': 'absent'});
      expect(await session.revokeEntry(sessionKey(2)), SignOutResult.absent);
      expect(jsonDecode(server.requests.last.body), {'entry': sessionKey(2)});
      server.routes['/auth/esi/revoke-others'] = (_) =>
          json({'status': 'revokedOthers'});
      expect(await session.revokeOthers(), SignOutResult.confirmed);
      expect(server.requests.last.body, '{}');
      for (final request in server.requests.skip(1)) {
        expect(request.url.origin, webServerBase.origin);
        expect(request.headers[authModeHeader], 'cookie');
        expect(request.headers[sessionRefHeader], refOf('a'));
        expect(request.headers, isNot(contains('authorization')));
        expect(request.followRedirects, isFalse);
      }
    },
  );

  test('Native completion supplies only a system family and retains the issuing origin', () async {
    final requests = <http.Request>[];
    const viewer = {
      'characterId': '410',
      'characterName': 'Pilot',
      'memberId': '21',
      'admin': false,
    };
    final client = MockClient((request) async {
      requests.add(request);
      return switch (request.url.pathSegments.last) {
        'begin' => json({
          'attemptId': 'a' * 43,
          'nativeReturn': 1,
          'delivery': 'code',
          'authorizationUrl': 'https://login.eveonline.com/oauth',
        }),
        'complete' => json({...viewer, 'session': 'b' * 43}),
        'viewer' => json(viewer),
        'sessions' => json(signIns([signInRow(0, client: 'app')])),
        _ => http.Response(
          '',
          307,
          headers: {'location': 'https://other.invalid/'},
        ),
      };
    });
    addTearDown(client.close);
    final account = ConnectedAccount(webServerBase, client, native: true);
    final (_, attempt) = await account.start(delivery: NativeDelivery.code);
    final (_, issued) = await account.complete(attempt!, code: '123456');
    final body = jsonDecode(requests[1].body) as Map<String, Object?>;
    expect(
      body.keys,
      unorderedEquals(['attemptId', 'proof', 'code', 'system']),
    );
    expect(
      body['system'],
      isIn(['android', 'ios', 'windows', 'linux', 'macos']),
    );
    expect(await issued!.sessions(), isA<SessionsPage>());
    expect(await issued.revokeOthers(), SignOutResult.unconfirmed);
    expect(requests.map((r) => r.url.pathSegments.last), [
      'begin',
      'complete',
      'viewer',
      'sessions',
      'revoke-others',
    ]);
    for (final r in requests.skip(3)) {
      expect(r.headers['authorization'], 'Bearer ${'b' * 43}');
      expect(r.headers, isNot(contains(authModeHeader)));
      expect(r.url.origin, webServerBase.origin);
      expect(r.followRedirects, isFalse);
    }
  });

  test('Reject the whole page on invalid shape or continuation', () async {
    final current = signInRow(0);
    final other = signInRow(4);
    final valid = signIns([current, other]);
    final series = [current, for (var i = 8; i >= 4; i--) signInRow(i)];
    for (final body in [
      {...valid, 'extra': true},
      signIns([]),
      signIns([other]),
      signIns([current, current]),
      signIns([current, other, other]),
      signIns([current, other], more: true),
      signIns([...series, other]),
      for (final change in [
        {'entry': 'bad'},
        {'entry': sessionKey(13).toUpperCase()},
        {'expiresAt': '2026-02-31T00:00:00.000Z'},
        {'lastUsedAt': '2026-01-01T10:01:00.000Z'},
        {'system': 'private'},
        {'client': 'brand v3'},
        {'accountId': '1'},
        {'characterName': 'x' * 129},
        {'characterName': ''},
      ])
        signIns([
          {...current, ...change},
        ]),
      signIns([
        current,
        {...other, 'expiresAt': '2027-01-03T00:00:00.000Z'},
      ]),
      for (final cursor in [
        'unknown:${sessionKey(9)}',
        'untrusted',
        '1:${sessionKey(4)}',
      ])
        {...signIns(series), 'next': cursor},
    ]) {
      server.routes['/auth/esi/sessions'] = (_) => json(body);
      expect(
        await session.sessions(),
        SessionsFailure.unavailable,
        reason: body.toString(),
      );
    }
    server.routes['/auth/esi/sessions'] = (_) => json(signIns([other]));
    expect(
      await session.sessions(after: 'unknown:${sessionKey(4)}'),
      SessionsFailure.unavailable,
    );
    expect(
      await session.sessions(after: 'unknown:${sessionKey(3)}'),
      SessionsFailure.unavailable,
    );
    server.routes['/auth/esi/sessions'] = (_) => json(signIns([current]));
    final missing = await session.sessions() as SessionsPage;
    expect(missing.entries.single.expiresAt, isNull);
  });

  test('Preserve session refusal through unreadable, oversized and missing replies', () async {
    for (final status in [401, 409, 404, 429, 503, 200]) {
      for (final data in ['{', 'x' * 8193]) {
        for (final action in ['sessions', 'revoke-others', 'revoke-session']) {
          server.routes['/auth/esi/$action'] = (_) =>
              http.Response(data, status);
        }
        final auth = status == 401 || status == 409;
        expect(
          await session.sessions(),
          auth
              ? SessionsFailure.checkViewer
              : status == 404
              ? SessionsFailure.unsupported
              : SessionsFailure.unavailable,
        );
        final result = auth
            ? SignOutResult.checkViewer
            : SignOutResult.unconfirmed;
        expect(await session.revokeEntry(sessionKey(2)), result);
        expect(await session.revokeOthers(), result);
      }
    }
  });

  test('Only exact acknowledgments decide the result, without retry', () async {
    for (final (status, body, single, bulk) in [
      (
        200,
        {'status': 'revoked'},
        SignOutResult.confirmed,
        SignOutResult.unconfirmed,
      ),
      (
        200,
        {'status': 'revokedOthers'},
        SignOutResult.unconfirmed,
        SignOutResult.confirmed,
      ),
      (
        200,
        {'status': 'revoked', 'extra': true},
        SignOutResult.unconfirmed,
        SignOutResult.unconfirmed,
      ),
      (429, {'status': 'busy'}, SignOutResult.refused, SignOutResult.refused),
      (
        503,
        {'status': 'busy'},
        SignOutResult.unconfirmed,
        SignOutResult.unconfirmed,
      ),
    ]) {
      server.routes['/auth/esi/revoke-session'] = (_) => json(body, status);
      server.routes['/auth/esi/revoke-others'] = (_) => json(body, status);
      expect(await session.revokeEntry(sessionKey(2)), single);
      expect(await session.revokeOthers(), bulk);
    }
    server.down = true;
    expect(await session.revokeOthers(), SignOutResult.unconfirmed);
    expect(server.to('/auth/esi/revoke-others'), hasLength(6));
  });
}
