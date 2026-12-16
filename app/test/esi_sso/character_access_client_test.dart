import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kaname_app/esi_sso/data/account_types.dart';
import 'package:kaname_app/esi_sso/data/character_access.dart';
import 'package:kaname_app/esi_sso/data/connected_account.dart';

import 'support/character_server.dart';

const _target = AccountPilot(characterId: '456', name: 'Alt');

void main() {
  test('no foreign, contradictory or malformed authorization is presented', () async {
    for (final response in [
      '{"characterId":"456"}',
      '{"characterId":"123"}',
      '{"characterId":"123","characterName":"Main","revision":"3",'
          '"generation":"2","phase":"serverHeld","permission":"saved",'
          '"policy":"optional","blocked":false,"canRead":true,"canMove":true,'
          '"canAllow":true,"canRemove":true}',
      '{"characterId":"456","characterName":"Alt","revision":"3",'
          '"generation":"2","phase":"deviceReserved","permission":"saved",'
          '"policy":"optional","blocked":false,"canRead":false,"canMove":false,'
          '"canAllow":false,"canRemove":true}',
      for (final value in ['true', 'null', '1'])
        '{"characterId":"456","characterName":"Alt","revision":"3",'
            '"generation":"2","phase":"serverHeld","permission":"saved",'
            '"policy":"optional","blocked":false,"canRead":true,"canMove":true,'
            '"needsRenewal":$value,"canAllow":true,"canRemove":true}',
      '[]',
      'not-json',
    ]) {
      final session = await characterLogin(
        (_) async => http.Response(response, 200),
      );
      final result = await session.details('456');
      expect(result.info, isNull);
      expect(result.failure, AccessResult.unavailable);
    }
  });
  test('The pilot confirms removal on a server that predates permission choices: only its exact response qualifies', () async {
    for (final (status, body) in [
      (404, '{}'),
      (404, '<html>not found</html>'),
      (503, '{"status":"signInFailed"}'),
      (404, '{"status":"unavailable"}'),
      (404, '{"status":"signInFailed","redirect":true}'),
    ]) {
      final session = await characterLogin(
        (_) async => http.Response(body, status),
      );
      expect(
        (await session.details('456')).failure,
        isNot(AccessResult.unsupported),
      );
    }
  });
  test('An older server understands only signer operations', () async {
    final requests = <String>[];
    final session = await characterLogin((request) async {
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
    const target = (characterId: '456', revision: '1');
    expect((await session.details('456')).failure, AccessResult.unsupported);
    expect((await session.readCharacter(target)).$1, AccountNotice.unavailable);
    expect(await session.removePermission(target), AccessResult.unsupported);
    expect(
      (await session.authority.start(
        session: session,
        target: target,
        delivery: NativeDelivery.code,
      )).$2,
      isNull,
    );
    expect(requests, [
      'character-move',
      'character-move',
      'character-access',
      'character-skills',
      'character-remove',
      'character-allow',
    ]);
  });
  test('an unrelated success cannot release a parked character', () async {
    final session = await characterLogin(
      (_) async => http.Response('{"status":"confirmed"}', 200),
    );
    final move = session.moveFor(_target, '1');
    expect(await move.release('a' * 43, '5'), AccountNotice.unavailable);
    expect(await move.join('a' * 43, 'b' * 64), AccountNotice.unavailable);
  });
}
