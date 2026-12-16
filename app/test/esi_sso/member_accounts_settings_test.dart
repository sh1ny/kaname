import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/intl.dart';
import 'package:kaname_app/esi_sso/data/account_types.dart';
import 'package:kaname_app/esi_sso/data/call_log_client.dart';
import 'package:kaname_app/esi_sso/data/connected_account.dart';
import 'package:kaname_app/esi_sso/data/desktop_platform.dart';
import 'package:kaname_app/esi_sso/data/session_credential.dart';
import 'package:kaname_app/esi_sso/logic/account.dart';
import 'package:kaname_app/esi_sso/logic/call_log.dart';
import 'package:kaname_app/esi_sso/logic/session_gate.dart';
import 'package:kaname_app/esi_sso/ui/account_page.dart';
import 'package:kaname_app/esi_sso/ui/call_log_panel.dart';
import 'package:kaname_app/esi_sso/ui/esi_account_section.dart';
import 'package:kaname_app/esi_sso/ui/gate_page.dart';
import 'package:kaname_app/esi_sso/ui/native_waiting_sheet.dart';
import 'package:kaname_app/esi_sso/ui/sign_in_keys.dart';
import 'package:kaname_app/l10n/generated/app_localizations.dart';
import 'package:kaname_app/server/data/server_address.dart';
import 'package:kaname_app/server/logic/server_status.dart';
import 'package:kaname_client/kaname_client.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump_shell.dart';
import 'support/gate_support.dart' show AnsweringHealth;
import 'support/native_browser.dart' show Browser;

const _next = 'Next characters';
const _unlink = 'Unlink';
const _recover = 'Revoke old session';
const _mainRequired = 'Select a new main before unlinking this character.';
const _guest = 'Account state: Guest';
const _member = 'Account state: Member';
const _none = 'Account state: No membership';
const _observationPrefix = 'Affiliation observed:';
const _unknown = 'Affiliation unknown';

MemberAffiliation _affiliation(String corp, [String? alliance]) =>
    MemberAffiliation(
      corporationId: corp,
      allianceId: alliance,
      observedAt: DateTime.utc(2026, 11, 29, 8, 45),
    );

