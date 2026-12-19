// The settlement gate (privacy-scope design D4, "Commit outcome unknown").
// The outstanding writers are real Postgres transactions held open on direct
// connections; the gate's watermark and polls run against the real database;
// its retry schedule runs on the injected clock. Assertions are on admission
// results, poll and attempt counts, never on elapsed time.
@Tags(['settlement-gate'])
library;

import 'package:kaname_core/kaname_core.dart';
import 'package:kaname_server/src/generated/protocol.dart'
    show MemberAccountStatus;
import 'package:kaname_server/src/privacy/privacy_scope.dart';
import 'package:kaname_server/src/privacy/settlement_gate.dart';
import 'package:postgres/postgres.dart' as pg;
import 'package:test/test.dart';

import '../support/cookie_session_pod.dart';
import '../support/scoped_fixture.dart';

void main() {
  late ScopedFixture f;
  late ({LiveViewer viewer, CookiePilot pilot}) a;
  // What the boot settlement already used.
  late int bootOpens;
  late int bootPolls;
  late int bootMarks;

  setUp(() async {
    f = ScopedFixture();
    await f.start();
    a = await f.signIn(409);
    bootOpens = f.opens;
    bootPolls = f.gate.polls;
    bootMarks = f.gate.watermarkAttempts;
  });

  GatePair pair() => (a.viewer.account, DataClass.charactersAndAlts);
  ScopedMessage message() =>
      ScopedMessage(DataClass.charactersAndAlts, a.viewer.account);

  /// A transaction of a writer that has written and not yet ended, as an old
  /// process's commit or a commit with a lost acknowledgment would be.
  Future<
    ({
      int receipt,
      Future<void> Function() commit,
      Future<void> Function() rollback,
    })
  >
  writer() async {
    final connection = await f.connect('kaname-test-writer');
    addTearDown(connection.close);
    await connection.execute('BEGIN');
    final rows = await connection.execute(
      pg.Sql.named('''
        INSERT INTO esi_call_log_entry
          ("recordedAt", operation, outcome, status, cost, "latencyMicros",
           bucket, "memberId", "characterId", "accountExcluded",
           "ownershipGeneration")
        VALUES (now() AT TIME ZONE 'UTC', 'op', 'ok', 200, 1, 1, 'b',
           @account, 409, false, 0)
        RETURNING id
      '''),
      parameters: {'account': a.viewer.account},
    );
    return (
      receipt: rows.single.single! as int,
      commit: () async {
        await connection.execute('COMMIT');
      },
      rollback: () async {
        await connection.execute('ROLLBACK');
      },
    );
  }

  /// Fires the retry timer and waits for the attempt it starts to end.
  Future<void> retry([SettlementGate? gate]) async {
    f.clock.elapse((gate ?? f.gate).retryEvery);
    await f.untilIdle(gate);
  }

  group('a commit whose outcome is unknown', () {
    test('lost acknowledgment closes streams and publishes nothing', () async {
      final inbox = f.open(a.viewer);
      await inbox.next();
      // Keep the gate from settling until the test has looked.
      final trapped = Barrier();
      f.beforeOpen = trapped.hold;
      await f.use(
        (s) =>
            s.db.unsafeSimpleExecute('CREATE TABLE kaname_test_ack (id int)'),
      );
      // The commit succeeds; its answer never reaches the run.
      f.wakes.afterCommit = () async => throw StateError('acknowledgment lost');
      addTearDown(() => f.wakes.afterCommit = null);
      final claims = await f.cookies.claims(409);
      final proven = ProvenCharacter.fromProof(
        claims,
        now: f.cookies.now,
        source: (account: a.viewer.account, session: a.viewer.session),
      )!;

      await expectLater(
        PrivacyScopes.mutateProven<int>(
          f.session,
          'test: change',
          proven,
          a.viewer,
          (open, _) async {
            open.beginWrite();
            open.wakeAfterCommit(message());
            await open.session.db.unsafeExecute(
              'INSERT INTO kaname_test_ack VALUES (1)',
              transaction: open.transaction,
            );
            return commit(1);
          },
        ),
        throwsA(
          isA<InternalRunFailed>().having(
            (e) => e.afterWrite,
            'afterWrite',
            isTrue,
          ),
        ),
      );

      expect(
        await f.use(
          (s) => s.db.unsafeQuery('SELECT count(*) FROM kaname_test_ack'),
        ),
        [
          [1],
        ],
        reason: 'the change is durable',
      );
      await inbox.untilClosed();
      expect(f.bus.published, isEmpty);
      expect(f.logs, anyElement(contains('change unconfirmed')));
      expect(f.admit(a.viewer), isA<ScopedRefused<List<int>>>());
      trapped.release();
      await f.gate.untilOpen(pair());
      expect(f.bus.published, isEmpty, reason: 'nothing late either');
      expect(f.admit(a.viewer), isA<ScopedAdmitted<List<int>>>());
    }, timeout: scopedHangGuard);

    for (final deferred in [true, false]) {
      test('a named rejection is a rollback, not an unknown outcome '
          '(deferred: $deferred)', () async {
        final inbox = f.open(a.viewer);
        await inbox.next();
        await f.use(
          (s) => s.db.unsafeSimpleExecute('''
            CREATE TABLE kaname_test_parent (id int PRIMARY KEY);
            CREATE TABLE kaname_test_child (parent int
              REFERENCES kaname_test_parent DEFERRABLE INITIALLY DEFERRED);
          '''),
        );
        final proven = ProvenCharacter.fromProof(
          await f.cookies.claims(409),
          now: f.cookies.now,
          source: (account: a.viewer.account, session: a.viewer.session),
        )!;
        final sealed = await PrivacyScopes.mutateProven(
          f.session,
          'test: change',
          proven,
          a.viewer,
          (open, _) async {
            open.beginWrite();
            open.wakeAfterCommit(message());
            await open.session.db.unsafeSimpleExecute(
              '${deferred ? '' : 'SET CONSTRAINTS ALL IMMEDIATE; '}'
              'INSERT INTO kaname_test_child VALUES (1)',
              transaction: open.transaction,
            );
            return commit(MemberAccountStatus.unlinked);
          },
          onForeignKeyViolation: MemberAccountStatus.refused,
        );

        expect(Delivery.outcome(sealed), MemberAccountStatus.refused);
        expect(f.bus.published, isEmpty);
        expect(f.logs, isNot(anyElement(contains('change unconfirmed'))));
        expect(f.admit(a.viewer), isA<ScopedAdmitted<List<int>>>());
        expect(inbox.closed, isFalse);
      }, timeout: scopedHangGuard);
    }

    test('the gate closes in the same synchronous step', () async {
      final inbox = f.open(a.viewer);
      await inbox.next();

      f.wakes.commitUnknown([message()]);

      expect(f.bus.active, 0, reason: 'the open stream is closed already');
      expect(f.admit(a.viewer), isA<ScopedRefused<List<int>>>());
      await inbox.untilClosed();
    }, timeout: scopedHangGuard);

    test('replacement is refused until settlement', () async {
      final held = await writer();
      final inbox = f.open(a.viewer);
      expect(await inbox.next(), isEmpty, reason: 'state A');

      f.wakes.commitUnknown([message()]);
      await inbox.untilClosed();
      await f.untilIdle();
      expect(f.admit(a.viewer), isA<ScopedRefused<List<int>>>());

      await held.commit();
      expect(
        f.admit(a.viewer),
        isA<ScopedRefused<List<int>>>(),
        reason: 'a commit alone opens nothing until the gate has polled',
      );
      await retry();
      await f.gate.untilOpen(pair());

      final replacement = f.open(a.viewer);
      expect(await replacement.next(), [held.receipt], reason: 'state B');
      expect(f.gate.polls - bootPolls, 2);
      expect(f.gate.watermarkAttempts - bootMarks, 1);
    }, timeout: scopedHangGuard);

    for (final commits in [true, false]) {
      test('newest id: the outstanding writer holds the newest assigned id '
          '(commits: $commits)', () async {
        // The writer's insert is the newest id assigned and no unrelated
        // write completes before the replacement attempt: the gate's own
        // watermark transaction is the only other one.
        final held = await writer();
        f.wakes.commitUnknown([message()]);
        await f.untilIdle();
        expect(f.admit(a.viewer), isA<ScopedRefused<List<int>>>());
        await retry();
        expect(
          f.admit(a.viewer),
          isA<ScopedRefused<List<int>>>(),
          reason: 'still outstanding after another poll',
        );

        await (commits ? held.commit() : held.rollback());
        await retry();
        await f.gate.untilOpen(pair());

        final first = f.open(a.viewer);
        expect(await first.next(), commits ? [held.receipt] : isEmpty);
      }, timeout: scopedHangGuard);
    }

    for (final commits in [true, false]) {
      test('fresh gate waits for an old-process commit or rollback '
          '(commits: $commits)', () async {
        final held = await writer();
        // The in-memory state is gone: a new gate, closed for everything.
        final fresh = f.newGate();
        fresh.start();
        expect(f.admit(a.viewer, gate: fresh), isA<ScopedRefused<List<int>>>());
        expect(
          fresh.isGated((a.viewer.account + 1, DataClass.skills)),
          isTrue,
          reason: 'boot gates every account and class',
        );
        await f.untilIdle(fresh);
        expect(f.admit(a.viewer, gate: fresh), isA<ScopedRefused<List<int>>>());

        await (commits ? held.commit() : held.rollback());
        await retry(fresh);
        await fresh.untilOpen(pair());

        final first = f.open(a.viewer, gate: fresh);
        expect(await first.next(), commits ? [held.receipt] : isEmpty);
      }, timeout: scopedHangGuard);
    }

    for (final order in ['first then second', 'second then first']) {
      test('two transactions settle in either order ($order) and the pair '
          'stays closed until both have', () async {
        final one = await writer();
        f.wakes.commitUnknown([message()]);
        await f.untilIdle();
        final two = await writer();
        f.wakes.commitUnknown([message()]);
        expect(f.gate.attempting, isFalse, reason: 'the retry is scheduled');

        final (earlier, later) = order == 'first then second'
            ? (one, two)
            : (two, one);
        await earlier.commit();
        await retry();
        expect(f.admit(a.viewer), isA<ScopedRefused<List<int>>>());

        await later.rollback();
        await retry();
        await f.gate.untilOpen(pair());
        expect(f.admit(a.viewer), isA<ScopedAdmitted<List<int>>>());
      }, timeout: scopedHangGuard);
    }

    test('one attempt at a time: a held first attempt is not joined by a '
        'second', () async {
      final held = await writer();
      final hold = Barrier();
      var first = true;
      f.beforeOpen = () {
        if (!first) return Future.value();
        first = false;
        return hold.hold();
      };

      f.wakes.commitUnknown([message()]);
      await hold.reached;
      f.wakes.commitUnknown([message()]);
      expect(f.opens - bootOpens, 1, reason: 'the second report starts none');
      expect(f.gate.attempting, isTrue);
      expect(f.admit(a.viewer), isA<ScopedRefused<List<int>>>());

      hold.release();
      await f.untilIdle();
      expect(
        f.gate.watermarkAttempts - bootMarks,
        2,
        reason: 'one watermark per round',
      );
      expect(f.admit(a.viewer), isA<ScopedRefused<List<int>>>());

      await held.commit();
      await retry();
      await f.gate.untilOpen(pair());
    }, timeout: scopedHangGuard);

    for (final (step, open) in [('watermark', 1), ('poll', 2)]) {
      test('a held $step attempt ends at its five-second budget', () async {
        final hold = Barrier();
        var opened = 0;
        f.beforeOpen = () =>
            ++opened == open ? hold.hold() : Future<void>.value();

        f.wakes.commitUnknown([message()]);
        await hold.reached;
        f.clock.elapse(const Duration(seconds: 5));
        // The abandoned connection opens late and is closed unused.
        hold.release();
        await f.untilIdle();

        expect(f.logs, anyElement(contains('did not finish within 5 s')));
        expect(f.admit(a.viewer), isA<ScopedRefused<List<int>>>());
        await retry();
        await f.gate.untilOpen(pair());
      }, timeout: scopedHangGuard);
    }

    test('a failed first attempt leaves the pair closed and retries on the '
        'schedule', () async {
      final held = await writer();
      var opened = 0;
      f.beforeOpen = () async {
        if (++opened == 1) throw StateError('database down');
      };

      f.wakes.commitUnknown([message()]);
      await f.untilIdle();
      expect(f.opens - bootOpens, 1);
      expect(f.gate.watermarkAttempts - bootMarks, 1);
      expect(f.admit(a.viewer), isA<ScopedRefused<List<int>>>());

      await retry();
      expect(f.gate.watermarkAttempts - bootMarks, 2);
      expect(f.admit(a.viewer), isA<ScopedRefused<List<int>>>());

      await held.commit();
      await retry();
      await f.gate.untilOpen(pair());
    }, timeout: scopedHangGuard);

    test('new outcomes for another pair do not keep a settled pair '
        'closed', () async {
      final other = ScopedMessage(DataClass.skills, a.viewer.account);
      int? openedAt;
      var opens = 0;
      f.beforeOpen = () async {
        if (!f.gate.isGated(pair())) openedAt ??= opens;
        if (++opens <= 6) f.wakes.commitUnknown([other]);
      };
      f.wakes.commitUnknown([message()]);
      await f.untilIdle();
      expect(openedAt, lessThanOrEqualTo(2), reason: 'polled between marks');
    }, timeout: scopedHangGuard);

    test('a second unknown outcome while an earlier recovery finishes keeps '
        'the pair closed', () async {
      final one = await writer();
      final hold = Barrier();
      var opened = 0;
      f.beforeOpen = () {
        // The first open is the watermark, the second is the poll.
        return ++opened == 2 ? hold.hold() : Future.value();
      };
      f.wakes.commitUnknown([message()]);
      await hold.reached;
      await one.commit();
      final two = await writer();

      f.wakes.commitUnknown([message()]);
      hold.release();
      await f.untilIdle();
      expect(
        f.admit(a.viewer),
        isA<ScopedRefused<List<int>>>(),
        reason: 'the earlier watermark passed, the later one has not',
      );

      await two.commit();
      await retry();
      await f.gate.untilOpen(pair());
    }, timeout: scopedHangGuard);

    test(
      'a failing poll keeps the gate closed, one attempt at a time',
      () async {
        var failing = false;
        f.beforeOpen = () async {
          if (failing) throw StateError('database down');
        };
        f.wakes.commitUnknown([message()]);
        failing = true;
        // The watermark attempt may already have started; let it end first.
        await f.untilIdle();

        final opens = f.opens;
        final polls = f.gate.polls;
        for (var round = 1; round <= 3; round++) {
          await retry();
          expect(f.gate.attempting, isFalse);
          expect(f.opens, opens + round, reason: 'one attempt per retry');
          expect(f.admit(a.viewer), isA<ScopedRefused<List<int>>>());
        }
        expect(f.gate.polls - polls, 3);

        failing = false;
        await retry();
        await f.gate.untilOpen(pair());
      },
      timeout: scopedHangGuard,
    );

    test('a gate that stays closed names its wait once a minute', () async {
      await writer();
      f.wakes.commitUnknown([message()]);
      await f.untilIdle();
      for (var i = 0; i < 30; i++) {
        await retry();
      }
      expect(
        f.logs.where((l) => l.contains('waiting for earlier transactions')),
        hasLength(3),
        reason: '31 retries of five seconds make three minute marks',
      );
    }, timeout: scopedHangGuard);
  });
}
