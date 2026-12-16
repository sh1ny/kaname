import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:kaname_esi_sso/kaname_esi_sso.dart';
import 'package:kaname_server/src/esi/sso_sessions.dart';
import 'package:test/test.dart';

import 'character_fixture.dart';

extension NativeAttempt on CharacterFixture {
  Map<String, String> anonymous({int? ip}) {
    final h = headers()..remove('authorization');
    if (ip != null) h['x-forwarded-for'] = '192.0.2.$ip';
    return h;
  }

  Future<http.Response> beginNative(
    String proof, {
    String delivery = 'phone',
    int? ip,
  }) => post('begin', {
    'native': true,
    'nativeReturn': 1,
    'delivery': delivery,
    'proofDigest': ssoDigest(proof),
  }, custom: anonymous(ip: ip));
  Future<Approval> native({String delivery = 'phone', int? ip}) async {
    final proof = newOAuthProof();
    final r = await beginNative(proof, delivery: delivery, ip: ip);
    expect(r.statusCode, 200, reason: r.body);
    final map = jsonDecode(r.body) as Map<String, Object?>;
    return (
      attempt: map['attemptId']! as String,
      proof: proof,
      state: Uri.parse(map['authorizationUrl']! as String)
          .queryParameters['state']!,
      cookie: null,
    );
  }

  Future<String> answer(Approval a, {bool cancel = false}) async {
    final r = cancel
        ? await client.get(
            uri('callback?state=${a.state}&error=access_denied'),
            headers: anonymous(),
          )
        : await callback(a);
    return RegExp('(?:<code>|&amp;code=)([A-Za-z0-9_-]{22})')
        .firstMatch(r.body)![1]!;
  }

  Map<String, Object> request(Approval a) => {
    'attemptId': a.attempt,
    'proof': a.proof,
  };
  Future<http.Response> redeem(
    Approval a,
    String code, {
    Map<String, Object> extra = const {},
    Map<String, String>? custom,
  }) => post('complete', {
    ...request(a),
    'code': code,
    ...extra,
  }, custom: custom ?? anonymous());
  Future<http.Response> cancelNative(Approval a, {String? proof}) => post(
    'native-cancel',
    {...request(a), 'proof': proof ?? a.proof},
    custom: anonymous(),
  );
}
