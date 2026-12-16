import 'dart:async';
import 'dart:convert';

import 'package:flutter/semantics.dart';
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
import 'support/native_installation.dart';

void main() {
  testWidgets(
    'Platform Back leaves help before cancelling, without popping the destination',
    (t) async {
      final b = Browser();
      await b.pump(t, phone: true);
      final destination = b.shell.router.routeInformationProvider.value.uri;
      await b.start();
      await b.press(help);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.text(waiting), findsOneWidget);
      expect(b.events, isNot(contains('native-cancel')));
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.text(waiting), findsNothing);
      expect(b.events.where((e) => e == 'native-cancel'), hasLength(1));
      expect(b.shell.router.routeInformationProvider.value.uri, destination);
    },
  );
  testWidgets(
    'Phone buttons cover at least 48 by 48 through both delivery choices',
    (t) async {
      final b = Browser()..opens = false;
      await b.pump(t, phone: true);
      t.view.physicalSize = const Size(390, 844);
      await t.pump();
      await b.start();
      expectPhoneTargets(t, [cancel, retry]);
      b.opens = true;
      await b.press(retry);
      expectPhoneTargets(t, [help, cancel, reopen]);
      await b.press(help);
      expectPhoneTargets(t, ['Back', 'Open EVE Online']);
      await b.press('Open EVE Online');
      expectPhoneTargets(t, [cancel, 'Open EVE Online', 'Finish sign-in']);
      await t.pump(const Duration(minutes: 5));
      await t.pumpAndSettle();
      expectPhoneTargets(t, ['Close', 'Get a new code']);
      await b.press('Close');
      await b.start();
      await t.pump(const Duration(minutes: 5));
      await t.pumpAndSettle();
      expectPhoneTargets(t, ['Close', retry]);
    },
  );
  testWidgets(
    'A previous desktop return cannot mark a fresh wait as reopened',
    (t) async {
      final b = Browser();
      await b.pump(t);
      await b.start();
      await b.answer(attempt: 'z' * 43);
      await t.pump();
      expect(find.text(waiting), findsOneWidget);
      expect(
        find.text('The page is open in your browser again.'),
        findsNothing,
      );
      expect(b.events, isNot(contains('complete')));
    },
  );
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
        expect(
          find.textContaining(
            'Your characters and permissions stay as they are.',
          ),
          findsOneWidget,
        );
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
  Future<void> key(WidgetTester t, LogicalKeyboardKey key) async {
    await t.sendKeyEvent(key);
    await t.pumpAndSettle();
  }

  bool focused(WidgetTester t, Finder control) =>
      Focus.of(t.element(control)).hasFocus;
  void announce(WidgetTester t) {
    final dispatcher = t.binding.platformDispatcher;
    dispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
      supportsAnnounce: true,
    );
    addTearDown(dispatcher.clearAccessibilityFeaturesTestValue);
    addTearDown(
      () => t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed),
    );
  }

  testWidgets('Keyboard and phone controls', (t) async {
    final b = Browser();
    await b.pump(t);
    final opener = find.text('Sign in with EVE Online');
    Focus.of(t.element(opener)).requestFocus();
    await t.pumpAndSettle();
    await key(t, LogicalKeyboardKey.enter);
    expect(focused(t, find.text(waiting)), isTrue);
    for (final text in [help, cancel, reopen]) {
      await key(t, LogicalKeyboardKey.tab);
      expect(focused(t, find.text(text)), isTrue, reason: text);
    }
    await b.press(help);
    await key(t, LogicalKeyboardKey.escape);
    expect(find.text(waiting), findsOneWidget);
    expect(b.starts, 1);
    await key(t, LogicalKeyboardKey.escape);
    expect(focused(t, opener), isTrue);
    expect(b.events.last, 'native-cancel');
  });
  testWidgets('Narrow actions stay stacked and reachable at double text size', (
    t,
  ) async {
    t.view.physicalSize = const Size(320, 530);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final dispatcher = t.binding.platformDispatcher;
    dispatcher.textScaleFactorTestValue = 2;
    addTearDown(dispatcher.clearTextScaleFactorTestValue);
    final b = Browser();
    await b.pump(t, phone: true);
    await t.ensureVisible(find.byKey(SignInKeys.button));
    await b.start();
    for (final (before, after) in [(help, cancel), (cancel, reopen)]) {
      expect(
        t.getBottomLeft(find.text(before)).dy,
        lessThan(t.getTopLeft(find.text(after)).dy),
      );
    }
    await b.press(help);
    await b.press('Open EVE Online');
    expect(
      t.getBottomLeft(find.text('Open EVE Online')).dy,
      lessThan(t.getTopLeft(find.text('Finish sign-in')).dy),
    );
    await key(t, LogicalKeyboardKey.escape);
    expect(find.byKey(SignInKeys.code), findsNothing);
  });
  testWidgets('A result arrives in the background', (t) async {
    announce(t);
    final b = Browser()..opens = false;
    await b.pump(t);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.takeAnnouncements();
    await b.start();
    expect(focused(t, find.text(retry)), isFalse);
    b.opens = true;
    await b.owner.retry();
    await t.pumpAndSettle();
    b.reply = (_) async => http.Response('{"status":"refused"}', 200);
    await b.answer();
    await t.pumpAndSettle();
    expect(t.takeAnnouncements(), isEmpty);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    final current = t.takeAnnouncements().single;
    expect(
      current.message,
      "Kaname couldn't finish signing you in. Nothing was saved.",
    );
    expect(current.assertiveness, Assertiveness.assertive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    expect(t.takeAnnouncements(), isEmpty);
  });
  testWidgets(
    'Checking ignores Escape and announces only if it lasts a second',
    (t) async {
      announce(t);
      final b = Browser();
      await b.pump(t);
      await b.start();
      final hold = Completer<http.Response>();
      b.reply = (r) =>
          r.url.path.endsWith('/complete') ? hold.future : b.app.auth(r);
      t.takeAnnouncements();
      final done = b.answer();
      await t.pump();
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await t.binding.handlePopRoute();
      await t.pump(const Duration(milliseconds: 999));
      expect(find.text('Checking your sign-in…'), findsOneWidget);
      final bar = find.byType(LinearProgressIndicator);
      expect(t.widget<LinearProgressIndicator>(bar).value, isNull);
      expect(
        find.ancestor(of: bar, matching: find.byType(ExcludeSemantics)),
        findsWidgets,
      );
      expect(t.takeAnnouncements(), isEmpty);
      await t.pump(const Duration(milliseconds: 1));
      await t.pump();
      final checking = t.takeAnnouncements().single;
      expect(checking.message, 'Checking your sign-in…');
      expect(checking.assertiveness, Assertiveness.polite);
      t.binding.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(
            supportsAnnounce: true,
            disableAnimations: true,
          );
      await t.pump();
      expect(find.byType(LinearProgressIndicator), findsNothing);
      // Drain the accessibility change. An active ticker would never settle.
      await t.pumpAndSettle();
      expect(b.events, isNot(contains('native-cancel')));
      hold.complete(await b.app.auth(b.requests.last));
      await done;
      await t.pumpAndSettle();
      expect(t.takeAnnouncements().map((e) => e.message), [
        'Signed in as Native',
      ]);
    },
  );
  testWidgets('A timeout does not take focus back from another focus scope', (
    t,
  ) async {
    final b = Browser();
    await b.pump(t);
    await b.start();
    final outside = FocusNode();
    final attachment = outside.attach(t.element(find.byType(Overlay).first));
    attachment.reparent(parent: FocusManager.instance.rootScope);
    outside.requestFocus();
    await t.pumpAndSettle();
    addTearDown(outside.dispose);
    expect(outside.hasPrimaryFocus, isTrue);
    await t.pump(const Duration(minutes: 5));
    await t.pumpAndSettle();
    expect(find.text('Nothing came back from EVE Online'), findsOneWidget);
    expect(outside.hasPrimaryFocus, isTrue);
    b.owner.cancel();
    await t.pumpAndSettle();
    expect(outside.hasPrimaryFocus, isTrue);
  });
  testWidgets('A short restore is silent and a longer one announces once', (
    t,
  ) async {
    announce(t);
    final app = await SavedApp.create(t);
    final keep = Completer<http.Response>();
    t.takeAnnouncements();
    await app.pump(t, (_) => keep.future);
    app.up();
    await t.pump();
    await t.pump(const Duration(milliseconds: 999));
    expect(t.takeAnnouncements(), isEmpty);
    await t.pump(const Duration(milliseconds: 1));
    await t.pump();
    expect(t.takeAnnouncements().single.message, 'Checking your sign-in…');
    keep.complete(app.viewer());
    await t.pumpAndSettle();
    expect(t.takeAnnouncements(), isEmpty);
  });
  testWidgets('An unsaved account gets one alert after returning', (t) async {
    announce(t);
    final b = Browser();
    await b.pump(t);
    await b.start();
    b.app.keys.locked = true;
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.takeAnnouncements();
    await b.answer();
    await t.pumpAndSettle();
    expect(t.takeAnnouncements(), isEmpty);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    final alert = t.takeAnnouncements().single;
    expect(alert.assertiveness, Assertiveness.assertive);
    expect(alert.message, contains('Native'));
    expect(alert.message, contains("can't save"));
  });
  testWidgets(
    'A reopened approval prioritizes confirmation above the external action',
    (t) async {
      final b = Browser();
      await b.pump(t);
      await b.start();
      await b.press(reopen);
      expect(
        t.getTopLeft(find.text('The page is open in your browser again.')).dy,
        lessThan(
          t.getTopLeft(find.text('Kaname will notice when you approve.')).dy,
        ),
      );
      expect(
        find.descendant(
          of: find.byKey(SignInKeys.openEve),
          matching: find.byIcon(Icons.open_in_new),
        ),
        findsOneWidget,
      );
      await b.press(cancel);
    },
  );
  testWidgets(
    'A refused sign-in explains the failure before offering another sign-in',
    (t) async {
      final b = Browser();
      await b.pump(t);
      b.reply = (_) async => http.Response('{"status":"refused"}', 200);
      await b.start();
      await b.answer();
      await t.pumpAndSettle();
      final failure = find.textContaining("couldn't finish signing you in");
      expect(
        t.getTopLeft(failure).dy,
        lessThan(t.getTopLeft(find.byKey(SignInKeys.button)).dy),
      );
      expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);
    },
  );
  testWidgets(
    'Browser launch failure shows a warning instead of ordinary instructions',
    (t) async {
      final b = Browser()..opens = false;
      await b.pump(t);
      await b.start();
      expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);
      expect(find.text(help), findsNothing);
      await b.press(cancel);
    },
  );
  testWidgets('Code fallback stays readable on the dark panel', (t) async {
    t.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
    final b = Browser();
    await b.pump(t);
    await b.start();
    final label = t.element(find.text(help));
    final ink = DefaultTextStyle.of(label).style.color!;
    final panel = t
        .widget<Material>(
          find
              .ancestor(of: find.text(waiting), matching: find.byType(Material))
              .first,
        )
        .color!;
    final contrast =
        (ink.computeLuminance() + .05) / (panel.computeLuminance() + .05);
    expect(contrast, greaterThanOrEqualTo(4.5));
    await b.press(cancel);
  });
}
