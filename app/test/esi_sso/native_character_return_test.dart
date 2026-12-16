import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kaname_app/esi_sso/data/character_access.dart';
import 'package:kaname_app/esi_sso/data/connected_account.dart';
import 'package:kaname_app/esi_sso/data/native_records.dart';
import 'package:kaname_app/esi_sso/logic/account.dart';
import 'package:kaname_app/esi_sso/logic/account_actions.dart';
import 'package:kaname_app/esi_sso/logic/character_access.dart';
import 'package:kaname_app/esi_sso/ui/permission_sheet.dart';
import 'package:kaname_app/esi_sso/ui/sign_in_keys.dart';
import 'package:material_ui/material_ui.dart';

import 'support/native_browser.dart';
import 'support/ordered_account.dart';
import 'support/returning_computer.dart';

http.Response _json(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status);

final class _Actions {
  final b = Browser();
  final computer = ReturningComputer();
  String outcome = 'authorized';
  String revision = '8';
  bool failRead = false;
  bool signedOut = false;
  bool granted = false;
  bool returned = false;
  Completer<void>? hold;
  CharacterAccessNotifier get owner =>
      b.shell.container.read(characterAccessProvider.notifier);
  CharacterAccessState get view =>
      b.shell.container.read(characterAccessProvider);
  Future<void> start(
    WidgetTester t,
    NativeAction action, {
    bool typed = false,
    bool local = false,
  }) async {
    b.reply = reply;
    await b.pump(t, saved: true, desktop: local ? computer : null);
    if (action == NativeAction.link) {
      await b.owner.start(action);
    } else {
      await owner.open('32');
      if (local) {
        returned = true;
        await owner.giveBack();
        expect(view.returned, isTrue);
      }
      await owner.allowNative(renewal: action == NativeAction.renew);
    }
    await t.pumpAndSettle();
    if (typed) {
      await b.press(help);
      await b.press('Open EVE Online');
    }
  }

  Future<http.Response> reply(http.Request request) async {
    switch (request.url.pathSegments.last) {
      case 'viewer':
        return signedOut
            ? _json({'status': 'signInRequired'}, 401)
            : b.app.viewer(overrides: {'accountVersion': 1});
      case 'character-move':
        computer.returned = true;
        return _json({'status': 'released'});
      case 'character-access':
        if (failRead) return _json({}, 503);
        final local = returned && !computer.returned;
        return _json({
          'characterId': '32',
          'characterName': 'Alt',
          'blocked': false,
          'phase': local
              ? 'deviceReserved'
              : granted
              ? 'serverHeld'
              : 'serverReserved',
          'generation': '2',
          'revision': revision,
          'permission': granted ? 'saved' : 'none',
          'policy': 'optional',
          'canAllow': !local,
          'canMove': granted,
          'canRead': granted,
          'canRemove': granted,
        });
      case 'complete':
        await hold?.future;
        if (signedOut) return _json({'status': 'signInRequired'}, 401);
        if (outcome == 'lost') throw http.ClientException('lost');
        if (outcome == 'authorized') granted = true;
        return _json({
          'status': outcome,
          if (outcome == 'added' || outcome == 'alreadyLinked')
            'characterId': '32',
          if (outcome == 'added' ||
              outcome == 'alreadyLinked' ||
              outcome == 'ownershipChanged' &&
                  jsonDecode(request.body)['link'] == true ||
              outcome == 'onAnotherAccount')
            'characterName': 'Alt',
          if (outcome == 'added') ...{
            'undoProof': 'u' * 43,
            'expiresAt': '2030-01-02T00:00:00Z',
          },
          if (outcome == 'wrongCharacter') 'characterName': 'Known',
        });
      default:
        return _json({}, 503);
    }
  }

  Future<void> finish(WidgetTester t, bool typed) async {
    if (typed) {
      await t.enterText(find.byKey(SignInKeys.code), 'c' * 22);
      await b.press('Finish sign-in');
    } else {
      await b.answer();
      await t.pumpAndSettle();
    }
  }
}