void main() {
  testWidgets('connected Settings shows account main and signing alt', (
    tester,
  ) async {
    final server = _Server()
      ..firstPage = _page(
        state: MemberState.guest,
        mainAffiliation: _affiliation('40', '90'),
        signerAffiliation: _affiliation('41', '91'),
      );
    final history = _HistoryRequests();
    await http.runWithClient(() async {
      await _open(tester, history: history);
      expect(find.text('Add a character'), findsNothing);
      await _signIn(tester);
      expect(server.rosterRequests, hasLength(1));
      expect(server.rosterRequests.single.url.origin, 'https://kaname.test');
      expect(
        server.rosterRequests.single.headers['authorization'],
        'Bearer ${'b' * 43}',
      );
      expect(server.rosterRequests.single.followRedirects, isFalse);
      expect(find.text('Main: Main Pilot'), findsOneWidget);
      expect(find.text(_mainRequired), findsOneWidget);
      expect(find.text('Signed in as: Alt Pilot'), findsOneWidget);
      expect(find.text(_guest), findsOneWidget);
      expect(find.text('Corporation ID: 40'), findsNothing);
      expect(find.text('Alliance ID: 90'), findsNothing);
      expect(find.text('Corporation ID: 41'), findsNothing);
      expect(find.text('Alliance ID: 91'), findsNothing);
      final localDate = DateFormat.yMMMd('en')
          .add_jm()
          .format(_affiliation('40').observedAt.toLocal());
      expect(find.text('$_observationPrefix $localDate'), findsNWidgets(2));
      expect(find.text('Add a character'), findsOneWidget);
      expect(find.text('Make main'), findsOneWidget);
      expect(find.text(_unlink), findsOneWidget);
      final firstPage = _historyPage('1', 'History before link', next: true);
      await _tap(tester, 'Refresh', settle: false);
      history.pages.single.complete(firstPage);
      await tester.pumpAndSettle();
      expect(find.text('History before link'), findsOneWidget);
      await _tap(tester, 'Show older requests', settle: false);
      expect(history.requests.last.after?.toJson(), firstPage.next!.toJson());
      final oldPage = history.pages.last;

      await _tap(tester, 'Add a character', settle: false);
      await _tap(tester, 'Finish sign-in', settle: false);
      await tester.pump();
      expect(find.text('Signed in as: Alt Pilot'), findsOneWidget);
      expect(
        server.linkRequests.map((request) => request.url.pathSegments.last),
        ['begin', 'complete'],
      );
      expect(
        server.linkRequests.map((request) => request.headers['authorization']),
        everyElement('Bearer ${'b' * 43}'),
      );
      expect(server.rosterRequests, hasLength(2));

      expect(find.text('History before link'), findsNothing);
      expect(find.text('Show older requests'), findsNothing);
      await _tap(tester, 'Refresh', settle: false);
      expect(history.requests, hasLength(3));
      expect(history.requests.last, (bearer: 'b' * 43, after: null));
      history.pages.last.complete(_historyPage('3', 'History after link'));
      await tester.pumpAndSettle();

      oldPage.complete(_historyPage('2', 'Delayed history before link'));
      await tester.pumpAndSettle();
      expect(find.text('History after link'), findsOneWidget);
      expect(find.text('Delayed history before link'), findsNothing);
      expect(find.text('Show older requests'), findsNothing);
    }, () => MockClient(server.call));
  });

  testWidgets('later pages still show the main and signer affiliations', (
    tester,
  ) async {
    final server = _Server()..firstPage = _page(state: MemberState.member);
    await http.runWithClient(() async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 800);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await _open(tester);
      await _signIn(tester);
      await _tap(tester, _next, settle: false);
      server.next.complete(
        _page(
          stale: true,
          state: MemberState.member,
          mainAffiliation: _affiliation('400'),
          signerAffiliation: _affiliation('410', '910'),
          otherAffiliation: _affiliation('420', '920'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(_member), findsOneWidget);
      expect(find.text('Main: Main Pilot'), findsOneWidget);
      expect(find.text('Signed in as: Alt Pilot'), findsOneWidget);
      expect(find.text('Corporation not known yet'), findsNWidgets(3));
      for (final id in ['400', '410', '420']) {
        expect(find.text('Corporation ID: $id'), findsNothing);
      }
      expect(find.textContaining(_observationPrefix), findsNWidgets(3));
    }, () => MockClient(server.call));
  });

  testWidgets('later pages show unknown affiliation for an off-page signer', (
    tester,
  ) async {
    final server = _Server()..firstPage = _page(state: MemberState.member);
    await http.runWithClient(() async {
      await _open(tester);
      await _signIn(tester);
      await _tap(tester, _next, settle: false);
      server.next.complete(
        _page(
          stale: true,
          state: MemberState.member,
          mainAffiliation: _affiliation('400'),
          otherAffiliation: _affiliation('420', '920'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Signed in as: Alt Pilot'), findsOneWidget);
      expect(find.text('Alt Pilot'), findsNothing);
      expect(find.text(_unknown), findsOneWidget);
      expect(find.textContaining(_observationPrefix), findsNWidgets(2));
    }, () => MockClient(server.call));
  });

  testWidgets('roster distinguishes unknown affiliation from no alliance', (
    tester,
  ) async {
    final server = _Server()
      ..firstPage = _page(
        self: true,
        state: MemberState.none,
        mainAffiliation: _affiliation('40'),
      );
    await http.runWithClient(() async {
      await _open(tester);
      await _signIn(tester);
      expect(find.text(_none), findsOneWidget);
      expect(find.text('No alliance'), findsOneWidget);
      expect(find.text(_unknown), findsOneWidget);
      expect(find.text('Corporation ID: 40'), findsNothing);
      expect(find.textContaining(_observationPrefix), findsOneWidget);
    }, () => MockClient(server.call));
  });

  testWidgets('refresh replaces account state and observed affiliation', (
    tester,
  ) async {
    final server = _Server()
      ..firstPage = _page(
        state: MemberState.member,
        mainAffiliation: _affiliation('400', '900'),
      );
    await http.runWithClient(() async {
      await _open(tester);
      await _signIn(tester);
      expect(find.text(_member), findsOneWidget);
      expect(find.text('Corporation ID: 400'), findsNothing);
      server.firstPage = _page(
        state: MemberState.guest,
        mainAffiliation: _affiliation('401'),
      );
      await _tap(tester, 'Refresh characters');
      expect(find.text(_guest), findsOneWidget);
      expect(find.text('Corporation ID: 401'), findsNothing);
      expect(find.text('No alliance'), findsOneWidget);
      expect(find.text(_member), findsNothing);
      expect(find.text('Corporation ID: 400'), findsNothing);
      expect(find.text('Alliance ID: 900'), findsNothing);
    }, () => MockClient(server.call));
  });

  testWidgets(
    'legacy roster does not claim no membership or unchecked affiliation',
    (tester) async {
      final server = _Server();
      await http.runWithClient(() async {
        await _open(tester);
        await _signIn(tester);
        expect(find.text('Main: Main Pilot'), findsOneWidget);
        expect(find.textContaining('Account state:'), findsNothing);
        expect(find.text(_unknown), findsNothing);
        expect(find.textContaining(_observationPrefix), findsNothing);
      }, () => MockClient(server.call));
    },
  );

  for (final changeOrigin in [false, true]) {
    testWidgets(
      changeOrigin
          ? 'old roster reply cannot cross an origin change'
          : 'old roster reply cannot cross sign-out',
      (tester) async {
        final server = _Server()
          ..firstPage = _page(
            state: MemberState.guest,
            mainAffiliation: _affiliation('40'),
          );
        await http.runWithClient(() async {
          final scope = await _open(tester);
          await _signIn(tester);
          expect(find.text(_guest), findsOneWidget);
          await _tap(tester, _next, settle: false);
          expect(server.nextPageCalls, 1);
          if (changeOrigin) {
            scope
                .read(_target.notifier)
                .change('https://other.kaname.test/api/');
          } else {
            await scope.read(accountProvider.notifier).signOut();
          }
          server.next.complete(
            _page(
              stale: true,
              state: MemberState.member,
              otherAffiliation: _affiliation('599', '600'),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('Stale second page'), findsNothing);
          expect(find.text('Main: Main Pilot'), findsNothing);
          expect(find.textContaining('Account state:'), findsNothing);
          expect(find.textContaining(_observationPrefix), findsNothing);
          expect(find.byKey(SignInKeys.button), findsOneWidget);
        }, () => MockClient(server.call));
      },
    );
  }

  testWidgets('confirmed self-unlink signs out without reusing the bearer', (
    tester,
  ) async {
    final server = _Server(self: true);
    await http.runWithClient(() async {
      await _open(tester);
      await _signIn(tester);
      await _tap(tester, _unlink, settle: false);
      expect(find.text('Main: Main Pilot'), findsNothing);
      expect(find.text('Refresh'), findsNothing);
      server.selfReply.complete();
      await tester.pumpAndSettle();
      expect(find.byKey(SignInKeys.button), findsOneWidget);
      expect(find.text('Main: Main Pilot'), findsNothing);
      expect(server.revocations, isEmpty);
    }, () => MockClient(server.call));
  });

  testWidgets(
    'confirmed unlink drops an older second page on the same bearer',
    (tester) async {
      final server = _Server()
        ..firstPage = _page(state: MemberState.guest)
        ..afterUnlink = _page(
          removed: true,
          state: MemberState.none,
          mainAffiliation: _affiliation('40'),
        );
      await http.runWithClient(() async {
        await _open(tester);
        await _signIn(tester);
        expect(find.text(_guest), findsOneWidget);
        await _tap(tester, _next, settle: false);
        expect(server.nextPageCalls, 1);
        await _tap(tester, _unlink);
        server.next.complete(
          _page(
            stale: true,
            state: MemberState.member,
            otherAffiliation: _affiliation('598'),
          ),
        );
        await tester.pumpAndSettle();
        expect(server.unlinkCalls, 1);
        expect(find.text('Stale second page'), findsNothing);
        expect(find.text('Main: Main Pilot'), findsOneWidget);
        expect(find.text(_next), findsNothing);
        expect(find.text(_none), findsOneWidget);
        expect(find.text(_member), findsNothing);
        expect(find.text('Corporation ID: 598'), findsNothing);
      }, () => MockClient(server.call));
    },
  );

  testWidgets('ambiguous unlink fences roster replies until fresh sign-in', (
    tester,
  ) async {
    final server = _Server(ambiguous: true);
    await http.runWithClient(() async {
      await _open(tester);
      await _signIn(tester);
      await _tap(tester, _next, settle: false);
      await _tap(tester, _unlink);
      server.next.complete(_page(stale: true));
      await tester.pumpAndSettle();
      expect(find.text('Stale second page'), findsNothing);
      expect(find.text('Refresh'), findsNothing);
      expect(find.byKey(SignInKeys.button), findsNothing);
      await _tap(tester, _recover);
      expect(find.byKey(SignInKeys.button), findsOneWidget);
      await _signIn(tester);
      expect(find.text('Main: Main Pilot'), findsOneWidget);
      expect(find.text('Stale second page'), findsNothing);
      expect(server.unlinkCalls, 1);
    }, () => MockClient(server.call));
  });

  for (final pendingHistory in [false, true]) {
    testWidgets(
      'roster confirms sign-out without treating lookup errors as revocation '
      'with history pending: $pendingHistory',
      (tester) async {
        final server = _Server();
        final history = _HistoryRequests();
        await http.runWithClient(() async {
          await _open(tester, history: history);
          await _signIn(tester);
          await _tap(tester, 'Refresh', settle: false);
          history.pages.single.complete(
            _historyPage('1', 'Original receipt', next: true),
          );
          await tester.pumpAndSettle();

          server.rosterDenied = true;
          server.viewerFailure = 503;
          await _tap(tester, 'Refresh characters');
          expect(
            find.text('The character list is unavailable.'),
            findsOneWidget,
          );
          expect(find.text('Original receipt'), findsOneWidget);
          expect(find.byKey(SignInKeys.button), findsNothing);

          if (pendingHistory) {
            await _tap(tester, 'Show older requests', settle: false);
          }
          server.viewerFailure = 401;
          await _tap(tester, 'Refresh characters');
          if (pendingHistory) {
            history.pages.last.complete(_historyPage('2', 'Delayed receipt'));
            await tester.pumpAndSettle();
          }
          expect(find.byKey(SignInKeys.button), findsOneWidget);
          expect(find.text('Refresh'), findsNothing);
          expect(find.text('Original receipt'), findsNothing);
          expect(find.text('Delayed receipt'), findsNothing);
          expect(find.text('Linked characters'), findsNothing);
        }, () => MockClient(server.call));
      },
    );
  }

  for (final replyPending in [false, true]) {
    testWidgets('returning to the original server requires recovery '
        'with unlink reply pending: $replyPending', (tester) async {
      final original = _Server(ambiguous: true);
      final other = _Server();
      final reply = original.unlinkReply = Completer<void>();
      await http.runWithClient(
        () async {
          final scope = await _open(tester);
          final target = scope.read(_target.notifier);
          try {
            await _signIn(tester);
            await _tap(tester, _unlink, settle: false);
            expect(original.unlinkCalls, 1);
            if (!replyPending) {
              reply.complete();
              await tester.pumpAndSettle();
            }
            target.change('https://other.kaname.test/api/');
            await tester.pumpAndSettle();
            await _signIn(tester);
            expect(
              other.rosterRequests.single.url.origin,
              'https://other.kaname.test',
            );
            expect(find.text('Refresh'), findsOneWidget);

            target.change('https://kaname.test/api/');
            await tester.pumpAndSettle();
            expect(find.byKey(SignInKeys.button), findsNothing);
            expect(find.text('Linked characters'), findsNothing);
            expect(find.text('Refresh'), findsNothing);
            expect(original.rosterRequests, hasLength(1));
            await _tap(tester, _recover);
            expect(other.revocations, isEmpty);
            expect(original.revocations, ['Bearer ${'b' * 43}']);
            await _signIn(tester);
            expect(
              original.rosterRequests.last.headers['authorization'],
              'Bearer ${'c' * 43}',
            );
            if (replyPending) {
              reply.complete();
              await tester.pumpAndSettle();
            }
            expect(find.text('Main: Main Pilot'), findsOneWidget);
            expect(find.text('Refresh'), findsOneWidget);
            expect(original.unlinkCalls, 1);
          } finally {
            if (!reply.isCompleted) reply.complete();
          }
        },
        () => MockClient(
          (request) => (request.url.host == 'kaname.test' ? original : other)
              .call(request),
        ),
      );
    });
  }

  for (final status in [200, 401]) {
    testWidgets('unlink distinguishes a typed denial from HTTP $status', (
      tester,
    ) async {
      final server = _Server()..unlinkDenialStatus = status;
      await http.runWithClient(() async {
        await _open(tester);
        await _signIn(tester);
        await _tap(tester, _unlink);
        expect(find.text('Refresh'), findsNothing);
        expect(find.text('Linked characters'), findsNothing);
        if (status == 200) {
          expect(find.text(_recover), findsNothing);
          expect(server.revocations, isEmpty);
        } else {
          expect(find.byKey(SignInKeys.button), findsNothing);
          await _tap(tester, _recover);
          expect(server.revocations, ['Bearer ${'b' * 43}']);
        }
        expect(find.byKey(SignInKeys.button), findsOneWidget);
        expect(server.unlinkCalls, 1);
      }, () => MockClient(server.call));
    });
  }

  testWidgets(
    'an unlink refused by HTTP 403 keeps the session without recovery',
    (tester) async {
      // A 403 is a capability refusal (design D8): the request did not run, so
      // there is nothing to recover and the session stays.
      final server = _Server()..unlinkDenialStatus = 403;
      await http.runWithClient(() async {
        await _open(tester);
        await _signIn(tester);
        await _tap(tester, _unlink);
        expect(find.text(_recover), findsNothing);
        expect(find.byKey(SignInKeys.button), findsNothing);
        expect(
          find.text("Kaname couldn't remove Another Alt. Nothing changed."),
          findsOneWidget,
        );
        expect(server.revocations, isEmpty);
        expect(server.unlinkCalls, 1);
      }, () => MockClient(server.call));
    },
  );

  testWidgets('an unexpected unlink result needs exact-session recovery', (
    tester,
  ) async {
    final server = _Server()
      ..unlinkReply = Completer<void>()
      ..unlinkStatus = MemberAccountStatus.mainChanged;
    final history = _HistoryRequests();
    await http.runWithClient(() async {
      await _open(tester, history: history);
      await _signIn(tester);
      await _tap(tester, 'Refresh', settle: false);
      history.pages.single.complete(_historyPage('1', 'Original receipt'));
      await tester.pumpAndSettle();
      expect(find.text('Original receipt'), findsOneWidget);

      await _tap(tester, _unlink, settle: false);
      expect(server.unlinkCalls, 1);
      expect(find.text('Refresh'), findsNothing);
      server.unlinkReply!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Original receipt'), findsNothing);
      expect(find.text('Linked characters'), findsNothing);
      expect(find.byKey(SignInKeys.button), findsNothing);
      expect(server.rosterRequests, hasLength(1));

      await _tap(tester, _recover);
      expect(server.revocations, ['Bearer ${'b' * 43}']);
      await _signIn(tester);
      expect(find.text('Linked characters'), findsOneWidget);
      expect(
        server.rosterRequests.last.headers['authorization'],
        'Bearer ${'c' * 43}',
      );
      expect(find.text('Original receipt'), findsNothing);
      expect(server.unlinkCalls, 1);
    }, () => MockClient(server.call));
  });

  for (final fault in ['begin', 'complete', 'main', 'refused', 'linked']) {
    testWidgets('Native account route reports $fault without Settings', (
      t,
    ) async {
      final server = _Server();
      await http.runWithClient(() async {
        final app = await pumpShell(
          t,
          location: '/settings/account',
          health: AnsweringHealth(),
          target: ConfiguredServer(Uri.parse('https://kaname.test/api/')),
          extraOverrides: [
            desktopListenerProvider.overrideWithValue(
              Browser()..blocked = true,
            ),
            nativeLauncherProvider.overrideWithValue((_) async => true),
            desktopAccountProvider.overrideWith((_) async => null),
          ],
        );
        final account = app.container.read(accountProvider.notifier);
        await account.complete(
          (await account.reserve(delivery: NativeDelivery.code)).$2!,
          code: '123456',
        );
        await t.pumpAndSettle();
        expect(find.byType(EsiAccountSection), findsNothing);
        if (fault == 'refused') {
          server.refuseMain = true;
          await _tap(t, 'Make main');
          expect(
            find.text('Kaname did not change the linked characters.'),
            findsOneWidget,
          );
          return;
        }
        if (fault == 'main') {
          server.mainAuthFailure = 401;
          await _tap(t, 'Make main');
          expect(
            find.text('Kaname could not complete the EVE request.'),
            findsOneWidget,
          );
          return;
        }
        server
          ..refuseLinkStart = fault == 'begin'
          ..refuseLink = fault == 'complete';
        await _tap(t, 'Add a character');
        if (fault != 'begin') await _tap(t, 'Finish sign-in');
        if (fault == 'linked') {
          expect(
            find.text('The character you chose is on your account.'),
            findsOneWidget,
          );
          expect(find.text('Undo'), findsNothing);
          return;
        }
        expect(
          find.text(
            'This account, device, or scope cannot perform the request.',
          ),
          findsOneWidget,
        );
        expect(find.text('Finish sign-in'), findsNothing);
      }, () => MockClient(server.call));
    });
  }

  for (final atStart in [false, true]) {
    for (final status in [401, 200, 503]) {
      final phase = atStart ? 'start' : 'completion';
      testWidgets(
        'refused link $phase checks the original viewer: HTTP $status',
        (tester) async {
          final history = _HistoryRequests();
          final viewerReply = Completer<void>();
          final server = _Server()
            ..refuseLinkStart = atStart
            ..refuseLink = !atStart;
          await http.runWithClient(() async {
            await _open(tester, history: history);
            await _signIn(tester);
            await _tap(tester, 'Refresh', settle: false);
            history.pages.single.complete(
              _historyPage('1', 'Original receipt', next: true),
            );
            await tester.pumpAndSettle();
            expect(find.text('Original receipt'), findsOneWidget);
            await _tap(tester, 'Show older requests', settle: false);

            if (!atStart) await _tap(tester, 'Add a character', settle: false);
            server
              ..viewerBearers.clear()
              ..viewerReply = viewerReply
              ..viewerFailure = status == 200 ? null : status;
            await _tap(
              tester,
              atStart ? 'Add a character' : 'Finish sign-in',
              settle: false,
            );
            expect(server.viewerBearers, ['Bearer ${'b' * 43}']);
            expect(find.byKey(SignInKeys.button), findsNothing);
            viewerReply.complete();
            await tester.pump();
            history.pages.last.complete(_historyPage('2', 'Delayed receipt'));
            await tester.pumpAndSettle();

            final invalid = status == 401;
            expect(
              find.byKey(SignInKeys.button),
              invalid ? findsOneWidget : findsNothing,
            );
            for (final label in [
              'Linked characters',
              'Refresh',
              'Delayed receipt',
            ]) {
              expect(find.text(label), invalid ? findsNothing : findsOneWidget);
            }
          }, () => MockClient(server.call));
        },
      );
    }
  }

  for (final (label, route, response) in [
    (
      'scoped completion',
      'complete',
      () => _json({'status': 'notAuthorized'}, 403),
    ),
    (
      'skills refresh',
      'character-skills',
      () => _json({'status': 'esiReauthorize'}, 403),
    ),
    (
      'skills holder check',
      'character-skills',
      () => _json({'status': 'holderOrScopeRequired'}, 403),
    ),
    (
      'scoped proxy denial',
      'complete',
      () => http.Response('Proxy needs sign-in', 401),
    ),
    (
      'skills proxy denial',
      'character-skills',
      () => http.Response('<p>Not authorized</p>', 403),
    ),
    (
      'skills invalid context',
      'character-skills',
      () => _json({'status': 'refused', 'reason': 'invalidContext'}, 503),
    ),
  ]) {
    for (final status in [401, 200, 503]) {
      testWidgets('$label refusal checks the captured viewer: HTTP $status', (
        tester,
      ) async {
        final history = _HistoryRequests();
        final server = _Server();
        await http.runWithClient(() async {
          await _open(tester, history: history, desktop: _Solo());
          await _signIn(tester);
          await _tap(tester, 'Refresh', settle: false);
          history.pages.single.complete(_historyPage('1', 'Original receipt'));
          await tester.pumpAndSettle();
          expect(find.text('Original receipt'), findsOneWidget);
          server.saved = route != 'complete';
          final details = find.text('Details').last;
          await tester.ensureVisible(details);
          await tester.tap(details);
          await tester.pumpAndSettle();
          if (route == 'complete') {
            await _tap(tester, 'Allow');
            await _tap(tester, 'Allow on EVE Online');
            await tester.enterText(
              find.widgetWithText(TextField, 'Code shown in your browser'),
              'a' * 22,
            );
          }
          server
            ..viewerBearers.clear()
            ..viewerFailure = status == 200 ? null : status
            ..refusedRoute = route
            ..refusedResponse = response;
          await _tap(
            tester,
            route == 'complete' ? 'Finish sign-in' : 'Read skills',
          );
          await _closeDetails(tester);
          expect(server.viewerBearers, ['Bearer ${'b' * 43}']);
          if (status == 401) {
            expect(find.byKey(SignInKeys.button), findsOneWidget);
            expect(find.text('Original receipt'), findsNothing);
            expect(find.text('Linked characters'), findsNothing);
          } else {
            expect(find.byKey(SignInKeys.button), findsNothing);
            expect(find.text('Original receipt'), findsOneWidget);
          }
        }, () => MockClient(server.call));
      });
    }
  }

  for (final route in ['complete', 'character-skills']) {
    testWidgets(
      '$route refusal keeps private history for the same live session',
      (tester) async {
        final server = _Server()..viewerHolder = 'serverHeld';
        final history = _HistoryRequests();
        await http.runWithClient(() async {
          await _open(tester, desktop: _Solo(), history: history);
          await _signIn(tester);
          await _tap(tester, 'Refresh', settle: false);
          history.pages.single.complete(_historyPage('1', 'Original receipt'));
          await tester.pumpAndSettle();
          expect(find.text('Original receipt'), findsOneWidget);
          server.viewerBearers.clear();
          expect(find.text('Signed in as: Alt Pilot'), findsOneWidget);
          server.saved = route != 'complete';
          final details = find.text('Details').last;
          await tester.ensureVisible(details);
          await tester.tap(details);
          await tester.pumpAndSettle();
          if (route == 'complete') {
            await _tap(tester, 'Allow');
            await _tap(tester, 'Allow on EVE Online');
            await tester.enterText(
              find.widgetWithText(TextField, 'Code shown in your browser'),
              'a' * 22,
            );
          }
          server
            ..viewerHolder = 'deviceReserved'
            ..refusedRoute = route
            ..refusedResponse = () => _json({'status': 'notAuthorized'}, 403);
          await _tap(
            tester,
            route == 'complete' ? 'Finish sign-in' : 'Read skills',
          );
          await _closeDetails(tester);
          expect(server.viewerBearers, ['Bearer ${'b' * 43}']);
          expect(find.text('Original receipt'), findsOneWidget);
          expect(
            find.textContaining('The original device must park'),
            findsNothing,
          );
          expect(find.text('Signed in as: Alt Pilot'), findsOneWidget);
        }, () => MockClient(server.call));
      },
    );
  }

  for (final viewerStatus in [503, 401]) {
    testWidgets(
      'Make main confirms session end before signing out ($viewerStatus)',
      (tester) async {
        final server = _Server();
        await http.runWithClient(() async {
          await _open(tester);
          await _signIn(tester);
          server.mainAuthFailure = 401;
          server.viewerFailure = viewerStatus;
          await _tap(tester, 'Make main');
          final oldBearer = 'Bearer ${'b' * 43}';
          expect(server.mainBearers, [oldBearer]);
          if (viewerStatus == 401) {
            expect(find.byKey(SignInKeys.button), findsOneWidget);
            expect(find.text('Refresh'), findsNothing);
            return;
          }
          expect(
            find.text('Kaname could not complete the EVE request.'),
            findsOneWidget,
          );
          expect(find.byKey(SignInKeys.button), findsNothing);
          expect(find.text('Refresh'), findsOneWidget);
          server.mainAuthFailure = null;
          await _tap(tester, 'Make main');
          expect(server.mainBearers, [oldBearer, oldBearer]);
          expect(
            find.text('Kaname could not complete the EVE request.'),
            findsNothing,
          );
        }, () => MockClient(server.call));
      },
    );
  }

  testWidgets(
    'lost revocation acknowledgment requires same-session retry then fresh sign-in',
    (tester) async {
      final server = _Server(ambiguous: true, loseRevoke: true);
      await http.runWithClient(() async {
        await _open(tester);
        await _signIn(tester);
        await _tap(tester, _unlink);
        await _tap(tester, _recover);
        expect(find.byKey(SignInKeys.button), findsNothing);
        expect(find.text('Refresh'), findsNothing);
        await _tap(tester, _recover);
        expect(find.text('Main: Main Pilot'), findsNothing);
        expect(server.revocations, List.filled(2, 'Bearer ${'b' * 43}'));
        expect(server.unlinkCalls, 1);
        await _signIn(tester);
        expect(find.text('Main: Main Pilot'), findsOneWidget);
      }, () => MockClient(server.call));
    },
  );

  testWidgets('solo skills remain available while unlink recovery is pending', (
    tester,
  ) async {
    final server = _Server(ambiguous: true, loseRevoke: true);
    final desktop = _Solo();
    await http.runWithClient(() async {
      await _open(tester, desktop: desktop);
      await _signIn(tester);
      await _tap(tester, _unlink);
      await _tap(tester, _recover);
      await _tap(tester, 'Read skills in solo mode', settle: false);
      expect(desktop.reads, 1);
      expect(find.text('Refresh'), findsNothing);
      expect(find.text('Linked characters'), findsNothing);

      // Exact revocation can finish while the unrelated local read is pending.
      await _tap(tester, _recover, settle: false);
      desktop.result.complete((
        AccountNotice.none,
        (count: 12, totalSp: 345),
        null,
      ));
      await tester.pumpAndSettle();
      expect(find.text('12 skills, 345 skill points'), findsOneWidget);
      expect(find.byKey(SignInKeys.button), findsOneWidget);
      expect(find.text('Refresh'), findsNothing);
      expect(server.revocations, List.filled(2, 'Bearer ${'b' * 43}'));
    }, () => MockClient(server.call));
  }, skip: !hasDesktopHolder);

  for (final ambiguous in [false, true]) {
    testWidgets(
      ambiguous
          ? 'lost unlink keeps own history empty until fresh sign-in'
          : 'unlink fences a pending old own-history reply',
      (tester) async {
        final reply = Completer<void>();
        final server = _Server(ambiguous: ambiguous)..unlinkReply = reply;
        if (ambiguous) {
          server.unlinkCharacter = '450';
          final first = _page();
          server.next.complete(
            MemberRosterPage(
              status: MemberRosterStatus.ok,
              accountId: first.accountId,
              main: first.main,
              signing: first.signing,
              characters: [
                MemberCharacter(
                  characterId: '450',
                  name: 'Page-two alt',
                  blocked: false,
                ),
              ],
            ),
          );
        }
        final history = _HistoryRequests();
        await http.runWithClient(() async {
          final scope = await _open(tester, history: history);
          await _signIn(tester);
          if (ambiguous) {
            expect(find.text('Page-two alt'), findsNothing);
            await _tap(tester, _next);
            expect(find.text('Page-two alt'), findsOneWidget);
            expect(find.text('Main Pilot'), findsNothing);
            expect(find.text('Main: Main Pilot'), findsOneWidget);
            expect(find.text(_mainRequired), findsOneWidget);
          }
          final oldCharacter = ambiguous ? '450' : '411';
          final first = _historyPage(
            '1',
            'Old first page',
            next: true,
            character: oldCharacter,
          );
          await _tap(tester, 'Refresh', settle: false);
          history.pages.single.complete(first);
          await tester.pumpAndSettle();
          expect(find.text('Old first page'), findsOneWidget);
          await _tap(tester, 'Show older requests', settle: false);
          expect(history.requests.last.after?.toJson(), first.next!.toJson());
          await _tap(tester, _unlink, settle: false);
          expect(server.unlinkCalls, 1);
          expect(find.text('Refresh'), findsNothing);
          reply.complete();
          await tester.pumpAndSettle();
          history.pages.last.complete(
            _historyPage('2', 'Old second page', character: oldCharacter),
          );
          await tester.pumpAndSettle();
          expect(find.text('Old first page'), findsNothing);
          expect(find.text('Old second page'), findsNothing);
          expect(find.text('Show older requests'), findsNothing);
          if (!ambiguous) return;

          expect(find.text('Refresh'), findsNothing);
          await scope.read(callLogProvider.notifier).own();
          expect(history.requests, hasLength(2));
          expect(server.revocations, isEmpty);
          await _tap(tester, _recover);
          expect(server.revocations, ['Bearer ${'b' * 43}']);
          expect(server.unlinkCalls, 1);
          expect(find.text('Refresh'), findsNothing);
          await scope.read(callLogProvider.notifier).own();
          expect(history.requests, hasLength(2));
          await _signIn(tester);
          expect(find.text('Show older requests'), findsNothing);
          await _tap(tester, 'Refresh', settle: false);
          expect(history.requests.last, (bearer: 'c' * 43, after: null));
          history.pages.last.complete(_historyPage('3', 'Settled first page'));
          await tester.pumpAndSettle();
          expect(find.text('Settled first page'), findsOneWidget);
          expect(find.text('Old first page'), findsNothing);
          expect(find.text('Old second page'), findsNothing);
        }, () => MockClient(server.call));
      },
    );
  }
}

final _target = NotifierProvider<_Target, ServerTarget>(_Target.new);

final class _Target extends Notifier<ServerTarget> {
  @override
  ServerTarget build() =>
      ConfiguredServer(Uri.parse('https://kaname.test/api/'));

  void change(String uri) => state = ConfiguredServer(Uri.parse(uri));
}

Future<ProviderContainer> _open(
  WidgetTester tester, {
  DesktopAccount? desktop,
  _HistoryRequests? history,
}) async {
  final scope = ProviderContainer(
    overrides: [
      desktopListenerProvider.overrideWithValue(Browser()..blocked = true),
      nativeLauncherProvider.overrideWithValue((_) async => true),
      serverTargetProvider.overrideWithBuild((ref, _) => ref.watch(_target)),
      desktopAccountProvider.overrideWith((_) async => desktop),
      if (history != null)
        callLogAccessProvider.overrideWith((ref) {
          final bound = ref.watch(connectedAccountBindingProvider);
          final target = ref.watch(serverTargetProvider);
          final credential =
              target is ConfiguredServer && target.uri == bound?.base
              ? bound?.credential
              : null;
          return credential is BearerCredential
              ? _History(history, credential.token)
              : null;
        }),
    ],
  );
  addTearDown(scope.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: scope,
      child: MaterialApp(
        theme: EmberTheme.dark(),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (_, child) => NativeFlowHost(child: child!),
        home: Consumer(
          builder: (context, ref, _) {
            final account = ref.watch(accountProvider);
            final gate = switch (account) {
              AccountUnlinkRecovery(:final revoking) => GateRecovering(
                revoking: revoking,
              ),
              _ when account.connected == null => const GateSignIn(),
              _ => const GateOpen(),
            };
            return Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: [
                    if (gate is! GateOpen)
                      SizedBox(
                        height: 320,
                        child: GatePage(
                          gate: gate,
                          location: Uri.parse('/settings/account'),
                        ),
                      ),
                    if (desktop != null) const EsiAccountSection(),
                    const CustomScrollView(
                      shrinkWrap: true,
                      primary: false,
                      physics: NeverScrollableScrollPhysics(),
                      slivers: [AccountCharacters()],
                    ),
                    const OwnRequestsRefresh(),
                    const CallLogPanel(),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return scope;
}

Future<void> _signIn(WidgetTester tester) async {
  final scope = ProviderScope.containerOf(
    tester.element(find.byType(Scaffold).first),
  );
  final account = scope.read(accountProvider.notifier);
  await account.complete(
    (await account.reserve(delivery: NativeDelivery.code)).$2!,
    code: '123456',
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(
  WidgetTester tester,
  String label, {
  bool settle = true,
}) async {
  final finder = find.text(label);
  expect(finder, findsOneWidget);
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  if (label == 'Add a character') {
    await tester.pump();
    final dialog = ModalRoute.of(tester.element(find.byType(AlertDialog)))!;
    await tester.pump(dialog.transitionDuration);
    await tester.tap(find.text('Sign in with EVE Online'));
    await tester.pump();
    await tester.pump(dialog.reverseTransitionDuration);
  }
  if (label == 'Add a character' || label == 'Allow on EVE Online') {
    await tester.pump();
    final code = find.text('Use a code instead');
    if (code.evaluate().isNotEmpty) {
      await tester.tap(code);
      await tester.pump();
      await tester.pump();
    }
    if (label == 'Add a character' &&
        find.text('Finish sign-in').evaluate().isNotEmpty) {
      await tester.enterText(
        find.widgetWithText(TextField, 'Code shown in your browser'),
        'a' * 22,
      );
    }
  }
  if (label == _unlink) {
    // The old call-history page may still be loading behind the confirmation.
    // Finish this route's transition without waiting for that page.
    await tester.pump();
    final dialog = ModalRoute.of(tester.element(find.byType(AlertDialog)))!;
    await tester.pump(dialog.transitionDuration);
    final remove = find.widgetWithText(FilledButton, 'Remove Another Alt');
    final action = remove.evaluate().isNotEmpty
        ? remove
        : find.widgetWithText(FilledButton, 'Remove and sign out');
    await tester.ensureVisible(action);
    await tester.tap(action);
  }
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
}

http.Response _json(Object payload, [int code = 200]) =>
    http.Response(jsonEncode(payload), code);

MemberRosterPage _page({
  bool removed = false,
  bool stale = false,
  bool self = false,
  MemberState? state,
  MemberAffiliation? mainAffiliation,
  MemberAffiliation? signerAffiliation,
  MemberAffiliation? otherAffiliation,
}) {
  final main = MemberCharacter(
    characterId: '410',
    name: 'Main Pilot',
    blocked: false,
    affiliation: mainAffiliation,
  );
  final signer = MemberCharacter(
    characterId: '411',
    name: 'Alt Pilot',
    blocked: false,
    affiliation: signerAffiliation,
  );
  final other = MemberCharacter(
    characterId: '412',
    name: 'Another Alt',
    blocked: false,
    affiliation: otherAffiliation,
  );
  return MemberRosterPage(
    status: MemberRosterStatus.ok,
    accountId: '1',
    accountState: state,
    main: main,
    signing: signer,
    characters: stale
        ? [
            MemberCharacter(
              characterId: '450',
              name: 'Stale second page',
              blocked: false,
              affiliation: otherAffiliation,
            ),
          ]
        : [main, if (!removed) self ? signer : other],
    next: removed || stale || self ? null : '412',
  );
}

EsiCallLogPage _historyPage(
  String id,
  String operation, {
  bool next = false,
  String character = '411',
}) {
  final time = DateTime.utc(2026, 11, 27);
  final cursor = EsiCallLogCursor(recordedAt: time, id: id);
  return EsiCallLogPage(
    status: 'ok',
    next: next ? cursor : null,
    rows: [
      EsiCallLogReceipt(
        cursor: cursor,
        recordedAt: time,
        characterId: character,
        operation: operation,
        outcome: 'success',
        latencyMicros: 1,
      ),
    ],
  );
}

Future<void> _closeDetails(WidgetTester tester) async {
  if (find.byType(Dialog).evaluate().isNotEmpty) {
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
  }
  if (find.text('Kaname may read').evaluate().isNotEmpty) {
    await tester.tap(find.byTooltip('Close').last);
    await tester.pumpAndSettle();
  }
}

final class _Server {
  _Server({this.ambiguous = false, this.loseRevoke = false, this.self = false});

  final bool ambiguous;
  final bool loseRevoke;
  final bool self;
  MemberRosterPage? firstPage;
  MemberRosterPage? afterUnlink;
  final selfReply = Completer<void>();
  Completer<void>? unlinkReply;
  String? unlinkCharacter;
  final next = Completer<MemberRosterPage>();
  final revocations = <String>[];
  final rosterRequests = <http.Request>[];
  final linkRequests = <http.Request>[];
  final mainBearers = <String>[];
  int? mainAuthFailure;
  bool refuseMain = false;
  int signIns = 0;
  int nextPageCalls = 0;
  int unlinkCalls = 0;
  bool saved = false;
  int? unlinkDenialStatus;
  bool rosterDenied = false;
  MemberAccountStatus? unlinkStatus;
  bool refuseLink = false;
  bool refuseLinkStart = false;
  Completer<void>? viewerReply;
  final viewerBearers = <String>[];
  int? viewerFailure;
  String? viewerHolder;
  String? refusedRoute;
  http.Response Function()? refusedResponse;

  Future<http.Response> call(http.Request request) async {
    const pilot = {
      'characterId': '411',
      'characterName': 'Alt Pilot',
      'memberId': '1',
      'admin': false,
    };
    switch (request.url.pathSegments) {
      case ['auth', 'esi', 'sessions']:
        return _json({}, 404);
      case ['api', 'memberRoster', 'page']:
        rosterRequests.add(request);
        if (rosterDenied) {
          return _json(
            MemberRosterPage(
              status: MemberRosterStatus.denied,
              characters: [],
            ).toJson(),
          );
        }
        final arguments = jsonDecode(request.body) as Map<String, Object?>;
        if (arguments['after'] != null) {
          nextPageCalls++;
          return _json((await next.future).toJson());
        }
        final removed = unlinkCalls != 0;
        final page =
            (removed ? afterUnlink : firstPage) ??
            _page(removed: removed, self: self);
        return _json(page.toJson());
      case ['auth', 'esi', 'character-access']:
        final id =
            (jsonDecode(request.body) as Map<String, Object?>)['characterId'];
        return _json({
          'characterId': id,
          'characterName': self ? 'Alt Pilot' : 'Another Alt',
          'blocked': false,
          'phase': saved ? 'serverHeld' : 'unassigned',
          'generation': saved ? '2' : '0',
          'revision': '0',
          'permission': saved ? 'saved' : 'none',
          'policy': 'optional',
          'canAllow': true,
          'canMove': saved,
          'canRead': saved,
          'canRemove': saved,
        });
      case ['api', 'memberAccount', 'unlinkCharacter']:
        final args = jsonDecode(request.body) as Map<String, Object?>;
        expect(args['characterId'], unlinkCharacter ?? (self ? '411' : '412'));
        unlinkCalls++;
        await unlinkReply?.future;
        if (unlinkDenialStatus case final status?) {
          return status == 200
              ? _json(
                  MemberAccountMutation(status: MemberAccountStatus.denied)
                      .toJson(),
                )
              : _json({'status': 'authenticationFailed'}, status);
        }
        if (ambiguous) throw http.ClientException('lost reply');
        if (self) await selfReply.future;
        return _json(
          MemberAccountMutation(
            status:
                unlinkStatus ??
                (self
                    ? MemberAccountStatus.selfUnlinked
                    : MemberAccountStatus.unlinked),
          ).toJson(),
        );
      case ['api', 'memberAccount', 'makeMain']:
        mainBearers.add(request.headers['authorization']!);
        if (mainAuthFailure case final status?) {
          return _json({'status': 'authenticationFailed'}, status);
        }
        return _json(
          MemberAccountMutation(
            status: refuseMain
                ? MemberAccountStatus.refused
                : MemberAccountStatus.mainChanged,
          ).toJson(),
        );
    }
    if (refusedResponse case final refuse?
        when request.url.pathSegments.last == refusedRoute) {
      return refuse();
    }
    switch (request.url.pathSegments.last) {
      case 'native-return':
        return _json({'nativeReturn': 1});
      case 'character-allow':
      case 'begin':
        if ((jsonDecode(request.body) as Map<String, Object?>)['link'] ==
            true) {
          linkRequests.add(request);
          if (refuseLinkStart) return _json({'status': 'blocked'}, 403);
        }
        return _json({
          'attemptId': 'a' * 43,
          'nativeReturn': 1,
          'delivery': 'code',
          'authorizationUrl': 'https://login.eveonline.com/authorize',
        });
      case 'complete':
        if ((jsonDecode(request.body) as Map<String, Object?>)['link'] ==
            true) {
          linkRequests.add(request);
          if (refuseLink) return _json({'status': 'blocked'}, 403);
          return _json({'status': 'linked'});
        }
        return _json({...pilot, 'session': (++signIns == 1 ? 'b' : 'c') * 43});
      case 'viewer':
        viewerBearers.add(request.headers['authorization']!);
        await viewerReply?.future;
        if (viewerFailure case final status?) {
          return _json({
            'status': status == 401 ? 'signInRequired' : 'unavailable',
          }, status);
        }
        return _json({...pilot, 'holder': ?viewerHolder});
      case 'sign-out':
        revocations.add(request.headers['authorization']!);
        if (loseRevoke && revocations.length == 1) {
          throw http.ClientException('lost acknowledgment');
        }
        return _json({'status': 'signedOut'});
      default:
        fail('unexpected request: ${request.url.path}');
    }
  }
}

final class _HistoryRequests {
  final requests = <({String bearer, EsiCallLogCursor? after})>[];
  final pages = <Completer<EsiCallLogPage>>[];
}

final class _History implements CallLogAccess {
  _History(this._log, this._bearer);

  final _HistoryRequests _log;
  final String _bearer;

  @override
  Future<EsiCallLogPage> own(EsiCallLogCursor? after) {
    _log.requests.add((bearer: _bearer, after: after));
    final page = Completer<EsiCallLogPage>();
    _log.pages.add(page);
    return page.future;
  }

  @override
  Future<EsiRouteCountPage> totals() async => fail('not an administrator');
}

final class _Solo implements DesktopAccount {
  final result = Completer<SkillsRead>();
  var reads = 0;

  @override
  final clientId = 'solo-fixture';

  @override
  final pilot = const AccountPilot(
    characterId: '999',
    name: 'Solo Pilot',
    holder: 'solo',
    desktopSkills: DesktopSkills.authorized,
  );

  @override
  Future<SkillsRead> skills() {
    reads++;
    return result.future;
  }

  @override
  bool permitsServerGrant(String characterId) => true;

  @override
  bool ownsReservationFor(String origin, String characterId) => false;

  @override
  bool canReturnTo(String origin, String characterId) => false;

  @override
  DesktopRegistrationResult configure(String clientId) =>
      fail('unexpected configure');

  @override
  Future<AccountNotice> identify() => fail('unexpected identify');

  @override
  Future<AccountNotice> authorizeSkills({SavedTakeSource? source}) =>
      fail('unexpected authorize');

  @override
  Future<AccountNotice> disableSkills() => fail('unexpected disable');

  @override
  Future<AccountNotice> take(HolderRemote remote) => fail('unexpected take');

  @override
  Future<AccountNotice> returnTo(HolderRemote remote) =>
      fail('unexpected return');

  @override
  void cancel() {}

  @override
  Future<void> close() async {}
}
