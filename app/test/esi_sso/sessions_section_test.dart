import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kaname_app/esi_sso/data/connected_account.dart';
import 'package:kaname_app/esi_sso/logic/account.dart';
import 'package:kaname_app/esi_sso/logic/sessions.dart';
import 'package:kaname_app/esi_sso/logic/sign_in.dart';
import 'package:kaname_app/esi_sso/ui/sessions_section.dart';
import 'package:kaname_app/l10n/generated/app_localizations.dart';
import 'package:kaname_app/server/data/server_address.dart';
import 'package:kaname_app/settings/data/theme_preference_store.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump_shell.dart';
import 'support/gate_support.dart';
import 'support/session_entries.dart';
import 'support/web_session_support.dart';

const _title = "Where you're signed in";
const _list = '/auth/esi/sessions';
const _end = '/auth/esi/revoke-session';
const _other = 'Signed in as Tovan Liss';
final _section = find.byKey(const ValueKey('sessions'));
Finder _text(String text) =>
    find.descendant(of: _section, matching: find.text(text));
Finder _button(int i) => find.byKey(ValueKey('end-${sessionKey(i)}'));
Future<void> _press(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

void _focused(WidgetTester t, Finder f) {
  expect(
    Focus.of(t.element(f)).hasFocus,
    isTrue,
    reason: FocusManager.instance.primaryFocus.toString(),
  );
}

void main() {
  late GateRig rig;
  late FakeBrowserServer server;
  late List<Map<String, Object?>> rows;
  setUp(() {
    rig = GateRig();
    server = rig.server..signIn(refOf('a'));
    rows = [
      signInRow(0, expiry: DateTime.utc(2027, 1, 3, 12)),
      signInRow(1, name: 'Tovan Liss', client: 'app', system: 'android'),
    ];
    server.routes[_list] = (_) => json(signIns(rows));
  });

  testWidgets('An alt inspects the account', (t) async {
    await rig.pump(t, location: '/settings/account');
    expect(_text(_title), findsOneWidget);
    expect(_text('This browser'), findsOneWidget);
    expect(_text('Firefox on Windows'), findsOneWidget);
    expect(_text('Kaname app on Android'), findsOneWidget);
    expect(_text('Signed in as Aster Vey'), findsOneWidget);
    expect(_text(_other), findsOneWidget);
    expect(_text('Ends on 3 Jan'), findsOneWidget);
    expect(_text('In use now'), findsOneWidget);
    expect(t.getTopLeft(_button(0)).dy, lessThan(t.getTopLeft(_button(1)).dy));
    await t.ensureVisible(_section);
    await t.pumpAndSettle();
    expect(
      find.bySemanticsLabel(
        RegExp(
          'Firefox on Windows.*This browser.*Ends on 3 Jan',
          caseSensitive: false,
        ),
      ),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(
        RegExp('Sign out Kaname app on Android, signed in as Tovan Liss'),
      ),
      findsOneWidget,
    );
    expect(_text(sessionKey(1)), findsNothing);
    expect(_text(refOf('a')), findsNothing);
  });
  testWidgets('The current session predates the longer lifetime', (t) async {
    rows.first = signInRow(0, expiry: DateTime.utc(2026, 12, 15, 12));
    await rig.pump(t, location: '/settings/account');
    expect(_text('Ends on 15 Dec'), findsOneWidget);
  });
  for (final (hour, offset, expected) in [(0, -4, '2 Jan'), (23, 3, '4 Jan')]) {
    testWidgets('Local calendar across midnight: $expected', (t) async {
      rows.first = signInRow(0, expiry: DateTime.utc(2027, 1, 3, hour));
      await pumpShell(
        t,
        location: '/settings/account',
        realGate: true,
        target: ConfiguredServer(webServerBase),
        health: rig.health,
        extraOverrides: [
          ...rig.overrides,
          sessionLocalTimeProvider.overrideWithValue(
            (utc) => utc.add(Duration(hours: offset)),
          ),
        ],
      );
      expect(_text('Ends on $expected'), findsOneWidget);
      expect(find.textContaining('Ends on '), findsOneWidget);
    });
  }
  testWidgets('The list omits the deadline', (t) async {
    rows.first = signInRow(0);
    await rig.pump(t, location: '/settings/account');
    expect(_text(_other), findsOneWidget);
    expect(find.textContaining('Ends on '), findsNothing);
  });
  testWidgets('No connected session', (t) async {
    await pumpShell(t);
    expect(find.text(_title), findsNothing);
  });
  testWidgets('Only this session', (t) async {
    rows.removeLast();
    await rig.pump(t, location: '/settings/account');
    expect(
      _text(
        "You're not signed in anywhere else. Every sign-in ends after 30 days.",
      ),
      findsOneWidget,
    );
    expect(_text('Sign out'), findsOneWidget);
  });
  testWidgets('More results fail and then load', (t) async {
    var attempt = 0;
    server.routes[_list] = (r) => r.body == '{}'
        ? json(
            signIns([
              rows.first,
              for (var i = 8; i >= 4; i--) signInRow(i),
            ], more: true),
          )
        : ++attempt == 1
        ? http.Response('', 503)
        : json(signIns([rows.last]));
    await rig.pump(t, location: '/settings/account');
    await _press(t, _text('Show more'));
    expect(_text('Sign out'), findsNWidgets(6));
    expect(_text("Kaname couldn't load more sign-ins."), findsOneWidget);
    _focused(t, _text('Try again'));
    await _press(t, _text('Try again'));
    expect(_text(_other), findsOneWidget);
    expect(_text('Show more'), findsNothing);
    _focused(t, _text('Sign out').last);
    expect(server.to(_list)[1].body, server.to(_list)[2].body);
  });
  testWidgets('Duplicate labels and missing information', (t) async {
    rows = [
      signInRow(0),
      signInRow(4, used: DateTime.utc(2025, 12, 5)),
      signInRow(3),
      signInRow(2, client: 'unknown', system: 'unknown'),
      signInRow(1, system: 'unknown'),
    ];
    await rig.pump(t, location: '/settings/account');
    expect(_text('Browser and system not known'), findsOneWidget);
    expect(_text('Firefox, system not known'), findsOneWidget);
    expect(_text('Last use not known'), findsNWidgets(3));
    expect(
      find.textContaining("Kaname doesn't keep computer names"),
      findsOneWidget,
    );
    await t.ensureVisible(_button(4));
    await t.pumpAndSettle();
    expect(
      find.bySemanticsLabel(
        RegExp(
          'Sign out Firefox on Windows.*Aster Vey.*used on 5 Dec',
          caseSensitive: false,
        ),
      ),
      findsOneWidget,
    );
  });
  testWidgets('Loading fails on the first page', (t) async {
    server.routes[_list] = (_) => json({'status': 'busy'}, 429);
    await rig.pump(t, location: '/settings/account');
    expect(_text("Kaname couldn't load this list."), findsOneWidget);
    await _press(t, _text('Try again'));
    _focused(t, _text('Try again'));
    server.routes[_list] = (_) => json(signIns(rows));
    await _press(t, _text('Try again'));
    _focused(t, _text(_title));
  });
  testWidgets(
    'A slow initial read announces once and does not block the account page',
    (t) async {
      final slow = Completer<http.Response>();
      server.routes[_list] = (_) => slow.future;
      await rig.pump(t, location: '/settings/account');
      await t.ensureVisible(_section);
      await t.pump(const Duration(seconds: 1));
      await t.pumpAndSettle();
      expect(
        find.bySemanticsLabel("Loading where you're signed in"),
        findsOneWidget,
      );
      expect(find.text('Account and characters'), findsWidgets);
      slow.complete(json(signIns(rows)));
      await t.pumpAndSettle();
      expect(
        find.bySemanticsLabel("Loading where you're signed in"),
        findsNothing,
      );
    },
  );
  testWidgets('An older server has no list', (t) async {
    server.routes[_list] = (_) => http.Response('', 404);
    final app = await rig.pump(t, location: '/settings/account');
    expect(app.container.read(sessionsProvider), isA<SessionsUnsupported>());
    expect(
      _text("This Kaname server can't list your sign-ins yet."),
      findsOneWidget,
    );
    expect(_text('Try again'), findsNothing);
    expect(_text('Sign out everywhere else'), findsNothing);
  });
  testWidgets('Sign out this session', (t) async {
    await rig.pump(t, location: '/settings/account');
    await _press(t, _button(0));
    expect(server.ended, [refOf('a')]);
    expect(server.to(_end), isEmpty);
    expect(find.text('Sign in with EVE Online'), findsOneWidget);
  });
  testWidgets('End a browser from an app', (t) async {
    const viewer = {
      'characterId': '410',
      'characterName': 'Pilot',
      'memberId': '21',
      'admin': false,
    };
    final client = MockClient(
      (request) async => switch (request.url.pathSegments.last) {
        'begin' => json({
          'attemptId': 'a' * 43,
          'nativeReturn': 1,
          'delivery': 'code',
          'authorizationUrl': 'https://login.eveonline.com/oauth',
        }),
        'complete' => json({...viewer, 'session': 'b' * 43}),
        'viewer' => json(viewer),
        _ => server.handle(request),
      },
    );
    addTearDown(client.close);
    final api = ConnectedAccount(webServerBase, client, native: true);
    final (_, attempt) = await api.start(delivery: NativeDelivery.code);
    final (_, session) = await api.complete(attempt!, code: '123456');
    rows = [signInRow(0, client: 'app'), signInRow(1)];
    server.routes[_end] = (_) => json({'status': 'revoked'});
    await pumpShell(
      t,
      location: '/settings/account',
      target: ConfiguredServer(webServerBase),
      health: rig.health,
      extraOverrides: [
        accountProvider.overrideWithBuild(
          (_, _) => AccountIdle(connected: session),
        ),
        desktopAccountProvider.overrideWith((_) async => null),
      ],
    );
    expect(_text('This app'), findsOneWidget);
    await _press(t, _button(1));
    expect(
      server.to(_end).single.headers['authorization'],
      'Bearer ${'b' * 43}',
    );
    expect(_text('Sign out'), findsOneWidget);
    expect(find.text('Firefox on Windows signed out'), findsOneWidget);
  });
  testWidgets('An uncertain result', (t) async {
    server.routes[_end] = (_) => throw http.ClientException('lost');
    await rig.pump(t, location: '/settings/account');
    await _press(t, _button(1));
    expect(
      _text(
        "Kaname couldn't confirm this sign-out. It may still be signed in.",
      ),
      findsOneWidget,
    );
    _focused(t, _text('Check again'));
    await _press(t, _text('Check again'));
    expect(server.to(_end), hasLength(1));
    expect(server.to(_list), hasLength(2));
    _focused(t, _text('Sign out').last);
  });
  testWidgets('The server declined before acting', (t) async {
    server.routes[_end] = (_) => json({'status': 'busy'}, 429);
    await rig.pump(t, location: '/settings/account');
    await _press(t, _button(1));
    expect(_text("Kaname couldn't sign this one out."), findsOneWidget);
    _focused(t, _text('Try again'));
    server.routes[_end] = (_) => json({'status': 'absent'});
    await _press(t, _text('Try again'));
    expect(find.text('That sign-in had already ended'), findsOneWidget);
    _focused(t, _text('Sign out'));
  });
  testWidgets('Confirmed removal', (t) async {
    final ack = Completer<http.Response>();
    server.routes[_end] = (_) => ack.future;
    rows.insert(1, signInRow(2, client: 'chrome'));
    await rig.pump(t, location: '/settings/account');
    await _press(t, _button(2));
    expect(_text('Signing out…'), findsOneWidget);
    _focused(t, _text('Signing out…'));
    expect(_text('Sign out'), findsNWidgets(2));
    ack.complete(json({'status': 'revoked'}));
    await t.pumpAndSettle();
    expect(jsonDecode(server.to(_end).single.body), {'entry': sessionKey(2)});
    expect(find.text('Chrome on Windows signed out'), findsOneWidget);
    _focused(t, _text('Sign out').last);
    await t.pump(const Duration(milliseconds: 2600));
    await t.pumpAndSettle();
    expect(find.text('Chrome on Windows signed out'), findsNothing);
  });
  for (final kind in [WebAttemptKind.link, WebAttemptKind.permission]) {
    testWidgets('Cancel restores This session for ${kind.name}', (t) async {
      final app = await rig.pump(t, location: '/settings/account');
      final flow = app.container.read(signInProvider.notifier);
      await flow.pressWrite(kind, rig.opener.open());
      await t.pumpAndSettle();
      flow.cancel();
      await t.pumpAndSettle();
      await _press(t, _button(0));
      expect(server.ended, [refOf('a')]);
      expect(server.to(_end), isEmpty);
    });
    testWidgets('A permission or character change is finishing: ${kind.name}', (
      t,
    ) async {
      final app = await rig.pump(t, location: '/settings/account');
      await app.container
          .read(signInProvider.notifier)
          .pressWrite(kind, rig.opener.open());
      await t.pumpAndSettle();
      expect(_text('An account change is finishing.'), findsOneWidget);
      await _press(t, _button(0));
      expect(server.ended, isEmpty);
      await _press(t, _button(1));
      expect(server.to(_end), hasLength(1));
    });
  }
  testWidgets('Controls during unlink recovery', (t) async {
    final reply = Completer<http.Response>();
    server.routes['/api/memberAccount/unlinkCharacter'] = (_) => reply.future;
    server.endAnswers.add(EndAnswer.retry);
    final app = await rig.pump(t, location: '/settings/account');
    final account = app.container.read(accountProvider.notifier);
    final review = await removalReview(server, account, '2112000002');
    final unlink = account.unlink(review, removePermissions: true);
    await t.pump();
    expect(app.container.read(accountProvider), isA<AccountWorking>());
    expect(find.text(_title), findsNothing);
    reply.complete(http.Response('', 503));
    await unlink;
    await t.pumpAndSettle();
    expect(find.text(_other, skipOffstage: false), findsNothing);
    expect(server.to(_list), hasLength(1));
  });
  testWidgets('The same character signs in elsewhere in the browser', (
    t,
  ) async {
    final app = await rig.pump(t, location: '/settings/account');
    await t.ensureVisible(_button(0));
    await t.pumpAndSettle();
    await t.sendKeyEvent(LogicalKeyboardKey.tab);
    Focus.of(t.element(_text('Sign out').first)).requestFocus();
    await t.pump();
    final account = app.container.read(accountProvider.notifier);
    await account.checkViewer();
    await t.pumpAndSettle();
    expect(_text('Dismiss'), findsNothing);
    server.signIn(refOf('b'));
    rows.removeLast();
    await account.checkViewer();
    await t.pumpAndSettle();
    expect(_text(_other), findsNothing);
    expect(
      _text('Another tab signed in again. This page now shows that sign-in.'),
      findsOneWidget,
    );
    _focused(t, _text(_title));
    await _press(t, _text('Dismiss'));
    expect(_text('Dismiss'), findsNothing);
  });
  testWidgets(
    'Leaving the account page drops rows and ignores replacement until return',
    (t) async {
      final app = await rig.pump(t, location: '/settings/account');
      app.router.go('/');
      await t.pumpAndSettle();
      expect(find.text(_other, skipOffstage: false), findsNothing);
      server.signIn(refOf('b'));
      await app.container.read(accountProvider.notifier).checkViewer();
      await t.pumpAndSettle();
      expect(server.to(_list), hasLength(1));
      app.router.go('/settings/account');
      await t.pumpAndSettle();
      expect(server.to(_list), hasLength(2));
      expect(_text('Dismiss'), findsNothing);
    },
  );
  for (final theme in [ThemeChoice.light, ThemeChoice.dark]) {
    for (final size in [const Size(390, 844), const Size(1200, 900)]) {
      testWidgets('Keyboard and large type at $size in ${theme.name}', (
        t,
      ) async {
        t.platformDispatcher.textScaleFactorTestValue = 1.6;
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        setWindowSize(t, size);
        final tab = await WebTab.open(server);
        await t.pumpWidget(
          UncontrolledProviderScope(
            container: tab.container,
            child: MaterialApp(
              theme: theme == ThemeChoice.dark
                  ? EmberTheme.dark()
                  : EmberTheme.light(),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              home: const Scaffold(
                body: SingleChildScrollView(
                  padding: EdgeInsets.all(16),
                  child: SessionsSection(),
                ),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        await t.ensureVisible(_button(0));
        await t.pumpAndSettle();
        if (size.width == 390) {
          expect(t.getSize(_button(1)).height, greaterThanOrEqualTo(44));
        }
        Focus.of(t.element(_text('Sign out').first)).requestFocus();
        await t.pump();
        await t.sendKeyEvent(LogicalKeyboardKey.tab);
        await t.pumpAndSettle();
        _focused(t, _text('Sign out').last);
      });
    }
  }
}
