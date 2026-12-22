// Design A2 (task 8.2): the privacy scope adds no live-session lookup and at
// most 5% to the median of the classed reads. The same file runs unchanged
// on origin/main and on the change branch, so the two medians compare one
// request path each.
//
// A benchmark, never a test gate: it lives outside test/, so CI never runs
// it. Run it on a quiet machine against the throwaway test database only:
//
//   SERVERPOD_SESSION_PERSISTENT_LOG_ENABLED=true \
//     dart run tool/test_database.dart test \
//     benchmark/privacy_scope_benchmark.dart --reporter expanded
//
// Persistent session logs let the lookup pass read each request's queries
// back from Serverpod's own log tables, which both trees share.
import 'dart:math';

import 'package:kaname_server/src/esi/esi_call_log_endpoint.dart';
import 'package:kaname_server/src/esi/esi_call_log_store.dart';
import 'package:kaname_server/src/esi/sso_sessions.dart';
import 'package:kaname_server/src/generated/protocol.dart';
import 'package:serverpod/protocol.dart' as sp;
import 'package:serverpod/serverpod.dart';
import 'package:test/test.dart';

import '../test/integration/support/test_access.dart';
import '../test/integration/test_tools/serverpod_test_tools.dart';

const _accounts = 100;
const _charactersPerAccount = 3;
const _receiptsPerCharacter = 10;
const _warmup = 30;
const _rounds = 300;

/// One signed-in account: its id and its exact session.
typedef _Pilot = ({int account, int session});

/// A request the benchmark times, made as [pilot].
typedef _Request = ({
  String name,
  String endpoint,
  String method,
  Future<Object?> Function(TestSessionBuilder signed) call,
  bool admin,
});

void main() {
  withServerpod(
    'privacy scope benchmark',
    rollbackDatabase: RollbackDatabase.disabled,
    (builder, endpoints) {
      final now = DateTime.utc(2090, 3, 10, 12);

      TestSessionBuilder signed(_Pilot pilot) => builder.copyWith(
        authentication: AuthenticationOverride.authenticationInfo(
          '${pilot.account}',
          {},
          authId: '${pilot.session}',
        ),
      );

      test(
        'classed reads: medians and live-session lookups per request',
        () async {
          final session = builder.build();
          addTearDown(session.close);
          await session.db.unsafeExecute(
            'TRUNCATE esi_call_log_entry, esi_call_log_exclusion, '
            'esi_call_log_seal, esi_session, access_group_session, '
            'access_group_search_window, character_affiliation, '
            'esi_identity, member_account, access_group, '
            'access_group_member, access_group_manager, access_group_grant',
          );
          SsoSessions(now: () => now).bind(session.serverpod);
          bindTestAccess(session.serverpod);
          EsiCallLogReads(EsiCallLogStore(now: () => now))
              .bind(session.serverpod);

          final pilots = <_Pilot>[];
          var character = 90000000;
          for (var a = 0; a < _accounts; a++) {
            pilots.add(
              await _seed(session, [
                for (var c = 0; c < _charactersPerAccount; c++) character++,
              ], now),
            );
          }
          await session.db.transaction(
            (tx) => assignTestAdministrator(session, tx, pilots.first.account),
          );

          final requests = <_Request>[
            (
              name: 'call log, own rows',
              endpoint: 'esiCallLog',
              method: 'ownRows',
              call: (s) => endpoints.esiCallLog.ownRows(s, null),
              admin: false,
            ),
            (
              name: 'call log, route totals',
              endpoint: 'esiCallLog',
              method: 'routeCounts',
              call: (s) => endpoints.esiCallLog.routeCounts(s),
              admin: true,
            ),
            (
              name: 'access summary',
              endpoint: 'accessControl',
              method: 'summary',
              call: (s) => endpoints.accessControl.summary(s),
              admin: false,
            ),
            (
              name: 'group index',
              endpoint: 'accessControl',
              method: 'groupIndex',
              call: (s) => endpoints.accessControl.groupIndex(s, null, null),
              admin: true,
            ),
          ];

          final totals = await endpoints.esiCallLog.routeCounts(
            signed(pilots.first),
          );
          if (totals.rows.isEmpty) {
            throw StateError(
              'Route totals are empty: no seeded receipt is '
              'inside the sealed window.',
            );
          }

          final report = StringBuffer('privacy-scope benchmark\n');
          for (final request in requests) {
            _Pilot pilotFor(int i) =>
                request.admin ? pilots.first : pilots[i % pilots.length];
            for (var i = 0; i < _warmup; i++) {
              await request.call(signed(pilotFor(i)));
            }
            final micros = <int>[];
            for (var i = 0; i < _rounds; i++) {
              final watch = Stopwatch()..start();
              await request.call(signed(pilotFor(i)));
              micros.add(watch.elapsedMicroseconds);
            }
            micros.sort();
            report.writeln(
              '${request.name}: median ${micros[micros.length ~/ 2]} us, '
              'p90 ${micros[(micros.length * 9) ~/ 10]} us',
            );
          }

          final pod = session.serverpod;
          final before = pod.runtimeSettings;
          await pod.updateRuntimeSettings(
            before.copyWith(
              logSettings: before.logSettings.copyWith(
                logAllSessions: true,
                logAllQueries: true,
              ),
            ),
          );
          addTearDown(() => pod.updateRuntimeSettings(before));
          for (final request in requests) {
            await request.call(
              signed(_lookupPilot(request, pilots))
                  .copyWith(enableLogging: true),
            );
            final lookups = await _lookups(session, request);
            report.writeln(
              '${request.name}: ${lookups.reads} statements read esi_session '
              'of ${lookups.total} queries',
            );
          }
          // The result is the report, read by a person; nothing is asserted.
          print(report);
        },
        timeout: const Timeout(Duration(minutes: 30)),
      );
    },
  );
}

