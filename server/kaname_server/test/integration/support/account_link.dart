import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:kaname_esi_sso/kaname_esi_sso.dart';
import 'package:kaname_server/src/esi/sso_sessions.dart';
import 'package:test/test.dart';

import 'character_fixture.dart';

extension AccountLink on CharacterFixture {
  Future<Approval> beginLink({bool native = false, bool current = true}) async {
    final proof = newOAuthProof();
    final r = await post('begin', {
      'native': native,
      if (native) ...{'nativeReturn': 1, 'delivery': 'code'},
      'link': true,
      'proofDigest': ssoDigest(proof),
      if (current) 'accountVersion': 1,
    }, custom: native ? headers() : cookie(main));
    expect(r.statusCode, 200, reason: r.body);
    final body = jsonDecode(r.body) as Map<String, Object?>;
    final query = Uri.parse(body['authorizationUrl']! as String)
        .queryParameters;
    expect(query['scope'] ?? '', isEmpty);
    return (
      proof: proof,
      attempt: body['attemptId']! as String,
      state: query['state']!,
      cookie: r.headers['set-cookie']?.split(';').first,
    );
  }

  Future<http.Response> collect(
    Approval a, {
    String? bearer,
    Map<String, String>? custom,
  }) => post('link-result', {
    'attemptId': a.attempt,
    'proof': a.proof,
  }, custom: custom ?? cookie(bearer ?? main));
  Future<Map<String, Object?>> link(int id, {bool current = true}) async {
    approvedCharacter = id;
    final a = await beginLink(native: true, current: current);
    final r = await callback(a);
    expect(r.statusCode, 200, reason: r.body);
    final code = RegExp('<code>([^<]+)</code>').firstMatch(r.body)![1]!;
    final result = await post('complete', {
      'link': true,
      'proof': a.proof,
      'attemptId': a.attempt,
      'code': code,
    });
    expect(result.statusCode, 200, reason: result.body);
    return jsonDecode(result.body) as Map<String, Object?>;
  }

  Future<String> undo(Map<String, Object?> link, {String? bearer}) async {
    final r = await post('undo-link', {
      'characterId': link['characterId'],
      'proof': link['undoProof'],
    }, bearer: bearer);
    expect(r.statusCode, 200, reason: r.body);
    return (jsonDecode(r.body) as Map<String, Object?>)['status']! as String;
  }

  Future<String> mutate(
    String method,
    Map<String, Object?> body, {
    String? bearer,
  }) async {
    final r = await client.post(
      Uri.parse('${pod.baseUrl}memberAccount/$method'),
      headers: headers(bearer: bearer),
      body: jsonEncode(body),
    );
    expect(r.statusCode, 200, reason: r.body);
    return (jsonDecode(r.body) as Map<String, Object?>)['status']! as String;
  }

  Future<String> promote(int id, String mainId, {String revision = '0'}) =>
      mutate('chooseMain', {
        'characterId': '$id',
        'revision': revision,
        'expectedMain': mainId,
      });
  Future<String> detachChecked(
    Map<String, Object?> snapshot, {
    String? bearer,
  }) => mutate('removeCharacter', {
    'characterId': snapshot['characterId'],
    'revision': snapshot['revision'],
    'assignmentGeneration': snapshot['generation'],
    'phase': snapshot['phase'],
    'removePermissions': false,
    'rank': snapshot['rank'],
    'remainingRank': snapshot['remainingRank'],
    'remainingName': snapshot['remainingName'],
    'expectedMain': '409',
  }, bearer: bearer);
}
