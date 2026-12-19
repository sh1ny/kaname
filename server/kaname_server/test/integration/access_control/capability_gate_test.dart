import 'package:kaname_server/src/access_control/capability_catalogue.dart';
import 'package:kaname_server/src/access_control/capability_gate.dart';
import 'package:kaname_server/src/access_control/state_capability_policy.dart';
import 'package:kaname_server/src/affiliation/member_state_reader.dart';
import 'package:kaname_server/src/esi/sso_sessions.dart';
import 'package:kaname_server/src/generated/protocol.dart';
import 'package:kaname_server/src/kaname_serverpod.dart';
import 'package:kaname_server/src/static_data/static_data_capabilities.dart';
import 'package:serverpod/serverpod.dart';
import 'package:test/test.dart';

import '../support/scratch_database.dart';
import '../support/test_access.dart';

const _setting = 'KANAME_STATE_CAPABILITY_GRANTS';
final _now = DateTime.utc(2026, 12, 1, 10);

void main() {
  late ScratchDatabase database;
  KanameServerpod? pod;
  late SsoSessions sso;
  late int account;
  late int signingId;
  late AuthenticationInfo auth;
  var admitted = 0;

  Future<T> db<T>(Future<T> Function(Session) action) =>
      pod!.withSession(action, enableLogging: false);

  Future<void> start({String? grants = 'member:static-data.admin'}) async {
    await pod?.shutdown(exitProcess: false);
    sso = SsoSessions(now: () => _now);
    final current = pod = KanameServerpod(
      ['--mode', 'test', '--apply-migrations'],
      environment: {
        'KANAME_ORG_TREE': 'corporation:40',
        'KANAME_MEMBER_STATE_RULES': 'tree=member,corporation:71=guest',
        _setting: ?grants,
      },
      configOverride: (config) => config.copyWith(
        database: (config.database! as PostgresDatabaseConfig).withName(
          database.name,
        ),
        redis: RedisConfig(enabled: false, host: 'localhost', port: 8091),
        futureCallExecutionEnabled: false,
      ),
    );
    sso.bind(current);
    await current.start(runInGuardedZone: false);
  }

  Future<int> linkIdentity(int character) => db((s) async {
    return (await SsoIdentityRow.db.insertRow(
      s,
      SsoIdentityRow(
        characterId: character,
        owner: 'operator-test',
        characterName: 'Pilot $character',
        blocked: false,
        accountId: account,
      ),
    )).id!;
  });

  Future<void> observe(int id, int corporation) => db((s) async {
    await s.db.unsafeExecute(
      '''
      INSERT INTO character_affiliation
        ("identityId", "corporationId", "observedAt", "lookupOrder")
      VALUES (@identity, @corporation, @now, 1)
      ON CONFLICT ("identityId") DO UPDATE SET
        "corporationId" = excluded."corporationId",
        "observedAt" = excluded."observedAt",
        "lookupOrder" = character_affiliation."lookupOrder" + 1
      ''',
      parameters: QueryParameters.named({
        'identity': id,
        'corporation': corporation,
        'now': _now,
      }),
    );
  });

  Future<int> assignGroup() => db((s) async {
    final group = (await AccessGroupRow.db.insertRow(
      s,
      AccessGroupRow(label: 'Publishers'),
    )).id!;
    await AccessGroupGrantRow.db.insertRow(
      s,
      AccessGroupGrantRow(
        groupId: group,
        capabilityId: staticDataAdminCapability.id,
      ),
    );
    return (await AccessGroupMemberRow.db.insertRow(
      s,
      AccessGroupMemberRow(groupId: group, accountId: account),
    )).id!;
  });

  Future<void> removeGroup(int edge) => db((s) async {
    await AccessGroupMemberRow.db.deleteWhere(
      s,
      where: (t) => t.id.equals(edge),
    );
  });

  /// Runs [action] in a session that authentication selected for [auth], as
  /// Serverpod does for a request carrying the bearer (design D14).
  Future<T> signedIn<T>(Future<T> Function(Session) action) => db((s) {
    s.updateAuthenticated(auth);
    return action(s);
  });

  Future<CapabilityResult<int>> authorize([AuthenticationInfo? caller]) =>
      signedIn(
        (s) => CapabilityGate.forPod(s.serverpod)!.authorize(
          s,
          caller,
          staticDataAdminCapability,
          run: (admission) {
            admitted++;
            return admission.accountId;
          },
        ),
      );

  setUpAll(() async {
    database = await ScratchDatabase.create();
  });
  tearDownAll(() => database.drop());

  setUp(() async {
    admitted = 0;
    addTearDown(() async {
      await pod?.shutdown(exitProcess: false);
      pod = null;
    });
    await start();
    account = await db((s) async {
      await s.db.unsafeExecute(
        'TRUNCATE member_account, access_group RESTART IDENTITY CASCADE',
      );
      return (await MemberAccountRow.db.insertRow(s, MemberAccountRow())).id!;
    });
    signingId = await linkIdentity(41);
    final bearer = 'a' * 43;
    await db(
      (s) => SsoSessionRow.db.insertRow(
        s,
        SsoSessionRow(
          digest: ssoDigest(bearer),
          identityId: signingId,
          accountId: account,
          expiresAt: _now.add(const Duration(hours: 1)),
        ),
      ),
    );
    auth = (await db((s) => sso.authenticate(s, bearer)))!;
  });

  test('The protected group does not inherit new module permissions', () async {
    const newCapability = Capability('sample.publish', CapabilityKind.ordinary);
    await db(
      (s) => s.db.transaction((tx) => assignTestAdministrator(s, tx, account)),
    );
    await signedIn((s) async {
      final catalogue = CapabilityCatalogue([
        ...CapabilityGate.forPod(s.serverpod)!.catalogue.declarations,
        newCapability,
      ]);
      final gate = CapabilityGate(
        catalogue: catalogue,
        policy: StateCapabilityPolicy.fromEnvironment(catalogue, const {}),
        states: MemberStateReader.forPod(s.serverpod),
      );
      final summary = await gate.summary(s, auth);
      expect(
        summary,
        isA<CapabilityAllowed<({int account, List<String> ids})>>(),
      );
      final rights =
          (summary as CapabilityAllowed<({int account, List<String> ids})>)
              .value
              .ids;
      expect(rights, contains(staticDataAdminCapability.id));
      expect(rights, isNot(contains(newCapability.id)));
      expect(
        await gate.authorize(
          s,
          auth,
          newCapability,
          run: (_) => fail('The new capability was implicitly granted'),
        ),
        isA<CapabilityDenied<Never>>(),
      );
    });
  });

  test('A stale or forged permission is presented', () async {
    expect(
      await authorize(
        AuthenticationInfo('$account', {Scope.admin}, authId: auth.authId),
      ),
      isA<CapabilityDenied<int>>(),
    );
    await assignGroup();
    expect(await authorize(), isA<CapabilityDenied<int>>());
    expect(
      await authorize(
        AuthenticationInfo('999', {Scope.admin}, authId: auth.authId),
      ),
      isA<CapabilityDenied<int>>(),
    );
    await db(
      (s) => s.db.unsafeExecute('UPDATE esi_identity SET blocked = true'),
    );
    expect(await authorize(auth), isA<CapabilityDenied<int>>());
    await db(
      (s) => s.db.unsafeExecute(
        'UPDATE esi_identity SET blocked = false, "accountId" = NULL',
      ),
    );
    expect(await authorize(auth), isA<CapabilityDenied<int>>());
    await db(
      (s) =>
          s.db.unsafeExecute('UPDATE esi_identity SET "accountId" = $account'),
    );
    await db(
      (s) => s.db.unsafeExecute(
        'UPDATE esi_session SET "expiresAt" = @now',
        parameters: QueryParameters.named({'now': _now}),
      ),
    );
    expect(await authorize(auth), isA<CapabilityDenied<int>>());
    expect(await db((s) => SsoSessionRow.db.count(s)), 0);
    expect(await authorize(auth), isA<CapabilityDenied<int>>());
    expect(admitted, 0);
  });

  test('A capability is revoked after initial authentication', () async {
    final edge = await assignGroup();
    expect(
      await authorize(auth),
      isA<CapabilityAllowed<int>>().having((a) => a.value, 'account', account),
    );
    await removeGroup(edge);
    expect(await authorize(auth), isA<CapabilityDenied<int>>());
    expect(await db((s) => sso.authenticate(s, 'a' * 43)), isNotNull);
    expect(admitted, 1);
  });

  test('The grant store is unavailable', () async {
    await assignGroup();
    await db(
      (s) => s.db.unsafeExecute(
        'ALTER TABLE access_group RENAME TO offline_access_group',
      ),
    );
    addTearDown(
      () => db(
        (s) => s.db.unsafeExecute(
          'ALTER TABLE offline_access_group RENAME TO access_group',
        ),
      ),
    );
    expect(await db((s) => sso.authenticate(s, 'a' * 43)), isNotNull);
    expect(await authorize(auth), isA<CapabilityUnavailable<int>>());
    expect(admitted, 0);
  });

  test("A linked alt changes the account's effective state", () async {
    final alt = await linkIdentity(42);
    await observe(signingId, 71);
    await observe(alt, 40);
    expect(await authorize(auth), isA<CapabilityAllowed<int>>());
    await observe(alt, 72);
    expect(await authorize(auth), isA<CapabilityDenied<int>>());
    expect(admitted, 1);
  });

  test('Redundant sources protect a grant until the last is removed', () async {
    await observe(signingId, 40);
    final edge = await assignGroup();
    expect(await authorize(auth), isA<CapabilityAllowed<int>>());
    await removeGroup(edge);
    expect(await authorize(auth), isA<CapabilityAllowed<int>>());
    await observe(signingId, 71);
    expect(await authorize(auth), isA<CapabilityDenied<int>>());
    expect(admitted, 2);
  });

  test('An outside account has no implicit permission', () async {
    await observe(signingId, 72);
    expect(await authorize(auth), isA<CapabilityDenied<int>>());
    await assignGroup();
    expect(await authorize(auth), isA<CapabilityAllowed<int>>());
    expect(admitted, 1);
  });

  test('The operator changes state grants', () async {
    await observe(signingId, 40);
    expect(await authorize(auth), isA<CapabilityAllowed<int>>());
    await start(grants: null);
    expect(await authorize(auth), isA<CapabilityDenied<int>>());
    await start(grants: 'guest:static-data.admin');
    expect(await authorize(auth), isA<CapabilityDenied<int>>());
    await observe(signingId, 71);
    expect(await authorize(auth), isA<CapabilityAllowed<int>>());
    expect(admitted, 2);
  });
}
