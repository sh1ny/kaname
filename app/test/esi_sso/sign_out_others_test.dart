import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kaname_app/esi_sso/logic/account.dart';
import 'package:kaname_app/esi_sso/logic/sessions.dart';
import 'package:kaname_client/kaname_client.dart'
    show MemberAccountMutation, MemberAccountStatus;
import 'package:material_ui/material_ui.dart';

import '../support/pump_shell.dart';
import 'support/gate_support.dart';
import 'support/session_entries.dart';
import 'support/web_session_support.dart';

const _list = '/auth/esi/sessions';
const _all = '/auth/esi/revoke-others';
const _one = '/auth/esi/revoke-session';
const _action = 'Sign out everywhere else';
const _question = 'Sign out everywhere else?';
const _heading = "Where you're signed in";
const _progress = 'Signing out everywhere else…';
const _success = 'Signed out everywhere else';
const _dismiss = 'Dismiss';
const _failed = "Kaname couldn't load this list.";
const _unknown = "Kaname couldn't confirm this sign-out.";
const _noList = "Kaname couldn't sign you out everywhere else.";
const _denial = 'The server refused it, so it changed nothing.';
const _later = 'Signed in as New pilot';
const _old = 'Signed in as Tovan Liss';
final _section = find.byKey(const ValueKey('sessions'));
Finder _text(String text) =>
    find.descendant(of: _section, matching: find.text(text));
final _dialog = find.byKey(const ValueKey('end-others-dialog'));
Finder _in(String text) =>
    find.descendant(of: _dialog, matching: find.text(text));
