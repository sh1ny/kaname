import 'dart:async';

import 'package:kaname_server/src/esi/esi_call_log_endpoint.dart';
import 'package:kaname_server/src/esi/esi_call_log_store.dart';
import 'package:kaname_server/src/esi/sso_sessions.dart';
import 'package:kaname_server/src/generated/protocol.dart';
import 'package:serverpod/serverpod.dart';
import 'package:test/test.dart';

import '../access_control/access_test_install.dart';
import '../support/observed_database_session.dart';
import '../support/scratch_database.dart';
import '../support/test_access.dart';
import '../test_tools/serverpod_test_tools.dart';

const _operation = 'GetCharactersCharacterIdSkills';

typedef _Pilot = ({int account, int character, int session});

void main() {
  withServerpod('Scoped ESI receipt projections', (sessions, endpoints) {
    late Session session;
    late _Pilot first;
    late _Pilot second;
    late DateTime now;

    TestSessionBuilder signed(_Pilot viewer) => sessions.copyWith(
      authentication: AuthenticationOverride.authenticationInfo(
        viewer.account.toString(),
        {},
        authId: viewer.session.toString(),
      ),
    );

    Future<_Pilot> addPilot(int character) => session.db.transaction((
      transaction,
    ) async {
      final identity = await SsoIdentityRow.db.insertRow(
        session,
        SsoIdentityRow(
          characterId: character,
          owner: 'b3duZXI=',
          characterName: 'Pilot',
          blocked: false,
        ),
        transaction: transaction,
      );
      final account = await MemberAccountRow.db.insertRow(
        session,
        MemberAccountRow(mainIdentityId: identity.id!),
        transaction: transaction,
      );
      await SsoIdentityRow.db.updateRow(
        session,
        identity.copyWith(accountId: account.id),
        transaction: transaction,
      );
      final signed = await SsoSessionRow.db.insertRow(
        session,
        SsoSessionRow(
          digest: 'test-session-$character',
          accountId: account.id!,
          identityId: identity.id!,
          expiresAt: now.add(const Duration(days: 1)),
        ),
        transaction: transaction,
      );
      return (account: account.id!, character: character, session: signed.id!);
    });

    Future<void> receipt(_Pilot viewer, DateTime at) async {
      await EsiCallLogRow.db.insertRow(
        session,
        EsiCallLogRow(
          recordedAt: at,
          operation: _operation,
          outcome: 'success',
          status: 200,
          cost: 2,
          latencyMicros: 10,
          memberId: viewer.account,
          characterId: viewer.character,
        ),
      );
    }

    setUp(() async {
      now = DateTime.now().toUtc();
      session = sessions.build();
      addTearDown(session.close);
      SsoSessions(now: () => now).bind(session.serverpod);
      bindTestAccess(session.serverpod);
      await session.db.unsafeExecute('DELETE FROM esi_call_log_seal');
      first = await addPilot(511);
      second = await addPilot(512);
      await session.db.transaction(
        (tx) => assignTestAdministrator(session, tx, first.account),
      );
      addTearDown(() async {
        final cleanup = sessions.build();
        try {
          await cleanup.db.unsafeExecute('DELETE FROM access_group_member');
          await EsiCallLogRow.db.deleteWhere(
            cleanup,
            where: (t) => t.characterId.between(511, 516),
          );
          await cleanup.db.unsafeExecute('''
            DELETE FROM esi_session WHERE "identityId" IN
              (SELECT id FROM esi_identity WHERE "characterId" BETWEEN 511 AND 516)
          ''');
          await cleanup.db.unsafeExecute('''
            UPDATE esi_identity SET "accountId" = NULL
            WHERE "characterId" BETWEEN 511 AND 516
          ''');
          await cleanup.db.unsafeExecute('''
            DELETE FROM member_account WHERE "mainIdentityId" IN
              (SELECT id FROM esi_identity WHERE "characterId" BETWEEN 511 AND 516)
          ''');
          await SsoIdentityRow.db.deleteWhere(
            cleanup,
            where: (t) => t.characterId.between(511, 516),
          );
        } finally {
          await cleanup.close();
        }
      });
    });

    test('A member pages through their own calls', () async {
      for (var i = 0; i < 101; i++) {
        await receipt(first, now.subtract(Duration(seconds: i)));
      }
      await receipt(second, now);
      final page = await endpoints.esiCallLog.ownRows(signed(first), null);
      expect(page.rows, hasLength(100));
      expect(page.rows.map((r) => r.characterId).toSet(), {'511'});
      final older = await endpoints.esiCallLog.ownRows(
        signed(first),
        page.next,
      );
      expect(older.rows.single.characterId, '511');
      expect(
        older.rows.single.recordedAt.isBefore(page.rows.last.recordedAt),
        isTrue,
      );
      expect(older.next, isNull);
    });

    test('An admin reads both views', () async {
      final yesterday = now.subtract(const Duration(days: 2));
      await receipt(first, now);
      await receipt(second, yesterday);
      for (var id = 513; id < 517; id++) {
        await receipt(await addPilot(id), yesterday);
      }
      final admin = signed(first);
      expect(
        (await endpoints.esiCallLog.ownRows(
          admin,
          null,
        )).rows.single.characterId,
        '511',
      );
      final totals = await endpoints.esiCallLog.routeCounts(admin);
      expect(totals.rows.single.operation, _operation);
      expect(totals.rows.single.total, 5);
      expect(totals.rows.single.errors, 0);
    });

    test('An anonymous or forged viewer requests data', () async {
      await receipt(first, now);
      final denied = await endpoints.esiCallLog.ownRows(sessions, null);
      expect(denied.status, 'denied');
      expect(denied.rows, isEmpty);
      final borrowed = (await endpoints.esiCallLog.ownRows(
        signed(first),
        null,
      )).rows.single.cursor;
      expect(
        (await endpoints.esiCallLog.ownRows(signed(second), borrowed)).rows,
        isEmpty,
      );
      expect(
        (await endpoints.esiCallLog.routeCounts(signed(second))).status,
        'denied',
      );
    });

    test('Log reads reach the server work limit', () async {
      final reader = EsiCallLogReads(EsiCallLogStore());
      final viewers = [
        for (final pilot in [
          first,
          second,
          await addPilot(513),
          await addPilot(514),
          await addPilot(515),
        ])
          signed(pilot).build(),
      ];
      for (final viewer in viewers) {
        addTearDown(viewer.close);
      }
      final pending = [
        for (final viewer in viewers.take(4)) reader.own(viewer, null),
      ];
      final refused = [
        reader.own(viewers.first, null),
        reader.own(viewers.last, null),
      ];
      expect((await Future.wait(refused)).map((page) => page.status), [
        'busy',
        'busy',
      ]);
      expect(
        (await Future.wait(pending)).map((page) => page.status),
        List.filled(4, 'ok'),
      );
      expect((await reader.own(viewers.last, null)).status, 'ok');
    });

    test(
      'a sparse page advances on visible rows, not removed characters',
      () async {
        final hidden = await addPilot(513);
        final time = now.subtract(const Duration(hours: 1));
        await receipt(first, time.subtract(const Duration(seconds: 1000)));
        for (var index = 0; index < 101; index++) {
          await receipt(first, time.subtract(Duration(seconds: index)));
          await receipt((
            account: first.account,
            character: hidden.character,
            session: hidden.session,
          ), time.add(Duration(seconds: index)));
        }
        final auth = signed(first);
        final page = await endpoints.esiCallLog.ownRows(auth, null);
        expect(page.rows, hasLength(100));
        expect(page.rows.map((row) => row.characterId).toSet(), {'511'});
        final remaining = await endpoints.esiCallLog.ownRows(auth, page.next);
        expect(remaining.rows.map((row) => row.recordedAt), [
          time.subtract(const Duration(seconds: 100)),
          time.subtract(const Duration(seconds: 1000)),
        ]);
        expect(remaining.next, isNull);
      },
    );

    test('Admins read the same released window', () async {
      final at = DateTime.utc(2026, 11, 25, 9);
      var clock = at;
      final store = EsiCallLogStore(now: () => clock);
      final reader = EsiCallLogReads(store);
      await session.db.transaction(
        (tx) => assignTestAdministrator(session, tx, second.account),
      );
      final admin = signed(first).build();
      final other = signed(second).build();
      addTearDown(admin.close);
      addTearDown(other.close);
      for (final pilot in [
        first,
        second,
        await addPilot(513),
        await addPilot(514),
        await addPilot(515),
      ]) {
        await receipt(pilot, at.subtract(const Duration(days: 2)));
      }
      final before = await reader.totals(admin);
      expect(before.rows.single.total, 5);
      await receipt(second, at);
      expect((await reader.totals(other)).rows.single.total, 5);
      clock = at.add(const Duration(days: 1));
      expect((await reader.totals(other)).rows.single.total, 6);
    });

    test('a revoked exact signer cannot use cached route totals', () async {
      final date = DateTime.utc(2026, 11, 25, 9);
      final reader = EsiCallLogReads(EsiCallLogStore(now: () => date));
      final acting = signed(first).build();
      addTearDown(acting.close);
      await EsiCallLogRow.db.insertRow(
        session,
        EsiCallLogRow(
          recordedAt: date.subtract(const Duration(days: 1)),
          operation: 'GetStatus',
          outcome: 'success',
          latencyMicros: 1,
          characterId: first.character,
        ),
      );
      expect((await reader.totals(acting)).rows.single.total, 1);
      await SsoSessionRow.db.deleteWhere(
        session,
        where: (t) => t.id.equals(first.session),
      );
      final denied = await reader.totals(acting);
      expect(denied.status, 'denied');
      expect(denied.rows, isEmpty);
    });

    test('newer seal refuses prior results for owners waiters and cache hits before admission', () async {
      var clock = DateTime.utc(2026, 11, 25, 9);
      final store = EsiCallLogStore(now: () => clock);
      await session.db.transaction(
        (tx) => assignTestAdministrator(session, tx, second.account),
      );
      final owner = signed(first).build();
      final waiter = signed(second).build();
      addTearDown(owner.close);
      addTearDown(waiter.close);
      for (final pilot in [
        first,
        second,
        await addPilot(513),
        await addPilot(514),
        await addPilot(515),
      ]) {
        await receipt(pilot, clock.subtract(const Duration(days: 2)));
      }

      for (final warmCache in [false, true]) {
        final paused = Completer<void>();
        final resume = Completer<void>();
        final calculating = Completer<void>();
        final joined = Completer<void>();
        final releaseCalculation = Completer<void>();
        var calculations = 0;
        final expected = warmCache ? 1 : 2;
        var checks = 0;
        var fence = !warmCache;
        final reader = EsiCallLogReads(
          store,
          beforeAggregate: ({required joining}) async {
            if (joining) {
              joined.complete();
            } else {
              expect(++calculations, 1);
              calculating.complete();
              if (!warmCache) await releaseCalculation.future;
            }
          },
          readSeal: (admitting) async {
            if (fence) {
              if (++checks == expected) paused.complete();
              await resume.future;
            }
            return store.currentSeal(admitting);
          },
        );
        final responses = <Future<EsiRouteCountPage>>[];
        try {
          if (warmCache) {
            final admitted = await reader.totals(owner);
            expect(admitted.rows.single.total, 5);
            fence = true;
            responses.add(reader.totals(owner));
          } else {
            final original = reader.totals(owner);
            responses.add(original);
            await Future.any([
              calculating.future,
              original.then(
                (_) => fail('the original request did not calculate'),
              ),
            ]);
            final waiting = reader.totals(waiter);
            responses.add(waiting);
            await Future.any([
              joined.future,
              waiting.then((_) => fail('the second request did not join')),
            ]);
            releaseCalculation.complete();
          }
          await Future.any([
            paused.future,
            for (final response in responses)
              response.then((_) => fail('response did not await admission')),
          ]);
          clock = clock.add(const Duration(days: 1));
          await store.sealWindow(session);
        } finally {
          if (!releaseCalculation.isCompleted) releaseCalculation.complete();
          resume.complete();
        }
        for (final page in await Future.wait(responses)) {
          expect(page.status, 'unavailable');
          expect(page.rows, isEmpty);
        }
        expect(calculations, 1);
      }
    }, timeout: const Timeout(Duration(minutes: 3)));
  }, rollbackDatabase: RollbackDatabase.disabled);

  group('Route totals use only the protected group', () {
    late AccessTestInstall install;
    late AccessPilot admin;
    late AccessPilot member;

    setUpAll(() async {
      install = AccessTestInstall(await ScratchDatabase.create());
    });
    tearDownAll(() => install.database.drop());
    setUp(() async {
      await install.start();
      addTearDown(install.stop);
      await install.reset();
      admin = await install.signIn(11);
      member = await install.signIn(12);
    });

    test('Static-data administration does not grant route totals', () async {
      final group = await install.asPilot(
        admin,
        (s) => install.endpoint.create(s, 'Publishers', ['static-data.admin']),
      );
      final set = await install.asPilot(
        admin,
        (s) =>
            install.endpoint.setMember(s, group.groupId!, member.account, true),
      );
      expect(set.status, AccessStatus.ok);
      expect((await install.summary(member)).capabilityIds, [
        'static-data.admin',
      ]);
      final reader = EsiCallLogReads(EsiCallLogStore(now: () => install.now));
      expect((await install.asPilot(member, reader.totals)).status, 'denied');
      expect(
        (await install.asPilot(member, (s) => reader.own(s, null))).status,
        'ok',
      );
    });

    test('A revoked admin cannot read cached totals', () async {
      final reader = EsiCallLogReads(EsiCallLogStore(now: () => install.now));
      expect((await install.asPilot(admin, reader.totals)).status, 'ok');
      expect(
        (await install.asPilot(
          admin,
          (s) => install.endpoint.setAdministrator(s, member.account, true),
        )).status,
        AccessStatus.ok,
      );
      expect(
        (await install.asPilot(
          admin,
          (s) => install.endpoint.setAdministrator(s, admin.account, false),
        )).status,
        AccessStatus.ok,
      );
      expect((await install.asPilot(admin, reader.totals)).status, 'denied');
      expect(
        (await install.asPilot(admin, (s) => reader.own(s, null))).status,
        'ok',
      );
    });

    test('Totals leave a slot for own history', () async {
      final people = [
        member,
        for (final n in [13, 14, 15, 16]) await install.signIn(n),
      ];
      final allInGate = Completer<void>();
      final release = Completer<void>();
      var gateCalls = 0;
      var sealCalls = 0;
      final reader = EsiCallLogReads(
        EsiCallLogStore(now: () => install.now),
        readSeal: (_) async {
          sealCalls++;
          return null;
        },
      );
      final held = [
        for (final pilot in people.take(3))
          install.asPilot(pilot, (s) async {
            final observed = ObservedDatabaseSession(
              s,
              beforeTransaction: () async {
                if (++gateCalls == 3) allInGate.complete();
                await release.future;
              },
            );
            addTearDown(observed.close);
            return reader.totals(observed);
          }),
      ];
      try {
        await Future.any([
          allInGate.future,
          for (final reply in held)
            reply.then(
              (r) => fail(
                'Totals settled before entering its bounded authorization: ${r.status}',
              ),
            ),
        ]);
        await install.asPilot(people[3], (s) async {
          final extra = ObservedDatabaseSession(s);
          addTearDown(extra.close);
          expect((await reader.totals(extra)).status, 'busy');
          expect(extra.databaseAccesses, 0);
        });
        expect(
          (await install.asPilot(people[4], (s) => reader.own(s, null))).status,
          'ok',
        );
        expect(sealCalls, 0);
      } finally {
        release.complete();
        await Future.wait(held);
      }
      expect(
        (await Future.wait(held)).map((r) => r.status),
        everyElement('denied'),
      );
    }, timeout: const Timeout(Duration(minutes: 3)));
  });
}
