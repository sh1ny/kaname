import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kaname_app/esi_sso/data/account_types.dart';
import 'package:kaname_app/esi_sso/data/connected_account.dart';
import 'package:kaname_app/esi_sso/data/session_credential.dart';

import 'support/ordered_account.dart';
import 'support/web_session_support.dart';

void main() {
  const viewer = {
    'characterId': '1',
    'characterName': 'Signer',
    'memberId': '9',
  };
  test('An older server omits the member-state fields', () {
    final pilot = AccountPilot.parse(viewer)!;
    expect(pilot.standing, AccountStanding.member);
    expect(pilot.orderedAccount, false);
  });
  test('No automatic downgrade', () {
    for (final bad in [null, '1', true, 2, 0]) {
      expect(AccountPilot.parse({...viewer, 'accountVersion': bad}), isNull);
    }
  });
  test('Mixed versions', () async {
    final server = accountServer();
    final tab = await WebTab.open(server);
    expect(tab.session!.pilot.orderedAccount, true);
    server.accountVersion = 'unsupported';
    expect(await tab.session!.refresh(), isA<ViewerRefreshUnavailable>());
  });
  Future<(WebTab, WebAttempt)> begin(FakeBrowserServer server) async {
    server.routes['/auth/esi/begin'] = (_) => json({
      'attemptId': 'a' * 43,
      'authorizationUrl': 'https://login.eveonline.com/authorize',
      'notice': 'test',
    });
    final tab = await WebTab.open(server);
    final result = await tab.notifier.beginWeb(
      WebAttemptKind.link,
      '/settings/account',
    );
    return (tab, (result as WebBeginStarted).attempt);
  }

  test('Earlier server reports link success', () async {
    final server = accountServer()..accountVersion = null;
    final (tab, a) = await begin(server);
    expect(await tab.session!.collectLink(a), isA<LegacyAddition>());
    expect(server.to('/auth/esi/link-result'), isEmpty);
  });
  test('An exact link outcome reaches its starting tab', () async {
    final server = accountServer();
    final (tab, a) = await begin(server);
    final body = jsonDecode(
      server.to('/auth/esi/begin').single.body,
    ) as Map<String, Object?>;
    expect(body['accountVersion'], 1);
    server.routes['/auth/esi/link-result'] = (r) => json({
      'status': 'absorbed',
      'characterId': '2',
      'characterName': 'Alt',
      'undoProof': 'c' * 43,
      'expiresAt': '2026-12-13T23:12:00.000Z',
    });
    final value = await tab.session!.collectLink(a) as AddedCharacter;
    expect(value.retired, true);
    expect(value.name, 'Alt');
    final request = server.to('/auth/esi/link-result').single;
    expect(request.headers[sessionRefHeader], refOf('a'));
    expect(request.url.query, isEmpty);
  });
  test('Another sign-in replaces the cookie before collection', () async {
    final server = accountServer();
    final (tab, a) = await begin(server);
    server.signIn(refOf('b'));
    server.routes['/auth/esi/link-result'] = (_) =>
        json({'status': 'differentSession'}, 409);
    expect(await tab.session!.collectLink(a), isNull);
    expect(server.to('/auth/esi/link-result'), hasLength(1));
  });
  test('Repeating an existing link', () async {
    final server = accountServer();
    final (tab, a) = await begin(server);
    server.routes['/auth/esi/link-result'] = (_) => json({
      'status': 'alreadyLinked',
      'characterId': '2',
      'characterName': 'Alt',
    });
    expect((await tab.session!.collectLink(a) as RepeatAddition).name, 'Alt');
    server.routes['/auth/esi/link-result'] = (_) => json({'status': 'linked'});
    expect(await tab.session!.collectLink(a), isNull);
  });
}
