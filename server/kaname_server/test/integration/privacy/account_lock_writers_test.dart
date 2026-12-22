// Design A3: every writer that changes a delivery subject takes the account
// row lock first, so a send-time check, which takes that row FOR SHARE, waits
// for it. One regression test per writer. Each holds the real writer right
// after its account lock, starts a send-time check, and observes the check
// queued behind the writer's backend in Postgres. Nothing waits for a
// duration; the only real-time limit is the hang guard.
//
// The refresh and grant-approval writers need the vault and grant harness
// and are covered in esi/connected_sso_test.dart ("the send-time account lock
// waits for ...").
@Tags(['settlement-gate'])
library;

import 'dart:async';

import 'package:kaname_server/src/esi/esi_call_log_store.dart';
import 'package:kaname_server/src/esi/member_accounts.dart';
import 'package:kaname_server/src/privacy/privacy_scope.dart';
import 'package:serverpod/serverpod.dart';
import 'package:test/test.dart';

import '../support/account_change.dart';
import '../support/cookie_session_pod.dart';
import '../support/observed_database_session.dart';
import '../support/scoped_fixture.dart';
import '../support/unlink_snapshot.dart';

void main() {
  late ScopedFixture f;

  setUp(() async {
    f = ScopedFixture();
    await f.start();
  });

  /// Pauses one real writer right after it takes the account lock.
  final holds = <_Hold>[];
  tearDown(() {
    for (final hold in holds) {
      hold.letGo();
    }
    holds.clear();
  });

  _Hold newHold() {
    final hold = _Hold();
    holds.add(hold);
    return hold;
  }

  /// Opens a stream for [watcher] that reads a receipt of [character], starts
  /// the writer, and proves the stream's check waits for the writer.
  Future<void> checkWaitsFor({
    required ({CookiePilot pilot, LiveViewer viewer}) watcher,
    required int character,
    required Future<Object?> Function(_Hold hold) writer,
  }) async {
    final receipt = await f.addReceipt(watcher.viewer.account, character);
    final readDone = Completer<void>();
    final checkLocked = Completer<void>();
    final hold = newHold();
    final ended = Ticks();
    final inbox = f.open(
      watcher.viewer,
      hooks: ScopedDeliveryHooks(
        runEnded: ended.tick,
        afterRead: () async {
          if (hold.held.isCompleted && !readDone.isCompleted) {
            readDone.complete();
          }
        },
        afterLocks: (_) async {
          if (hold.held.isCompleted && !checkLocked.isCompleted) {
            checkLocked.complete();
          }
        },
      ),
    );
    expect(await inbox.next(), [receipt]);
    await ended.atLeast(1);

    final writing = writer(hold);
    final pid = await Future.any([
      hold.held.future,
      writing.then<int>(
        (_) => fail('The writer finished without holding the account lock'),
        onError: (Object error) =>
            fail('The writer failed before holding the account lock: $error'),
      ),
    ]);
    await f.wake(watcher.viewer.account);
    await readDone.future;
    await f.untilBlockedBy(pid, checkLocked.future);
    expect(inbox.arrived, hasLength(1), reason: 'nothing is sent meanwhile');

    hold.letGo();
    await writing;
    await ended.atLeast(2);
    expect(
      [for (final value in inbox.arrived.skip(1)) ...value],
      isNot(contains(receipt)),
      reason: 'the subject left the account, so its data is never sent again',
    );
  }

  /// Runs [action] on a session paused by [hold] after its account lock.
  Future<T> paused<T>(_Hold hold, Future<T> Function(Session) action) =>
      f.use((s) async {
        final observed = hold.observe(s);
        try {
          return await action(observed);
        } finally {
          await observed.close();
        }
      });

  Future<MemberActor> actorOf(Session s, CookiePilot pilot) async {
    final current = (await f.cookies.sessions.viewer(s, pilot.bearer))!;
    return (
      account: current.accountId,
      session: current.sessionId,
      character: current.identity.characterId,
      live: LiveViewer.forTest(current.accountId, current.sessionId),
    );
  }

  MemberAccounts accounts() =>
      MemberAccounts(f.cookies.sessions, EsiCallLogStore());

  group('the send-time check waits for the writer that changes a subject', () {
    test('unlink', () async {
      final a = await f.signIn(409);
      await f.addAlt(a.viewer.account, 410);
      await checkWaitsFor(
        watcher: a,
        character: 410,
        writer: (hold) => paused(
          hold,
          (s) async => statusOf(
            accounts().unlink(
              s,
              byId(await actorOf(s, a.pilot)),
              410,
              await keepAccess(s, 410),
            ),
          ),
        ),
      );
      expect(await _accountOf(f, 410), isNull);
    }, timeout: scopedHangGuard);

    test('Undo', () async {
      final a = await f.signIn(409);
      final claims = await f.cookies.claims(411, owner: 'owner-411');
      final linked = await f.use(
        (s) async => linkIssuedOf(
          s,
          linkAs(
            accounts(),
            s,
            await actorOf(s, a.pilot),
            claims,
            claims.expiresAt,
            () => f.cookies.now,
            f.cookies.sessions.registerBrowserAttempt(),
            issueUndo: true,
          ),
        ),
      );
      expect(linked.result, isA<Linked>());
      final proof = linked.proof!;
      await checkWaitsFor(
        watcher: a,
        character: 411,
        writer: (hold) => paused(
          hold,
          (s) async => undoOf(
            accounts().undo(s, byId(await actorOf(s, a.pilot)), 411, proof),
          ),
        ),
      );
      expect(await _accountOf(f, 411), isNull);
    }, timeout: scopedHangGuard);

    // Absorption and transfer during a link move a character off another
    // account, so the watcher is that other account.
    for (final transfer in [false, true]) {
      test(transfer ? 'transfer during link' : 'absorption', () async {
        final mover = await f.signIn(409);
        final other = await f.signIn(
          500,
          owner: transfer ? 'before' : 'owner-500',
        );
        final claims = await f.cookies.claims(
          500,
          owner: transfer ? 'after' : 'owner-500',
        );
        await checkWaitsFor(
          watcher: other,
          character: 500,
          writer: (hold) => paused(
            hold,
            (s) async => linkOf(
              linkAs(
                accounts(),
                s,
                await actorOf(s, mover.pilot),
                claims,
                claims.expiresAt,
                () => f.cookies.now,
                f.cookies.sessions.registerBrowserAttempt(),
              ),
            ),
          ),
        );
        expect(
          await _accountOf(f, 500),
          transfer ? isNull : mover.viewer.account,
        );
      }, timeout: scopedHangGuard);
    }

    test('sign-in', () async {
      final a = await f.signIn(409);
      await f.addAlt(a.viewer.account, 410);
      await checkWaitsFor(
        watcher: a,
        character: 410,
        writer: (hold) {
          f.cookies.observe = hold.observe;
          return f.cookies.signIn(410, owner: 'new-owner');
        },
      ).whenComplete(() => f.cookies.observe = null);
      expect(await _accountOf(f, 410), isNot(a.viewer.account));
    }, timeout: scopedHangGuard);
  });
}

/// Where [character] is linked now.
Future<int?> _accountOf(ScopedFixture f, int character) => f.use(
  (s) async =>
      (await s.db.unsafeQuery(
            'SELECT "accountId" FROM esi_identity '
            'WHERE "characterId" = @c::bigint',
            parameters: QueryParameters.named({'c': character}),
          )).single.single
          as int?,
);

/// A writer held after its account lock until [letGo].
final class _Hold {
  final held = Completer<int>();
  final _release = Completer<void>();

  /// Lets the writer continue.
  void letGo() {
    if (!_release.isCompleted) _release.complete();
  }

  /// Wraps [source] so its first account lock pauses the writer.
  ObservedDatabaseSession observe(Session source) => ObservedDatabaseSession(
    source,
    afterAccountLock: (tx) async {
      if (held.isCompleted) return;
      final pid = await source.db.unsafeQuery(
        'SELECT pg_backend_pid()',
        transaction: tx,
      );
      held.complete(pid.single.single! as int);
      await _release.future;
    },
  );
}
