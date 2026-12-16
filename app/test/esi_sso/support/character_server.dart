import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kaname_app/esi_sso/data/connected_account.dart';

/// A native session signed in as the main, with caller-controlled target replies.
Future<ConnectedSession> characterLogin(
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
            'nativeReturn': 1,
            'delivery': 'code',
            'authorizationUrl': 'https://login.eveonline.com/authorize',
          }),
          200,
        );
      case 'complete':
        if (jsonDecode(request.body) case {'scoped': true}) {
          return send(request);
        }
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
  final (_, attempt) = await api.start(delivery: NativeDelivery.code);
  return (await api.complete(attempt!, code: 'a' * 22)).$2!;
}
