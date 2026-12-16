import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kaname_app/esi_sso/data/native_installation.dart';
import 'package:kaname_app/esi_sso/data/native_records.dart';
import 'package:kaname_app/esi_sso/data/phone_return.dart';
import 'package:kaname_app/esi_sso/logic/account.dart';
import 'package:kaname_app/esi_sso/ui/sign_in_keys.dart';
import 'package:kaname_app/server/data/server_address.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

import 'support/native_browser.dart' show Browser;
import 'support/native_installation.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = binding.defaultBinaryMessenger;
  const channel = MethodChannel('io.github.sh1ny.kaname/return');
  const prefix = 'io.github.sh1ny.kaname://signin/return?';
  final id = 'a' * 43;
  final code = 'b' * 22;
  final link = '${prefix}attempt=$id&code=$code';
  final navigation = <MethodCall>[];
  late PhoneReturnInbox inbox;
  late List<String> delivered;
  setUp(() {
    navigation.clear();
    delivered = [];
    messenger.setMockMethodCallHandler(SystemChannels.navigation, (call) async {
      navigation.add(call);
      return null;
    });
    messenger.setMockMethodCallHandler(SystemChannels.restoration, (
      call,
    ) async {
      navigation.add(call);
      return null;
    });
    inbox = PhoneReturnInbox((answer) {
      delivered.add('${answer.id}:${answer.code}');
      expect(answer.toString(), isNot(contains(code)));
    });
  });
  tearDown(() {
    inbox.close();
    messenger.setMockMethodCallHandler(channel, null);
    messenger.setMockMethodCallHandler(SystemChannels.navigation, null);
    messenger.setMockMethodCallHandler(SystemChannels.restoration, null);
    for (final call in navigation) {
      expect(
        call.method,
        anyOf('selectMultiEntryHistory', 'routeInformationUpdated'),
      );
      if (call.method == 'routeInformationUpdated') {
        expect(call.arguments, containsPair('uri', '/settings/appearance'));
        expect('${call.arguments}', isNot(contains('kaname://')));
        expect('${call.arguments}', isNot(contains(code)));
        expect('${call.arguments}', isNot(contains(id)));
      }
    }
  });
  Future<void> warm() => messenger.handlePlatformMessage(
    channel.name,
    channel.codec.encodeMethodCall(const MethodCall('available')),
    null,
  );
  test('Only literal app links reach the owner', () async {
    for (final variant in [
      link.replaceFirst('kaname', 'other'),
      link.replaceFirst('signin', 'signIn'),
      link.replaceFirst('signin', 'who@signin'),
      link.replaceFirst('signin', 'signin:80'),
      link.replaceFirst('return?', 'return/?'),
      link.replaceFirst('return?', 'ret%75rn?'),
      link.replaceFirst('attempt=', '%61ttempt='),
      link.replaceFirst('attempt=', 'status=ok&attempt='),
      '$link#',
      '$link&code=$code',
      '$link\n',
      '$link${'x' * 256}',
      link.replaceFirst('a' * 43, 'a' * 42),
      link.replaceFirst(code, 'é' * 22),
      '${prefix}code=$code&attempt=$id',
    ]) {
      expect(parsePhoneReturn(variant), isNull, reason: variant);
    }
    final answer = parsePhoneReturn(link)!;
    expect(answer.id, id);
    expect(answer.code, code);
  });
  test('Initial launch and concurrent warm notification drain once without losing the next answer', () async {
    final entered = Completer<void>();
    final cold = Completer<List<String>>();
    var calls = 0;
    messenger.setMockMethodCallHandler(channel, (request) async {
      expect(request.arguments, isNull);
      expect(request.method, 'drain');
      if (calls++ == 0) {
        entered.complete();
        return cold.future;
      }
      return [link.replaceFirst(id, 'c' * 43)];
    });
    final ready = inbox.start();
    await entered.future;
    await warm();
    await warm();
    expect(delivered, isEmpty);
    cold.complete([link, link]);
    await ready;
    expect(calls, 2);
    expect(delivered, ['$id:$code', '${'c' * 43}:$code']);
  });
  test(
    'A warm batch is bounded and ignores duplicate and oversized launches',
    () async {
      var batch = <Object?>[];
      messenger.setMockMethodCallHandler(channel, (_) async => batch);
      await inbox.start();
      batch = [
        'x' * 257,
        42,
        link,
        link,
        for (final c in ['c', 'd', 'e', 'f']) link.replaceFirst(id, c * 43),
      ];
      await warm();
      expect(delivered, [
        for (final c in ['a', 'c', 'd', 'e']) '${c * 43}:$code',
      ]);
      inbox.close();
      await warm();
      expect(delivered.length, 4);
    },
  );
  group('Fresh phone process', () {
    final start = DateTime.utc(2026, 1, 1);
    late DateTime now;
    late List<String> launches;
    late SavedApp app;
    late WidgetTester t;
    late List<http.Request> calls;
    Future<http.Response> Function(http.Request)? reply;
    Future<http.Response> send(http.Request r) {
      calls.add(r);
      return (reply ?? app.auth)(r);
    }

    Future<void> put({
      NativeAction action = NativeAction.signIn,
      String? attemptId,
      bool typed = false,
      String? generation,
    }) async {
      final saved = await app.store.save(
        app.store.slot(SessionSlot.attempt),
        SavedApproval(
          app.base,
          id: attemptId ?? id,
          proof: 'p' * 43,
          launch: Uri.parse('https://login.eveonline.com/authorize'),
          action: action,
          typed: typed,
          started: start,
          deadline: start.add(const Duration(minutes: 5)),
          destination: '/settings/appearance',
          sessionGeneration: generation,
          character:
              action == NativeAction.permission || action == NativeAction.renew
              ? '32'
              : null,
          revision:
              action == NativeAction.permission || action == NativeAction.renew
              ? '8'
              : null,
        ),
      );
      expect(saved?.state, SlotState.eligible);
    }

    Future<void> create(WidgetTester tester, {bool saved = false}) async {
      t = tester;
      now = start;
      calls = [];
      reply = null;
      launches = [];
      app = await SavedApp.create(t, saved: saved);
      messenger.setMockMethodCallHandler(channel, (_) async {
        final result = launches;
        launches = [];
        return result;
      });
    }

    Future<void> cold({bool answer = true, Uri? base}) async {
      await app.restart(t);
      if (answer) launches.add(link);
      await app.pump(
        t,
        send,
        phone: true,
        target: ConfiguredServer(base ?? app.base),
        clock: () => now,
        location: '/settings',
        launch: (_) async => true,
      );
      app.up();
      await t.pumpAndSettle();
    }

    Iterable<http.Request> completions() =>
        calls.where((r) => r.url.path.endsWith('/complete'));
    for (final mode in ['locked', 'blocked', 'expired']) {
      testWidgets('An interrupted phone return waits for storage: $mode', (
        tester,
      ) async {
        await create(tester);
        await put();
        final journal = sqlite3.open(
          p.join(app.directory.path, 'connected.sqlite'),
        );
        addTearDown(journal.close);
        final original = app.store.slot(SessionSlot.session);
        if (mode == 'blocked') {
          journal.execute("UPDATE installation SET session_generation='x'");
        } else {
          app.keys.locked = true;
        }
        await cold();
        expect(completions(), isEmpty);
        expect(find.textContaining("can't finish here"), findsNothing);
        if (mode == 'blocked') {
          journal.execute('UPDATE installation SET session_generation=?', [
            original.generation,
          ]);
        } else {
          app.keys.locked = false;
        }
        if (mode == 'expired') now = start.add(const Duration(minutes: 5));
        await t.tap(find.byKey(SignInKeys.tryAgain));
        await t.pumpAndSettle();
        if (mode == 'expired') {
          expect(completions(), isEmpty);
          expect(
            find.textContaining('This sign-in ended before it finished.'),
            findsOneWidget,
          );
        } else {
          expect(completions(), hasLength(1));
          expect(
            jsonDecode(completions().single.body),
            containsPair('proof', 'p' * 43),
          );
          expect(find.text('Signed in as Native'), findsOneWidget);
        }
      });
    }
    testWidgets('A fresh sign-in while locked accepts only its own return', (
      tester,
    ) async {
      await create(tester);
      final earlier = 'z' * 43;
      await put(attemptId: earlier);
      app.keys.locked = true;
      final b = Browser()..app = app;
      final h = await app.pump(
        t,
        b.send,
        phone: true,
        clock: () => now,
        launch: b.open,
      );
      app.up();
      await t.pumpAndSettle();
      await h.container
          .read(nativeFlowProvider.notifier)
          .start(NativeAction.signIn);
      launches.add(link.replaceFirst(id, earlier));
      await warm();
      await t.pumpAndSettle();
      expect(h.container.read(accountProvider).connected, isNull);
      launches.add(link.replaceFirst(id, b.id));
      await warm();
      await t.pumpAndSettle();
      expect(h.container.read(accountProvider).connected?.pilot.name, 'Native');
    });

    for (final (point, timing) in [
      ('session read', 'before'),
      ('proof read', 'before'),
      ('proof check', 'before'),
      ('attempt fence', 'before'),
      ('session check', 'before'),
      ('reserve session', 'after'),
      ('session before save', 'after'),
      ('session write', 'after'),
      ('read back', 'after'),
      ('publish session', 'after'),
      ('proof cleanup', 'cleanup'),
    ]) {
      for (final fault in [
        if (!{
          'session check',
          'reserve session',
          'publish session',
          'proof check',
        }.contains(point))
          'timeout',
        'failure',
        if (timing == 'before') 'expired',
      ]) {
        testWidgets('Phone return storage boundary: $point $fault', (
          tester,
        ) async {
          await create(tester);
          await put();
          final db = sqlite3.open(
            p.join(app.directory.path, 'connected.sqlite'),
          );
          addTearDown(db.close);
          final generation = app.store.slot(SessionSlot.session).generation;
          final held = Completer<void>();
          var hit = false;
          Future<void> failOperation() async {
            if (hit) return;
            hit = true;
            if (fault == 'timeout') {
              await held.future;
              return;
            }
            throw StateError('Storage unavailable');
          }

          var reads = 0;
          app.keys.beforeRead = () async {
            reads++;
            if ((point == 'session read' && reads == 1) ||
                (point == 'proof read' && reads == 2) ||
                (point == 'session before save' && reads == 3) ||
                (point == 'read back' && reads == 4)) {
              await failOperation();
            }
            if (point == 'proof check' && reads == 2) {
              hit = true;
              db.execute('BEGIN EXCLUSIVE');
            }
          };
          if (point == 'session write') app.keys.beforeWrite = failOperation;
          if (point == 'proof cleanup' || point == 'attempt fence') {
            app.keys.beforeDelete = failOperation;
          }
          if (point == 'attempt fence') {
            db.execute(
              "CREATE TRIGGER blocked BEFORE UPDATE OF attempt_state ON installation WHEN NEW.attempt_state='suspended' BEGIN SELECT RAISE(FAIL,'busy'); END",
            );
          }
          if (point == 'reserve session' || point == 'publish session') {
            final state = point == 'reserve session' ? 'suspended' : 'eligible';
            db.execute(
              "CREATE TRIGGER blocked BEFORE UPDATE OF session_state ON installation WHEN NEW.session_state='$state' BEGIN SELECT RAISE(FAIL,'busy'); END",
            );
          }
          await cold(answer: false);
          if (point == 'session check') {
            hit = true;
            db.execute("UPDATE installation SET session_generation='x'");
          }
          launches.add(link);
          await warm();
          await t.pumpAndSettle();
          if (fault == 'timeout') {
            await t.pump(storageDeadline);
            held.complete();
            await t.pumpAndSettle();
          }
          if (point != 'reserve session' && point != 'publish session') {
            expect(hit, isTrue, reason: point);
          }
          if (timing == 'before') {
            expect(completions(), isEmpty);
            expect(find.text('Try again').hitTestable(), findsOneWidget);
          } else {
            expect(completions(), hasLength(1));
            if (timing == 'after') {
              expect(find.text('Try saving again'), findsOneWidget);
            }
          }
          if (point == 'session check') {
            db.execute('UPDATE installation SET session_generation=?', [
              generation,
            ]);
          }
          if (point == 'attempt fence' ||
              point == 'reserve session' ||
              point == 'publish session') {
            db.execute('DROP TRIGGER blocked');
          }
          if (point == 'proof check') db.execute('ROLLBACK');
          await t.pumpAndSettle();
          if (fault == 'expired') now = start.add(const Duration(minutes: 5));
          if (timing != 'cleanup') {
            await t.tap(
              find
                  .text(timing == 'before' ? 'Try again' : 'Try saving again')
                  .hitTestable(),
            );
            await t.pumpAndSettle();
          }
          if (fault == 'expired') {
            expect(completions(), isEmpty);
            expect(find.textContaining('Signed in as'), findsNothing);
          } else {
            expect(completions(), hasLength(1));
            expect(
              jsonDecode(completions().single.body),
              containsPair('proof', 'p' * 43),
            );
            expect(
              app.store.slot(SessionSlot.session).state,
              SlotState.eligible,
            );
            expect(
              app.store.slot(SessionSlot.attempt).state,
              isNot(SlotState.eligible),
            );
          }
        });
      }
    }
    testWidgets('A different session cannot retry the saved account approval', (
      tester,
    ) async {
      await create(tester, saved: true);
      await put(
        action: NativeAction.link,
        generation: app.store.slot(SessionSlot.session).generation,
      );
      var reads = 0;
      app.keys.beforeRead = () async {
        if (++reads == 2) throw StateError('locked proof');
      };
      await cold();
      expect(find.text('Try again'), findsOneWidget);
      await app.save();
      await t.tap(find.text('Try again'));
      await t.pumpAndSettle();
      expect(completions(), isEmpty);
      expect(
        find.textContaining("The character wasn't added."),
        findsOneWidget,
      );
    });

    testWidgets('The phone closes the app during approval', (tester) async {
      await create(tester);
      await put();
      await cold();
      launches.add(link);
      await warm();
      await t.pumpAndSettle();
      expect(completions(), hasLength(1));
      final body = jsonDecode(completions().single.body);
      expect(body, containsPair('attemptId', id));
      expect(body, containsPair('proof', 'p' * 43));
      expect(body, containsPair('code', code));
      expect(find.text('Signed in as Native'), findsOneWidget);
      expect(app.store.alreadyHandled(id), isTrue);
      await cold();
      expect(completions(), hasLength(1));
      expect(find.textContaining("can't finish here"), findsNothing);
    });
    testWidgets('The phone closes the app during a requested code wait', (
      tester,
    ) async {
      await create(tester);
      await put(typed: true);
      await cold(answer: false);
      expect(find.byKey(SignInKeys.code), findsOneWidget);
      expect(completions(), isEmpty);
      await t.enterText(find.byKey(SignInKeys.code), 'secret');
      await cold(answer: false);
      expect(
        t.widget<TextField>(find.byKey(SignInKeys.code)).controller!.text,
        isEmpty,
      );
      await t.tap(find.text('Cancel'));
      await t.pumpAndSettle();
      expect(app.store.slot(SessionSlot.attempt).state, SlotState.empty);
    });
    for (final why in [
      'expired',
      'clock back',
      'missing proof',
      'missing actor',
      'changed actor',
    ]) {
      testWidgets('A phone cannot recover: $why', (tester) async {
        final actor = why.endsWith('actor');
        await create(tester, saved: actor);
        await put(
          action: actor ? NativeAction.link : NativeAction.signIn,
          generation: actor
              ? app.store.slot(SessionSlot.session).generation
              : null,
        );
        switch (why) {
          case 'expired':
            now = start.add(const Duration(minutes: 5));
          case 'clock back':
            now = start.subtract(const Duration(seconds: 1));
          case 'missing proof':
            app.keys.values.remove(SessionSlot.attempt.key);
          case 'missing actor':
            app.keys.values.remove(SessionSlot.session.key);
          case 'changed actor':
            await app.save();
        }
        await cold();
        expect(completions(), isEmpty);
        expect(app.store.slot(SessionSlot.attempt).state, SlotState.empty);
        expect(
          find.textContaining(
            actor
                ? "The character wasn't added."
                : 'This sign-in ended before it finished.',
          ),
          findsOneWidget,
        );
      });
    }
    for (final local in [true, false]) {
      testWidgets('A phone cannot save the attempt: localhost=$local', (
        tester,
      ) async {
        await create(tester);
        final base = local ? Uri.parse('http://localhost/api/') : app.base;
        app.keys.locked = !local;
        final b = Browser()..app = app;
        final h = await app.pump(
          t,
          b.send,
          phone: true,
          target: ConfiguredServer(base),
          launch: b.open,
        );
        app.up();
        await t.pumpAndSettle();
        await h.container
            .read(nativeFlowProvider.notifier)
            .start(NativeAction.signIn);
        await t.pumpAndSettle();
        expect(b.launches, hasLength(1));
        expect(
          app.store.slot(SessionSlot.attempt).state,
          isNot(SlotState.eligible),
        );
        await cold(base: base);
        expect(completions(), isEmpty);
        expect(
          find.textContaining("This sign-in can't finish here."),
          findsOneWidget,
        );
        if (local) expect(app.keys.operations, 0);
      });
    }
    http.Response details() => http.Response(
      jsonEncode({
        'characterId': '32',
        'characterName': 'Alt',
        'blocked': false,
        'phase': 'serverReserved',
        'generation': '2',
        'revision': '8',
        'permission': 'none',
        'policy': 'optional',
        'canAllow': true,
        'canMove': false,
        'canRead': false,
        'canRemove': false,
      }),
      200,
    );
    for (final action in [NativeAction.permission, NativeAction.renew]) {
      for (final (status, words) in [
        ('wrongCharacter', 'You approved as Known'),
        ('missingSkills', 'EVE Online left out Skills.'),
        ('cancelled', 'Cancelled.'),
        ('refused', "Alt can't be given a permission"),
        ('ownershipChanged', 'Alt changed EVE accounts'),
        ('unavailable', "EVE Online isn't answering"),
        ('busy', 'Kaname is busy'),
        ('lost', "It couldn't reload your account either"),
      ]) {
        testWidgets('Cold approval outcome: $action $status', (tester) async {
          await create(tester, saved: true);
          await put(
            action: action,
            generation: app.store.slot(SessionSlot.session).generation,
          );
          reply = (r) async {
            switch (r.url.pathSegments.last) {
              case 'character-access':
                return status == 'lost' && completions().isNotEmpty
                    ? http.Response('{}', 503)
                    : details();
              case 'complete':
                return status == 'lost'
                    ? http.Response('{}', 503)
                    : http.Response(
                        jsonEncode({
                          'status': status,
                          if (status == 'wrongCharacter')
                            'characterName': 'Known',
                        }),
                        200,
                      );
              default:
                return app.auth(r);
            }
          };
          await cold();
          expect(find.textContaining(words), findsOneWidget);
          expect(find.textContaining('may now read'), findsNothing);
          expect(completions(), hasLength(1));
          await t.tap(find.text('Close'));
          await t.pumpAndSettle();
          expect(find.textContaining(words), findsNothing);
          expect(completions(), hasLength(1));
        });
      }
    }

    for (final beforeRead in [true, false]) {
      testWidgets(
        'Permission expires at the original deadline: before refresh=$beforeRead',
        (tester) async {
          await create(tester, saved: true);
          await put(
            action: NativeAction.permission,
            generation: app.store.slot(SessionSlot.session).generation,
          );
          final deadline = start.add(const Duration(minutes: 5));
          if (beforeRead) now = deadline;
          var reads = 0;
          reply = (r) async {
            if (r.url.path.endsWith('/character-access')) {
              reads++;
              now = deadline;
              return details();
            }
            return app.auth(r);
          };
          await cold();
          expect(reads, beforeRead ? 0 : 1);
          expect(completions(), isEmpty);
          expect(app.store.slot(SessionSlot.attempt).state, SlotState.empty);
          expect(
            find.textContaining('This sign-in ended before it finished.'),
            findsOneWidget,
          );
        },
      );
    }

    for (final action in NativeAction.values) {
      testWidgets(
        'Only a definitive incorrect answer resumes the same $action',
        (tester) async {
          final write = action != NativeAction.signIn;
          await create(tester, saved: write);
          await put(
            action: action,
            generation: write
                ? app.store.slot(SessionSlot.session).generation
                : null,
          );
          const key = SessionSlot.attempt;
          final original = app.store.slot(key);
          SlotState? atDispatch;
          reply = (r) async {
            switch (r.url.pathSegments.last) {
              case 'character-access':
                return details();
              case 'complete':
                atDispatch = app.store.slot(key).state;
                return http.Response('{"status":"invalidCode"}', 400);
              default:
                return app.auth(r);
            }
          };
          await cold();
          expect(atDispatch, write ? SlotState.submitted : SlotState.suspended);
          expect(app.store.slot(key), original);
          await cold(answer: false);
          expect(completions(), hasLength(1));
          expect(find.byKey(SignInKeys.cancel), findsOneWidget);
          await t.tap(find.byKey(SignInKeys.cancel));
          await t.pumpAndSettle();
          expect(app.store.slot(key).state, SlotState.empty);
        },
      );
    }
    for (final action in [
      NativeAction.link,
      NativeAction.permission,
      NativeAction.signIn,
    ]) {
      testWidgets('Process death after fencing $action cannot submit again', (
        tester,
      ) async {
        final write = action != NativeAction.signIn;
        await create(tester, saved: write);
        await put(
          action: action,
          generation: write
              ? app.store.slot(SessionSlot.session).generation
              : null,
        );
        const key = SessionSlot.attempt;
        await app.store.fence(
          key,
          app.store.slot(key),
          state: write ? SlotState.submitted : SlotState.suspended,
        );
        reply = (r) async =>
            r.url.path.endsWith('/character-access') ? details() : app.auth(r);
        await cold();
        expect(completions(), isEmpty);
        expect(app.store.slot(key).state, SlotState.empty);
        if (write) {
          expect(
            find.textContaining('Your account has been reloaded'),
            findsOneWidget,
          );
          expect(
            calls.where((r) => r.url.path.endsWith('/viewer')),
            hasLength(2),
          );
          if (action == NativeAction.permission) {
            expect(calls.last.url.path, endsWith('/character-access'));
          }
        } else {
          expect(find.textContaining("couldn't confirm"), findsOneWidget);
        }
      });
    }
    testWidgets('The saved generation cannot dispatch after local revocation', (
      tester,
    ) async {
      await create(tester);
      await put();
      await cold(answer: false);
      const slot = SessionSlot.attempt;
      await app.store.retire(slot, app.store.slot(slot));
      launches.add(link);
      await warm();
      await t.pumpAndSettle();
      expect(completions(), isEmpty);
      expect(find.textContaining('ended before it finished'), findsOneWidget);
    });
    testWidgets('An ambiguous rejection cannot rearm a submitted phone write', (
      tester,
    ) async {
      await create(tester, saved: true);
      await put(
        action: NativeAction.link,
        generation: app.store.slot(SessionSlot.session).generation,
      );
      reply = (r) async => r.url.path.endsWith('/complete')
          ? http.Response('{"status":"invalidCode","other":true}', 400)
          : app.auth(r);
      await cold();
      expect(
        app.store.slot(SessionSlot.attempt).state,
        isNot(SlotState.eligible),
      );
      await cold();
      expect(completions(), hasLength(1));
    });
    testWidgets('Another phone receives the answer', (tester) async {
      await create(tester, saved: true);
      await cold();
      expect(completions(), isEmpty);
      expect(
        find.textContaining("This sign-in can't finish here."),
        findsOneWidget,
      );
      expect(calls.map((r) => r.url.pathSegments.last), ['viewer']);
      await t.tap(find.text('Dismiss'));
      await t.pumpAndSettle();
      expect(find.textContaining("can't finish here"), findsNothing);
      expect(app.store.slot(SessionSlot.session).state, SlotState.eligible);
    });
    testWidgets('A different link leaves the current phone wait intact', (
      tester,
    ) async {
      await create(tester);
      await put();
      await cold(answer: false);
      launches.add(link.replaceFirst(id, 'z' * 43));
      await warm();
      await t.pumpAndSettle();
      expect(find.textContaining('earlier sign-in'), findsOneWidget);
      expect(completions(), isEmpty);
      launches.add(link);
      await warm();
      await t.pumpAndSettle();
      expect(completions(), hasLength(1));
    });
  });
}
