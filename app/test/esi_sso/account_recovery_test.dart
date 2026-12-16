import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kaname_app/esi_sso/data/connected_account.dart';
import 'package:kaname_app/esi_sso/data/native_installation.dart';
import 'package:kaname_app/esi_sso/logic/account.dart';
import 'package:kaname_app/esi_sso/logic/character_access.dart';
import 'package:kaname_app/esi_sso/logic/session_gate.dart';
import 'package:kaname_app/esi_sso/ui/sign_in_keys.dart';
import 'package:kaname_app/server/data/server_address.dart';
import 'package:kaname_app/server/logic/server_status.dart';
import 'package:kaname_client/kaname_client.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

import '../support/pump_shell.dart';
import 'support/gate_support.dart';
import 'support/native_installation.dart';
import 'support/ordered_account.dart';
import 'support/session_entries.dart';
import 'support/web_session_support.dart';

const _account = '/settings/account';
const _add = 'Add a character';
const _list = '/auth/esi/sessions';

Future<void> _press(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

void main() {
  const key = SessionSlot.session;
  http.Response ack() => json({'status': 'signedOut'});
  Database denyWrites(SavedApp app) {
    final db = sqlite3.open(p.join(app.directory.path, 'connected.sqlite'));
    addTearDown(db.close);
    db.execute(
      "CREATE TRIGGER blocked BEFORE UPDATE ON installation BEGIN SELECT RAISE(FAIL,'blocked'); END",
    );
    return db;
  }

  testWidgets(
    'A saved sign-in stays on one API base through restart, Change and sign-out',
    (t) async {
      final app = await SavedApp.create(t, saved: false);
      final first = await app.pump(t, app.auth);
      app.up();
      await app.login(t, first);
      expect(app.store.slot(key).state, SlotState.eligible);
      await app.restart(t);
      app.requests.clear();
      final second = await app.pump(
        t,
        (request) async =>
            request.url.path.endsWith('/sign-out') ? ack() : app.auth(request),
      );
      app.up();
      await t.pumpAndSettle();
      expect(
        app.requests.single.headers['authorization'],
        'Bearer ${app.token}',
      );
      expect(second.container.read(gateProvider), isA<GateOpen>());
      final next = ConfiguredServer(Uri.parse('https://other.test/api/'));
      await second.container
          .read(serverTargetProvider.notifier)
          .change(next.uri.toString());
      await t.pump();
      app.up();
      await t.pumpAndSettle();
      expect(second.container.read(gateProvider), isA<GateSignIn>());
      expect(app.requests, hasLength(1));
      app.replacement = 'b' * 43;
      await app.login(t, second);
      await second.container.read(accountProvider.notifier).signOut();
      expect(app.requests.last.url, next.uri.resolve('/auth/esi/sign-out'));
      expect(
        app.requests.last.headers['authorization'],
        'Bearer ${app.replacement}',
      );
      await app.restart(t);
      app.requests.clear();
      final last = await app.pump(t, app.auth, target: next);
      app.up();
      await t.pumpAndSettle();
      expect(last.container.read(gateProvider), isA<GateSignIn>());
      expect(app.requests, isEmpty);
    },
  );

  for (final standing in ['member', 'noAccess']) {
    testWidgets('Sign out this device: $standing', (t) async {
      final app = await SavedApp.create(t);
      final deleting = Completer<void>();
      final release = Completer<void>();
      final reply = Completer<http.Response>();
      SlotState? atSend;
      final h = await app.pump(t, (request) async {
        if (request.url.path.endsWith('/viewer')) {
          return app.viewer(standing: standing);
        }
        atSend = app.store.slot(key).state;
        return reply.future;
      });
      app.up();
      await t.pumpAndSettle();
      app.keys.beforeDelete = () async {
        deleting.complete();
        await release.future;
      };
      try {
        final owner = h.container.read(accountProvider.notifier);
        if (standing == 'member') {
          unawaited(owner.signOut());
        } else {
          await t.tap(find.byKey(SignInKeys.noAccessSignOut));
        }
        expect(h.container.read(accountProvider).connected, isNull);
        await t.pump();
        expect(atSend, SlotState.empty);
        expect(
          app.requests.last.headers['authorization'],
          'Bearer ${app.token}',
        );
        expect(deleting.isCompleted, isTrue);
        expect(app.requests.last.url.path, '/auth/esi/sign-out');
        reply.complete(ack());
        await t.pumpAndSettle();
        expect(h.container.read(gateProvider), isA<GateSignIn>());
        expect(find.text("You've been signed out."), findsNothing);
      } finally {
        app.keys.locked = true;
        if (!reply.isCompleted) reply.complete(ack());
        release.complete();
        await t.pump();
      }
      await app.restart(t);
      app.keys.locked = false;
      app.keys.beforeDelete = null;
      final next = await app.pump(
        t,
        (_) async => fail('Retired bearer reused'),
      );
      app.up();
      await t.pumpAndSettle();
      expect(next.container.read(gateProvider), isA<GateSignIn>());
    });
  }
  testWidgets('Sign-out is unconfirmed', (t) async {
    final app = await SavedApp.create(t);
    final delayed = Completer<http.Response>();
    var acknowledgments = 0;
    final h = await app.pump(t, (request) async {
      if (request.url.path.endsWith('/viewer')) {
        return app.requests.length == 1 ? app.viewer() : delayed.future;
      }
      return ++acknowledgments == 1
          ? json({'status': 'signedOut', 'extra': true})
          : ack();
    });
    app.up();
    await t.pumpAndSettle();
    final owner = h.container.read(accountProvider.notifier);
    final late = owner.checkSession(
      h.container.read(accountProvider).connected!,
    );
    await t.pump();
    await owner.signOut();
    delayed.complete(app.viewer());
    await late;
    await t.pumpAndSettle();
    expect(find.text('Sign-out not confirmed'), findsOneWidget);
    expect(app.store.slot(key).state, SlotState.empty);
    await t.tap(find.byKey(SignInKeys.signOutAgain));
    await t.pumpAndSettle();
    expect(h.container.read(gateProvider), isA<GateSignIn>());
    expect(
      app.requests.skip(2).map((r) => r.headers['authorization']),
      List.filled(2, 'Bearer ${app.token}'),
    );
  });
  for (final failure in ['busy', 'damaged', 'after retirement']) {
    testWidgets(
      'Sign-out still revokes when the local session row is unreadable: $failure',
      (t) async {
        final app = await SavedApp.create(t);
        var revocations = 0;
        final h = await app.pump(t, (request) async {
          if (request.url.path.endsWith('/viewer')) return app.viewer();
          expect(request.url.path, '/auth/esi/sign-out');
          expect(request.headers['authorization'], 'Bearer ${app.token}');
          return ++revocations == 1 ? http.Response('{}', 503) : ack();
        });
        app.up();
        await t.pumpAndSettle();
        final db = sqlite3.open(p.join(app.directory.path, 'connected.sqlite'));
        addTearDown(db.close);
        switch (failure) {
          case 'busy':
            db.execute('BEGIN EXCLUSIVE');
          case 'damaged':
            db.execute("UPDATE installation SET session_generation='x'");
          case 'after retirement':
            db.execute(
              "CREATE TRIGGER damage AFTER UPDATE ON installation BEGIN UPDATE installation SET session_generation='x'; END",
            );
        }
        final owner = h.container.read(accountProvider.notifier);
        await owner.signOut();
        expect(revocations, 1);
        expect(
          h.container.read(accountProvider),
          isA<AccountSignOutUnconfirmed>().having(
            (s) => s.sending,
            'sending',
            isFalse,
          ),
        );
        if (failure == 'busy') db.execute('ROLLBACK');
        await owner.retrySignOut();
        expect(revocations, 2);
        expect(h.container.read(gateProvider), isA<GateSignIn>());
        if (failure == 'busy') {
          expect(app.store.slot(key).state, SlotState.empty);
        }
      },
    );
  }

  testWidgets('Neither store can record sign-out', (t) async {
    final app = await SavedApp.create(t);
    final h = await app.pump(
      t,
      (request) async => request.url.path.endsWith('/viewer')
          ? app.viewer()
          : throw http.ClientException('offline'),
    );
    app.up();
    await t.pumpAndSettle();
    final db = denyWrites(app);
    app.keys.locked = true;
    final owner = h.container.read(accountProvider.notifier);
    await owner.signOut();
    expect(h.container.read(accountProvider), isA<AccountSignOutUnconfirmed>());
    expect(app.store.slot(key).state, SlotState.eligible);
    db.execute('DROP TRIGGER blocked');
    await owner.retrySignOut();
    expect(h.container.read(accountProvider), isA<AccountSignOutUnconfirmed>());
    expect(app.store.slot(key).state, SlotState.empty);
    await app.restart(t);
    app.keys.locked = false;
    final next = await app.pump(
      t,
      (_) async => fail('Revoked session restored'),
    );
    app.up();
    await t.pumpAndSettle();
    expect(next.container.read(gateProvider), isA<GateSignIn>());
  });
  for (final source in ['transfer', 'noAccess', 'refusal']) {
    testWidgets('Confirmed session loss: $source', (t) async {
      final app = await SavedApp.create(t);
      final h = await app.pump(
        t,
        (r) async => app.replacement != null
            ? app.auth(r)
            : app.requests.length == 1
            ? app.viewer(standing: source == 'noAccess' ? 'noAccess' : 'member')
            : json({'status': 'signInRequired'}, 401),
      );
      app.up();
      await t.pumpAndSettle();
      final owner = h.container.read(accountProvider.notifier);
      final actor = h.container.read(accountProvider).connected!;
      switch (source) {
        case 'transfer':
          owner.rejectConnected(actor);
        case 'noAccess':
          await t.tap(find.text('Check again'));
        case 'refusal':
          await owner.checkSession(actor);
      }
      await t.pumpAndSettle();
      expect(h.container.read(accountProvider).connected, isNull);
      expect(app.store.slot(key).state, SlotState.empty);
      await app.signInAgain(t, h);
    });
  }
  for (final mode in ['undo', 'unlink', 'refusal', 'self', 'blocked']) {
    testWidgets('Restart during a membership change: $mode', (t) async {
      final app = await SavedApp.create(t);
      final write = Completer<http.Response>();
      final sent = <String>[];
      Future<http.Response> send(http.Request request) async {
        if (app.replacement != null) return app.auth(request);
        final route = request.url.pathSegments.last;
        switch (route) {
          case 'viewer':
            return app.viewer(
              overrides: {if (mode == 'undo') 'accountVersion': 1},
            );
          case 'character-access':
            return json({
              'characterId': '31',
              'characterName': 'Native',
              'blocked': false,
              'phase': 'serverHeld',
              'generation': '2',
              'revision': '8',
              'permission': 'saved',
              'policy': 'optional',
              'canAllow': false,
              'canMove': false,
              'canRead': false,
              'canRemove': true,
            });
          case 'complete':
            return json({
              'status': 'added',
              'characterId': '3',
              'characterName': 'Nila',
              'undoProof': 'c' * 43,
              'expiresAt': '2035-01-01T00:00:00Z',
            });
          case 'undo-link':
          case 'unlinkCharacter':
            sent.add(route);
            return write.future;
          case 'sign-out':
            return ack();
          default:
            return app.auth(request);
        }
      }

      final h = await app.pump(t, send);
      app.up();
      await t.pumpAndSettle();
      final owner = h.container.read(accountProvider.notifier);
      final container = h.container;
      Future<void> perform() async {
        if (mode == 'undo') {
          await owner.complete(
            (await owner.reserve(
              delivery: NativeDelivery.code,
              link: true,
            )).$2!,
            code: 'a' * 22,
          );
          final idle = container.read(accountProvider) as AccountIdle;
          await owner.undo(idle.addition! as AddedCharacter);
        } else {
          final review = await owner.checkUnlink(
            MemberCharacter(characterId: '31', name: 'Native', blocked: false),
          );
          if (mode == 'blocked') {
            denyWrites(app);
            app.keys.locked = true;
          }
          await owner.unlink(review!, removePermissions: false);
        }
      }

      final pending = http.runWithClient(perform, () => MockClient(send));
      await t.pump();
      if (mode == 'blocked') {
        expect(sent, isEmpty);
        expect(app.store.slot(key).state, SlotState.eligible);
        await pending;
        return;
      }
      expect(sent, [mode == 'undo' ? 'undo-link' : 'unlinkCharacter']);
      expect(app.store.slot(key).state, SlotState.revokeOnly);
      if (mode == 'refusal' || mode == 'self') {
        write.complete(
          json(
            MemberAccountMutation(
              status: mode == 'self'
                  ? MemberAccountStatus.selfUnlinked
                  : MemberAccountStatus.refused,
            ).toJson(),
          ),
        );
        await pending;
        expect(
          app.store.slot(key).state,
          mode == 'self' ? SlotState.empty : SlotState.eligible,
        );
        if (mode == 'self') await app.signInAgain(t, h);
        return;
      }
      await app.restart(t);
      app.requests.clear();
      final next = await app.pump(t, send);
      app.up();
      await t.pumpAndSettle();
      expect(app.requests.map((r) => r.url.path), ['/auth/esi/sign-out']);
      expect(
        app.requests.single.headers['authorization'],
        'Bearer ${app.token}',
      );
      expect(next.container.read(gateProvider), isA<GateSignIn>());
      expect(app.store.slot(key).state, SlotState.empty);
      write.complete(http.Response('', 503));
      await pending;
      expect(sent, hasLength(1));
      await app.signInAgain(t, next);
    });
  }
  late GateRig rig;
  late FakeBrowserServer server;
  late OrderedRosterPage first;

  Future<void> start(
    WidgetTester t, {
    String location = _account,
    bool phone = false,
  }) async {
    await pumpShell(
      t,
      location: location,
      size: phone ? const Size(390, 844) : const Size(1440, 960),
      target: ConfiguredServer(webServerBase),
      health: rig.health,
      extraOverrides: [
        ...rig.overrides,
        characterClockProvider.overrideWithValue(t.binding.clock.now),
      ],
      realGate: true,
    );
  }

  setUp(() {
    rig = GateRig();
    server = rig.server
      ..accountVersion = 1
      ..signIn(refOf('a'), characterId: '1');
    first = accountBatch(1, total: 2);
    server.routes[orderedPath] = (_) => json(first.toJson());
    server.routes[_list] = (_) => json(signIns([signInRow(0)]));
  });

  const undo = '/auth/esi/undo-link', collect = '/auth/esi/link-result';
  Future<void> tap(WidgetTester t, String label) =>
      _press(t, find.text(label).last);
  Future<void> add(
    WidgetTester t, {
    String status = 'added',
    String outcome = 'linked',
    bool unknown = false,
  }) async {
    server.routes[collect] = (_) => json({
      'status': status,
      'characterId': '3',
      'characterName': 'Nila',
      if (status != 'alreadyLinked') ...{
        'undoProof': 'c' * 43,
        'expiresAt': t.binding.clock
            .now()
            .toUtc()
            .add(const Duration(minutes: 5))
            .toIso8601String(),
      },
    });
    await tap(t, _add);
    expect(
      find.textContaining('choose Switch character first.'),
      findsOneWidget,
    );
    expect(rig.attempts.begins, isEmpty);
    await tap(t, 'Sign in with EVE Online');
    expect(rig.attempts.begins.single['link'], true);
    rig.attempts.answerWith(
      unknown ? json({'status': 'unknown'}) : settled(outcome, name: 'Nila'),
    );
    rig.platform.wakeups.focusWindow();
    await t.pumpAndSettle();
  }

  testWidgets('Another sign-in replaces the cookie before collection', (
    t,
  ) async {
    await start(t);
    await tap(t, _add);
    await tap(t, 'Sign in with EVE Online');
    server.routes[collect] = (_) {
      server.signIn(refOf('b'), characterId: '1');
      return json({}, 409);
    };
    rig.attempts.answerWith(settled('linked', name: 'Nila'));
    rig.platform.wakeups.focusWindow();
    await t.pumpAndSettle();
    expect(server.to(collect), hasLength(1));
    expect(find.textContaining('Nila'), findsNothing);
    expect(find.text('Undo'), findsNothing);
  });
  testWidgets('Uncertain Undo while the browser changes sessions', (t) async {
    await start(t);
    await add(t);
    final lost = Completer<http.Response>();
    server.routes[undo] = (_) => lost.future;
    await tap(t, 'Undo');
    expect(rig.platform.markers.value, refOf('a'));
    expect(find.text('Pilot 2'), findsNothing);
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump();
    server.signIn(refOf('b'), characterId: '1');
    final reloaded = await WebTab.open(
      server,
      markers: rig.platform.markers,
      check: false,
    );
    await t.pumpAndSettle();

    expect(server.ended, [refOf('a')]);
    expect(server.cookie, refOf('b'));
    expect(reloaded.shownRef, refOf('b'));
    expect(rig.platform.markers.value, isNull);
    lost.complete(json({}, 503));
    await t.pumpAndSettle();
    expect(server.to(undo), hasLength(1));
  });
  testWidgets('Add outcome unconfirmed', (t) async {
    await start(t);
    server.routes[orderedPath] = (_) => json({}, 503);
    await add(t, unknown: true);
    expect(
      find.textContaining("can't say whether one was added."),
      findsOneWidget,
    );
    server.routes[orderedPath] = (_) => json(first.toJson());
    await tap(t, 'Check again');
    expect(
      find.textContaining('Your account has been reloaded.'),
      findsOneWidget,
    );
    expect(rig.attempts.begins, hasLength(1));
    expect(find.text('Undo'), findsNothing);
  });
}
