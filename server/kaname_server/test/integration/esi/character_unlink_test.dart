import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:kaname_esi_sso/kaname_esi_sso.dart';
import 'package:kaname_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../support/character_fixture.dart';

void main() {
  late CharacterFixture f;
  setUp(() async {
    f = CharacterFixture();
    await f.start(policy: ScopePolicy.personalSkills);
  });
  Future<Map<String, Object?>> choice({bool remove = true}) async {
    final info = await f.details();
    return {
      'characterId': '410',
      'revision': info['revision'],
      'assignmentGeneration': info['generation'],
      'phase': info['phase'],
      'removePermissions': remove,
    };
  }

  Future<http.Response> send(
    Map<String, Object?> body, {
    String? bearer,
    String method = 'unlinkCharacter',
  }) => f.client.post(
    Uri.parse('${f.pod.baseUrl}memberAccount/$method'),
    headers: f.headers(bearer: bearer),
    body: jsonEncode(body),
  );
  Future<String> detach(Map<String, Object?> snapshot) async {
    final result = await send(snapshot);
    expect(result.statusCode, 200, reason: result.body);
    return (jsonDecode(result.body) as Map<String, Object?>)['status']!
        as String;
  }

  Future<SsoIdentityRow> target() => f.use(
    (s) async => (await SsoIdentityRow.db.findFirstRow(
      s,
      where: (t) => t.characterId.equals(410),
    ))!,
  );
  Future<SsoHolderRow> holder() =>
      f.use((s) async => (await SsoHolderRow.db.findFirstRow(s))!);
  Future<int> consent() => f.use((s) => SsoOptInRow.db.count(s));
  Future<int> sessions() => f.use((s) => SsoSessionRow.db.count(s));
  Future<bool> encrypted() => f.use(
    (s) async =>
        (await s.db.unsafeQuery(
              'SELECT "sealedCredential" IS NOT NULL FROM esi_token_vault',
            )).single.single!
            as bool,
  );
  test(
    'Unlinking leaves existing ESI authorization with the character',
    () async {
      await f.seed();
      final old = await holder();
      expect(await detach(await choice(remove: false)), 'unlinked');
      expect((await target()).accountId, isNull);
      expect(await sessions(), 1);
      expect((await holder()).toJson(), old.toJson());
      expect(await consent(), 1);
      expect(await encrypted(), true);
      expect((await f.readSkills()).statusCode, 403);
      expect((await f.readSkills(bearer: f.alt)).statusCode, 401);
    },
  );
  test('Unlink and remove server permissions', () async {
    await f.seed();
    final pending = await f.begin();
    final before = await holder();
    expect(await detach(await choice()), 'unlinked');
    expect(await consent(), 0);
    expect(await encrypted(), false);
    expect(await sessions(), 1);
    final detached = await target();
    expect(detached.accountId, isNull);
    expect(detached.wasDetached, true);
    expect(detached.authorityRevision, 1);
    final row = await holder();
    expect(row.proofDigest, before.proofDigest);
    expect(row.vaultGeneration, isNull);
    await f.callback(pending);
    expect(await f.outcome(pending), isNot('granted'));
    expect(await consent(), 0);
    expect(await encrypted(), false);
  });
  test('Retirement fails', () async {
    await f.seed();
    final before = await holder();
    await f.sql(
      'ALTER TABLE esi_identity ADD CONSTRAINT fixture_fail CHECK ("accountId" IS NOT NULL)',
    );
    expect(await detach(await choice()), 'unavailable');
    expect((await target()).accountId, f.account);
    expect(await consent(), 1);
    expect(await encrypted(), true);
    expect((await holder()).toJson(), before.toJson());
    expect(await sessions(), 2);
    expect((await f.readSkills()).statusCode, 200);
  });
  for (final change in [
    'grant',
    'main',
    'move',
    'generation',
    'transfer',
    'detach',
    'session',
  ]) {
    test('An old confirmation cannot erase another grant: $change', () async {
      await f.seed();
      final asked = await choice();
      switch (change) {
        case 'grant':
          final approval = await f.begin();
          await f.callback(approval);
          expect(await f.outcome(approval), 'granted');
        case 'main':
          expect(
            (await send({'characterId': '410'}, method: 'makeMain')).statusCode,
            200,
          );
        case 'move':
          await f.sql("UPDATE esi_holder_assignment SET phase='toDevice'");
        case 'generation':
          await f.sql('UPDATE esi_holder_assignment SET generation=8');
        case 'transfer':
          await f.sql(
            'UPDATE esi_identity SET "accountId"=NULL,"authorityRevision"=1 WHERE "characterId"=410',
          );
        case 'detach':
          await f.sql(
            'UPDATE esi_identity SET "authorityRevision"=2 WHERE "characterId"=410',
          );
        case 'session':
          await f.use((s) => f.sessions.signOut(s, f.main));
      }
      final before = await target();
      final held = await holder();
      final live = await sessions();
      if (change == 'session') {
        expect((await send(asked)).statusCode, 401);
      } else {
        expect(
          await detach(asked),
          change == 'main' ? 'mainRequired' : 'refused',
        );
      }
      expect((await target()).toJson(), before.toJson());
      expect((await holder()).toJson(), held.toJson());
      expect(await sessions(), live);
      expect(await encrypted(), true);
    });
  }
  test('Undo keeps permissions', () async {
    await f.seed();
    final keep = await choice(remove: false);
    for (final key in keep.keys) {
      final reply = await send({...keep}..remove(key));
      expect(reply.statusCode, isNot(200));
      expect((await target()).accountId, f.account);
    }
    expect(
      (await send({'characterId': '410'}, method: 'unlink')).statusCode,
      isNot(200),
    );
    expect(await detach(keep), 'unlinked');
    expect(await encrypted(), true);
    expect(await consent(), 1);
  });
  test('Unlink during an unresolved local move', () async {
    await f.seed();
    await f.sql("UPDATE esi_holder_assignment SET phase='toDevice'");
    final before = await holder();
    expect(await detach(await choice(remove: false)), 'unlinked');
    expect((await holder()).toJson(), before.toJson());
    expect(await encrypted(), true);
    expect(await consent(), 1);
  });
  test('Server access remains while parking', () async {
    await f.seed();
    await f.sql("UPDATE esi_holder_assignment SET phase='toDevice'");
    final before = await holder();
    expect(await detach(await choice()), 'unlinked');
    expect((await holder()).proofDigest, before.proofDigest);
    expect((await holder()).phase, 'toDevice');
    expect(await encrypted(), false);
    expect(await consent(), 0);
  });
  test('only consent is removed even for a blocked target', () async {
    await f.seed(consentOnly: true);
    await f.sql('UPDATE esi_identity SET blocked=TRUE WHERE "characterId"=410');
    expect(await detach(await choice()), 'unlinked');
    expect(await consent(), 0);
    expect((await target()).blocked, true);
  });
}
