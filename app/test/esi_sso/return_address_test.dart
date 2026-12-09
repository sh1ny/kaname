import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kaname_app/esi_sso/data/connected_account.dart';

/// Starts a web sign-in for [path] and returns the `returnTo` it sent.
Future<String> _sent(String path) async {
  String? sent;
  final client = MockClient((request) async {
    sent =
        (jsonDecode(request.body) as Map<String, Object?>)['returnTo']
            as String?;
    return http.Response('{}', 503);
  });
  addTearDown(client.close);
  final api = ConnectedAccount(
    Uri.parse('https://kaname.test/api/'),
    client,
    native: false,
  );
  await api.beginWeb(kind: WebAttemptKind.signIn, returnTo: path);
  return sent!;
}

int _jsonBytes(String path) => utf8.encode(jsonEncode(path)).length;

void main() {
  test('an address of exactly 1,024 JSON bytes is sent unchanged', () async {
    final path = '/${'a' * 1021}';
    expect(_jsonBytes(path), 1024);
    expect(await _sent(path), path);
  });

  test('one JSON byte over is replaced by the root', () async {
    final path = '/${'a' * 1022}';
    expect(_jsonBytes(path), 1025);
    expect(await _sent(path), '/');
  });

  test('escapes and multibyte characters count toward the limit', () async {
    final quoted = '/${'"' * 511}';
    expect(_jsonBytes(quoted), 1025);
    expect(await _sent(quoted), '/');
    final wide = '/${'é' * 511}';
    expect(_jsonBytes(wide), 1025);
    expect(await _sent(wide), '/');
  });

  test('a link past the body limit is replaced by the root', () async {
    expect(await _sent('/${'a' * 4000}'), '/');
  });
}
