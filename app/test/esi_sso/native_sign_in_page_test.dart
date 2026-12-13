import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kaname_app/esi_sso/data/account_types.dart';
import 'package:kaname_app/esi_sso/data/connected_account.dart';
import 'package:kaname_app/esi_sso/logic/account.dart';
import 'package:kaname_app/esi_sso/logic/session_gate.dart';
import 'package:kaname_app/esi_sso/logic/session_platform.dart';
import 'package:kaname_app/esi_sso/ui/sign_in_keys.dart';
import 'package:kaname_app/l10n/generated/app_localizations.dart';
import 'package:kaname_app/server/data/server_address.dart';
import 'package:kaname_app/server/logic/server_status.dart';
import 'package:kaname_app/shell/ui/app_frame.dart';
import 'package:kaname_app/shell/ui/shell_keys.dart';
import 'package:kaname_client/kaname_client.dart';
import 'package:material_ui/material_ui.dart';

import '../server/fake_server_address_store.dart';
import '../server/fake_server_health.dart';
import '../support/pump_shell.dart';
import '../support/test_sessions.dart';
import 'support/web_session_support.dart';

final _server = Uri.parse('https://kaname.test/api/');

final _inputs = ServerAddress(
  isWeb: false,
  isDebug: false,
  define: '',
  base: Uri.parse('https://kaname.test/'),
);

/// A desktop whose own pilot is [characterId] and holds a reservation.
final class _ReservedDesktop implements DesktopAccount {
  _ReservedDesktop(this.characterId);

  final String characterId;
  var returns = 0;

  @override
  String? get clientId => 'fixture-native';

  @override
  AccountPilot? get pilot => AccountPilot(
    characterId: characterId,
    name: 'Aster Vey',
    holder: 'deviceReserved',
  );

  @override
  bool permitsServerGrant(String characterId) => true;

  @override
  bool ownsReservationFor(String origin, String characterId) => true;

  @override
  Future<AccountNotice> returnTo(HolderRemote remote) async {
    returns++;
    return AccountNotice.none;
  }

  @override
  Future<AccountNotice> take(HolderRemote remote) => fail('unexpected take');

  @override
  AccountNotice configure(String clientId) => fail('unexpected configure');

  @override
  Future<AccountNotice> identify() => fail('unexpected identify');

  @override
  Future<AccountNotice> authorizeSkills({SavedTakeSource? source}) =>
      fail('unexpected authorize');

  @override
  Future<AccountNotice> disableSkills() => fail('unexpected disable');

  @override
  Future<SkillsRead> skills() => fail('unexpected skills read');

  @override
  void cancel() {}

  @override
  Future<void> close() async {}
}

Future<ShellHarness> _pump(
  WidgetTester tester, {
  required ServerTarget target,
  FakeServerAddressStore? store,
  FakeServerHealth? health,
  DesktopAccount? desktop,
  ConnectedSession? session,
}) => pumpShell(
  tester,
  location: '/settings',
  size: const Size(1440, 900),
  target: target,
  health: health ?? FakeServerHealth(),
  realGate: true,
  extraOverrides: <Override>[
    webSessionPlatformProvider.overrideWithValue(null),
    signInChannelProvider.overrideWithValue(null),
    desktopAccountProvider.overrideWith((_) async => desktop),
    serverAddressInputsProvider.overrideWithValue(_inputs),
    serverAddressStoreProvider.overrideWithValue(
      store ?? FakeServerAddressStore(),
    ),
    if (session != null)
      accountProvider.overrideWithBuild(
        (_, _) => AccountIdle(connected: session),
      ),
  ],
  settle: false,
);

void _answerHealth(FakeServerHealth health) => health.answer(
  HealthReport(
    version: '0.0.1',
    postgres: DependencyStatus.up,
    redis: DependencyStatus.up,
  ),
);

bool _enabled(WidgetTester tester) =>
    tester.widget<ButtonStyleButton>(find.byKey(SignInKeys.button)).onPressed !=
    null;

