import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'support/web_session_support.dart';

void main() {
  late FakeBrowserServer server;
  late WebTab tab;
  setUp(() async {
    server = FakeBrowserServer()..signIn(refOf('a'));
    tab = await WebTab.open(server);
  });

  Future<({Completer<void> release, Future<void> check})> hold() async {
    final arrived = Completer<void>();
    final release = server.holdViewer = Completer<void>();
    server.viewerArrived = arrived.complete;
    final check = tab.notifier.checkSession(tab.session!);
    await Future.any([
      arrived.future,
      check.then<void>((_) => fail('No viewer request')),
    ]);
    server.holdViewer = null;
    server.viewerArrived = null;
    return (release: release, check: check);
  }

  test('Concurrent refusals for one session', () async {
    server.cookie = null;
    final first = await hold();
    final second = tab.notifier.checkSession(tab.session!);
    first.release.complete();
    await Future.wait([first.check, second]);
    expect(tab.viewerChecks, 2);
    expect(tab.session, isNull);
  });

  for (final olderFirst in [true, false]) {
    test(
      olderFirst
          ? 'A focus check adopts another session during a refusal check'
          : 'B finishes before the old refusal',
      () async {
        final a = tab.session!;
        server.cookie = null;
        final old = await hold();
        server.signIn(refOf('b'));
        await tab.notifier.checkViewer();
        final b = tab.session!;
        expect(tab.shownRef, refOf('b'));
        await tab.notifier.checkSession(a);
        server.signIn(refOf('c'));
        final next = server.holdViewer = Completer<void>();
        final bCheck = tab.notifier.checkSession(b);
        if (olderFirst) {
          old.release.complete();
          await old.check;
        }
        expect(tab.shownRef, refOf('b'));
        final shared = tab.notifier.checkSession(b);
        next.complete();
        if (!olderFirst) {
          // B's callers must not depend on the held response for A.
          try {
            expect(bCheck, isNot(same(old.check)));
            await Future.wait([bCheck, shared]);
            expect(tab.shownRef, refOf('c'));
          } finally {
            old.release.complete();
            await old.check;
          }
        } else {
          await Future.wait([bCheck, shared]);
        }
        expect(tab.viewerChecks, 4);
        expect(tab.shownRef, refOf('c'));
      },
    );
  }

  test('A reload of the same credential cannot discard a refusal', () async {
    final captured = tab.session!;
    server.cookie = null;
    final first = await hold();
    server.signIn(refOf('a'));
    await tab.notifier.reloadViewer();
    expect(tab.session, isNot(same(captured)));
    final second = tab.notifier.checkSession(tab.session!);
    first.release.complete();
    await Future.wait([first.check, second]);
    expect(tab.viewerChecks, 3);
    expect(tab.session, isNull);
  });

  test(
    'A late refusal captured before a same-credential reload still checks',
    () async {
      final captured = tab.session!;
      await tab.notifier.reloadViewer();
      server.cookie = null;
      await tab.notifier.checkSession(captured);
      expect(tab.session, isNull);
    },
  );
}
