import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kaname_app/esi_sso/logic/account.dart';
import 'package:kaname_app/esi_sso/logic/sessions.dart';
import 'package:kaname_app/server/data/server_address.dart';
import 'package:kaname_app/server/logic/server_target.dart';

import 'support/session_entries.dart';
import 'support/web_session_support.dart';

const _list = '/auth/esi/sessions';
const _end = '/auth/esi/revoke-session';

void main() {
  late FakeBrowserServer server;
  late WebTab tab;
  late SessionsNotifier actions;
  late SessionsState Function() read;
  late void Function() leave;
  final shown = [signInRow(0), signInRow(2), signInRow(1)];
  setUp(() async {
    server = FakeBrowserServer()..signIn(refOf('a'));
    server.routes[_list] = (_) => json(signIns(shown));
    tab = await WebTab.open(server);
    final view = tab.container.listen(sessionsProvider, (_, _) {});
    read = view.read;
    leave = view.close;
    actions = tab.container.read(sessionsProvider.notifier);
    await settle();
    expect(read().rows, hasLength(3));
  });

  test('A late page arrives after a viewer change', () async {
    final delayed = Completer<http.Response>();
    final sent = Completer<void>();
    server.routes[_list] = (_) {
      sent.complete();
      return delayed.future;
    };
    final old = actions.refresh();
    await sent.future;
    server.signIn(refOf('b'));
    server.routes[_list] = (_) => json(signIns([signInRow(0, name: 'B')]));
    await tab.notifier.checkViewer();
    await settle();
    delayed.complete(json(signIns(shown)));
    await old;
    expect(read().rows.single.characterName, 'B');
    await tab.notifier.checkViewer();
    await settle();
    expect(server.to(_list), hasLength(3));
  });

  test(
    'Fence a pending row on server change before the viewer resets',
    () async {
      var base = webServerBase;
      final container = ProviderContainer.test(
        overrides: [
          serverTargetProvider.overrideWithBuild(
            (_, _) => ConfiguredServer(base),
          ),
          accountProvider.overrideWithBuild(
            (_, _) => AccountIdle(connected: tab.session),
          ),
        ],
      );
      final ready = Completer<void>();
      final view = container.listen(sessionsProvider, (_, next) {
        if (next is SessionsReady && !ready.isCompleted) {
          ready.complete();
        }
      });
      await ready.future;
      final sent = Completer<void>();
      final late = Completer<http.Response>();
      server.routes[_end] = (_) {
        sent.complete();
        return late.future;
      };
      final result = container
          .read(sessionsProvider.notifier)
          .remove(sessionKey(1));
      await sent.future;
      base = Uri.parse('https://other.invalid/api/');
      container.invalidate(serverTargetProvider);
      expect(view.read(), isA<SessionsHidden>());
      late.complete(json({'status': 'revoked'}));
      expect(await result, isNull);
      expect(view.read(), isA<SessionsHidden>());
    },
  );

  for (final reason in ['membership', 'credential', 'leave', 'sign out']) {
    test('Fence a pending row on $reason', () async {
      final late = Completer<http.Response>();
      final sent = Completer<void>();
      server.routes[_end] = (_) {
        sent.complete();
        return late.future;
      };
      final result = actions.remove(sessionKey(1));
      await sent.future;
      expect(read().actions[sessionKey(1)], RowAction.sending);
      await actions.remove(sessionKey(1));
      expect(server.to(_end), hasLength(1));
      final refreshed = Completer<void>();
      if (reason == 'membership' || reason == 'credential') {
        tab.container.listen(sessionsProvider, (_, next) {
          if (next is SessionsReady && !refreshed.isCompleted) {
            refreshed.complete();
          }
        });
      }
      switch (reason) {
        case 'membership':
          tab.container.read(membershipEpochProvider.notifier).advance();
        case 'credential':
          server.signIn(refOf('b'));
          await tab.notifier.checkViewer();
        case 'leave':
          leave();
        case 'sign out':
          await tab.notifier.signOut();
      }
      await tab.container.pump();
      if (reason == 'membership' || reason == 'credential') {
        // The new view cannot inherit a pending action from the old rows.
        expect(read().actions, isEmpty);
        await refreshed.future;
      }
      late.complete(json({'status': 'revoked'}));
      expect(await result, isNull);
      if (reason == 'leave') {
        final reopened = tab.container.listen(sessionsProvider, (_, _) {});
        expect(reopened.read(), isA<SessionsLoading>());
        await settle();
        expect(reopened.read().rows, hasLength(3));
        expect(server.to(_list), hasLength(2));
      } else if (reason == 'sign out') {
        expect(read(), isA<SessionsHidden>());
      } else {
        expect(read().rows.map((r) => r.key), contains(sessionKey(1)));
        expect(read().actions, isEmpty);
      }
    });
  }

  const bulk = '/auth/esi/revoke-others';
  for (final resultFirst in [true, false]) {
    test('An alt joins during sign-out: result first $resultFirst', () async {
      final done = Completer<http.Response>();
      final join = Completer<http.Response>();
      final sent = Completer<void>();
      server.routes[bulk] = (_) => done.future;
      final request = actions.signOutOthers();
      server.routes[_list] = (_) {
        sent.complete();
        return join.future;
      };
      tab.container.read(membershipEpochProvider.notifier).advance();
      await sent.future;
      server.routes[_list] = (_) => json(signIns([signInRow(0)]));
      if (!resultFirst) {
        join.complete(json(signIns(shown)));
        await settle();
      }
      done.complete(json({'status': 'revokedOthers'}));
      await request;
      if (resultFirst) join.complete(json(signIns(shown)));
      await settle();
      expect(server.to(_list), hasLength(3));
      expect(server.to(bulk), hasLength(1));
      expect(read().rows.single.current, isTrue);
      expect(
        tab.container.read(bulkSignOutProvider).outcome,
        BulkOutcome.committed,
      );
    });
  }
  test('A different credential takes over', () async {
    final done = Completer<http.Response>();
    final sent = Completer<void>();
    server.routes[bulk] = (_) {
      sent.complete();
      return done.future;
    };
    final request = actions.signOutOthers();
    await sent.future;
    await actions.signOutOthers();
    expect(server.to(bulk), hasLength(1));
    server.signIn(refOf('b'));
    await tab.notifier.checkViewer();
    done.complete(json({'status': 'revokedOthers'}));
    await request;
    await settle();
    expect(tab.container.read(bulkSignOutProvider).outcome, BulkOutcome.idle);
    expect(read().rows, hasLength(3));
    expect(server.to(_list), hasLength(2));
  });
  for (final single in ['revoked', 'absent', 'busy', 'lost']) {
    for (final all in ['revokedOthers', 'busy', 'lost']) {
      for (final rowFirst in [true, false]) {
        test(
          'A bulk refusal restores a row outcome: $single, $all, row first $rowFirst',
          () async {
            final row = Completer<http.Response>();
            final done = Completer<http.Response>();
            final started = Completer<void>();
            final sent = Completer<void>();
            server.routes[_end] = (_) {
              started.complete();
              return row.future;
            };
            server.routes[bulk] = (_) {
              sent.complete();
              return done.future;
            };
            server.routes[_list] = (_) => json(signIns([signInRow(0)]));
            final key = sessionKey(1);
            final one = actions.remove(key);
            await started.future;
            final multiple = actions.signOutOthers();
            await sent.future;
            http.Response reply(String status) => json(
              {'status': status},
              status == 'busy'
                  ? 429
                  : status == 'lost'
                  ? 502
                  : 200,
            );
            if (rowFirst) {
              row.complete(reply(single));
              await settle();
              expect(read().rows, hasLength(3));
              expect(read().actions[key], RowAction.sending);
            }
            done.complete(reply(all));
            await multiple;
            if (!rowFirst) row.complete(reply(single));
            final feedback = await one;
            await settle();
            expect(server.to(bulk), hasLength(1));
            expect(server.to(_end), hasLength(1));
            if (all == 'busy') {
              expect(feedback, isNotNull);
              expect(
                read().rows.map((r) => r.key).contains(key),
                single == 'busy' || single == 'lost',
              );
              expect(read().actions[key], switch (single) {
                'lost' => RowAction.check,
                'busy' => RowAction.retry,
                _ => null,
              });
            } else {
              expect(feedback, isNull);
              expect(read().actions, isEmpty);
              expect(read().rows, hasLength(all == 'lost' ? 3 : 1));
            }
          },
        );
      }
    }
  }
  test('Concurrent actions settle by key, not position', () async {
    final first = Completer<http.Response>();
    final sent = Completer<void>();
    server.routes[_end] = (_) {
      sent.complete();
      return first.future;
    };
    final held = actions.remove(sessionKey(2));
    await sent.future;
    server.routes[_end] = (_) => json({'status': 'absent'});
    await actions.remove(sessionKey(1));
    expect(read().rows.last.key, sessionKey(2));
    first.complete(json({'status': 'busy'}, 429));
    await held;
    expect(read().actions, {sessionKey(2): RowAction.retry});
    await actions.remove(sessionKey(0));
    await actions.remove(sessionKey(1));
    expect(server.to(_end), hasLength(2));
  });
  test('A lost sign-out is checked by reading, never replayed', () async {
    server.routes[_end] = (_) => throw http.ClientException('lost');
    await actions.remove(sessionKey(1));
    expect(read().actions[sessionKey(1)], RowAction.check);
    await actions.remove(sessionKey(1));
    await actions.refresh();
    expect(server.to(_end), hasLength(1));
    expect(server.to(_list), hasLength(2));
    expect(read().actions, isEmpty);
  });
  test(
    'The list and row both check the viewer on an unreadable refusal',
    () async {
      server.routes[_end] = (_) => http.Response('?', 409);
      await actions.remove(sessionKey(1));
      expect(tab.viewerChecks, 2);
      expect(read().actions[sessionKey(1)], RowAction.retry);
      server.routes[_list] = (_) => http.Response('?', 401);
      server.cookie = null;
      await actions.refresh();
      expect(tab.viewerChecks, 3);
      expect(read(), isA<SessionsHidden>());
    },
  );
  test(
    'A refresh captured before revocation cannot restore the entry',
    () async {
      final sampled = Completer<void>();
      final reply = Completer<http.Response>();
      server.routes[_list] = (_) {
        sampled.complete();
        return reply.future;
      };
      server.routes[_end] = (_) => json({'status': 'revoked'});
      final refresh = actions.refresh();
      await sampled.future;
      await actions.remove(sessionKey(1));
      expect(read().rows.map((r) => r.key), [0, 2].map(sessionKey));
      reply.complete(json(signIns(shown)));
      await refresh;
      expect(read().rows.map((r) => r.key), [0, 2].map(sessionKey));
    },
  );
  test('A pending continuation never resurrects a removed row', () async {
    final first = [signInRow(0), for (var i = 8; i >= 4; i--) signInRow(i)];
    server.routes[_list] = (_) => json(signIns(first, more: true));
    await actions.refresh();
    final next = Completer<http.Response>();
    server.routes[_list] = (_) => next.future;
    final page = actions.more();
    server.routes[_end] = (_) => json({'status': 'revoked'});
    await actions.remove(sessionKey(7));
    next.complete(json(signIns([signInRow(2)])));
    await page;
    expect(read().rows.map((r) => r.key), [0, 8, 6, 5, 4, 2].map(sessionKey));
  });
}
