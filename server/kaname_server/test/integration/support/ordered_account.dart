import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:test/test.dart';

import 'character_fixture.dart';

extension OrderedAccount on CharacterFixture {
  Future<http.Response> requestRoster({
    String path = 'memberRoster/ordered',
    String? bearer,
    String body = '{"after":null}',
  }) => client.post(
    Uri.parse('${pod.baseUrl}$path'),
    headers: headers(bearer: bearer),
    body: body,
  );

  Future<Map<String, Object?>> ordered({
    String? bearer,
    String? after,
    String status = 'ok',
    bool generated = false,
  }) async {
    final r = await requestRoster(
      path: generated ? 'memberRoster' : 'memberRoster/ordered',
      bearer: bearer,
      body: jsonEncode({if (generated) 'method': 'ordered', 'after': after}),
    );
    expect(r.statusCode, 200, reason: r.body);
    final page = jsonDecode(r.body) as Map<String, Object?>;
    expect(page['status'], status, reason: r.body);
    return page;
  }

  Future<void> pad() => sql('''
    INSERT INTO esi_identity ("accountId", "characterId", "characterName", owner, blocked)
    SELECT $account, n, 'Equal', 'owner', false FROM generate_series(411,509) n
  ''');

  Future<void> affiliation(int character, int corporation) => sql('''
    INSERT INTO character_affiliation ("identityId","corporationId","observedAt","lookupOrder")
    SELECT id, $corporation, '${now.toUtc().toIso8601String()}', 1 FROM esi_identity WHERE "characterId"=$character
    ON CONFLICT ("identityId") DO UPDATE SET "corporationId"=excluded."corporationId", "observedAt"=excluded."observedAt", "lookupOrder"=character_affiliation."lookupOrder"+1
  ''');
}

extension OrderedFields on Map<String, Object?> {
  List<Map<String, Object?>> get cards =>
      (this['characters']! as List<Object?>).cast<Map<String, Object?>>();
  List<String> get ids =>
      cards.map((row) => row['characterId']! as String).toList();
  String get next => this['next']! as String;
  Map<String, Object?> field(String name) =>
      this[name]! as Map<String, Object?>;
}
