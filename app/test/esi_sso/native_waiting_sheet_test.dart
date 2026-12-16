import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kaname_app/esi_sso/data/native_installation.dart';
import 'package:kaname_app/esi_sso/data/native_records.dart';
import 'package:kaname_app/esi_sso/logic/account.dart';
import 'package:kaname_app/esi_sso/ui/sign_in_keys.dart';
import 'package:kaname_app/server/logic/server_status.dart';
import 'package:material_ui/material_ui.dart';

import 'support/native_browser.dart';

void main() {
  testWidgets('Start and reopen', (t) async {
    final b = Browser();
    await b.pump(t);
    await t.tap(find.byKey(SignInKeys.button));
    await b.start();
    expect(find.text(waiting), findsOneWidget);
    expect(find.byKey(SignInKeys.code), findsNothing);
    expect(jsonDecode(b.requests.last.body), containsPair('port', 45321));
    await b.press(reopen);
    expect(b.launches, [b.launches.first, b.launches.first]);
    expect(b.starts, 1);
    expect(
      find.text('The page is open in your browser again.'),
      findsOneWidget,
    );
    await Future.wait([b.answer(), b.answer()]);
    await t.pumpAndSettle();
    expect(b.events.where((e) => e == 'complete'), hasLength(1));
    expect(find.text(waiting), findsNothing);
  });
  for (final action in NativeAction.values) {
    testWidgets('A new client reaches an older server: ${action.name}', (
      t,
    ) async {
      final b = Browser()..support = 404;
      await b.pump(t, saved: action != NativeAction.signIn);
      if (action == NativeAction.signIn) {
        await b.start();
        await b.start();
        expect(b.events.where((e) => e == 'native-return'), hasLength(2));
        expect(
          find.textContaining("can't sign you in from this app yet"),
          findsOneWidget,
        );
        expect(find.text('Change'), findsOneWidget);
      } else {
        await b.owner.start(
          action,
          name: 'Native',
          target: action == NativeAction.link
              ? null
              : (characterId: '31', revision: '1'),
        );
        await t.pumpAndSettle();
        expect(find.textContaining('needs an update'), findsOneWidget);
        expect(find.text('Close'), findsOneWidget);
        await t.sendKeyEvent(LogicalKeyboardKey.escape);
        await t.pumpAndSettle();
        expect(find.textContaining('needs an update'), findsNothing);
      }
      expect(b.launches, isEmpty);
      expect(b.starts, 0);
      expect(find.byKey(SignInKeys.code), findsNothing);
    });
  }
  for (final status in [0, 429, 503, 200]) {
    testWidgets('Start fails: $status including a missing echo', (t) async {
      final b = Browser()
        ..support = status
        ..echo = false;
      await b.pump(t);
      await b.start();
      expect(b.launches, isEmpty);
      expect(find.text(waiting), findsNothing);
      expect(
        find.textContaining(switch (status) {
          429 => 'busy right now',
          200 => 'needs an update',
          _ => "can't be reached to sign in",
        }),
        findsOneWidget,
      );
      expect(
        t.widget<FilledButton>(find.byKey(SignInKeys.button)).enabled,
        isTrue,
      );
    });
  }
  testWidgets('Browser launch fails', (t) async {
    final b = Browser()..opens = false;
    await b.pump(t);
    await b.start();
    expect(find.textContaining('default browser'), findsOneWidget);
    b.opens = true;
    await b.press(retry);
    expect(b.launches, [b.launches.first, b.launches.first]);
    expect(b.starts, 1);
    await b.press(cancel);
    expect(b.armed, isNull);
  });
  testWidgets('A return wins over a late failure to launch', (t) async {
    final b = Browser()..launchReply = Completer();
    await b.pump(t);
    await b.start();
    await b.answer();
    b.launchReply!.complete(false);
    await t.pumpAndSettle();
    expect(find.textContaining('default browser'), findsNothing);
    expect(
      b.shell.container.read(accountProvider).connected?.pilot.name,
      'Native',
    );
  });
  testWidgets('Cancel or replace the attempt', (t) async {
    final b = Browser()..release = Completer();
    await b.pump(t);
    await b.start();
    final old = b.id;
    await b.press(cancel);
    expect(b.armed, isNull);
    expect(find.text(waiting), findsNothing);
    await b.start();
    expect(b.starts, 1);
    b.release!.complete();
    await t.pumpAndSettle();
    expect(b.starts, 2);
    await b.answer(attempt: old);
    expect(b.events, isNot(contains('complete')));
    expect(b.armed, b.id);
    await b.press(cancel);
  });
  testWidgets(
    'Cancel during begin releases a late reservation without launching',
    (t) async {
      final b = Browser()..begin = Completer();
      await b.pump(t);
      await b.start();
      expect(b.starts, 1);
      b.owner.cancel();
      b.begin!.complete();
      await t.pumpAndSettle();
      expect(b.events, ['native-return', 'begin', 'native-cancel']);
      expect(b.launches, isEmpty);
    },
  );
  testWidgets('No answer arrives', (t) async {
    final b = Browser();
    await b.pump(t);
    await b.start();
    await t.pump(const Duration(minutes: 4));
    await b.press(reopen);
    await t.pump(const Duration(minutes: 1));
    await t.pumpAndSettle();
    expect(find.text('Nothing came back from EVE Online'), findsOneWidget);
    await b.answer();
    expect(b.events, isNot(contains('complete')));
    await b.press(retry);
    expect(b.starts, 2);
    await b.press(cancel);
  });
  testWidgets('A computer cannot listen', (t) async {
    final b = Browser()..blocked = true;
    await b.pump(t);
    await b.start();
    expect(b.starts, 0);
    expect(b.launches, isEmpty);
    expect(find.text('Use a code instead'), findsOneWidget);
    await b.press(cancel);
    await b.start();
    b.blocked = false;
    await b.press(retry);
    expect(b.armed, b.id);
    await b.press(cancel);
  });
  testWidgets('Cancel during storage prevents launch and republication', (
    t,
  ) async {
    final b = Browser();
    await b.pump(t, phone: true);
    final hold = Completer<void>();
    final entered = Completer<void>();
    b.app.keys.beforeWrite = () async {
      entered.complete();
      await hold.future;
    };
    await b.start();
    await entered.future;
    b.owner.cancel();
    hold.complete();
    await t.pumpAndSettle();
    expect(b.events.last, 'native-cancel');
    expect(b.launches, isEmpty);
    expect(b.app.store.slot(SessionSlot.attempt).state, SlotState.empty);
  });
  testWidgets(
    'A server changes during a check: obsolete begin cannot reach replacement',
    (t) async {
      final b = Browser()..begin = Completer();
      await b.pump(t);
      await b.start();
      final server = b.shell.container.read(serverTargetProvider.notifier);
      await server.change('https://replacement.test/other/');
      await server.change(b.app.base.toString());
      b.begin!.complete();
      await t.pump();
      b.app.up();
      await t.pumpAndSettle();
      expect(b.launches, isEmpty);
      expect(b.events.last, 'native-cancel');
      expect(
        b.requests.last.url,
        b.app.base.resolve('/auth/esi/native-cancel'),
      );
    },
  );
  testWidgets('The first answer wins while the pilot considers a code', (
    t,
  ) async {
    final b = Browser();
    await b.pump(t);
    await b.start();
    await b.press(help);
    await b.press('Back');
    expect(b.events.last, 'begin');
    await b.press(help);
    await b.answer();
    await t.pumpAndSettle();
    expect(b.starts, 1);
    expect(b.events, isNot(contains('native-cancel')));
    expect(b.events, contains('complete'));
  });
  testWidgets('Start a code attempt', (t) async {
    final b = Browser()..release = Completer();
    await b.pump(t);
    await b.start();
    final id = b.id;
    await b.press(help);
    await b.press('Open EVE Online');
    expect(b.events.last, 'native-cancel');
    expect(b.starts, 1);
    await b.answer(attempt: id);
    b.release!.completeError(http.ClientException('offline'));
    await t.pumpAndSettle();
    expect(b.starts, 2);
    expect(b.launches.first, isNot(b.launches.last));
    expect(
      t.widget<TextField>(find.byKey(SignInKeys.code)).obscureText,
      isTrue,
    );
    await b.press('Open EVE Online');
    expect(b.launches.last, b.launches[1]);
    await t.enterText(find.byKey(SignInKeys.code), '  pasted  ');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pumpAndSettle();
    final request = b.requests.singleWhere(
      (r) => r.url.path.endsWith('/complete'),
    );
    expect(jsonDecode(request.body), containsPair('attemptId', b.id));
    expect(jsonDecode(request.body), containsPair('code', 'pasted'));
  });
  testWidgets('Correct a code', (t) async {
    final b = Browser()..blocked = true;
    await b.pump(t);
    await b.start();
    await b.press('Use a code instead');
    await b.press('Finish sign-in');
    expect(b.events, isNot(contains('complete')));
    expect(find.text('Enter the code from your browser.'), findsOneWidget);
    b.reply = (_) async => http.Response('{"status":"invalidCode"}', 400);
    await t.enterText(find.byKey(SignInKeys.code), 'wrong');
    await b.press('Finish sign-in');
    expect(find.textContaining("That code doesn't match"), findsOneWidget);
    final field = t.widget<TextField>(find.byKey(SignInKeys.code));
    expect(field.focusNode!.hasFocus, isTrue);
    expect(field.controller!.selection.textInside('wrong'), 'wrong');
    expect(b.starts, 1);
    await b.press(cancel);
  });
  for (final clock in [true, false]) {
    testWidgets('A code no longer works: expiry=$clock', (t) async {
      final b = Browser()..blocked = true;
      await b.pump(t);
      await b.start();
      await b.press('Use a code instead');
      if (clock) {
        await t.pump(const Duration(minutes: 5));
        await t.pumpAndSettle();
      } else {
        b.reply = (_) async => http.Response('{"status":"ended"}', 400);
        await t.enterText(find.byKey(SignInKeys.code), 'spent');
        await b.press('Finish sign-in');
      }
      expect(find.text('This code no longer works'), findsOneWidget);
      expect(find.byKey(SignInKeys.code), findsNothing);
      await b.press('Get a new code');
      expect(b.starts, 2);
      expect(find.byKey(SignInKeys.code), findsOneWidget);
      await b.press(cancel);
    });
  }
}