void main() {
  testWidgets('Restart a connected native app', (tester) async {
    final initial = FakeServerHealth();
    final first = await _pump(
      tester,
      target: ConfiguredServer(_server),
      session: await testSession(),
      health: initial,
    );
    await tester.pump();
    _answerHealth(initial);
    await tester.pumpAndSettle();
    expect(first.container.read(gateProvider), isA<GateOpen>());
    await tester.pumpWidget(const SizedBox.shrink());
    final health = FakeServerHealth();
    final second = await _pump(
      tester,
      target: ConfiguredServer(_server),
      health: health,
    );
    await tester.pump();
    _answerHealth(health);
    await tester.pumpAndSettle();
    expect(second.container.read(gateProvider), isA<GateSignIn>());
    expect(find.text("You've been signed out."), findsNothing);
    expect(second.container.read(accountProvider).connected, isNull);
  });

  testWidgets('The native app loses the shown credential', (tester) async {
    final former = await testSession();
    final health = FakeServerHealth();
    final harness = await _pump(
      tester,
      target: ConfiguredServer(_server),
      session: former,
      health: health,
    );
    await tester.pump();
    _answerHealth(health);
    await tester.pumpAndSettle();
    harness.container.read(accountProvider.notifier).rejectConnected(former);
    await tester.pumpAndSettle();
    expect(find.text("You've been signed out."), findsOneWidget);
    expect(find.textContaining('more than eight places'), findsOneWidget);
  });

  testWidgets('a connected desktop app', (tester) async {
    final health = FakeServerHealth();
    final harness = await _pump(
      tester,
      target: ConfiguredServer(_server),
      health: health,
    );
    await tester.pump();

    // The first health check started with the frame unmounted.
    expect(health.calls, 1);
    expect(find.byType(AppFrame), findsNothing);
    _answerHealth(health);
    await tester.pumpAndSettle();

    expect(harness.container.read(gateProvider), isA<GateSignIn>());
    expect(find.byKey(SignInKeys.page), findsOne);
    expect(find.byKey(SignInKeys.serverName), findsOne);
    expect(
      tester.widget<Text>(find.byKey(SignInKeys.serverName)).data,
      contains('kaname.test'),
    );
    expect(find.byKey(SignInKeys.change), findsOne);
    expect(_enabled(tester), isTrue);
  });

  testWidgets('a desktop or phone app with no server', (tester) async {
    await _pump(tester, target: const NoServer());
    await tester.pumpAndSettle();

    expect(find.byKey(SignInKeys.page), findsNothing);
    expect(find.byType(AppFrame), findsOne);
    expect(
      find.descendant(
        of: find.byKey(ShellKeys.chip),
        matching: find.text('Sign in'),
      ),
      findsOne,
    );
  });

  testWidgets('the server is stopped', (tester) async {
    final health = FakeServerHealth();
    await _pump(tester, target: ConfiguredServer(_server), health: health);
    await tester.pump();
    health.fail(StateError('down'));
    await tester.pumpAndSettle();

    expect(find.byKey(SignInKeys.unreachable), findsOne);
    expect(find.byKey(SignInKeys.tryAgain), findsOne);
    expect(find.textContaining('Bad state'), findsNothing);
    expect(find.byType(AppFrame), findsNothing);
  });

  testWidgets('invalid address', (tester) async {
    await _pump(tester, target: const InvalidServer('localhost'));
    await tester.pumpAndSettle();

    expect(find.byKey(SignInKeys.page), findsOne);
    expect(find.byKey(SignInKeys.addressInvalid), findsOne);
    expect(_enabled(tester), isFalse);
    expect(find.byKey(SignInKeys.change), findsOne);
    expect(find.text('localhost'), findsNothing);
  });

  testWidgets('the build\'s address is invalid', (tester) async {
    await _pump(tester, target: const InvalidServer('not a url'));
    await tester.pumpAndSettle();

    expect(find.byKey(SignInKeys.addressInvalid), findsOne);
    expect(_enabled(tester), isFalse);
    expect(find.byKey(SignInKeys.change), findsOne);
  });

  testWidgets('an address that isn\'t secure', (tester) async {
    final health = FakeServerHealth();
    await _pump(
      tester,
      target: ConfiguredServer(Uri.parse('http://kaname.test/api/')),
      health: health,
    );
    await tester.pump();
    _answerHealth(health);
    await tester.pumpAndSettle();

    expect(find.byKey(SignInKeys.serverName), findsOne);
    expect(find.byKey(SignInKeys.addressInsecure), findsOne);
    expect(_enabled(tester), isFalse);
    expect(find.byKey(SignInKeys.change), findsOne);
  });

  testWidgets('the pilot changes the server', (tester) async {
    final store = FakeServerAddressStore();
    final health = FakeServerHealth();
    final harness = await _pump(
      tester,
      target: ConfiguredServer(_server),
      store: store,
      health: health,
    );
    await tester.pump();
    // The old target's check is still out when the pilot changes the server.
    await tester.tap(find.byKey(SignInKeys.change));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byKey(SignInKeys.changeField),
        matching: find.byType(TextField),
      ),
      'https://kaname.example/api/',
    );
    await tester.tap(find.byKey(SignInKeys.changeConfirm));
    await tester.pumpAndSettle();

    expect(store.saves, ['https://kaname.example/api/']);
    final target = harness.container.read(serverTargetProvider);
    expect(target, isA<ConfiguredServer>());
    expect(
      (target as ConfiguredServer).uri,
      Uri.parse('https://kaname.example/api/'),
    );
    expect(
      tester.widget<Text>(find.byKey(SignInKeys.serverName)).data,
      contains('kaname.example'),
    );
    // One check for the new target; the old target's reply is dropped.
    expect(health.calls, 2);
    health.pending.first.complete(
      HealthReport(
        version: '0.0.1',
        postgres: DependencyStatus.up,
        redis: DependencyStatus.up,
      ),
    );
    await tester.pumpAndSettle();
    expect(health.calls, 2);
    expect(harness.container.read(serverStatusProvider), isA<Checking>());
    _answerHealth(health);
    await tester.pumpAndSettle();
    expect(harness.container.read(serverStatusProvider), isA<Connected>());
  });

  testWidgets('an invalid address', (tester) async {
    final store = FakeServerAddressStore();
    final health = FakeServerHealth();
    final harness = await _pump(
      tester,
      target: ConfiguredServer(_server),
      store: store,
      health: health,
    );
    await tester.pump();
    _answerHealth(health);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(SignInKeys.change));
    await tester.pumpAndSettle();
    for (final raw in ['localhost', 'ftp://kaname.example/', '']) {
      await tester.enterText(
        find.descendant(
          of: find.byKey(SignInKeys.changeField),
          matching: find.byType(TextField),
        ),
        raw,
      );
      await tester.tap(find.byKey(SignInKeys.changeConfirm));
      await tester.pumpAndSettle();

      expect(find.byKey(SignInKeys.changeRefusal), findsOne);
      expect(store.saves, isEmpty);
      expect(
        (harness.container.read(serverTargetProvider) as ConfiguredServer).uri,
        _server,
      );
    }
  });

  testWidgets('a desktop with a reservation has no access', (tester) async {
    final session = await testSession(standing: 'noAccess');
    final desktop = _ReservedDesktop(session.pilot.characterId);
    final health = FakeServerHealth();
    final harness = await _pump(
      tester,
      target: ConfiguredServer(_server),
      health: health,
      desktop: desktop,
      session: session,
    );
    await tester.pump();
    _answerHealth(health);
    await tester.pumpAndSettle();

    expect(harness.container.read(gateProvider), isA<GateNoAccess>());
    expect(find.byKey(SignInKeys.noAccess), findsOne);
    expect(find.byKey(SignInKeys.noAccessSignOut), findsOne);
    expect(find.byKey(SignInKeys.noAccessReturn), findsOne);
    expect(find.byType(AppFrame), findsNothing);

    await tester.tap(find.byKey(SignInKeys.noAccessReturn));
    await tester.pumpAndSettle();
    expect(desktop.returns, 1);
  });

  testWidgets('a native sign-in finishes with the typed code on the page', (
    tester,
  ) async {
    final requests = <String>[];
    final client = MockClient((request) async {
      requests.add(request.url.pathSegments.last);
      final viewer = {
        'memberId': '9007199254740993',
        'characterId': '2112000001',
        'characterName': 'Aster Vey',
        'admin': false,
      };
      return switch (request.url.pathSegments.last) {
        'begin' => json({
          'attemptId': 'a' * 43,
          'authorizationUrl': 'https://login.eveonline.com/oauth',
        }),
        'complete' => json({...viewer, 'session': 'b' * 43}),
        _ => json(viewer),
      };
    });
    addTearDown(client.close);
    await http.runWithClient(() async {
      final health = FakeServerHealth();
      final harness = await _pump(
        tester,
        target: ConfiguredServer(_server),
        health: health,
      );
      await tester.pump();
      _answerHealth(health);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(SignInKeys.button));
      await tester.pumpAndSettle();
      // The frame stays unmounted while the typed-code flow runs.
      expect(find.byType(AppFrame), findsNothing);
      expect(find.byKey(SignInKeys.code), findsOne);
      expect(find.byKey(SignInKeys.finish), findsOne);

      await tester.enterText(
        find.descendant(
          of: find.byKey(SignInKeys.code),
          matching: find.byType(TextField),
        ),
        'typed-code',
      );
      await tester.tap(find.byKey(SignInKeys.finish));
      await tester.pumpAndSettle();

      expect(requests, contains('complete'));
      expect(harness.container.read(gateProvider), isA<GateOpen>());
      expect(find.byType(AppFrame), findsOne);
    }, () => client);
  });

  testWidgets('a native completion the server refuses says the fixed refusal', (
    tester,
  ) async {
    final client = MockClient((request) async {
      return switch (request.url.pathSegments.last) {
        'begin' => json({
          'attemptId': 'a' * 43,
          'authorizationUrl': 'https://login.eveonline.com/oauth',
        }),
        'complete' => json({'status': 'refused'}, 403),
        _ => json(const <String, Object?>{}),
      };
    });
    addTearDown(client.close);
    await http.runWithClient(() async {
      final health = FakeServerHealth();
      final harness = await _pump(
        tester,
        target: ConfiguredServer(_server),
        health: health,
      );
      await tester.pump();
      _answerHealth(health);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(SignInKeys.button));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: find.byKey(SignInKeys.code),
          matching: find.byType(TextField),
        ),
        'typed-code',
      );
      await tester.tap(find.byKey(SignInKeys.finish));
      await tester.pumpAndSettle();

      expect(harness.container.read(gateProvider), isA<GateSignIn>());
      expect(
        harness.container.read(accountProvider),
        isA<AccountIdle>().having(
          (state) => state.notice,
          'notice',
          AccountNotice.blocked,
        ),
      );
      expect(
        find.text(lookupAppLocalizations(const Locale('en')).esiBlocked),
        findsOne,
      );
    }, () => client);
  });
}
