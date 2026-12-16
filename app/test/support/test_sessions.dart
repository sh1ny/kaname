import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kaname_app/esi_sso/data/connected_account.dart';
import 'package:kaname_app/esi_sso/logic/account.dart';
import 'package:kaname_app/esi_sso/logic/sessions.dart';
import 'package:kaname_app/shell/logic/session_actions.dart';

final _origin = Uri.parse('https://kaname.test/api/');

/// A connected session for [name], made through the real sign-in flow over
/// a fake server. Each call makes a distinct session, even for one
/// character.
Future<ConnectedSession> testSession({
  String name = 'Aster Vey',
  String characterId = '2112000001',
  String accountId = '9007199254740993',
  String token = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
  String? standing,
}) async {
  final viewer = {
    'memberId': accountId,
    'characterId': characterId,
    'characterName': name,
    'admin': false,
    'standing': ?standing,
  };
  http.Response json(Object body) => http.Response(
    jsonEncode(body),
    200,
    headers: {'content-type': 'application/json'},
  );
  final client = MockClient(
    (request) async => switch (request.url.pathSegments.last) {
      'begin' => json({
        'attemptId': token,
        'authorizationUrl': 'https://login.eveonline.com/oauth',
      }),
      'complete' => json({...viewer, 'session': token}),
      'viewer' => json(viewer),
      _ => json({}),
    },
  );
  addTearDown(client.close);
  final account = ConnectedAccount(_origin, client, native: false);
  final (_, attempt) = await account.start(delivery: NativeDelivery.code);
  final (_, session) = await account.complete(attempt!, code: 'a' * 22);
  return session!;
}

/// The test's view of the account: the current session, whether an account
/// change is finishing, and how often sign-out ran.
final class TestAccount extends Notifier<TestAccountState> {
  @override
  TestAccountState build() => const (session: null, busy: false, signOuts: 0);

  /// Makes [session] current, as a sign-in that replaces the last one does.
  void use(ConnectedSession? session) =>
      state = (session: session, busy: state.busy, signOuts: state.signOuts);

  /// Marks an account change as finishing, or done.
  void setBusy(bool busy) =>
      state = (session: state.session, busy: busy, signOuts: state.signOuts);

  /// What the account's sign-out does to local state: drops the session.
  Future<void> signOut() async {
    state = (session: null, busy: state.busy, signOuts: state.signOuts + 1);
  }
}

/// The test account's state.
typedef TestAccountState = ({
  ConnectedSession? session,
  bool busy,
  int signOuts,
});

/// The test account.
final testAccountProvider = NotifierProvider<TestAccount, TestAccountState>(
  TestAccount.new,
);

/// Binds the frame's session, busy flag and sign-out to [testAccountProvider].
final List<Override> testAccountOverrides = [
  desktopAccountProvider.overrideWith((_) async => null),
  connectedAccountSessionProvider.overrideWith(
    (ref) => ref.watch(testAccountProvider.select((state) => state.session)),
  ),
  accountBusyProvider.overrideWith(
    (ref) => ref.watch(testAccountProvider.select((state) => state.busy)),
  ),
  signOutHereBusyProvider.overrideWith(
    (ref) => ref.watch(testAccountProvider.select((state) => state.busy)),
  ),
  signOutActionProvider.overrideWith(
    (ref) => ref.read(testAccountProvider.notifier).signOut,
  ),
];
