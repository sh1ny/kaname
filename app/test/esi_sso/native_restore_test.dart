import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kaname_app/esi_sso/data/connected_account.dart';
import 'package:kaname_app/esi_sso/data/native_installation.dart';
import 'package:kaname_app/esi_sso/data/native_session_store.dart';
import 'package:kaname_app/esi_sso/logic/account.dart';
import 'package:kaname_app/esi_sso/logic/session_gate.dart';
import 'package:kaname_app/esi_sso/ui/sign_in_keys.dart';
import 'package:kaname_app/server/data/server_address.dart';
import 'package:kaname_app/server/logic/server_status.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

import 'support/native_browser.dart';
import 'support/native_installation.dart';

void main() {
  for (final result in ['cancelled', 'refused', 'invalidCode']) {
    testWidgets(
      'A $result replacement keeps Try again for the locked sign-in',
      (t) async {
        final app = await SavedApp.create(t);
        app.keys.locked = true;
        const slot = SessionSlot.session;
        final original = app.store.slot(slot);
        final h = await app.pump(
          t,
          (r) async => r.url.path.endsWith('/complete')
              ? http.Response(
                  '{"status":"$result"}',
                  result == 'invalidCode' ? 400 : 200,
                )
              : app.auth(r),
        );
        app.up();
        await t.pumpAndSettle();
        await app.login(t, h);
        expect(app.store.slot(slot), original);
        expect(find.byKey(SignInKeys.tryAgain), findsOneWidget);
        app.keys.locked = false;
        await t.tap(find.byKey(SignInKeys.tryAgain));
        await t.pumpAndSettle();
        expect(
          h.container.read(accountProvider).connected?.pilot.name,
          'Native',
        );
        expect(
          app.requests.last.headers['authorization'],
          'Bearer ${app.token}',
        );
      },
    );
  }
  for (final restore in [true, false]) {
    testWidgets(
      'Retry ${restore ? "restore" : "save"} after another instance releases its lock',
      (t) async {
        final app = await SavedApp.create(t, saved: restore);
        var busy = true;
        final journal = (await t.runAsync(
          () => NativeSessionStore.open(
            app.directory,
            app.keys,
            acquire: () async {
              if (busy) throw StateError('Another instance owns the lock');
              return app.store.lease!;
            },
          ),
        ))!;
        addTearDown(journal.close);
        final h = await app.pump(
          t,
          app.auth,
          installation: NativeInstallation(
            store: journal,
            phone: false,
            localTest: false,
          ),
        );
        app.up();
        await t.pumpAndSettle();
        if (!restore) {
          await app.login(t, h);
          expect(find.text('Try saving again'), findsOneWidget);
        }
        busy = false;
        await t.tap(
          restore
              ? find.byKey(SignInKeys.tryAgain)
              : find.text('Try saving again'),
        );
        await t.pumpAndSettle();
        if (!restore) expect(find.text('Sign-in saved'), findsOneWidget);
        expect(
          h.container.read(accountProvider).connected?.pilot.name,
          'Native',
        );
        expect(journal.slot(SessionSlot.session).state, SlotState.eligible);
        expect(
          app.requests.where((r) => r.url.path.endsWith('/begin')),
          hasLength(restore ? 0 : 1),
        );
      },
    );
  }
  for (final failure in ['empty', 'unknown', 'malformed']) {
    testWidgets('Unavailable installation: $failure', (t) async {
      final b = Browser()..tester = t;
      final app = b.app = await SavedApp.create(t, saved: failure != 'empty');
      if (failure == 'malformed') {
        final db = sqlite3.open(p.join(app.directory.path, 'connected.sqlite'));
        try {
          db.execute("UPDATE installation SET session_generation='x'");
        } finally {
          db.close();
        }
      }
      var available = false;
      final installation = NativeInstallation(
        store: failure == 'malformed' ? app.store : null,
        phone: false,
        localTest: false,
        sessionAbsent: () async =>
            !await app.keys.contains(SessionSlot.session.key),
        reopen: () async =>
            available ? app.store : throw StateError('unavailable'),
      );
      b.shell = await app.pump(
        t,
        b.send,
        browser: b,
        launch: b.open,
        installation: installation,
      );
      app.up();
      await t.pumpAndSettle();
      if (failure == 'empty') {
        await b.start();
        await b.answer();
        await t.pumpAndSettle();
        expect(
          b.shell.container.read(accountProvider).connected?.pilot.name,
          'Native',
        );
        expect(find.text('Try saving again'), findsOneWidget);
        available = true;
        await b.press('Try saving again');
        expect(find.text('Sign-in saved'), findsOneWidget);
        expect(app.store.slot(SessionSlot.session).state, SlotState.eligible);
        expect(b.starts, 1);
      } else {
        expect(
          t.widget<FilledButton>(find.byKey(SignInKeys.button)).onPressed,
          isNull,
        );
        expect(find.textContaining('Unlock'), findsOneWidget);
        expect(
          find.textContaining('You can also sign in again now.'),
          findsNothing,
        );
        expect(b.launches, isEmpty);
        expect(b.events, isEmpty);
        if (failure == 'unknown') {
          available = true;
          await b.press('Try again');
          expect(
            b.shell.container.read(accountProvider).connected?.pilot.name,
            'Native',
          );
        }
      }
    });
  }
  for (final pendingSave in [true, false]) {
    testWidgets(
      'A server changes during a check: paused storage save=$pendingSave',
      (t) async {
        final app = await SavedApp.create(t, saved: !pendingSave);
        final blocked = Completer<void>();
        final release = Completer<void>();
        Future<void> pause() async {
          app.keys.beforeRead = null;
          app.keys.beforeWrite = null;
          blocked.complete();
          await release.future;
        }

        if (pendingSave) {
          app.keys.beforeWrite = pause;
        } else {
          app.keys.beforeRead = pause;
        }
        final h = await app.pump(t, app.auth);
        app.up();
        final owner = h.container.read(accountProvider.notifier);
        final issued = pendingSave
            ? owner.complete(
                (await owner.reserve(delivery: NativeDelivery.code)).$2!,
                code: 'a' * 22,
              )
            : null;
        await blocked.future;
        final target = h.container.read(serverTargetProvider.notifier);
        await target.change('https://kaname.test/other/');
        await target.change(app.base.toString());
        release.complete();
        await issued;
        await t.pump();
        app.up();
        await t.pumpAndSettle();
        expect(h.container.read(accountProvider).connected, isNull);
        expect(app.store.slot(SessionSlot.session).state, SlotState.empty);
        expect(
          app.requests.where((r) => r.url.path.endsWith('/viewer')),
          hasLength(pendingSave ? 1 : 0),
        );
      },
    );
  }
  testWidgets('Storage cannot open at launch', (t) async {
    final app = await SavedApp.create(t);
    app.keys.locked = true;
    final h = await app.pump(t, (_) async => app.viewer(), phone: true);
    t.view.physicalSize = const Size(390, 844);
    app.up();
    await t.pumpAndSettle();
    expect(
      find.text("Kaname can't open this phone's secure storage."),
      findsOneWidget,
    );
    expect(find.textContaining('If you were signed in'), findsOneWidget);
    expectPhoneTargets(t, ['Try again']);
    expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);
    expect(
      t.getTopLeft(find.byKey(SignInKeys.tryAgain)).dy,
      lessThan(t.getTopLeft(find.byKey(SignInKeys.button)).dy),
    );
    expect(find.byKey(SignInKeys.button), findsOneWidget);
    expect(app.requests, isEmpty);
    app.keys.locked = false;
    await t.tap(find.text('Try again'));
    await t.pumpAndSettle();
    expect(h.container.read(accountProvider).connected!.pilot.name, 'Native');
    expect(app.requests.single.url.path, '/auth/esi/viewer');
  });
  testWidgets('Confirm before opening the destination', (t) async {
    final app = await SavedApp.create(t);
    final reply = Completer<http.Response>();
    final harness = await app.pump(t, (_) => reply.future);
    app.health.fail(StateError('unreachable'));
    await t.pump();
    expect(harness.container.read(gateProvider), isA<GateConfirming>());
    expect(find.text('Checking your sign-in…'), findsOneWidget);
    expect(harness.container.read(accountProvider).connected, isNull);
    expect(app.requests.single.followRedirects, isFalse);
    expect(app.requests.single.url, app.base.resolve('/auth/esi/viewer'));
    expect(app.requests.single.headers['authorization'], 'Bearer ${app.token}');
    reply.complete(app.viewer());
    await t.pumpAndSettle();
    expect(harness.container.read(gateProvider), isA<GateOpen>());
    expect(
      harness.router.routeInformationProvider.value.uri.path,
      '/settings/appearance',
    );
    expect(find.byKey(SignInKeys.noticeBar), findsNothing);
    final session = harness.container.read(accountProvider).connected!;
    expect(session.credentialFor(app.base), isNotNull);
    expect(session.credentialFor(app.base.replace(path: '/other/')), isNull);
  });

  testWidgets('Session ended elsewhere', (t) async {
    final app = await SavedApp.create(t);
    final harness = await app.pump(
      t,
      (r) async => app.replacement == null
          ? http.Response('{"status":"signInRequired"}', 401)
          : app.auth(r),
    );
    app.up();
    await t.pumpAndSettle();
    expect(find.text("You've been signed out."), findsOneWidget);
    expect(harness.container.read(gateProvider), isA<GateSignIn>());
    expect(app.keys.values, isEmpty);
    await app.signInAgain(t, harness);
    expect(
      harness.router.routeInformationProvider.value.uri.path,
      '/settings/appearance',
    );
  });
  testWidgets(
    'Restart after confirmed session loss sends no retired credential',
    (t) async {
      final app = await SavedApp.create(t);
      await app.pump(
        t,
        (_) async => http.Response('{"status":"signInRequired"}', 401),
      );
      app.up();
      await t.pumpAndSettle();
      await app.restart(t);
      await app.pump(t, (_) async => fail('A retired credential was sent'));
      app.up();
      await t.pumpAndSettle();
      expect(find.text("You've been signed out."), findsNothing);
      expect(find.byKey(SignInKeys.button), findsOneWidget);
    },
  );

  testWidgets('Saved sign-in cannot be checked', (t) async {
    final app = await SavedApp.create(t);
    final replies = [
      http.Response('', 307, headers: {'location': 'https://elsewhere.test/'}),
      http.Response('{}', 429),
      http.Response('{}', 503),
      http.Response('{"status":"signInRequired","extra":true}', 401),
      http.Response('not json', 200),
      app.viewer(overrides: {'standing': null}),
      app.viewer(overrides: {'memberId': ''}),
      app.viewer(overrides: {'sessionRef': 'f' * 32}),
      app.viewer(standing: 'noAccess'),
    ];
    final harness = await app.pump(t, (_) async => replies.removeAt(0));
    app.up();
    await t.pumpAndSettle();
    while (replies.isNotEmpty) {
      expect(harness.container.read(gateProvider), isA<GateUnreachable>());
      expect(app.keys.values, isNotEmpty);
      expect(
        find.textContaining('Your sign-in is still saved.'),
        findsOneWidget,
      );
      await t.tap(find.byKey(SignInKeys.tryAgain));
      await t.pumpAndSettle();
    }
    expect(harness.container.read(gateProvider), isA<GateNoAccess>());
    expect(
      app.requests.every(
        (r) =>
            r.url.path == '/auth/esi/viewer' &&
            r.headers['authorization'] == 'Bearer ${app.token}',
      ),
      isTrue,
    );
  });

  testWidgets('A native app cannot confirm the saved sign-in', (t) async {
    final app = await SavedApp.create(t);
    final harness = await app.pump(
      t,
      (_) async => throw http.ClientException('offline'),
    );
    app.up();
    await t.pumpAndSettle();
    await t.tap(find.byKey(SignInKeys.tryAgain));
    await t.pumpAndSettle();
    expect(harness.container.read(accountProvider).connected, isNull);
    expect(
      harness.router.routeInformationProvider.value.uri.path,
      '/settings/appearance',
    );
    expect(find.byKey(SignInKeys.tryAgain), findsOneWidget);
    await t.tap(find.byKey(SignInKeys.change));
    await t.pumpAndSettle();
    expect(
      find.text(
        'Using another server forgets your sign-in to kaname.test on this computer.',
      ),
      findsOneWidget,
    );
  });

  for (final path in [
    'https://kaname.test/other/',
    'https://kaname.test:8443/api/',
    'http://kaname.test/api/',
    'https://other.test/api/',
  ]) {
    testWidgets('A server changes during a check: $path', (t) async {
      final app = await SavedApp.create(t);
      final delayed = Completer<http.Response>();
      final h = await app.pump(t, (_) => delayed.future);
      final target = h.container.read(serverTargetProvider.notifier);
      app.addresses.saveError = StateError('read only');
      expect(await target.change(path), isA<AddressRefused>());
      expect(app.store.slot(SessionSlot.session).state, SlotState.eligible);
      app.addresses.saveError = null;
      expect(await target.change(path), isA<AddressChanged>());
      expect(await target.change(app.base.toString()), isA<AddressChanged>());
      delayed.complete(app.viewer());
      await t.pump();
      app.up();
      await t.pumpAndSettle();
      expect(app.requests.length, 1);
      expect(h.container.read(accountProvider).connected, isNull);
      expect(app.store.slot(SessionSlot.session).state, SlotState.empty);
    });
  }
  testWidgets('The build points elsewhere', (t) async {
    final app = await SavedApp.create(t);
    for (final target in [
      const NoServer(),
      const InvalidServer('bad'),
      ConfiguredServer(app.base.replace(path: '/other/')),
    ]) {
      final h = await app.pump(
        t,
        (_) async => fail('Wrong server'),
        target: target,
      );
      if (target is NoServer) {
        expect(h.container.read(gateProvider), isA<GateOpen>());
      }
      app.up();
      await t.pump();
      expect(app.store.slot(SessionSlot.session).state, SlotState.empty);
      await app.restart(t);
      await app.save();
    }
  });
}
