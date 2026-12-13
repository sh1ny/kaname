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
