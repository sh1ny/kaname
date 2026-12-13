import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kaname_app/esi_sso/data/account_types.dart';
import 'package:kaname_app/esi_sso/data/connected_account.dart';

const _target = AccountPilot(characterId: '456', name: 'Alt');

Future<ConnectedSession> _login(
  Future<http.Response> Function(http.Request) send,
) async {
  const pilot = {
    'characterId': '123',
    'characterName': 'Signer',
    'memberId': 'fixture',
    'admin': false,
    'holder': 'serverHeld',
  };
  final client = MockClient((request) async {
    switch (request.url.pathSegments.last) {
      case 'begin':
        return http.Response(
          jsonEncode({
            'attemptId': 'a' * 43,
            'authorizationUrl': 'https://login.eveonline.com/authorize',
          }),
          200,
        );
      case 'complete':
        return http.Response(jsonEncode({...pilot, 'session': 'b' * 43}), 200);
      case 'viewer':
        return http.Response(jsonEncode(pilot), 200);
      default:
        return send(request);
    }
  });
  addTearDown(client.close);
  final api = ConnectedAccount(
    Uri.parse('https://fixture.test'),
    client,
    native: true,
  );
  final (_, attempt) = await api.start();
  return (await api.complete(attempt!)).$2!;
}

void main() {
  test('An older server understands only signer operations', () async {
    final requests = <String>[];
    final session = await _login((request) async {
      requests.add(request.url.pathSegments.last);
      return http.Response('{"status":"signInFailed"}', 404);
    });
    final move = session.moveFor(_target, '1');
    expect(await move.prepareTake(), isA<DeviceTakeUnprepared>());
    expect(
      await move.takeIntent('a' * 43, 5, reconcile: true),
      isA<DeviceTakeIncomplete>(),
    );
    expect(await move.take('a' * 43), isA<DeviceTakeIncomplete>());
    expect(requests, ['character-move', 'character-move']);
  });
  test('an unrelated success cannot release a parked character', () async {
    final session = await _login(
      (_) async => http.Response('{"status":"confirmed"}', 200),
    );
    final move = session.moveFor(_target, '1');
    expect(await move.release('a' * 43, '5'), AccountNotice.unavailable);
    expect(await move.join('a' * 43, 'b' * 64), AccountNotice.unavailable);
  });
}