_Pilot _lookupPilot(_Request request, List<_Pilot> pilots) =>
    request.admin ? pilots.first : pilots[pilots.length ~/ 2];

/// Inserts an account whose first character is its main and signer, with
/// call-log receipts on every character.
Future<_Pilot> _seed(Session session, List<int> characters, DateTime now) =>
    session.db.transaction((tx) async {
      final identities = [
        for (final character in characters)
          await SsoIdentityRow.db.insertRow(
            session,
            SsoIdentityRow(
              characterId: character,
              owner: 'bench-$character',
              characterName: 'Pilot $character',
              blocked: false,
            ),
            transaction: tx,
          ),
      ];
      final account = (await MemberAccountRow.db.insertRow(
        session,
        MemberAccountRow(mainIdentityId: identities.first.id),
        transaction: tx,
      )).id!;
      for (final identity in identities) {
        await SsoIdentityRow.db.updateRow(
          session,
          identity.copyWith(accountId: account),
          transaction: tx,
        );
      }
      final signer = await SsoSessionRow.db.insertRow(
        session,
        SsoSessionRow(
          digest: 'bench-${characters.first}',
          identityId: identities.first.id!,
          accountId: account,
          expiresAt: DateTime.utc(2100),
        ),
        transaction: tx,
      );
      final random = Random(characters.first);
      await EsiCallLogRow.db.insert(session, [
        for (final character in characters)
          for (var r = 0; r < _receiptsPerCharacter; r++)
            EsiCallLogRow(
              // The day before [now], inside the sealed five-day window
              // that route totals read.
              recordedAt: now.subtract(
                Duration(days: 1, minutes: random.nextInt(50)),
              ),
              operation: 'GetCharactersCharacterIdAssets',
              outcome: 'success',
              status: 200,
              cost: 1,
              latencyMicros: 10,
              memberId: account,
              characterId: character,
              ownershipGeneration: 0,
            ),
      ], transaction: tx);
      return (account: account, session: signer.id!);
    });

/// The queries the last [request] session ran, read back from Serverpod's
/// persistent session log once that session has closed.
Future<({int reads, int total})> _lookups(
  Session session,
  _Request request,
) async {
  for (var attempt = 0; attempt < 500; attempt++) {
    final log = (await sp.SessionLogEntry.db.find(
      session,
      where: (t) =>
          t.endpoint.equals(request.endpoint) &
          t.method.equals(request.method) &
          t.isOpen.equals(false),
      orderBy: (t) => t.id.desc(),
      limit: 1,
    )).firstOrNull;
    if (log != null) {
      final queries = await sp.QueryLogEntry.db.find(
        session,
        where: (t) => t.sessionLogId.equals(log.id!),
      );
      return (
        reads: queries.where((q) => q.query.contains('esi_session')).length,
        total: queries.length,
      );
    }
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  throw StateError(
    'No closed session log for ${request.endpoint}.${request.method}: '
    'run with SERVERPOD_SESSION_PERSISTENT_LOG_ENABLED=true.',
  );
}
