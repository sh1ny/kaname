import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kaname_app/esi_sso/data/account_types.dart';
import 'package:kaname_app/esi_sso/data/connected_account.dart';
import 'package:kaname_app/esi_sso/data/device_store.dart';
import 'package:kaname_app/esi_sso/data/native_account.dart';
import 'package:kaname_app/esi_sso/data/native_installation.dart';
import 'package:kaname_app/esi_sso/logic/account.dart';
import 'package:kaname_app/esi_sso/logic/native_installation.dart';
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
import 'support/native_browser.dart' show Browser;
import 'support/native_installation.dart';
import 'support/web_session_support.dart';

final _server = Uri.parse('https://kaname.test/api/');

final _inputs = ServerAddress(
  isWeb: false,
  isDebug: false,
  define: '',
  base: Uri.parse('https://kaname.test/'),
);

final class _Keyring implements DeviceSecrets {
  final _values = <String, String>{};

  @override
  Future<String?> read(String name) async => _values[name];

  @override
  Future<bool> contains(String name) async => _values.containsKey(name);

  @override
  Future<void> write(String name, String secret) async {
    _values[name] = secret;
  }

  @override
  Future<void> delete(String name) async {
    _values.remove(name);
  }
}

Future<ShellHarness> _pump(
  WidgetTester tester, {
  required ServerTarget target,
  FakeServerAddressStore? store,
  FakeServerHealth? health,
  DesktopAccount? desktop,
  SavedApp? saved,
  ConnectedSession? session,
}) => pumpShell(
  tester,
  location: '/settings',
  size: const Size(1440, 900),
  target: target,
  health: health ?? FakeServerHealth(),
  realGate: true,
  extraOverrides: <Override>[
    desktopListenerProvider.overrideWithValue(Browser()..blocked = true),
    nativeLauncherProvider.overrideWithValue((_) async => true),
    webSessionPlatformProvider.overrideWithValue(null),
    signInChannelProvider.overrideWithValue(null),
    desktopAccountProvider.overrideWith((_) async => desktop),
    if (saved != null)
      nativeInstallationProvider.overrideWithValue(
        NativeInstallation(store: saved.store, phone: false, localTest: false),
      ),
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
  for (final standing in ['member', 'guest', 'noAccess']) {
    testWidgets('Sign-in succeeds: $standing only after confirmation', (
      t,
    ) async {
      final b = Browser();
      await b.pump(t);
      b.app.standing = standing;
      final viewer = Completer<http.Response>();
      b.reply = (r) =>
          r.url.path.endsWith('/viewer') ? viewer.future : b.app.auth(r);
      await b.start();
      final receipt = b.answer();
      await t.pump();
      expect(b.shell.container.read(accountProvider).connected, isNull);
      expect(find.byType(AppFrame), findsNothing);
      viewer.complete(b.app.viewer(standing: standing));
      final page = await receipt;
      await t.pumpAndSettle();
      expect(page.html, contains('Native'));
      expect(b.app.store.slot(SessionSlot.session).state, SlotState.eligible);
      if (standing == 'noAccess') {
        expect(find.text('Check again'), findsOneWidget);
        expect(find.text('Sign out'), findsOneWidget);
      } else {
        expect(
          b.shell.router.routeInformationProvider.value.uri.path,
          '/settings/appearance',
        );
        expect(
          find.text(
            standing == 'guest'
                ? 'Signed in as Native as a guest'
                : 'Signed in as Native',
          ),
          findsOneWidget,
        );
      }
      await b.answer();
      expect(b.events.where((e) => e == 'complete'), hasLength(1));
    });
  }
  for (final (status, words) in [
    ('cancelled', 'Sign-in cancelled. Nothing changed.'),
    ('refused', "Kaname couldn't finish signing you in. Nothing was saved."),
    (
      'unavailable',
      "EVE Online's sign-in isn't answering. Try again when it's back.",
    ),
  ]) {
    testWidgets('EVE cancels or fails: $status', (t) async {
      final b = Browser();
      await b.pump(t);
      b.reply = (_) async => http.Response(jsonEncode({'status': status}), 200);
      await b.start();
      await b.answer();
      await t.pumpAndSettle();
      expect(find.bySemanticsLabel(words), findsOneWidget);
      expect(b.shell.container.read(accountProvider).connected, isNull);
      expect(b.events, isNot(contains('viewer')));
      await b.start();
      expect(b.starts, 2);
      await b.press('Cancel');
    });
  }
  for (final lost in [false, true]) {
    testWidgets('Sign-in confirmation is uncertain: lost=$lost', (t) async {
      final b = Browser();
      await b.pump(t);
      b.reply = (_) async {
        if (lost) throw http.ClientException('lost');
        return http.Response('{"status":"busy"}', 429);
      };
      await b.start();
      await b.answer();
      await t.pumpAndSettle();
      expect(
        find.text("Kaname can't reach the server to finish"),
        findsOneWidget,
      );
      b.reply = (_) async => http.Response('{"status":"ended"}', 400);
      await b.press('Try again');
      expect(
        find.bySemanticsLabel(
          "Kaname couldn't confirm the sign-in. Try again.",
        ),
        findsOneWidget,
      );
      final bodies = b.requests
          .where((r) => r.url.path.endsWith('/complete'))
          .map((r) => r.body)
          .toList();
      expect(bodies, [bodies.first, bodies.first]);
      expect(b.starts, 1);
    });
  }
  testWidgets(
    'Sign-in confirmation is uncertain: one budget and no second issuance',
    (t) async {
      final b = Browser();
      await b.pump(t);
      final issue = Completer<http.Response>();
      final viewer = Completer<http.Response>();
      b.reply = (r) =>
          r.url.path.endsWith('/complete') ? issue.future : viewer.future;
      await b.start();
      final receipt = b.answer();
      await t.pump();
      await t.pump(const Duration(seconds: 7));
      issue.complete(b.app.viewer(overrides: {'session': b.app.token}));
      await t.pump();
      expect(b.events.last, 'viewer');
      await t.pump(const Duration(seconds: 3));
      await t.pumpAndSettle();
      expect(
        find.text("Kaname can't reach the server to finish"),
        findsOneWidget,
      );
      expect((await receipt).html, contains('confirm the sign-in'));
      b.reply = null;
      await b.press('Try again');
      viewer.complete(http.Response('{}', 401));
      await t.pumpAndSettle();
      expect(b.events.where((e) => e == 'complete'), hasLength(1));
      expect(b.events.where((e) => e == 'viewer'), hasLength(2));
      expect(
        b.shell.container.read(accountProvider).connected?.pilot.name,
        'Native',
      );
      expect(b.events, isNot(contains('sign-out')));
    },
  );
  for (final reason in ['cancel', 'expiry', 'address']) {
    testWidgets('A pilot abandons an issued but unconfirmed session: $reason', (
      t,
    ) async {
      final b = Browser();
      await b.pump(t);
      final revoke = Completer<http.Response>();
      b.reply = (r) => switch (r.url.pathSegments.last) {
        'viewer' => Future.value(http.Response('{}', 503)),
        'sign-out' => revoke.future,
        _ => b.app.auth(r),
      };
      await b.start();
      await b.answer();
      await t.pumpAndSettle();
      if (reason == 'cancel') {
        await b.press('Cancel');
      } else if (reason == 'expiry') {
        await t.pump(const Duration(minutes: 5));
        await t.pumpAndSettle();
        expect(
          find.textContaining("couldn't confirm the sign-in"),
          findsOneWidget,
        );
      } else {
        await b.shell.container
            .read(serverTargetProvider.notifier)
            .change('https://new.test/api/');
        await t.pump();
        b.app.up();
        await t.pumpAndSettle();
      }
      final request = b.requests.singleWhere(
        (r) => r.url.path.endsWith('/sign-out'),
      );
      expect(request.url.origin, b.app.base.origin);
      expect(request.headers['authorization'], 'Bearer ${b.app.token}');
      expect(b.app.store.slot(SessionSlot.session).state, SlotState.empty);
      if (reason != 'address') {
        await b.start();
        expect(b.starts, 2);
        await b.press('Cancel');
      }
      revoke.complete(http.Response('{}', 503));
      await t.pump();
      expect(b.events.where((e) => e == 'sign-out'), hasLength(1));
    });
  }
  testWidgets('Restart a connected native app', (tester) async {
    final app = await SavedApp.create(tester);
    await app.restart(tester);
    final second = await app.pump(tester, (_) async => app.viewer());
    app.up();
    await tester.pumpAndSettle();
    expect(second.container.read(gateProvider), isA<GateOpen>());
    expect(find.text("You've been signed out."), findsNothing);
    expect(
      second.container.read(accountProvider).connected!.pilot.name,
      'Native',
    );
    expect(app.requests.single.url.path, '/auth/esi/viewer');
  });

  for (final change in [
    'grant',
    'unchanged',
    'replacement',
    'origin',
    'missing standing',
  ]) {
    testWidgets('native no-access check: $change', (t) async {
      final held = Completer<http.Response>();
      var checking = false;
      var token = 'b' * 43;
      const pilot = {
        'memberId': '42',
        'characterId': '31',
        'characterName': 'Native',
      };
      const blocked = {...pilot, 'standing': 'noAccess'};
      final client = MockClient((request) async {
        switch (request.url.pathSegments.last) {
          case 'begin':
            return json({
              'attemptId': 'a' * 43,
              'nativeReturn': 1,
              'delivery': 'code',
              'authorizationUrl': 'https://login.eveonline.com/oauth',
            });
          case 'complete':
            return json({...blocked, 'session': token});
          case 'viewer':
            if (!checking) return json(blocked);
            expect(request.headers['authorization'], 'Bearer $token');
            return held.future;
          case 'sign-out':
            return json({'status': 'signedOut'});
          default:
            return json({});
        }
      });
      addTearDown(client.close);
      await http.runWithClient(() async {
        final health = FakeServerHealth();
        final app = await _pump(
          t,
          target: ConfiguredServer(_server),
          health: health,
        );
        await t.pump();
        _answerHealth(health);
        await t.pumpAndSettle();
        final account = app.container.read(accountProvider.notifier);
        await account.complete(
          (await account.reserve(delivery: NativeDelivery.code)).$2!,
          code: 'a' * 22,
        );
        await t.pumpAndSettle();
        checking = true;
        await t.tap(find.text('Check again'));
        await t.pump();
        expect(find.text('Checking…'), findsOneWidget);
        if (change == 'origin') {
          await app.container
              .read(serverTargetProvider.notifier)
              .change('https://other.test');
          await t.pump();
          _answerHealth(health);
        } else if (change == 'replacement') {
          checking = false;
          token = 'c' * 43;
          await account.signOut();
          await account.complete(
            (await account.reserve(delivery: NativeDelivery.code)).$2!,
            code: 'a' * 22,
          );
        }
        held.complete(
          json({
            ...pilot,
            if (change != 'missing standing')
              'standing': change == 'unchanged' ? 'noAccess' : 'member',
          }),
        );
        await t.pumpAndSettle();
        final gate = app.container.read(gateProvider);
        if (change == 'origin') {
          expect(gate, isA<GateSignIn>());
        } else if (change == 'grant') {
          expect(gate, isA<GateOpen>());
        } else {
          expect(gate, isA<GateNoAccess>());
          if (change == 'unchanged') {
            expect(
              find.textContaining('You still have no access. Checked today at'),
              findsOneWidget,
            );
            expect(find.text('Check again'), findsOneWidget);
          } else if (change == 'missing standing') {
            expect(
              find.textContaining("Kaname couldn't check your access."),
              findsOneWidget,
            );
          }
        }
      }, () => client);
    });
  }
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

  for (final pending in [false, true]) {
    testWidgets(
      'a desktop with a reservation has no access after restart: pending=$pending',
      (tester) async {
        final directory = (await tester.runAsync(
          () => Directory.systemTemp.createTemp('kaname-return-'),
        ))!;
        addTearDown(() => directory.delete(recursive: true));
        final secrets = _Keyring();
        late DeviceStore store;
        Future<NativeAccount> open() async {
          store = (await tester.runAsync(
            () => DeviceStore.open(directory, secrets),
          ))!;
          return NativeAccount(
            store: store,
            httpClient: MockClient((_) async => fail('unexpected EVE call')),
            launch: (_) => fail('unexpected approval'),
            testPort: 0,
            now: () => DateTime.utc(2026, 12, 12),
          );
        }

        var desktop = await open();
        addTearDown(() => desktop.close());
        const clientId = 'fixture-native';
        expect(desktop.configure(clientId), DesktopRegistrationResult.saved);
        if (pending) {
          store.save((
            characterId: 456,
            owner: 'owner',
            name: 'Solo',
            registration: clientId,
            optInRevision: 1,
            grantRevision: null,
            phase: DevicePhase.solo,
            serverOrigin: null,
            assignment: null,
            proofDigest: null,
            vaultGeneration: null,
            ownerFingerprint: null,
          ));
          store.setSetting(DeviceStore.selectedCharacterSetting, '456');
        }
        const signIn = {
          'memberId': '9007199254740993',
          'characterId': '123',
          'characterName': 'Signer',
        };
        late String proof;
        final releases = <Map<String, Object?>>[];
        var lostAccess = false;
        Completer<http.Response>? duringCheck;
        http.Response reserved() => json({
          'sourceEpoch': '11',
          'generation': '5',
          'ownerFingerprint': 'a' * 64,
        });
        final client = MockClient((request) async {
          final viewer = {...signIn, if (lostAccess) 'standing': 'noAccess'};
          switch (request.url.pathSegments.last) {
            case 'begin':
              return json({
                'attemptId': 'a' * 43,
                'nativeReturn': 1,
                'delivery': 'code',
                'authorizationUrl': 'https://login.eveonline.com/oauth',
              });
            case 'complete':
              return json({...viewer, 'session': 'b' * 43});
            case 'viewer':
              if (duringCheck case final held?) {
                duringCheck = null;
                return held.future;
              }
              return json(viewer);
            case 'character-move':
              final body = jsonDecode(request.body) as Map<String, Object?>;
              expect(body['characterId'], '123');
              if (body['action'] == 'prepare') {
                return json({'sourceEpoch': '11'});
              }
              expect(body['action'], 'start');
              proof = body['proof']! as String;
              if (pending) throw http.RequestAbortedException();
              return reserved();
            case 'take-intent':
              expect(jsonDecode(request.body), {
                'action': 'reconcile',
                'sourceEpoch': '11',
                'proof': proof,
              });
              return reserved();
            case 'release':
              releases.add(jsonDecode(request.body) as Map<String, Object?>);
              return json({'status': 'released'});
            case 'sign-out':
              return json({'status': 'signedOut'});
            default:
              fail('unexpected request');
          }
        });
        addTearDown(client.close);
        final api = ConnectedAccount(_server, client, native: true);
        final (_, attempt) = await api.start(delivery: NativeDelivery.code);
        final (_, session) = await api.complete(attempt!, code: 'a' * 22);
        final target = session!.moveFor(session.pilot, '7');
        expect(
          await desktop.take(target),
          pending ? AccountNotice.unavailable : AccountNotice.none,
        );
        await tester.runAsync(desktop.close);
        desktop = await open();
        final selected = pending ? '456' : null;
        expect(desktop.pilot?.characterId, selected);
        expect(desktop.canReturnTo('https://other.test', '123'), isFalse);
        expect(desktop.canReturnTo(session.origin, '456'), isFalse);
        lostAccess = true;
        final saved = await SavedApp.create(tester, saved: false);
        saved.keys.locked = true;
        final health = FakeServerHealth();
        final harness = await http.runWithClient(
          () => _pump(
            tester,
            target: ConfiguredServer(_server),
            health: health,
            desktop: desktop,
            saved: saved,
          ),
          () => client,
        );
        await tester.pump();
        await http.runWithClient(() async {
          final login = harness.container.read(accountProvider.notifier);
          await login.complete(
            (await login.reserve(delivery: NativeDelivery.code)).$2!,
            code: 'a' * 22,
          );
        }, () => client);
        _answerHealth(health);
        await tester.pumpAndSettle();
        expect(harness.container.read(gateProvider), isA<GateNoAccess>());
        expect(find.byKey(SignInKeys.noAccess), findsOne);
        expect(find.byKey(SignInKeys.noAccessSignOut), findsOne);
        expect(find.byKey(SignInKeys.noAccessReturn), findsOne);
        expect(
          tester
              .getTopLeft(
                find.text('This sign-in lasts until you close Kaname.'),
              )
              .dy,
          greaterThan(
            tester.getBottomLeft(find.byKey(SignInKeys.noAccessReturn)).dy,
          ),
        );
        expect(find.byType(AppFrame), findsNothing);
        final lateCheck = duringCheck = Completer<http.Response>();
        await tester.tap(find.text('Check again'));
        await tester.pump();
        expect(find.text('Checking…'), findsOneWidget);
        await tester.tap(find.byKey(SignInKeys.noAccessReturn));
        await tester.pumpAndSettle();
        lateCheck.complete(json({...signIn, 'standing': 'member'}));
        await tester.pumpAndSettle();
        expect(harness.container.read(gateProvider), isA<GateNoAccess>());
        expect(releases.single, {'proof': proof, 'generation': '5'});
        expect(store.character(123)!.phase, DevicePhase.returned);
        expect(desktop.pilot?.characterId, selected);
        expect(find.byKey(SignInKeys.noAccessReturn), findsNothing);
        await tester.tap(find.byKey(SignInKeys.noAccessSignOut));
        await tester.pumpAndSettle();
        expect(harness.container.read(accountProvider).connected, isNull);
        expect(desktop.pilot?.characterId, selected);
      },
    );
  }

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
        'native-return' => json({'nativeReturn': 1}),
        'begin' => json({
          'attemptId': 'a' * 43,
          'nativeReturn': 1,
          'delivery': 'code',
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
      await tester.tap(find.text('Use a code instead'));
      await tester.pumpAndSettle();
      // The frame stays unmounted while the typed-code flow runs.
      expect(find.byType(AppFrame), findsNothing);
      expect(find.byKey(SignInKeys.code), findsOne);
      expect(find.byKey(SignInKeys.finish), findsOne);

      await tester.enterText(find.byKey(SignInKeys.code), 'typed-code');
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
        'native-return' => json({'nativeReturn': 1}),
        'begin' => json({
          'attemptId': 'a' * 43,
          'nativeReturn': 1,
          'delivery': 'code',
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
      await tester.tap(find.text('Use a code instead'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(SignInKeys.code), 'typed-code');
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
        find.bySemanticsLabel(
          lookupAppLocalizations(const Locale('en')).gateWordsFailed,
        ),
        findsOne,
      );
    }, () => client);
  });
}
