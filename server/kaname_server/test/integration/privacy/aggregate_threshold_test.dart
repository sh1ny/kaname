// Aggregates are released only when enough eligible distinct accounts
// contribute, carry no drill-down field and take no caller filter
// (privacy-scope spec, "Aggregates need five distinct accounts",
// "Aggregates allow no drill-down" and "One setting raises the threshold").
// Every read goes through the route-totals endpoint, so it crosses the
// capability gate, the sealed window, the threshold bound to the pod and the
// delivery exit together.
import 'package:kaname_server/src/esi/esi_call_log_endpoint.dart';
import 'package:kaname_server/src/esi/esi_call_log_store.dart'
    show EsiCallLogStore;
import 'package:kaname_server/src/esi/sso_sessions.dart';
import 'package:kaname_server/src/generated/protocol.dart';
import 'package:kaname_server/src/privacy/privacy_threshold.dart';
import 'package:serverpod/serverpod.dart';
import 'package:test/test.dart';

import '../support/test_access.dart';
import '../test_tools/serverpod_test_tools.dart';

const _assets = 'GetCharactersCharacterIdAssets';
const _blueprints = 'GetCharactersCharacterIdBlueprints';
const _probe = 'GetStatus';

void main() {
  withServerpod(
    'Aggregate threshold',
    rollbackDatabase: RollbackDatabase.disabled,
    (builder, endpoints) {
      // The released window ends at `day`; receipts an hour before it count.
      final day = DateTime.utc(2090, 3, 10);
      final now = day.add(const Duration(minutes: 2));
      final inWindow = day.subtract(const Duration(hours: 1));
      late Session session;
      late TestSessionBuilder admin;

      Future<void> receipt({
        required String route,
        required int? member,
        required int? character,
        String outcome = 'success',
      }) => EsiCallLogRow.db.insertRow(
        session,
        EsiCallLogRow(
          recordedAt: inWindow,
          operation: route,
          outcome: outcome,
          status: outcome == 'error' ? 500 : 200,
          cost: 1,
          latencyMicros: 10,
          memberId: member,
          characterId: character,
        ),
      );

      /// One call to [route] by each of [count] accounts, each with its own
      /// character; account numbers start at [first].
      Future<void> accounts(String route, int count, {int first = 1001}) async {
        for (var account = first; account < first + count; account++) {
          await receipt(route: route, member: account, character: account * 10);
        }
      }

      Future<EsiRouteCountPage> totals() =>
          endpoints.esiCallLog.routeCounts(admin);

      setUp(() async {
        session = builder.build();
        addTearDown(session.close);
        await session.db.unsafeExecute(
          'TRUNCATE esi_call_log_entry, esi_call_log_exclusion, '
          'esi_call_log_seal, esi_session, access_group_session, '
          'access_group_search_window, character_affiliation, esi_identity, '
          'member_account, access_group, access_group_member, '
          'access_group_manager, access_group_grant',
        );
        SsoSessions(now: () => now).bind(session.serverpod);
        // Each test starts at the default threshold and with a fresh reader,
        // so no cached release from an earlier test is reused.
        readPrivacyThreshold(const {}).bind(session.serverpod);
        EsiCallLogReads(EsiCallLogStore(now: () => now))
            .bind(session.serverpod);
        final signer = await addTestSigner(
          session,
          character: 900001,
          digest: 'aggregate-admin',
          now: now,
        );
        admin = builder.copyWith(
          authentication: AuthenticationOverride.authenticationInfo(
            signer.userIdentifier,
            {},
            authId: signer.authId,
          ),
        );
      });

      test('five distinct accounts release a route', () async {
        await accounts(_assets, 5);
        await receipt(
          route: _assets,
          member: 1001,
          character: 10010,
          outcome: 'error',
        );
        final page = await totals();
        expect(page.status, 'ok');
        expect(
          [for (final row in page.rows) (row.operation, row.total, row.errors)],
          [(_assets, 6, 1)],
        );
      });

      test('four accounts with alts leave the route absent', () async {
        await accounts(_blueprints, 5, first: 2001);
        for (var account = 1001; account <= 1004; account++) {
          for (var alt = 0; alt < 5; alt++) {
            await receipt(
              route: _assets,
              member: account,
              character: account * 10 + alt,
            );
          }
        }
        final withCalls = await totals();
        expect(withCalls.rows.map((row) => row.operation), [_blueprints]);

        // The same window with the route never called gives the same reply.
        await session.db.unsafeExecute(
          'DELETE FROM esi_call_log_entry WHERE operation = @route',
          parameters: QueryParameters.named({'route': _assets}),
        );
        EsiCallLogReads(EsiCallLogStore(now: () => now))
            .bind(session.serverpod);
        final neverCalled = await totals();
        expect(withCalls.toJson(), neverCalled.toJson());
      });

      test('a shared character counts neither account', () async {
        // Accounts 1001 to 1004 and 1006 are independent: five accounts.
        await accounts(_assets, 4);
        await accounts(_assets, 1, first: 1006);
        // Account 1005 counts only through account 1004's character.
        await receipt(route: _assets, member: 1005, character: 10040);
        // If only 1005 dropped out, five accounts would remain and release.
        final page = await totals();
        expect(page.status, 'ok');
        expect(page.rows, isEmpty);
      });

      test("filter fields don't narrow released totals", () async {
        await accounts(_assets, 5);
        await accounts(_blueprints, 5, first: 2001);
        await receipt(route: _probe, member: null, character: null);
        final plain = await totals();
        expect(plain.rows.map((row) => row.operation), [
          _assets,
          _blueprints,
          _probe,
        ]);

        // The same request through endpoint dispatch, with drill-down fields
        // a caller might add: none of them reaches the read. A fresh reader
        // has no cached release, so the filtered request computes its own.
        EsiCallLogReads(EsiCallLogStore(now: () => now))
            .bind(session.serverpod);
        final caller = admin.build();
        addTearDown(caller.close);
        final call = await caller.serverpod.endpoints.getMethodCallContext(
          createSessionCallback: (_) => caller,
          endpointPath: 'esiCallLog',
          methodName: 'routeCounts',
          parameters: {
            'period': 'P1D',
            'start': inWindow.toIso8601String(),
            'end': day.toIso8601String(),
            'memberId': '1001',
            'accountId': '1001',
            'characterId': '10010',
            'operation': _probe,
            'route': _assets,
          },
          serializationManager: caller.serverpod.serializationManager,
        );
        final filtered =
            await call.method.call(caller, call.arguments) as EsiRouteCountPage;
        expect(filtered.toJson(), plain.toJson());
      });

      test('released entries hold route, total and errors only', () async {
        await accounts(_assets, 5);
        await receipt(route: _probe, member: null, character: null);
        final page = await totals();
        expect(
          page.toJson().keys,
          unorderedEquals(['__className__', 'status', 'rows']),
        );
        expect(page.rows, hasLength(2));
        for (final row in page.rows) {
          expect(
            row.toJson().keys,
            unorderedEquals(['__className__', 'operation', 'total', 'errors']),
          );
        }
      });

      test('threshold 8 hides seven accounts', () async {
        readPrivacyThreshold({privacyThresholdVariable: '8'})
            .bind(session.serverpod);
        await accounts(_assets, 7);
        // A public route is not a personal aggregate: it is released anyway.
        await receipt(route: _probe, member: null, character: null);
        final page = await totals();
        expect(page.status, 'ok');
        expect(
          [for (final row in page.rows) (row.operation, row.total, row.errors)],
          [(_probe, 1, 0)],
        );
      });

      test('threshold 8 releases eight accounts', () async {
        readPrivacyThreshold({privacyThresholdVariable: '8'})
            .bind(session.serverpod);
        await accounts(_assets, 8);
        final page = await totals();
        expect(page.status, 'ok');
        expect(
          [for (final row in page.rows) (row.operation, row.total, row.errors)],
          [(_assets, 8, 0)],
        );
      });
    },
  );
}
