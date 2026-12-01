import 'dart:async';

import 'package:kaname_server/src/generated/protocol.dart';
import 'package:kaname_server/src/static_data/auto_update_setting_writer.dart';
import 'package:kaname_server/src/static_data/static_data_admin_endpoint.dart';
import 'package:test/test.dart';

import '../access_control/access_test_install.dart';
import '../support/observe_postgres_lock.dart';
import '../support/scratch_database.dart';
import '../support/static_data_test_auth.dart';
import '../test_tools/serverpod_test_tools.dart';

const _id = '9235606b-0c12-4a66-a7cc-48ef3a7a1801';

void main() {
  withServerpod('Static-data admin authorization', (sessions, endpoints) {
    final member = sessions.copyWith(
      authentication: AuthenticationOverride.authenticationInfo('2', {}),
    );

    test('Scoped admin action', () async {
      final request = sessions.build();
      addTearDown(request.close);
      final live = (await staticDataTestAuthentication(
        request,
        staticDataTestBearer,
      ))!;
      final admin = sessions.copyWith(
        authentication: AuthenticationOverride.authenticationInfo(
          live.userIdentifier,
          live.scopes,
          authId: live.authId,
        ),
      );
      final answer = await endpoints.staticDataAdmin.setAutoUpdate(
        admin,
        false,
        NoWrites(),
        _id,
      );
      expect(answer.outcome, AdminAnswerOutcome.settingConfirmed);
      expect(answer.autoUpdate, isFalse);
    });

    test('Anonymous, non-admin or former key holder', () async {
      final before = await endpoints.staticData.status(sessions);
      for (final caller in [sessions, member]) {
        expect(
          (await endpoints.staticDataAdmin.setAutoUpdate(
            caller,
            !before.autoUpdate,
            before.settingRevision,
            _id,
          )).outcome,
          AdminAnswerOutcome.notAuthorized,
        );
        await endpoints.staticData.status(caller);
      }
      expect(
        (await endpoints.staticData.status(sessions)).autoUpdate,
        before.autoUpdate,
      );
    });
  });

  group('Live admission from committed account grants', () {
    late AccessTestInstall install;
    late AccessPilot admin;
    late AccessPilot recipient;
    final endpoint = StaticDataAdminEndpoint();

    Future<AdminAnswer> write(AccessPilot pilot, {String id = _id}) =>
        install.asPilot(
          pilot,
          (s) => endpoint.setAutoUpdate(s, false, NoWrites(), id),
        );

    setUpAll(() async {
      install = AccessTestInstall(await ScratchDatabase.create());
    });
    tearDownAll(() => install.database.drop());
    setUp(() async {
      await install.start();
      addTearDown(install.stop);
      await install.reset();
      await install.db((s) => s.db.unsafeExecute('TRUNCATE sde_setting_write'));
      admin = await install.signIn(11);
      recipient = await install.signIn(12);
    });

    test('A group grants and then removes access', () async {
      expect(
        (await write(recipient)).outcome,
        AdminAnswerOutcome.notAuthorized,
      );
      final group = await install.asPilot(
        admin,
        (s) => install.endpoint.create(s, 'Publishers', ['static-data.admin']),
      );
      expect(group.status, AccessStatus.ok);
      Future<AccessStatus> setGrant(bool assigned) async =>
          (await install.asPilot(
            admin,
            (s) => install.endpoint.setMember(
              s,
              group.groupId!,
              recipient.account,
              assigned,
            ),
          )).status;
      expect(await setGrant(true), AccessStatus.ok);
      expect(
        (await write(recipient)).outcome,
        AdminAnswerOutcome.settingConfirmed,
      );
      expect(await setGrant(false), AccessStatus.ok);
      expect(
        (await write(recipient)).outcome,
        AdminAnswerOutcome.notAuthorized,
      );
      expect(await install.db((s) => SdeSettingWrite.db.count(s)), 1);
    });

    test('An existing session loses static-data authority', () async {
      Future<AccessStatus> assign(AccessPilot who, bool allowed) async =>
          (await install.asPilot(
            admin,
            (s) => install.endpoint.setAdministrator(s, who.account, allowed),
          )).status;
      expect(await assign(recipient, true), AccessStatus.ok);
      expect(await assign(admin, false), AccessStatus.ok);
      expect((await write(admin)).outcome, AdminAnswerOutcome.notAuthorized);
      expect(
        (await write(recipient)).outcome,
        AdminAnswerOutcome.settingConfirmed,
      );
      expect(await install.db((s) => SdeSettingWrite.db.count(s)), 1);
    });

    for (final replay in [false, true]) {
      test(
        'An auto-update request loses access while waiting for the setting lock (replay: $replay)',
        () async {
          if (replay) {
            expect(
              (await write(admin)).outcome,
              AdminAnswerOutcome.settingConfirmed,
            );
          }
          final ready = Completer<int>();
          final release = Completer<void>();
          final held = install.db(
            (s) => s.db.transaction((tx) async {
              await s.db.unsafeQuery(
                'SELECT pg_advisory_xact_lock($staticDataSettingLockKey)',
                transaction: tx,
              );
              final rows = await s.db.unsafeQuery(
                'SELECT pg_backend_pid()',
                transaction: tx,
              );
              ready.complete(rows.single.single as int);
              await release.future;
            }),
          );
          late Future<AdminAnswer> pending;
          try {
            final holder = await Future.any([
              ready.future,
              held.then((_) => fail('The settings lock settled early')),
            ]);
            pending = withPostgresWaitBarrier(() => write(admin));
            await install.db((s) => observePostgresLock(s, holder, pending));
            await install.db(
              (s) => SsoSessionRow.db.deleteWhere(
                s,
                where: (t) => t.id.equals(int.parse(admin.auth.authId)),
              ),
            );
          } finally {
            release.complete();
            await held;
          }
          final answer = await pending;
          expect(answer.outcome, AdminAnswerOutcome.notAuthorized);
          expect(answer.settingRevision, isNull);
          expect(
            await install.db((s) => SdeSettingWrite.db.count(s)),
            replay ? 1 : 0,
          );
        },
        timeout: const Timeout(Duration(minutes: 3)),
      );
    }
  });
}
