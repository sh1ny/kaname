import 'package:flutter_test/flutter_test.dart';
import 'package:kaname_app/esi_sso/data/native_installation.dart';
import 'package:kaname_app/esi_sso/data/native_records.dart';
import 'package:kaname_app/esi_sso/logic/account.dart';
import 'package:kaname_app/esi_sso/logic/session_gate.dart';
import 'package:kaname_app/esi_sso/ui/sign_in_keys.dart';
import 'package:kaname_app/server/data/server_address.dart';
import 'package:material_ui/material_ui.dart';

import 'support/native_browser.dart';
import 'support/native_installation.dart';

final _retry = find.text('Try saving again');
final _dismiss = find.text('Dismiss');
final _short = find.textContaining('until you close Kaname.');
final _localhost = ConfiguredServer(Uri.parse('http://localhost/api/'));

void main() {
  testWidgets('Phone save and dismiss buttons have full touch areas', (
    t,
  ) async {
    final b = Browser();
    await b.pump(t, phone: true);
    t.view.physicalSize = const Size(390, 844);
    await t.pump();
    b.app.keys.locked = true;
    await b.app.login(t, b.shell);
    expectPhoneTargets(t, ['Try saving again', 'Dismiss']);
  });
  testWidgets(
    'Replacement saves only the new viewer when storage unlocks during approval',
    (t) async {
      final app = await SavedApp.create(t);
      app.keys.locked = true;
      app.replacement = 'r' * 43;
      final h = await app.pump(t, (request) async {
        if (request.url.path.endsWith('/complete')) {
          expect(
            app.store.slot(SessionSlot.session).state,
            SlotState.suspended,
          );
          app.keys.locked = false;
        }
        return app.auth(request);
      });
      app.up();
      await app.login(t, h);
      final saved = await app.store.restore(
        SessionSlot.session,
        app.base,
      ) as SavedSession;
      expect(saved.bearer, app.replacement);
    },
  );
  testWidgets('An unsaved pilot has no access: Check again finds a guest', (
    t,
  ) async {
    final app = await SavedApp.create(t, saved: false)
      ..standing = 'noAccess';
    final h = await app.pump(t, app.auth);
    app.up();
    app.keys.locked = true;
    await app.login(t, h);
    app.standing = 'guest';
    await t.tap(find.text('Check again'));
    await t.pumpAndSettle();
    expect(_retry, findsOneWidget);
    expect(find.textContaining('as a guest,'), findsOneWidget);
    await t.tap(_dismiss);
    await t.pumpAndSettle();
    expect(_short, findsNothing);
    expect(_retry, findsNothing);
  });
  for (final standing in ['member', 'guest', 'noAccess']) {
    testWidgets('Local development is explicit: $standing', (t) async {
      final app = await SavedApp.create(t, saved: false)
        ..standing = standing;
      final h = await app.pump(t, app.auth, target: _localhost);
      app.up();
      await app.login(t, h);
      expect(_retry, findsNothing);
      expect(find.textContaining('only for testing'), findsOneWidget);
      expect(find.textContaining('secure storage'), findsNothing);
      expect(_short, findsOneWidget);
      if (standing == 'noAccess') {
        expect(_dismiss, findsNothing);
        expect(
          t.getTopLeft(_short).dy,
          greaterThan(
            t.getBottomLeft(find.byKey(SignInKeys.noAccessSignOut)).dy,
          ),
        );
        app.standing = 'guest';
        await t.tap(find.text('Check again'));
        await t.pumpAndSettle();
      }
      if (standing != 'member') {
        expect(find.textContaining('as a guest,'), findsOneWidget);
      }
      await t.tap(_dismiss);
      await t.pumpAndSettle();
      expect(_short, findsNothing);
      expect(app.keys.operations, 0);
    });
  }
  for (final phone in [true, false]) {
    testWidgets('Local development is explicit: opt-in, phone=$phone', (
      t,
    ) async {
      final app = await SavedApp.create(t, saved: false);
      final h = await app.pump(
        t,
        app.auth,
        target: _localhost,
        phone: phone,
        localTest: true,
      );
      app.up();
      await app.login(t, h);
      expect(
        app.store.slot(SessionSlot.session).state,
        phone ? SlotState.empty : SlotState.eligible,
      );
      await app.restart(t);
      final next = await app.pump(
        t,
        app.auth,
        target: _localhost,
        phone: phone,
        localTest: true,
      );
      app.up();
      await t.pumpAndSettle();
      expect(
        next.container.read(gateProvider),
        phone ? isA<GateSignIn>() : isA<GateOpen>(),
      );
      if (phone) expect(app.keys.operations, 0);
    });
  }
  for (final host in ['localhost:8080', '127.0.0.1', 'remote.test']) {
    testWidgets('Never authenticate over HTTP to $host', (t) async {
      final app = await SavedApp.create(t, saved: false);
      final h = await app.pump(
        t,
        app.auth,
        target: ConfiguredServer(Uri.parse('http://$host/api/')),
        localTest: true,
      );
      app.up();
      await h.container
          .read(nativeFlowProvider.notifier)
          .start(NativeAction.signIn);
      await t.pumpAndSettle();
      expect(h.container.read(accountProvider).connected, isNull);
      expect(app.keys.operations, 0);
      expect(app.requests, isEmpty);
    });
  }
  for (final standing in ['member', 'guest', 'noAccess']) {
    final title = standing == 'noAccess'
        ? 'An unsaved pilot has no access'
        : 'A save fails for a signed-in pilot';
    testWidgets('$title: $standing', (t) async {
      final app = await SavedApp.create(t, saved: false)
        ..standing = standing;
      final h = await app.pump(t, app.auth);
      app.up();
      app.keys.locked = true;
      await app.login(t, h);
      expect(h.container.read(accountProvider).connected!.pilot.name, 'Native');
      expect(_short, findsOneWidget);
      if (standing == 'guest') {
        expect(find.textContaining('as a guest,'), findsOneWidget);
      }
      if (standing == 'noAccess') {
        expect(_dismiss, findsNothing);
        expect(
          t.getTopLeft(_short).dy,
          greaterThan(
            t.getBottomLeft(find.byKey(SignInKeys.noAccessSignOut)).dy,
          ),
        );
        await t.tap(find.text('Check again'));
        await t.pumpAndSettle();
      } else {
        expect(_dismiss, findsOneWidget);
      }
      Focus.of(t.element(_retry)).requestFocus();
      await t.tap(_retry);
      await t.pumpAndSettle();
      expect(find.text("Kaname still can't save it."), findsOneWidget);
      expect(Focus.of(t.element(_retry)).hasFocus, isTrue);
      app.keys.locked = false;
      await t.tap(_retry);
      await t.pump();
      await t.pump();
      expect(find.text('Sign-in saved'), findsOneWidget);
      expect(_retry, findsNothing);
      if (standing != 'noAccess') {
        final surface = find
            .ancestor(
              of: find.text('Sign-in saved'),
              matching: find.byType(Material),
            )
            .first;
        expect(
          t.getSize(surface).width,
          t.view.physicalSize.width / t.view.devicePixelRatio,
        );
      }
      if (standing == 'noAccess') {
        expect(
          Focus.of(
            t.element(find.text("You're signed in, but have no access yet")),
          ).hasFocus,
          isTrue,
        );
        expect(find.text('Check again'), findsOneWidget);
      }
      await t.pump(const Duration(milliseconds: 2599));
      expect(find.text('Sign-in saved'), findsOneWidget);
      await t.pump(const Duration(milliseconds: 1));
      expect(find.text('Sign-in saved'), findsNothing);
      final saved = await app.store.restore(
        SessionSlot.session,
        app.base,
      ) as SavedSession;
      expect(saved.bearer, app.token);
      expect(
        app.requests.where((r) => r.url.path.endsWith('/begin')),
        hasLength(1),
      );
    });
  }
  testWidgets('A replacement disarms the previous sign-in even while locked', (
    t,
  ) async {
    final app = await SavedApp.create(t);
    app.keys.locked = true;
    app.replacement = 'r' * 43;
    final h = await app.pump(t, app.auth);
    app.up();
    await app.login(t, h);
    expect(_retry, findsOneWidget);
    app.keys.locked = false;
    await app.restart(t);
    final next = await app.pump(t, app.auth);
    app.up();
    await t.pumpAndSettle();
    expect(next.container.read(gateProvider), isA<GateSignIn>());
    expect(
      app.requests.where((r) => r.url.path.endsWith('/viewer')),
      hasLength(1),
    );
  });
}