void main() {
  for (final action in [
    NativeAction.link,
    NativeAction.permission,
    NativeAction.renew,
  ]) {
    for (final busy in [true, false]) {
      testWidgets('Start fails on an open page: $action busy=$busy', (t) async {
        final a = _Actions();
        a.b.support = busy ? 429 : 0;
        await a.start(t, action);
        expect(
          find.textContaining(
            busy ? 'busy right now' : "can't be reached to start",
          ),
          findsOneWidget,
        );
        expect(a.b.launches, isEmpty);
        await a.b.press('Dismiss');
        expect(
          find.textContaining(
            busy ? 'busy right now' : "can't be reached to start",
          ),
          findsNothing,
        );
      });
    }
  }
  for (final (status, words, page) in [
    ('cancelled', 'Cancelled. Nothing changed.', 'Sign-in cancelled.'),
    (
      'unavailable',
      "EVE Online isn't answering. Try again when it's back.",
      "EVE Online's sign-in isn't answering.",
    ),
    (
      'busy',
      'Kaname is busy right now. Try again in a moment.',
      "EVE Online's sign-in isn't answering.",
    ),
    (
      'refused',
      "Kaname couldn't finish. Nothing was saved.",
      "Kaname couldn't finish signing you in.",
    ),
  ]) {
    testWidgets('Add reports $status on the originating page and desktop tab', (
      t,
    ) async {
      final a = _Actions()..outcome = status;
      await a.start(t, NativeAction.link);
      final result = await a.b.answer();
      await t.pumpAndSettle();
      expect(find.bySemanticsLabel(words), findsOneWidget);
      expect(result.html, contains(page));
      expect(a.b.shell.container.read(accountProvider).connected, isNotNull);
      await a.b.press('Dismiss');
      expect(find.bySemanticsLabel(words), findsNothing);
    });
  }
  for (final typed in [false, true]) {
    for (final result in [
      'added',
      'alreadyLinked',
      'ownershipChanged',
      'onAnotherAccount',
    ]) {
      testWidgets('Confirm a character action: Add $result code=$typed', (
        t,
      ) async {
        final a = _Actions()..outcome = result;
        await a.start(t, NativeAction.link, typed: typed);
        await a.finish(t, typed);
        final addition = (a.b.shell.container.read(
          accountMessagesProvider,
        ) as LinkMessage).outcome;
        expect(addition, switch (result) {
          'added' => isA<AddedCharacter>(),
          'alreadyLinked' => isA<RepeatAddition>(),
          _ => isA<RefusedAddition>(),
        });
        expect(
          find.text('Undo'),
          result == 'added' ? findsOneWidget : findsNothing,
        );
        final complete = a.b.requests.singleWhere(
          (r) => r.url.path.endsWith('/complete'),
        );
        expect(jsonDecode(complete.body), containsPair('link', true));
        expect(complete.headers['authorization'], 'Bearer ${a.b.app.token}');
        if (result == 'added') expect(find.text('Alt added'), findsOneWidget);
      });
    }
    for (final action in [NativeAction.renew, NativeAction.permission]) {
      testWidgets('Confirm a character action: ${action.name} code=$typed', (
        t,
      ) async {
        final a = _Actions();
        await a.start(t, action, typed: typed);
        final args = jsonDecode(a.b.requests.last.body) as Map<String, Object?>;
        expect(args['characterId'], '32');
        expect(args['revision'], '8');
        await a.finish(t, typed);
        expect(a.view.result, AccessResult.granted);
        expect(find.text("Kaname may now read Alt's skills"), findsOneWidget);
        expect(find.byKey(SignInKeys.noticeDismiss), findsNothing);
        await t.pump(const Duration(seconds: 3));
        expect(find.text("Kaname may now read Alt's skills"), findsNothing);
        expect(a.b.events.where((e) => e == 'complete'), hasLength(1));
      });
    }
    testWidgets(
      'Move back under a different signer: fresh approval code=$typed',
      (t) async {
        final a = _Actions()
          ..returned = true
          ..outcome = 'missingSkills';
        await a.start(t, NativeAction.permission, typed: typed, local: true);
        await a.finish(t, typed);
        expect(
          a.b.events,
          containsAllInOrder(['character-move', 'character-allow', 'complete']),
        );
        expect(a.b.events.where((e) => e == 'character-move'), hasLength(1));
        expect(a.view.returned, isTrue);
        expect(a.view.result, AccessResult.missingSkills);
        expect(a.granted, isFalse);
      },
    );
  }
  for (final (status, result) in [
    ('wrongCharacter', AccessResult.wrongCharacter),
    ('missingSkills', AccessResult.missingSkills),
    ('cancelled', AccessResult.cancelled),
    ('ownershipChanged', AccessResult.transferred),
  ]) {
    testWidgets('A character action cannot finish: $status', (t) async {
      final a = _Actions()..outcome = status;
      await a.start(t, NativeAction.permission);
      final page = await a.b.answer();
      await t.pumpAndSettle();
      expect(a.view.result, result);
      expect(
        a.view.approvedName,
        status == 'wrongCharacter' ? 'Known' : isNull,
      );
      expect(page.html, isNot(contains('Known')));
      expect(a.granted, isFalse);
    });
  }
  for (final action in [NativeAction.link, NativeAction.permission]) {
    testWidgets(
      'A character action cannot finish: ${action.name} session lost before admission',
      (t) async {
        final a = _Actions();
        await a.start(t, action);
        a.signedOut = true;
        await a.finish(t, false);
        expect(a.b.shell.container.read(accountProvider).connected, isNull);
        expect(
          find.textContaining(
            action == NativeAction.link
                ? "The character wasn't added."
                : "The permission wasn't granted.",
          ),
          findsOneWidget,
        );
      },
    );
  }
  for (final change in ['actor', 'membership', 'revision']) {
    testWidgets(
      'A character action cannot finish: $change changes while waiting',
      (t) async {
        final a = _Actions();
        await a.start(t, NativeAction.permission);
        final c = a.b.shell.container;
        if (change == 'actor') {
          c
              .read(accountProvider.notifier)
              .rejectConnected(c.read(accountProvider).connected!);
        }
        if (change == 'membership') {
          c.read(membershipEpochProvider.notifier).advance();
        }
        if (change == 'revision') {
          a.revision = '9';
          await a.owner.refresh();
        }
        await a.b.answer();
        await t.pumpAndSettle();
        expect(a.b.events, isNot(contains('complete')));
      },
    );
  }
  for (final fail in [true, false]) {
    testWidgets('A character write might have committed: refresh fails=$fail', (
      t,
    ) async {
      final a = _Actions()..outcome = 'lost';
      await a.start(t, NativeAction.permission);
      a.failRead = fail;
      await a.finish(t, false);
      await a.b.answer();
      await t.pumpAndSettle();
      expect(a.b.events.where((e) => e == 'complete'), hasLength(1));
      expect(a.b.events.where((e) => e == 'character-access'), hasLength(2));
      expect(
        a.view.result,
        fail ? AccessResult.unknown : AccessResult.reloaded,
      );
      expect(
        find.textContaining('Your account has been reloaded.'),
        fail ? findsNothing : findsOneWidget,
      );
    });
  }
  testWidgets(
    'A character write might have committed: Add invalidates membership without another link',
    (t) async {
      final a = _Actions()..outcome = 'lost';
      await a.start(t, NativeAction.link);
      final before = a.b.shell.container.read(membershipEpochProvider);
      await a.finish(t, false);
      await a.b.answer();
      await t.pumpAndSettle();
      expect(a.b.events.where((e) => e == 'complete'), hasLength(1));
      expect(a.b.shell.container.read(membershipEpochProvider), before + 1);
      expect(
        a.b.shell.container.read(accountMessagesProvider),
        isA<LostLink>(),
      );
      expect(find.text('Undo'), findsNothing);
    },
  );
  for (final change in ['membership', 'target', 'actor']) {
    testWidgets(
      'A delayed disclosure never names a character after $change changes',
      (t) async {
        final a = _Actions()
          ..outcome = 'wrongCharacter'
          ..hold = Completer();
        await a.start(t, NativeAction.permission);
        final pending = a.b.answer();
        await t.pump();
        expect(a.b.events.last, 'complete');
        final c = a.b.shell.container;
        if (change == 'membership') {
          c.read(membershipEpochProvider.notifier).advance();
        }
        if (change == 'target') {
          a.revision = '9';
          await a.owner.refresh();
        }
        if (change == 'actor') {
          c
              .read(accountProvider.notifier)
              .rejectConnected(c.read(accountProvider).connected!);
        }
        a.hold!.complete();
        final page = await pending;
        await t.pumpAndSettle();
        expect(a.view.approvedName, isNull);
        expect(page.html, isNot(contains('Known')));
        expect(find.textContaining('Known'), findsNothing);
      },
    );
  }
  testWidgets(
    'After a successful Add reload, Close has focus and there is no second write',
    (t) async {
      await http.runWithClient(
        () async {
          final a = _Actions()..outcome = 'lost';
          await a.start(t, NativeAction.link);
          await a.finish(t, false);
          expect(
            find.bySemanticsLabel(
              "Kaname couldn't confirm the change. Your account has been reloaded.",
            ),
            findsOneWidget,
          );
          expect(Focus.of(t.element(find.text('Close'))).hasFocus, isTrue);
          await t.sendKeyEvent(LogicalKeyboardKey.escape);
          await t.pumpAndSettle();
          expect(find.textContaining('confirm the change'), findsNothing);
          expect(a.b.events.where((e) => e == 'complete'), hasLength(1));
        },
        () => MockClient(
          (request) async => request.url.path == orderedPath
              ? _json(
                  accountBatch(
                    1,
                    total: 1,
                    card: (_) => accountCard(31, name: 'Native'),
                  ).toJson(),
                )
              : _json({}, 404),
        ),
      );
    },
  );
  testWidgets(
    'A wrong grant returns focus to retry for the selected character',
    (t) async {
      final a = _Actions()..outcome = 'wrongCharacter';
      final b = a.b..reply = a.reply;
      await b.pump(t, saved: true);
      t.view.physicalSize = const Size(390, 844);
      await a.owner.open('32');
      await t.pumpAndSettle();
      unawaited(
        showPermissionSheet(
          t.element(find.byType(Scaffold).first),
          PermissionAction.allow,
        ),
      );
      await t.pumpAndSettle();
      await b.press('Allow on EVE Online');
      expect(find.text('A').hitTestable(), findsOneWidget);
      await a.finish(t, false);
      expect(
        Focus.of(t.element(find.text('Try again as Alt'))).hasFocus,
        isTrue,
      );
      expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);
      expect(find.widgetWithText(OutlinedButton, 'Not now'), findsOneWidget);
      expectPhoneTargets(t, ['Not now', 'Try again as Alt']);
      expect(
        find.bySemanticsLabel(
          RegExp(
            r"That wasn't Alt\. You approved as .* on EVE Online\. Nothing changed\.",
          ),
        ),
        findsOneWidget,
      );
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await t.pumpAndSettle();
      expect(b.starts, 1);
    },
  );
}