final _accept = _in(_action);
final _open = _text(_action);
final _check = _text('Check again');
final _cancel = _in('Cancel');
void _focus(WidgetTester t, Finder f) => expect(
  Focus.of(t.element(f)).hasFocus,
  isTrue,
  reason: FocusManager.instance.primaryFocus.toString(),
);
Future<void> _press(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

void main() {
  late GateRig rig;
  late FakeBrowserServer server;
  late List<Map<String, Object?>> rows;
  late ShellHarness app;
  late Completer<http.Response> pending;
  http.Response failed() => http.Response('', 503);
  http.Response refused() => json({'status': 'busy'}, 429);
  http.Response success() => json({'status': 'revokedOthers'});
  void loaded() {
    server.routes[_list] = (_) => json(signIns(rows));
  }

  void alone() {
    rows = [signInRow(0)];
    loaded();
  }

  void unavailable() {
    server.routes[_list] = (_) => failed();
  }

  Future<void> start(WidgetTester t, {bool phone = false}) async {
    pending = Completer<http.Response>();
    app = await rig.pump(
      t,
      location: '/settings/account',
      size: phone ? const Size(390, 844) : const Size(1200, 900),
    );
  }

  Future<void> submit(WidgetTester t) async {
    await _press(t, _open);
    expect(_in(_question), findsOneWidget);
    await _press(t, _accept);
  }

  Future<void> go(WidgetTester t, String path) async {
    app.router.go(path);
    await t.pumpAndSettle();
  }

  Future<void> leave(WidgetTester t) => go(t, '/');
  Future<void> restore(WidgetTester t) => go(t, '/settings/account');
  Future<void> replace(WidgetTester t) async {
    server.signIn(refOf('b'));
    alone();
    await app.container.read(accountProvider.notifier).checkViewer();
    await t.pumpAndSettle();
  }

  setUp(() {
    rig = GateRig();
    server = rig.server..signIn(refOf('a'));
    rows = [signInRow(0), signInRow(1, name: 'Tovan Liss')];
    loaded();
    server.routes[_all] = (_) => pending.future;
  });

  testWidgets('Nothing else to end', (t) async {
    final reply = Completer<http.Response>();
    server.routes[_list] = (_) => reply.future;
    await start(t);
    expect(_open, findsNothing);
    reply.complete(json(signIns([rows.first])));
    await t.pumpAndSettle();
    expect(_open, findsNothing);
    await leave(t);
    server.routes[_list] = (_) => http.Response('', 404);
    await restore(t);
    expect(_open, findsNothing);
    expect(server.to(_all), isEmpty);
  });
  for (final phone in [true, false]) {
    testWidgets(
      'Cancel: keyboard, Escape and button on ${phone ? 'phone' : 'desktop'}',
      (t) async {
        await start(t, phone: phone);
        await _press(t, _open);
        expect(
          _in(
            'Every other browser and app on your account is signed out, whichever character it used.',
          ),
          findsOneWidget,
        );
        expect(_in('You stay signed in here.'), findsOneWidget);
        expect(
          _in(
            'Signing in again there undoes it. Anything that signs in after you press stays signed in.',
          ),
          findsOneWidget,
        );
        if (phone) {
          expect(
            t.getTopLeft(_accept).dy,
            greaterThan(t.getTopLeft(_cancel).dy),
          );
          expect(
            t
                .getSize(
                  find.ancestor(
                    of: _accept,
                    matching: find.byType(FilledButton),
                  ),
                )
                .height,
            greaterThanOrEqualTo(44),
          );
        }
        _focus(t, _cancel);
        await t.sendKeyEvent(LogicalKeyboardKey.tab);
        await t.pumpAndSettle();
        _focus(t, _accept);
        await t.sendKeyEvent(LogicalKeyboardKey.tab);
        await t.pumpAndSettle();
        _focus(t, _cancel);
        await t.sendKeyEvent(LogicalKeyboardKey.escape);
        await t.pumpAndSettle();
        expect(_dialog, findsNothing);
        _focus(t, _open);
        await _press(t, _open);
        await _press(t, _cancel);
        _focus(t, _open);
        expect(server.to(_all), isEmpty);
      },
    );
  }
  testWidgets('A single sign-out is still pending', (t) async {
    final row = Completer<http.Response>();
    server.routes[_one] = (_) => row.future;
    await start(t);
    await _press(t, _text('Sign out').last);
    await submit(t);
    expect(server.to(_all).single.body, '{}');
    expect(_in('Signing out…'), findsOneWidget);
    _focus(t, _in(_question));
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();
    expect(server.to(_all), hasLength(1));
    row.complete(json({'status': 'absent'}));
    await t.pumpAndSettle();
    expect(find.text('That sign-in had already ended'), findsNothing);
    alone();
    pending.complete(success());
    await t.pumpAndSettle();
    expect(_dialog, findsNothing);
    expect(find.text(_success), findsOneWidget);
    _focus(t, _text(_heading));
    expect(server.to(_list), hasLength(2));
    await t.pump(const Duration(milliseconds: 2600));
    await t.pumpAndSettle();
    expect(find.text(_success), findsNothing);
  });
  for (final stage in [
    'question',
    'request',
    'check',
    'reply',
    'refusal',
    'membership',
  ]) {
    testWidgets('The viewer changes during $stage', (t) async {
      await start(t);
      await _press(t, _open);
      final read = Completer<http.Response>();
      if (stage == 'membership') {
        app.container.read(membershipEpochProvider.notifier).advance();
        await t.pumpAndSettle();
        expect(_dialog, findsNothing);
        expect(server.to(_all), isEmpty);
        return;
      }
      if (stage != 'question') await _press(t, _accept);
      if (stage == 'check') {
        pending.complete(failed());
        await t.pumpAndSettle();
        server.routes[_list] = (_) => read.future;
        await _press(t, _check);
      } else if (stage == 'reply') {
        server.routes[_list] = (_) => read.future;
        pending.complete(success());
        await t.pumpAndSettle();
      } else if (stage == 'refusal') {
        server.signIn(refOf('b'));
        alone();
        pending.complete(http.Response('stale', 409));
        await t.pumpAndSettle();
      }
      if (stage != 'refusal') await replace(t);
      if (!pending.isCompleted) pending.complete(success());
      read.complete(
        json(signIns([signInRow(0), signInRow(3, name: 'Obsolete')])),
      );
      await t.pumpAndSettle();
      expect(_dialog, findsNothing);
      expect(_text(_old), findsNothing);
      expect(find.textContaining('Obsolete'), findsNothing);
      expect(find.text(_success), findsNothing);
      expect(_text(_unknown), findsNothing);
      expect(server.to(_all), hasLength(stage == 'question' ? 0 : 1));
    });
  }
  for (final number in [1, 2]) {
    testWidgets('Another sign-in finishes after acceptance: $number', (
      t,
    ) async {
      await start(t);
      await submit(t);
      rows = [
        rows.first,
        for (var i = number; i > 0; i--)
          signInRow(i + 4, client: 'app', system: 'android', name: 'New pilot'),
      ];
      pending.complete(success());
      await t.pumpAndSettle();
      expect(_text('Signed out everywhere else.'), findsOneWidget);
      expect(
        _text(
          number == 1
              ? 'Kaname app on Android signed in after you pressed, so it stays signed in.'
              : 'Some sign-ins are newer than your press, so they stay signed in.',
        ),
        findsOneWidget,
      );
      expect(_text(_later), findsNWidgets(number));
      expect(_open, findsOneWidget);
      await _press(t, _text(_dismiss));
      expect(_text('Signed out everywhere else.'), findsNothing);
    });
  }
  testWidgets('Only the refresh fails', (t) async {
    await start(t);
    await submit(t);
    unavailable();
    pending.complete(success());
    await t.pumpAndSettle();
    expect(find.text(_success), findsOneWidget);
    expect(_text(_failed), findsOneWidget);
    expect(_open, findsOneWidget);
    expect(_text(_old), findsNothing);
    expect(find.textContaining('Nothing was signed out'), findsNothing);
  });
  for (final without in [false, true]) {
    testWidgets('Definite refusal before any change: no list $without', (
      t,
    ) async {
      if (without) unavailable();
      await start(t);
      await submit(t);
      pending.complete(refused());
      await t.pumpAndSettle();
      expect(
        _in(without ? _noList : "Kaname couldn't sign the others out."),
        findsOneWidget,
      );
      _focus(t, _in('Try again'));
      expect(find.textContaining('Nothing was signed out'), findsNothing);
      server.routes[_all] = (_) => success();
      alone();
      await _press(t, _in('Try again'));
      expect(server.to(_all), hasLength(2));
      expect(find.text(_success), findsOneWidget);
    });
    testWidgets('The result is unknown: no list $without', (t) async {
      if (without) unavailable();
      await start(t);
      await submit(t);
      pending.complete(failed());
      await t.pumpAndSettle();
      expect(_text(_unknown), findsOneWidget);
      expect(_open, findsNothing);
      expect(
        _text(
          without
              ? 'It may or may not have happened.'
              : 'The others may still be signed in.',
        ),
        findsOneWidget,
      );
      expect(_text('Try again'), findsNothing);
      _focus(t, _check);
      expect(_text(_old), without ? findsNothing : findsOneWidget);
      loaded();
      await _press(t, _check);
      expect(_text(_unknown), findsNothing);
      expect(_open, findsOneWidget);
      expect(server.to(_all), hasLength(1));
      _focus(t, _text(_heading));
    });
    testWidgets(
      'Checking fails after an uncertain sign-out: no list $without',
      (t) async {
        if (without) unavailable();
        await start(t);
        await submit(t);
        pending.complete(failed());
        await t.pumpAndSettle();
        unavailable();
        await _press(t, _check);
        expect(_text(_old), findsNothing);
        expect(_text(_unknown), findsOneWidget);
        expect(_text(_failed), findsOneWidget);
        expect(_open, findsOneWidget);
        _focus(t, _check);
        await t.sendKeyEvent(LogicalKeyboardKey.tab);
        await t.pumpAndSettle();
        _focus(t, _open);
        await _press(t, _open);
        await _press(t, _cancel);
        expect(_text(_unknown), findsOneWidget);
        expect(_check, findsOneWidget);
        final stale = Completer<http.Response>();
        server.routes[_list] = (_) => stale.future;
        await _press(t, _check);
        await submit(t);
        expect(server.to(_all), hasLength(2));
        stale.complete(json(signIns(rows)));
        await t.pumpAndSettle();
        expect(_text(_unknown), findsOneWidget);
        expect(_open, findsNothing);
        expect(_text(_old), findsNothing);
      },
    );
  }
  for (final issue in ['busy', 'bad page', 'unavailable']) {
    testWidgets('The list cannot load: $issue', (t) async {
      server.routes[_list] = (_) => switch (issue) {
        'busy' => refused(),
        'bad page' => json({'status': 'ok'}),
        _ => failed(),
      };
      await start(t);
      expect(_text(_failed), findsOneWidget);
      final stale = Completer<http.Response>();
      server.routes[_list] = (_) => stale.future;
      await _press(t, _text('Try again'));
      await submit(t);
      expect(server.to(_all), hasLength(1));
      alone();
      pending.complete(success());
      await t.pumpAndSettle();
      stale.complete(
        json(signIns([rows.first, signInRow(1, name: 'Tovan Liss')])),
      );
      await t.pumpAndSettle();
      expect(find.text(_success), findsOneWidget);
      expect(_text(_old), findsNothing);
      expect(_open, findsNothing);
    });
  }
  for (final when in ['before', 'away', 'back']) {
    for (final answer in ['success', 'refused', 'lost']) {
      testWidgets(
        'Return to Settings before the result arrives: $when $answer',
        (t) async {
          await start(t);
          await submit(t);
          if (when == 'back') {
            await t.binding.handlePopRoute();
            await t.pumpAndSettle();
          } else {
            await leave(t);
          }
          expect(_dialog, findsNothing);
          expect(find.text(_old, skipOffstage: false), findsNothing);
          if (when == 'before') await restore(t);
          if (when != 'away') {
            expect(_text(_progress), findsOneWidget);
            expect(_open, findsNothing);
            expect(server.to(_list), hasLength(1));
          }
          if (answer == 'success') alone();
          pending.complete(switch (answer) {
            'success' => success(),
            'refused' => refused(),
            _ => failed(),
          });
          await t.pumpAndSettle();
          if (when == 'away') await restore(t);
          expect(server.to(_list), hasLength(2));
          expect(server.to(_all), hasLength(1));
          expect(
            find.text(switch (answer) {
              'success' => _success,
              'refused' => _denial,
              _ => _unknown,
            }),
            findsOneWidget,
          );
          if (answer == 'refused' && when != 'away') {
            expect(Focus.of(t.element(_open)).hasFocus, isFalse);
          }
          await leave(t);
          await restore(t);
          expect(find.text(_success), findsNothing);
          expect(_text(_unknown), findsNothing);
          expect(
            _text(_denial),
            answer == 'refused' ? findsOneWidget : findsNothing,
          );
        },
      );
    }
  }
  for (final after in ['only', 'more', 'fail']) {
    testWidgets('Return to Settings with an uncertain result: $after', (
      t,
    ) async {
      await start(t);
      await submit(t);
      pending.complete(failed());
      await t.pumpAndSettle();
      await leave(t);
      alone();
      if (after == 'more') rows.add(signInRow(4, name: 'New pilot'));
      if (after == 'fail') unavailable();
      await restore(t);
      expect(_text(_old), findsNothing);
      expect(_text(_unknown), after == 'only' ? findsNothing : findsOneWidget);
      if (after == 'fail') {
        expect(_check, findsOneWidget);
        expect(_open, findsOneWidget);
        expect(_text(_failed), findsOneWidget);
        loaded();
        await _press(t, _check);
        expect(_text(_unknown), findsNothing);
        expect(_text(_failed), findsNothing);
      }
      if (after == 'more') expect(_text(_later), findsOneWidget);
      expect(server.to(_all), hasLength(1));
    });
  }
  for (final single in [true, false]) {
    for (final confirmed in [true, false]) {
      testWidgets(
        'Loading fails after an earlier sign-out: single $single, confirmed $confirmed',
        (t) async {
          await start(t);
          if (single) {
            server.routes[_one] = (_) =>
                confirmed ? json({'status': 'revoked'}) : failed();
            await _press(t, _text('Sign out').last);
          } else {
            await submit(t);
            if (confirmed) alone();
            pending.complete(confirmed ? success() : failed());
            await t.pumpAndSettle();
          }
          await leave(t);
          unavailable();
          await restore(t);
          expect(_text(_failed), findsOneWidget);
          expect(find.textContaining('Nothing was signed out'), findsNothing);
          expect(_open, findsOneWidget);
        },
      );
    }
  }
  for (final resultFirst in [false, true]) {
    testWidgets(
      'Uncertain result and an alt joins: result first $resultFirst',
      (t) async {
        final before = Completer<http.Response>();
        await start(t);
        await submit(t);
        server.routes[_list] = (_) => before.future;
        app.container.read(membershipEpochProvider.notifier).advance();
        await t.pumpAndSettle();
        expect(server.to(_list), hasLength(2));
        if (resultFirst) {
          pending.complete(failed());
          await t.pumpAndSettle();
        }
        before.complete(
          json(signIns([rows.first, signInRow(3, name: 'New pilot')])),
        );
        await t.pumpAndSettle();
        if (!resultFirst) {
          pending.complete(failed());
          await t.pumpAndSettle();
        }
        expect(_text(_unknown), findsOneWidget);
        expect(_text(_later), findsOneWidget);
        expect(_text(_old), findsNothing);
        expect(_check, findsOneWidget);
        expect(_open, findsNothing);
        alone();
        await _press(t, _check);
        expect(_check, findsNothing);
        expect(server.to(_all), hasLength(1));
      },
    );
  }
  testWidgets('Back while a single and a bulk sign-out are still pending', (
    t,
  ) async {
    final row = Completer<http.Response>();
    server.routes[_one] = (_) => row.future;
    await start(t);
    await _press(t, _text('Sign out').last);
    await submit(t);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(_dialog, findsNothing);
    expect(_text(_progress), findsOneWidget);
    expect(_text(_old), findsNothing);
    expect(server.to(_list), hasLength(1));
    row.complete(json({'status': 'absent'}));
    await t.pumpAndSettle();
    expect(find.text('That sign-in had already ended'), findsNothing);
    alone();
    pending.complete(success());
    await t.pumpAndSettle();
    expect(find.text(_success), findsOneWidget);
    expect(server.to(_list), hasLength(2));
  });
  testWidgets(
    'A successful write followed by leaving during reload is reported on return',
    (t) async {
      await start(t);
      await submit(t);
      final late = Completer<http.Response>();
      server.routes[_list] = (_) => late.future;
      pending.complete(success());
      await t.pumpAndSettle();
      expect(_dialog, findsNothing);
      expect(find.text(_success), findsNothing);
      await leave(t);
      late.complete(json(signIns(rows)));
      await t.pumpAndSettle();
      alone();
      await restore(t);
      expect(find.text(_success), findsOneWidget);
      expect(_text(_old), findsNothing);
      await leave(t);
      await restore(t);
      expect(find.text(_success), findsNothing);
    },
  );
  testWidgets('A pending question cannot bypass membership suspension', (
    t,
  ) async {
    await start(t);
    await _press(t, _open);
    final unlink = Completer<http.Response>();
    server.routes['/api/memberAccount/unlinkCharacter'] = (_) => unlink.future;
    final account = app.container.read(accountProvider.notifier);
    final review = await removalReview(server, account, '2112000002');
    final request = account.unlink(review, removePermissions: true);
    // The membership spinner never settles until the held RPC returns.
    await t.pump();
    await t.pump();
    expect(app.container.read(accountProvider), isA<AccountWorking>());
    expect(_dialog, findsNothing);
    expect(_text(_old), findsNothing);
    unlink.complete(
      json(
        MemberAccountMutation(status: MemberAccountStatus.unlinked).toJson(),
      ),
    );
    await request;
    await t.pumpAndSettle();
    expect(server.ended, isEmpty);
    expect(app.container.read(sessionsProvider), isA<SessionsReady>());
    expect(server.to(_all), isEmpty);
    expect(_open, findsOneWidget);
  });
  testWidgets(
    'Controls during unlink recovery: a dispatched result waits through a suspended membership read',
    (t) async {
      await start(t);
      await submit(t);
      final unlink = Completer<http.Response>();
      server.routes['/api/memberAccount/unlinkCharacter'] = (_) =>
          unlink.future;
      final account = app.container.read(accountProvider.notifier);
      final review = await removalReview(server, account, '2112000002');
      final request = account.unlink(review, removePermissions: true);
      // The membership spinner never settles until the held RPC returns.
      await t.pump();
      await t.pump();
      expect(app.container.read(accountProvider), isA<AccountWorking>());
      expect(_dialog, findsNothing);
      expect(_text(_old), findsNothing);
      pending.complete(success());
      await t.pump();
      expect(
        app.container.read(bulkSignOutProvider).outcome,
        BulkOutcome.committed,
      );
      expect(server.to(_list), hasLength(1));
      expect(find.text(_success), findsNothing);
      alone();
      unlink.complete(
        json(
          MemberAccountMutation(status: MemberAccountStatus.unlinked).toJson(),
        ),
      );
      await request;
      await t.pumpAndSettle();
      expect(server.ended, isEmpty);
      expect(app.container.read(sessionsProvider), isA<SessionsReady>());
      expect(server.to(_all), hasLength(1));
      expect(find.text(_success), findsOneWidget);
    },
  );
  testWidgets(
    'Refusal checks the same viewer and never replays automatically',
    (t) async {
      await start(t);
      await submit(t);
      final n = server.to('/auth/esi/viewer').length;
      pending.complete(http.Response('stale', 401));
      await t.pumpAndSettle();
      expect(server.to('/auth/esi/viewer'), hasLength(n + 1));
      expect(_in('Try again'), findsOneWidget);
      await _press(t, _cancel);
      expect(server.to(_all), hasLength(1));
      expect(_text(_old), findsOneWidget);
    },
  );
  testWidgets('Leave during sign-out', (t) async {
    final held = Completer<http.Response>();
    server.routes[_one] = (_) => held.future;
    await start(t);
    await _press(t, _text('Sign out').last);
    await submit(t);
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await t.pumpAndSettle();
    expect(_in('Signing out…'), findsOneWidget);
    await leave(t);
    held.complete(refused());
    await t.pumpAndSettle();
    await restore(t);
    expect(_text(_progress), findsOneWidget);
    expect(server.to(_list), hasLength(1));
    alone();
    pending.complete(success());
    await t.pumpAndSettle();
    expect(find.text(_success), findsOneWidget);
    expect(server.to(_list), hasLength(2));
    expect(server.to(_all), hasLength(1));
  });
  for (final path in ['/settings/account', '/settings/account#devices']) {
    testWidgets('Refusal after leaving the dialog: $path', (t) async {
      await start(t);
      await submit(t);
      await leave(t);
      pending.complete(refused());
      await t.pumpAndSettle();
      final hold = Completer<http.Response>();
      server.routes[_list] = (_) => hold.future;
      await go(t, path);
      expect(_text(_denial), findsOneWidget);
      _focus(t, _open);
      expect(_open.hitTestable(), findsOneWidget);
      hold.complete(failed());
      await t.pumpAndSettle();
      expect(_open, findsOneWidget);
      expect(_text('Try again'), findsOneWidget);
      await _press(t, _open);
      await _press(t, _cancel);
      expect(_text(_denial), findsOneWidget);
      await leave(t);
      unavailable();
      await go(t, path);
      expect(Focus.of(t.element(_open)).hasFocus, isFalse);
      expect(_text(_denial), findsOneWidget);
      await _press(t, _text(_dismiss));
      expect(_open, findsOneWidget);
      _focus(t, _text(_heading));
    });
  }
  for (final lost in [false, true]) {
    testWidgets('Confirm again before the returning list arrives: lost $lost', (
      t,
    ) async {
      await start(t);
      await submit(t);
      await leave(t);
      pending.complete(refused());
      await t.pumpAndSettle();

      final stale = Completer<http.Response>();
      server.routes[_list] = (_) => stale.future;
      await restore(t);
      expect(_text(_denial), findsOneWidget);
      expect(server.to(_list), hasLength(2));
      pending = Completer<http.Response>();
      await submit(t);
      pending.complete(lost ? failed() : refused());
      await t.pumpAndSettle();
      if (lost) {
        expect(_text(_unknown), findsOneWidget);
        _focus(t, _check);
      } else {
        expect(_in(_noList), findsOneWidget);
        await _press(t, _cancel);
        expect(_text(_denial), findsOneWidget);
      }
      stale.complete(json(signIns(rows)));
      await t.pumpAndSettle();
      expect(_text(_old), findsNothing);
      expect(_text(_failed), findsOneWidget);
      alone();
      await _press(t, lost ? _check : _text('Try again'));
      expect(_text(_unknown), findsNothing);
      expect(_text(_failed), findsNothing);
      expect(server.to(_list), hasLength(3));
      expect(server.to(_all), hasLength(2));
    });
  }
  testWidgets('A returning refusal hides but does not erase a lost reply', (
    t,
  ) async {
    unavailable();
    await start(t);
    await submit(t);
    pending.complete(failed());
    await t.pumpAndSettle();
    await _press(t, _check);
    pending = Completer<http.Response>();
    await submit(t);
    await leave(t);
    pending.complete(refused());
    await t.pumpAndSettle();
    await restore(t);
    expect(_text(_denial), findsOneWidget);
    expect(_check, findsNothing);
    expect(_open, findsOneWidget);
    await _press(t, _text(_dismiss));
    expect(_text(_denial), findsNothing);
    expect(_text(_unknown), findsOneWidget);
    expect(_text(_failed), findsOneWidget);
    expect(_check, findsOneWidget);
    expect(_open, findsOneWidget);
  });
}
