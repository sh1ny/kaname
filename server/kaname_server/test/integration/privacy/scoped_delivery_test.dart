// Scoped delivery (privacy-scope design D4, D12; realtime-bus delta). Every
// ordering below is forced with event barriers or Postgres lock observation;
// nothing waits for a duration, and the only real-time limit is the hang
// guard.
@Tags(['settlement-gate'])
library;

import 'dart:async';

import 'package:kaname_core/kaname_core.dart';
import 'package:kaname_server/src/esi/sso_sessions.dart';
import 'package:kaname_server/src/privacy/privacy_scope.dart';
import 'package:serverpod/serverpod.dart';
import 'package:test/test.dart';

import '../support/scoped_fixture.dart';

void main() {
  late ScopedFixture f;

  setUp(() async {
    f = ScopedFixture();
    await f.start();
  });

  /// The number of a backend inside [transaction].
  Future<int> pidOf(Transaction transaction) async =>
      (await f.session.db.unsafeQuery(
            'SELECT pg_backend_pid()',
            transaction: transaction,
          )).single.single!
          as int;

  /// A writer as every membership writer is (design A3): it takes the account
  /// row `FOR UPDATE`, changes the subject, and holds its commit until
  /// released. Returns the writer's backend once it holds the lock.
  Future<({int pid, void Function() commit, Future<void> done})> unlinking(
    int account,
    int character,
  ) async {
    final held = Completer<int>();
    final release = Completer<void>();
    addTearDown(() {
      if (!release.isCompleted) release.complete();
    });
    final done = f.use(
      (s) => s.db.transaction((tx) async {
        await SsoSessions.lockAccountMains(Opener.forTest(s, tx), account);
        await s.db.unsafeExecute(
          'UPDATE esi_identity SET "accountId" = NULL, '
          '"ownershipGeneration" = "ownershipGeneration" + 1 '
          'WHERE "characterId" = @c::bigint',
          parameters: QueryParameters.named({'c': character}),
          transaction: tx,
        );
        held.complete(await pidOf(tx));
        await release.future;
      }),
    );
    final pid = await Future.any([held.future, done.then((_) => -1)]);
    expect(pid, isNot(-1), reason: 'The writer ended before it held the lock');
    return (pid: pid, commit: release.complete, done: done);
  }

  group('scoped messages reach only viewers the scope allows', () {
    test('wake-up reaches only its own account', () async {
      final a = await f.signIn(409);
      final b = await f.signIn(500, owner: 'other');
      var aWakes = 0;
      var bWakes = 0;
      final inA = f.open(
        a.viewer,
        hooks: ScopedDeliveryHooks(wakeProcessed: (_) => aWakes++),
      );
      final inB = f.open(
        b.viewer,
        hooks: ScopedDeliveryHooks(wakeProcessed: (_) => bWakes++),
      );
      await inA.next();
      await inB.next();

      await f.wake(a.viewer.account);
      await inA.next();
      expect((aWakes, bWakes), (1, 0));

      await f.wake(b.viewer.account);
      await inB.next();
      expect((aWakes, bWakes), (1, 1));
    }, timeout: scopedHangGuard);

    test('messages during a read coalesce into one more read', () async {
      final a = await f.signIn(409);
      final hold = Barrier();
      var reads = 0;
      final processed = Ticks();
      final ended = Ticks();
      final inbox = f.open(
        a.viewer,
        reader: f.receipts(
          afterRead: (_) async {
            if (++reads == 1) await hold.hold();
          },
        ),
        hooks: ScopedDeliveryHooks(
          wakeProcessed: (_) => processed.tick(),
          runEnded: ended.tick,
        ),
      );
      await hold.reached;
      for (var i = 0; i < 3; i++) {
        await f.wake(a.viewer.account);
      }
      await processed.atLeast(3);
      hold.release();

      expect(await inbox.next(), isEmpty);
      // Counted once the run has nothing in flight and nothing pending.
      await ended.atLeast(1);
      expect(reads, 2, reason: 'the held read and exactly one more');
      expect(inbox.arrived, hasLength(1));
    }, timeout: scopedHangGuard);

    test('a stream reads nothing until it is listened to', () async {
      final a = await f.signIn(409);
      final events = <String>[];
      final processed = Ticks();
      final ended = Ticks();
      final admitted = f.admit(
        a.viewer,
        reader: f.receipts(afterRead: (_) async => events.add('read')),
        hooks: ScopedDeliveryHooks(
          wakeProcessed: (_) => processed.tick(),
          runEnded: ended.tick,
        ),
      );
      final stream = (admitted as ScopedAdmitted<List<int>>).stream;
      for (var i = 0; i < 3; i++) {
        await f.wake(a.viewer.account);
      }
      await processed.atLeast(3);
      events.add('listen');
      final inbox = Inbox(stream);

      expect(await inbox.next(), isEmpty);
      await ended.atLeast(1);
      expect(events, ['listen', 'read'], reason: 'one read, after listen');
      expect(inbox.arrived, hasLength(1));
    }, timeout: scopedHangGuard);

    test('a paused stream reads once on resume', () async {
      final a = await f.signIn(409);
      final events = <String>[];
      final processed = Ticks();
      final ended = Ticks();
      final inbox = f.open(
        a.viewer,
        reader: f.receipts(afterRead: (_) async => events.add('read')),
        hooks: ScopedDeliveryHooks(
          wakeProcessed: (_) => processed.tick(),
          runEnded: ended.tick,
        ),
      );
      await inbox.next();
      await ended.atLeast(1);
      inbox.pause();
      final receipt = await f.addReceipt(a.viewer.account, 409);
      for (var i = 0; i < 3; i++) {
        await f.wake(a.viewer.account);
      }
      await processed.atLeast(3);
      events.add('resume');
      inbox.resume();

      expect(await inbox.next(), [receipt]);
      await ended.atLeast(2);
      expect(events, ['read', 'resume', 'read']);
      expect(inbox.arrived, hasLength(2));
    }, timeout: scopedHangGuard);

    test('processed wake-up discards the held read', () async {
      final a = await f.signIn(409);
      final first = await f.addReceipt(a.viewer.account, 409);
      final hold = Barrier();
      var reads = 0;
      final processed = Ticks();
      final inbox = f.open(
        a.viewer,
        reader: f.receipts(
          afterRead: (_) async {
            if (++reads == 1) await hold.hold();
          },
        ),
        hooks: ScopedDeliveryHooks(wakeProcessed: (_) => processed.tick()),
      );
      await hold.reached;
      final second = await f.addReceipt(a.viewer.account, 409);
      await f.wake(a.viewer.account);
      await processed.atLeast(1);
      hold.release();

      expect(await inbox.next(), [first, second]);
      expect(inbox.arrived, hasLength(1), reason: 'state A is never sent');
    }, timeout: scopedHangGuard);

    test('unwatched account message is dropped', () async {
      final a = await f.signIn(409);
      var processed = 0;
      final inbox = f.open(
        a.viewer,
        hooks: ScopedDeliveryHooks(wakeProcessed: (_) => processed++),
      );
      await inbox.next();

      await f.wake(a.viewer.account + 1000);
      await f.wake(a.viewer.account, DataClass.esiRequestHistory);
      expect(processed, 0);

      await f.wake(a.viewer.account);
      await inbox.next();
      expect(processed, 1);
    }, timeout: scopedHangGuard);
  });

  group('scoped wake-ups follow commits', () {
    Future<Sealed<int>> change(
      ScopedFixture f,
      int account,
      Future<RunEnd<int>> Function(Opener open) body,
    ) async {
      final claims = await f.cookies.claims(409);
      final proven = ProvenCharacter.fromProof(
        claims,
        now: f.cookies.now,
        source: (account: account, session: 1),
      )!;
      return PrivacyScopes.mutateProven<int>(
        f.session,
        'test: change',
        proven,
        LiveViewer.forTest(account, 1),
        (open, _) => body(open),
      );
    }

    test('a proven key runs only for the session its attempt started '
        'from', () async {
      final claims = await f.cookies.claims(409);
      final ran = <String>[];
      for (final (name, source, viewer) in [
        ('sign-in key', null, LiveViewer.forTest(7, 1)),
        ('another attempt', (account: 7, session: 1), LiveViewer.forTest(7, 2)),
        ('another account', (account: 7, session: 1), LiveViewer.forTest(8, 1)),
        (
          'another request',
          (account: 7, session: 1),
          LiveViewer.forTest(7, 1, request: _OtherRequest()),
        ),
      ]) {
        final proven = ProvenCharacter.fromProof(
          claims,
          now: f.cookies.now,
          source: source,
        )!;
        expect(
          () => PrivacyScopes.mutateProven<int>(
            f.session,
            'test: change',
            proven,
            viewer,
            (open, _) async {
              ran.add(name);
              return commit(1);
            },
          ),
          throwsArgumentError,
          reason: name,
        );
      }
      expect(ran, isEmpty);
    }, timeout: scopedHangGuard);

    test('a scope mutates a proven key only from its own attempt', () async {
      final claims = await f.cookies.claims(409);
      final ran = <String>[];
      await f.session.db.transaction((tx) async {
        final scope = (await PrivacyScopes.resolve(
          f.session,
          tx,
          (open) async => LiveViewer.forTest(7, 1, transaction: tx),
        ))!;
        for (final (name, source) in [
          ('sign-in key', null),
          ('another attempt', (account: 7, session: 2)),
          ('another account', (account: 8, session: 1)),
          ('own attempt', (account: 7, session: 1)),
        ]) {
          final proven = ProvenCharacter.fromProof(
            claims,
            now: f.cookies.now,
            source: source,
          )!;
          Future<Sealed<int>> run() =>
              scope.mutate<int>('test: change', proven, (open) async {
                ran.add(name);
                return commit(1);
              });
          if (name == 'own attempt') {
            await run();
          } else {
            expect(run, throwsArgumentError, reason: name);
          }
        }
      });
      expect(ran, ['own attempt']);
    }, timeout: scopedHangGuard);

    test('rolled-back change publishes nothing', () async {
      final a = await f.signIn(409);
      final inbox = f.open(a.viewer);
      await inbox.next();

      await change(f, a.viewer.account, (open) async {
        open.wakeAfterCommit(
          ScopedMessage(DataClass.charactersAndAlts, a.viewer.account),
        );
        return abort(1);
      });
      expect(f.bus.published, isEmpty);

      await expectLater(
        change(f, a.viewer.account, (open) async {
          open.wakeAfterCommit(
            ScopedMessage(DataClass.charactersAndAlts, a.viewer.account),
          );
          throw StateError('a fault inside the run');
        }),
        throwsA(isA<InternalRunFailed>()),
      );
      expect(f.bus.published, isEmpty);
      expect(inbox.arrived, hasLength(1), reason: 'no stream re-read');
    }, timeout: scopedHangGuard);

    test('a committed change publishes only after the commit', () async {
      final a = await f.signIn(409);
      final inbox = f.open(a.viewer);
      await inbox.next();

      await change(f, a.viewer.account, (open) async {
        open.wakeAfterCommit(
          ScopedMessage(DataClass.charactersAndAlts, a.viewer.account),
        );
        expect(f.bus.published, isEmpty, reason: 'still inside the run');
        return commit(1);
      });
      expect(f.bus.published, hasLength(1));
      await inbox.next();
    }, timeout: scopedHangGuard);

    test('late wake-up sends the newer state after', () async {
      final a = await f.signIn(409);
      final held = Barrier();
      final ended = Ticks();
      var reads = 0;
      final inbox = f.open(
        a.viewer,
        hooks: ScopedDeliveryHooks(
          afterRead: () async {
            if (++reads == 1) await held.hold();
          },
          runEnded: ended.tick,
        ),
      );
      // State A is read and still awaits delivery when B commits; B's
      // wake-up is published only after A has been delivered.
      await held.reached;
      final receipt = await f.addReceipt(a.viewer.account, 409);
      held.release();
      expect(await inbox.next(), isEmpty, reason: 'state A is sent');
      await ended.atLeast(1);

      await f.wake(a.viewer.account);

      expect(await inbox.next(), [receipt], reason: 'state B follows');
      await ended.atLeast(2);
      expect(inbox.arrived, hasLength(2), reason: 'no stale A after B');
    }, timeout: scopedHangGuard);

    test('failed publish closes streams', () async {
      final a = await f.signIn(409);
      final inbox = f.open(a.viewer);
      await inbox.next();
      f.bus.failPublish = true;

      await change(f, a.viewer.account, (open) async {
        open.wakeAfterCommit(
          ScopedMessage(DataClass.charactersAndAlts, a.viewer.account),
        );
        return commit(1);
      });

      await inbox.untilClosed();
      expect(f.logs, anyElement(contains('wake-up lost')));
      expect(f.bus.active, 0, reason: 'the listener is removed');
    }, timeout: scopedHangGuard);
    test('a failed publication closes only its own pair', () async {
      final a = await f.signIn(409);
      final b = await f.signIn(410);
      final first = f.open(a.viewer);
      final second = f.open(b.viewer);
      await first.next();
      await second.next();
      final lost = ScopedMessage(DataClass.charactersAndAlts, b.viewer.account);
      f.bus.failFor = (message) => message == lost;

      await change(f, a.viewer.account, (open) async {
        open
          ..wakeAfterCommit(
            ScopedMessage(DataClass.charactersAndAlts, a.viewer.account),
          )
          ..wakeAfterCommit(lost);
        return commit(1);
      });
      await second.untilClosed();
      await first.next();
      expect(first.closed, isFalse, reason: 'its own wake-up succeeded');
    }, timeout: scopedHangGuard);

    test('a publication that fails during a send-time check sends '
        'nothing', () async {
      final a = await f.signIn(409);
      final checked = Barrier();
      final ended = Ticks();
      var checks = 0;
      final inbox = f.open(
        a.viewer,
        hooks: ScopedDeliveryHooks(
          afterChecked: (_) async {
            if (++checks == 2) await checked.hold();
          },
          runEnded: ended.tick,
        ),
      );
      await inbox.next();
      await ended.atLeast(1);
      await f.wake(a.viewer.account);
      await checked.reached;
      f.bus.failPublish = true;

      await change(f, a.viewer.account, (open) async {
        open.wakeAfterCommit(
          ScopedMessage(DataClass.charactersAndAlts, a.viewer.account),
        );
        return commit(1);
      });
      await inbox.untilClosed();
      expect(f.bus.active, 0, reason: 'the listener is removed');
      checked.release();
      await ended.atLeast(2);

      expect(inbox.arrived, hasLength(1), reason: 'nothing after the close');
      expect(f.logs, anyElement(contains('wake-up lost')));
      expect(f.logs, isNot(anyElement(contains('failed ('))));
    }, timeout: scopedHangGuard);
  });

  group('a scoped stream ends when its viewer loses the right', () {
    test('revoked idle stream closes at the next message', () async {
      final a = await f.signIn(409);
      final inbox = f.open(a.viewer);
      await inbox.next();

      await f.cookies.end(a.pilot);
      await f.wake(a.viewer.account);

      await inbox.untilClosed();
      expect(inbox.arrived, hasLength(1));
      expect(f.logs, anyElement(contains('no longer allowed')));
      expect(f.bus.active, 0);
    }, timeout: scopedHangGuard);

    test('live stream sends a second delivery', () async {
      final a = await f.signIn(409);
      final inbox = f.open(a.viewer);
      await inbox.next();

      await f.wake(a.viewer.account);
      await inbox.next();

      expect(inbox.closed, isFalse);
      expect(f.logs, isNot(anyElement(contains('no longer allowed'))));
    }, timeout: scopedHangGuard);

    test('revocation during a re-read closes the stream', () async {
      final a = await f.signIn(409);
      final hold = Barrier();
      var reads = 0;
      final processed = Ticks();
      final inbox = f.open(
        a.viewer,
        reader: f.receipts(
          afterRead: (_) async {
            if (++reads == 2) await hold.hold();
          },
        ),
        hooks: ScopedDeliveryHooks(wakeProcessed: (_) => processed.tick()),
      );
      await inbox.next();
      await f.wake(a.viewer.account);
      await hold.reached;

      await f.cookies.end(a.pilot);
      await f.wake(a.viewer.account);
      await processed.atLeast(2);
      hold.release();

      await inbox.untilClosed();
      expect(inbox.arrived, hasLength(1), reason: 'nothing after the close');
      expect(f.logs, anyElement(contains('no longer allowed')));
    }, timeout: scopedHangGuard);

    test('revocation between read and send sends nothing', () async {
      final a = await f.signIn(409);
      final hold = Barrier();
      final inbox = f.open(
        a.viewer,
        hooks: ScopedDeliveryHooks(afterRead: hold.hold),
      );
      await hold.reached;

      await f.cookies.end(a.pilot);
      hold.release();

      await inbox.untilClosed();
      expect(inbox.arrived, isEmpty);
      expect(f.logs, anyElement(contains('no longer allowed')));
    }, timeout: scopedHangGuard);

    test('revocation waits for the held send-time check', () async {
      final a = await f.signIn(409);
      final held = Completer<int>();
      final release = Completer<void>();
      addTearDown(() {
        if (!release.isCompleted) release.complete();
      });
      final sent = Barrier();
      final inbox = f.open(
        a.viewer,
        hooks: ScopedDeliveryHooks(
          afterChecked: (tx) async {
            held.complete(await pidOf(tx));
            await release.future;
          },
          afterSent: (_) => sent.hold(),
        ),
      );
      final holder = await held.future;

      final revoked = f.cookies.end(a.pilot);
      await f.untilBlockedBy(holder, revoked);
      expect(inbox.arrived, isEmpty, reason: 'not yet handed off');
      release.complete();
      await sent.reached;
      await inbox.next();
      // Design D4: the result was handed off while the check still held the
      // lock the revocation waits for.
      await f.untilBlockedBy(holder, revoked);
      sent.release();
      await revoked;
      expect(inbox.arrived, hasLength(1));
    }, timeout: scopedHangGuard);

    test('unlinked alt\'s held result is not sent when the unlink holds '
        'the account lock first', () async {
      final a = await f.signIn(409);
      await f.addAlt(a.viewer.account, 410);
      final mine = await f.addReceipt(a.viewer.account, 409);
      await f.addReceipt(a.viewer.account, 410);
      final hold = Barrier();
      final checkLocked = Completer<void>();
      final inbox = f.open(
        a.viewer,
        hooks: ScopedDeliveryHooks(
          afterRead: hold.hold,
          afterLocks: (_) async {
            if (!checkLocked.isCompleted) checkLocked.complete();
          },
        ),
      );
      await hold.reached;
      final writer = await unlinking(a.viewer.account, 410);

      hold.release();
      await f.untilBlockedBy(writer.pid, checkLocked.future);
      writer.commit();
      await writer.done;

      expect(await inbox.next(), [
        mine,
      ], reason: 'the check saw the unlink and the next read left the alt out');
      expect(inbox.arrived, hasLength(1));
    }, timeout: scopedHangGuard);

    for (final (change, sql) in [
      ('is blocked', 'blocked = true'),
      (
        'changes owner generation',
        '"ownershipGeneration" = "ownershipGeneration" + 1',
      ),
      ('moves to another account', '"accountId" = @other::bigint'),
    ]) {
      test('an alt that $change between read and send is read again', () async {
        final a = await f.signIn(409);
        final b = await f.signIn(500, owner: 'other');
        await f.addAlt(a.viewer.account, 410);
        final mine = await f.addReceipt(a.viewer.account, 409);
        await f.addReceipt(a.viewer.account, 410);
        final hold = Barrier();
        final inbox = f.open(
          a.viewer,
          hooks: ScopedDeliveryHooks(afterRead: hold.hold),
        );
        await hold.reached;
        await f.use(
          (s) => s.db.unsafeExecute(
            'UPDATE esi_identity SET $sql WHERE "characterId" = 410',
            parameters: sql.contains('@other')
                ? QueryParameters.named({'other': b.viewer.account})
                : null,
          ),
        );
        hold.release();

        expect(await inbox.next(), [mine], reason: 'the held read had the alt');
        expect(inbox.arrived, hasLength(1));
      }, timeout: scopedHangGuard);
    }

    test("a relinked alt's held result is not sent", () async {
      final a = await f.signIn(409);
      await f.addAlt(a.viewer.account, 410);
      final mine = await f.addReceipt(a.viewer.account, 409);
      final before = await f.addReceipt(a.viewer.account, 410);
      final hold = Barrier();
      final inbox = f.open(
        a.viewer,
        hooks: ScopedDeliveryHooks(afterRead: hold.hold),
      );
      await hold.reached;
      // The alt leaves and comes back with the same owner, so its account
      // and ownership generation read as before; only its membership moved.
      for (final account in [null, a.viewer.account]) {
        await f.use(
          (s) => s.db.unsafeExecute(
            'UPDATE esi_identity SET "accountId" = @account::bigint, '
            '"membershipRevision" = "membershipRevision" + 1 '
            'WHERE "characterId" = 410',
            parameters: QueryParameters.named({'account': account}),
          ),
        );
      }
      final after = await f.addReceipt(a.viewer.account, 409);
      hold.release();

      expect(await inbox.next(), [
        mine,
        before,
        after,
      ], reason: 'the held read ended before the last receipt');
      expect(inbox.arrived, hasLength(1));
    }, timeout: scopedHangGuard);

    test('an unlink that arrives while the check holds the locks waits, '
        'so the old result is sent before it', () async {
      final a = await f.signIn(409);
      await f.addAlt(a.viewer.account, 410);
      final mine = await f.addReceipt(a.viewer.account, 409);
      final alts = await f.addReceipt(a.viewer.account, 410);
      final held = Completer<int>();
      final release = Completer<void>();
      addTearDown(() {
        if (!release.isCompleted) release.complete();
      });
      final sent = Barrier();
      final inbox = f.open(
        a.viewer,
        hooks: ScopedDeliveryHooks(
          afterLocks: (tx) async {
            held.complete(await pidOf(tx));
            await release.future;
          },
          afterSent: (_) => sent.hold(),
        ),
      );
      final checker = await held.future;

      final writing = unlinking(a.viewer.account, 410);
      await f.untilBlockedBy(checker, writing);
      release.complete();
      await sent.reached;
      expect(await inbox.next(), [mine, alts]);
      // Design D4: the old result went out while the unlink still waited.
      await f.untilBlockedBy(checker, writing);
      sent.release();
      final writer = await writing;
      writer.commit();
      await writer.done;
    }, timeout: scopedHangGuard);

    test('cancel removes the listener and drops the read', () async {
      final a = await f.signIn(409);
      final hold = Barrier();
      final ended = Ticks();
      var reads = 0;
      final inbox = f.open(
        a.viewer,
        reader: f.receipts(
          afterRead: (_) async {
            if (++reads == 1) await hold.hold();
          },
        ),
        hooks: ScopedDeliveryHooks(runEnded: ended.tick),
      );
      await hold.reached;
      expect(f.bus.active, 1);

      await inbox.cancel();
      expect(f.bus.active, 0, reason: 'removed at once');
      hold.release();
      await ended.atLeast(1);

      expect(inbox.arrived, isEmpty);
      expect(f.logs, isNot(anyElement(contains('failed'))));
    }, timeout: scopedHangGuard);

    test('cancel during the send-time check sends nothing', () async {
      final a = await f.signIn(409);
      final hold = Barrier();
      final ended = Ticks();
      final inbox = f.open(
        a.viewer,
        hooks: ScopedDeliveryHooks(
          afterLocks: (_) => hold.hold(),
          runEnded: ended.tick,
        ),
      );
      await hold.reached;

      await inbox.cancel();
      hold.release();
      await ended.atLeast(1);

      expect(inbox.arrived, isEmpty);
    }, timeout: scopedHangGuard);

    test('a wake-up received during the send-time check suppresses the '
        'send and causes one more read', () async {
      final a = await f.signIn(409);
      final hold = Barrier();
      final processed = Ticks();
      var checks = 0;
      final inbox = f.open(
        a.viewer,
        hooks: ScopedDeliveryHooks(
          afterChecked: (_) async {
            if (++checks == 1) await hold.hold();
          },
          wakeProcessed: (_) => processed.tick(),
        ),
      );
      await hold.reached;
      await f.wake(a.viewer.account);
      await processed.atLeast(1);
      hold.release();

      await inbox.next();
      expect(checks, 2);
      expect(inbox.arrived, hasLength(1));
    }, timeout: scopedHangGuard);
  });

  group('an expired session met at send time', () {
    /// Moves the clock past [pilot]'s session expiry and returns the moment.
    Future<DateTime> expire(int session) async {
      final expires = await f.use(
        (s) async =>
            (await s.db.unsafeQuery(
                  'SELECT "expiresAt" FROM esi_session WHERE id = @id::bigint',
                  parameters: QueryParameters.named({'id': session}),
                )).single.single!
                as DateTime,
      );
      return expires.toUtc().add(const Duration(seconds: 1));
    }

    test('two sessions at expiry send nothing, delete durably and neither '
        'reports unavailable', () async {
      final a = await f.signIn(409);
      final holds = [Barrier(), Barrier()];
      final inboxes = [
        for (final hold in holds)
          f.open(a.viewer, hooks: ScopedDeliveryHooks(afterRead: hold.hold)),
      ];
      for (final hold in holds) {
        await hold.reached;
      }
      f.cookies.now = await expire(a.viewer.session);
      for (final hold in holds) {
        hold.release();
      }
      for (final inbox in inboxes) {
        await inbox.untilClosed();
      }

      expect(inboxes.expand((i) => i.arrived), isEmpty);
      expect(await f.cookies.sessionExists(a.pilot), isFalse);
      expect(
        f.logs.where((l) => l.contains('no longer allowed')),
        hasLength(2),
      );
      expect(f.logs, isNot(anyElement(contains('unavailable'))));
    }, timeout: scopedHangGuard);

    test('a backward clock step cannot undo the deletion', () async {
      final a = await f.signIn(409);
      final hold = Barrier();
      final inbox = f.open(
        a.viewer,
        hooks: ScopedDeliveryHooks(afterRead: hold.hold),
      );
      await hold.reached;
      final before = f.cookies.now;
      final after = await expire(a.viewer.session);
      var reads = 0;
      // The check reads the clock once and sees the expiry; every later read
      // is a backward step to before it.
      f.cookies.clockScript = () => reads++ == 0 ? after : before;
      hold.release();
      await inbox.untilClosed();
      f.cookies.clockScript = null;

      expect(inbox.arrived, isEmpty);
      expect(await f.cookies.sessionExists(a.pilot), isFalse);
      expect(f.logs, anyElement(contains('no longer allowed')));
      final again = f.open(a.viewer);
      await again.untilClosed();
      expect(again.arrived, isEmpty, reason: 'the session stays gone');
    }, timeout: scopedHangGuard);

    test('a send-time check past its statement budget sends nothing and '
        'closes as unavailable', () async {
      final a = await f.signIn(409);
      // Another transaction holds the account row the check must share.
      final holder = await f.connect('kaname-test-holder');
      addTearDown(holder.close);
      await holder.execute('BEGIN');
      await holder.execute(
        'SELECT 1 FROM member_account WHERE id = ${a.viewer.account} '
        'FOR UPDATE',
      );
      final inbox = f.open(
        a.viewer,
        // Only the check, which waits for the held row, gets the short
        // budget; the read before it keeps the normal one.
        hooks: ScopedDeliveryHooks(checkBudget: '50ms'),
      );
      await inbox.untilClosed();
      await holder.execute('ROLLBACK');

      expect(inbox.arrived, isEmpty);
      expect(f.logs, anyElement(contains('send-time check failed')));
      expect(f.logs, anyElement(contains('unavailable')));
    }, timeout: scopedHangGuard);

    test('a failed deletion commit sends nothing and closes as '
        'unavailable', () async {
      final a = await f.signIn(409);
      await f.use(
        (s) => s.db.unsafeSimpleExecute(r'''
          CREATE FUNCTION kaname_test_refuse_delete() RETURNS trigger
            LANGUAGE plpgsql AS $$ BEGIN RAISE EXCEPTION 'refused'; END $$;
          CREATE CONSTRAINT TRIGGER kaname_test_refuse_delete
            AFTER DELETE ON esi_session DEFERRABLE INITIALLY DEFERRED
            FOR EACH ROW EXECUTE FUNCTION kaname_test_refuse_delete();
        '''),
      );
      final hold = Barrier();
      final inbox = f.open(
        a.viewer,
        hooks: ScopedDeliveryHooks(afterRead: hold.hold),
      );
      await hold.reached;
      f.cookies.now = await expire(a.viewer.session);
      hold.release();
      await inbox.untilClosed();

      expect(inbox.arrived, isEmpty);
      expect(f.logs, anyElement(contains('unavailable')));
      expect(f.logs, isNot(anyElement(contains('no longer allowed'))));
      expect(await f.cookies.sessionExists(a.pilot), isTrue);
    }, timeout: scopedHangGuard);
  });
}

/// A request other than the one a proven change runs in.
final class _OtherRequest implements Session {
  @override
  Object? noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('session ${invocation.memberName}');
}
