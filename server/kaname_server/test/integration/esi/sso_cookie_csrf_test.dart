import 'dart:convert';
import 'dart:io';

import 'package:kaname_client/kaname_client.dart' as wire;
import 'package:kaname_server/src/esi/server_sso.dart';
import 'package:kaname_server/src/generated/protocol.dart';
import 'package:serverpod/serverpod.dart';
import 'package:serverpod_shared/serverpod_shared.dart';
import 'package:test/test.dart';

import '../support/cookie_session_pod.dart';

const _hangGuard = Timeout(Duration(minutes: 3));

void main() {
  late CookiePod cookies;
  late CookiePilot pilot;

  setUp(() async {
    cookies = await CookiePod.start();
    addTearDown(cookies.stop);
    addTearDown(cookies.close);
    pilot = await cookies.signIn(410);
  });

  Map<String, Object?> decode(CookieReply reply) =>
      jsonDecode(reply.body) as Map<String, Object?>;

  Future<CookieReply> viewer(Map<String, List<String>> headers) =>
      cookies.send('auth/esi/viewer', headers: headers);

  /// The status of an authenticated read; `denied` means no session.
  Future<String> ownRows(Map<String, List<String>> headers) async =>
      (await cookies.client(headers).esiCallLog.ownRows(null)).status;

  group('Given a live session cookie', () {
    test('a reload keeps the pilot signed in', () async {
      final reply = await viewer(
        cookies.browserHeaders(pilot, namePilot: false),
      );
      expect(reply.status, 200);
      expect(decode(reply)['sessionRef'], pilot.ref);
      expect(decode(reply)['memberId'], pilot.accountId.toString());
    }, timeout: _hangGuard);

    test('the app\'s own call', () async {
      final headers = cookies.browserHeaders(pilot);
      expect(await ownRows(headers), 'ok');
      final reply = await viewer(headers);
      expect(reply.status, 200);
      expect(decode(reply)['sessionRef'], pilot.ref);
    }, timeout: _hangGuard);

    test('an unnamed cookie call does not authenticate', () async {
      final unnamed = cookies.browserHeaders(pilot, namePilot: false);
      await expectLater(
        cookies.client(unnamed).esiCallLog.ownRows(null),
        throwsA(
          isA<wire.ServerpodClientHttpException>().having(
            (e) => e.statusCode,
            'statusCode',
            401,
          ),
        ),
      );
    }, timeout: _hangGuard);

    test('a native bearer call keeps working with no marker', () async {
      final headers = {
        'authorization': ['Bearer ${pilot.bearer}'],
        'x-forwarded-proto': ['https'],
        'x-forwarded-host': ['kaname.test'],
        'x-forwarded-for': ['192.0.2.1'],
        'content-type': ['application/json'],
      };
      expect(await ownRows(headers), 'ok');
      expect((await viewer(headers)).status, 200);
    }, timeout: _hangGuard);

    test('a cross-site form', () async {
      Map<String, List<String>> without(String name) =>
          cookies.browserHeaders(pilot)..remove(name);
      // A missing Origin passes Serverpod and is refused by Kaname.
      final missingOrigin = without('origin');
      expect(await ownRows(missingOrigin), 'denied');
      expect((await viewer(missingOrigin)).status, 401);
      // No marker, or the anonymous transport marker.
      final missingMarker = without(cookieMarker);
      expect(await ownRows(missingMarker), 'denied');
      expect((await viewer(missingMarker)).status, 401);
      final transport = cookies.browserHeaders(pilot)
        ..[cookieMarker] = ['cookie-transport'];
      expect(await ownRows(transport), 'denied');
      expect((await viewer(transport)).status, 401);
      // A foreign Origin.
      final foreign = cookies.browserHeaders(pilot)
        ..['origin'] = ['https://elsewhere.test'];
      await expectLater(
        cookies.client(foreign).esiCallLog.ownRows(null),
        throwsA(isA<wire.ServerpodClientForbidden>()),
      );
      expect((await viewer(foreign)).status, 400);
      // A state change from another site changes nothing.
      for (final headers in [missingOrigin, missingMarker, foreign]) {
        await cookies.send('auth/esi/sign-out', headers: headers);
      }
      expect(await cookies.sessionExists(pilot), isTrue);
    }, timeout: _hangGuard);

    test('mixed or repeated credentials', () async {
      final other = await cookies.signIn(411, owner: 'other');
      // A bearer alongside: the bearer decides, the cookie does not.
      final garbage = cookies.browserHeaders(pilot)
        ..['authorization'] = ['Bearer ${'x' * 43}'];
      expect(await ownRows(garbage), 'denied');
      expect((await viewer(garbage)).status, 401);
      final both = cookies.browserHeaders(pilot, named: other.ref)
        ..['authorization'] = ['Bearer ${other.bearer}'];
      final reply = await viewer(both);
      expect(reply.status, 200);
      expect(decode(reply)['sessionRef'], other.ref);
      // The same bearer value as the cookie is still refused: both is mixed.
      final same = cookies.browserHeaders(pilot)
        ..['authorization'] = ['Bearer ${pilot.bearer}'];
      expect(await ownRows(same), 'denied');
      // Two Origin headers, two marker headers.
      final twoOrigins = cookies.browserHeaders(pilot)
        ..['origin'] = [cookieOrigin, cookieOrigin];
      expect((await viewer(twoOrigins)).status, isNot(200));
      final twoMarkers = cookies.browserHeaders(pilot)
        ..[cookieMarker] = ['cookie', 'cookie'];
      expect((await viewer(twoMarkers)).status, 401);
      final twoCookies = cookies.browserHeaders(pilot)
        ..['cookie'] = [
          '$cookieName=${pilot.bearer}',
          '$cookieName=${pilot.bearer}',
        ];
      expect((await viewer(twoCookies)).status, 401);
    }, timeout: _hangGuard);

    test(
      'a streaming connection with the cookie is not authenticated',
      () async {
        final headers = cookies.browserHeaders(pilot);
        final socket = await WebSocket.connect(
          'ws://127.0.0.1:${cookies.pod.port}/v1/websocket',
          headers: {
            for (final MapEntry(:key, :value) in headers.entries)
              if (key != 'content-type') key: value,
          },
        );
        addTearDown(socket.close);
        final protocol = Protocol();
        final response = socket
            .cast<String>()
            .map(
              (message) => WebSocketMessage.fromJsonString(message, protocol),
            )
            .firstWhere((message) => message is OpenMethodStreamResponse);
        socket.add(
          OpenMethodStreamCommand.buildMessage(
            endpoint: 'staticData',
            method: 'bundleAnnouncements',
            args: const {},
            connectionId: UuidValueJsonExtension.fromJson(
              '9f1f6a67-12cd-4ed2-866e-a3b5fd024164',
            ),
            inputStreams: const [],
            authMode: 'cookie',
          ),
        );
        await response;
        expect(cookies.handled.where((h) => h.stream), isNotEmpty);
        expect(
          cookies.handled.where((h) => h.stream && h.authenticated),
          isEmpty,
        );
      },
      timeout: _hangGuard,
    );
  });

  group('Given the registered callback', () {
    ServerpodConfig base() => ServerpodConfig(
      apiServer: ServerConfig(
        port: 8080,
        publicScheme: 'http',
        publicHost: 'localhost',
        publicPort: 8080,
      ),
      allowedOrigins: const ['https://placeholder.test'],
    );

    Map<String, String> env(String redirect, {bool local = false}) => {
      'KANAME_ESI_SSO_REDIRECT_URI': redirect,
      if (local) 'KANAME_ESI_SSO_ALLOW_LOCAL_HTTP': 'true',
    };

    test('the cookie and allowed origins come from its origin', () {
      final config = ServerSso.webSessionConfig(
        env('https://kaname.test/auth/esi/callback'),
      )(base());
      expect(config.allowedOrigins, ['https://kaname.test']);
      final cookie = config.authCookie!;
      expect(cookie.name, '__Host-kaname-session');
      expect(cookie.secure, isTrue);
      expect(cookie.sameSite, CookieSameSite.strict);
      expect(cookie.path, '/');
      expect(cookie.domain, isNull);
    });

    test('plain localhost counts only with its opt-in', () {
      const local = 'http://localhost/auth/esi/callback';
      final withOptIn = ServerSso.webSessionConfig(env(local, local: true))(
        base(),
      );
      expect(withOptIn.allowedOrigins, ['http://localhost']);
      expect(withOptIn.authCookie!.name, '__Host-kaname-session');
      final without = ServerSso.webSessionConfig(env(local))(base());
      expect(without.allowedOrigins, ['https://placeholder.test']);
      expect(without.authCookie, isNull);
    });

    test('an unusable callback leaves the configuration alone', () {
      for (final bad in [
        '',
        'https://kaname.test/other',
        'https://kaname.test/auth/esi/callback?x=1',
        'http://kaname.test/auth/esi/callback',
      ]) {
        final config = ServerSso.webSessionConfig(env(bad))(base());
        expect(config.allowedOrigins, [
          'https://placeholder.test',
        ], reason: bad);
        expect(config.authCookie, isNull, reason: bad);
      }
    });

    test('the running server holds them', () {
      final config = cookies.pod.pod.config;
      expect(config.allowedOrigins, [cookieOrigin]);
      expect(config.authCookie!.name, cookieName);
    });
  });
}
