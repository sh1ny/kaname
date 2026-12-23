import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jose/jose.dart';
import 'package:kaname_esi_sso/kaname_esi_sso.dart';
import 'package:kaname_server/src/access_control/access_control_endpoint.dart';
import 'package:kaname_server/src/access_control/access_control_ingress.dart';
import 'package:kaname_server/src/esi/esi_call_log_store.dart';
import 'package:kaname_server/src/esi/member_accounts.dart';
import 'package:kaname_server/src/esi/server_esi_vault.dart';
import 'package:kaname_server/src/esi/server_sso_grants.dart';
import 'package:kaname_server/src/esi/sso_handoff.dart';
import 'package:kaname_server/src/esi/sso_sessions.dart';
import 'package:kaname_server/src/generated/protocol.dart';
import 'package:kaname_server/src/kaname_serverpod.dart';
import 'package:kaname_server/src/privacy/privacy_scope.dart';
import 'package:kaname_server/src/sharing/sharing_policy_store.dart';
import 'package:serverpod/serverpod.dart';
import 'package:test/test.dart';

import '../support/account_change.dart';
import '../support/scratch_database.dart';
import '../support/unlink_snapshot.dart';

/// One verified ordinary sign-in against the scratch database.
typedef AccessPilot = ({
  String account,
  String bearer,
  AuthenticationInfo auth,
});

/// Real Postgres and verified fixture JWTs, with no CCP or Redis connection.
final class AccessTestInstall {
  AccessTestInstall(this.database);

  final ScratchDatabase database;
  final endpoint = AccessControlEndpoint();
  var now = DateTime.utc(2026, 12, 1, 10);
  final key = JsonWebKey.generate('RS256', keyBitLength: 2048);
  KanameServerpod? _pod;
  late SsoSessions sso;
  late final verifier = CcpJwtVerifier(
    now: () => now,
    loadKeys: () async => [
      {
        'kty': 'RSA',
        'use': 'sig',
        'alg': 'RS256',
        'kid': 'access-test',
        'e': (key.toJson()['e'] as String).replaceAll('=', ''),
        'n': (key.toJson()['n'] as String).replaceAll('=', ''),
      },
    ],
  );

  String get baseUrl => 'http://127.0.0.1:${_pod!.server.port}/';

  Future<void> start({
    Set<int> bootstrap = const {11},
    Map<String, String> environment = const {},
    bool logSessions = false,
  }) async {
    await stop();
    sso = SsoSessions(now: () => now, bootstrapCharacters: bootstrap);
    final current = _pod = KanameServerpod(
      ['--mode', 'test', '--apply-migrations'],
      environment: environment,
      authenticationHandler: sso.authenticate,
      configOverride: (config) => config.copyWith(
        database: (config.database! as PostgresDatabaseConfig).withName(
          database.name,
        ),
        redis: RedisConfig(enabled: false, host: 'localhost', port: 8091),
        futureCallExecutionEnabled: false,
        sessionLogs: config.sessionLogs.copyWith(
          persistentEnabled: logSessions,
        ),
      ),
    );
    sso.bind(current);
    current.server.addMiddleware(AccessControlIngress().middleware);
    await current.start(runInGuardedZone: false);
    if (logSessions) {
      final settings = current.runtimeSettings;
      await current.updateRuntimeSettings(
        settings.copyWith(
          logSettings: settings.logSettings.copyWith(
            logAllSessions: true,
            logAllQueries: true,
          ),
        ),
      );
    }
  }

  /// The real Skills grant and reading-assignment writers, on this
  /// install's sessions and clock; neither reaches CCP.
  ({ServerSsoGrants grants, SsoHandoff handoff}) writers() {
    SharingPolicyStore(ScopePolicy.personalSkills).bind(_pod!);
    final vault = createServerEsiVault(
      _pod!,
      now: () => now,
      readKey: () => base64Encode(List.filled(32, 21)),
      refresh: (_, _) async => fail('no refresh expected'),
    );
    final oauth = CcpOAuth(
      MockClient((_) async => fail('no CCP call expected')),
      now: () => now,
    );
    return (
      grants: ServerSsoGrants(
        sessions: sso,
        gate: sso.gate,
        vault: vault,
        oauth: oauth,
        verifier: verifier,
        registration: CcpConfidential(
          'server',
          Uri.parse('${baseUrl}auth/esi/callback'),
          'test',
        ),
      ),
      handoff: SsoHandoff(sessions: sso, vault: vault.vault, now: () => now),
    );
  }

  Future<void> reset() async {
    await db(
      (s) => s.db.unsafeExecute(
        'TRUNCATE member_account, access_group, esi_identity RESTART IDENTITY CASCADE',
      ),
    );
  }

  Future<void> stop() async {
    final pod = _pod;
    _pod = null;
    await pod?.shutdown(exitProcess: false);
  }

  Future<T> db<T>(Future<T> Function(Session) action) =>
      _pod!.withSession(action, enableLogging: false);

  Future<T> asPilot<T>(AccessPilot pilot, Future<T> Function(Session) action) =>
      db((session) async {
        session.updateAuthenticated(pilot.auth);
        return action(session);
      });

  Future<CcpVerifiedIdentity> claims(
    int character, {
    String owner = 'same-owner',
  }) async {
    final signature = JsonWebSignatureBuilder()
      ..stringContent = jsonEncode({
        'iss': 'login.eveonline.com',
        'aud': ['fixture-app', 'EVE Online'],
        'sub': 'CHARACTER:EVE:$character',
        'name': 'Pilot $character',
        'owner': owner,
        'exp': now.add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000,
      })
      ..addRecipient(
        JsonWebKey.fromJson({...key.toJson(), 'kid': 'access-test'}),
        algorithm: 'RS256',
      );
    return await verifier.verify(
      signature.build().toCompactSerialization(),
      clientId: 'fixture-app',
    ) as CcpVerifiedIdentity;
  }

  Future<AccessPilot> signIn(
    int character, {
    String owner = 'same-owner',
    Session Function(Session)? observe,
  }) async {
    final verified = await claims(character, owner: owner);
    return db((s) async {
      final observed = observe?.call(s) ?? s;
      if (!identical(observed, s)) addTearDown(observed.close);
      final response = (await sso.signIn(
        observed,
        verified,
        verified.expiresAt,
        sso.registerBrowserAttempt(),
      ))!;
      final bearer = response['session']! as String;
      return (
        account: response['memberId']! as String,
        bearer: bearer,
        auth: (await sso.authenticate(s, bearer))!,
      );
    });
  }

  Future<bool> link(
    AccessPilot actor,
    int target, {
    String owner = 'same-owner',
    Session Function(Session)? observe,
  }) async {
    final verified = await claims(target, owner: owner);
    return db((s) async {
      final viewer = (await sso.viewerForRefresh(s, actor.bearer))!;
      final observed = observe?.call(s) ?? s;
      if (!identical(observed, s)) addTearDown(observed.close);
      final result = await linkOf(
        linkAs(
          MemberAccounts(sso, EsiCallLogStore()),
          observed,
          (
            account: viewer.accountId,
            session: viewer.sessionId,
            character: viewer.identity.characterId,
            live: LiveViewer.forTest(viewer.accountId, viewer.sessionId),
          ),
          verified,
          verified.expiresAt,
          () => now,
          sso.registerBrowserAttempt(),
        ),
      );
      return result is Linked;
    });
  }

  /// Unlinks [character] from [actor]'s account through the real writer.
  Future<MemberAccountStatus> unlink(AccessPilot actor, int character) =>
      db((s) async {
        final viewer = (await sso.viewerForRefresh(s, actor.bearer))!;
        return statusOf(
          MemberAccounts(sso, EsiCallLogStore()).unlink(
            s,
            SessionById(LiveViewer.forTest(viewer.accountId, viewer.sessionId)),
            character,
            await keepAccess(s, character),
          ),
        );
      });

  /// Exercises the actual serialized response, not an already filtered UI.
  Future<Map<String, Object?>> rpc(
    AccessPilot who,
    String method,
    Map<String, Object?> arguments,
  ) async {
    final response = await http.post(
      Uri.parse('${baseUrl}accessControl/$method'),
      headers: {
        'authorization': 'Bearer ${who.bearer}',
        'content-type': 'application/json',
      },
      body: jsonEncode(arguments),
    );
    expect(response.statusCode, 200, reason: response.body);
    return jsonDecode(response.body) as Map<String, Object?>;
  }

  Future<Map<String, Object?>> search(
    AccessPilot who,
    String name, {
    bool admin = true,
    String group = '10',
    String role = 'member',
  }) => rpc(who, 'groupSearch', {
    'groupId': group,
    'role': role,
    'admin': admin,
    'query': name,
  });

  Future<String> selection(
    AccessPilot who,
    int character, {
    String group = '10',
    GroupRole role = GroupRole.member,
    bool admin = true,
  }) async {
    final answer = await asPilot(
      who,
      (s) => endpoint.groupSearch(s, group, role, admin, 'Pilot $character'),
    );
    expect(answer.status, AccessStatus.ok);
    return answer.matches
        .singleWhere((m) => m.portrait == '$character')
        .selection!;
  }

  /// A selection in the format before the membership revision existed.
  ///
  /// It is sealed under the old `add:` purpose with the session's own key,
  /// as an earlier release did. [revision] is the revision field the old
  /// format carried; it defaults to the character's authority revision.
  Future<String> legacySelection(
    AccessPilot who,
    int character, {
    String group = '10',
    GroupRole role = GroupRole.member,
    bool admin = true,
    int? revision,
  }) async {
    // A search makes the session's reference key exist.
    await selection(who, character, group: group, role: role, admin: admin);
    return db((s) async {
      final secret =
          (await s.db.unsafeQuery(
                'SELECT secret FROM access_group_session WHERE "sessionId"=@id',
                parameters: QueryParameters.named({
                  'id': int.parse(who.auth.authId),
                }),
              )).single.single!
              as List<int>;
      final row = (await SsoIdentityRow.db.findFirstRow(
        s,
        where: (t) => t.characterId.equals(character),
      ))!;
      final fields =
          '${row.id}:${row.accountId}:${row.characterId}:'
          '${row.ownershipGeneration}:${revision ?? row.authorityRevision}:'
          '${ssoDigest(row.characterName)}';
      final box = await AesGcm.with256bits().encrypt(
        utf8.encode(fields),
        secretKey: SecretKey(Uint8List.fromList(secret)),
        aad: utf8.encode('1:${who.auth.authId}:add:$admin:$group:${role.name}'),
      );
      return base64UrlEncode(box.concatenation());
    });
  }

  Future<String> removal(
    AccessPilot who,
    int character, {
    String group = '10',
    GroupRole role = GroupRole.member,
  }) async {
    final list = await asPilot(
      who,
      (s) => endpoint.groupPeople(s, group, role, null),
    );
    return list.people.singleWhere((m) => m.portrait == '$character').remove;
  }

  Future<Map<String, Object?>> assignment(
    AccessPilot who,
    String reference, {
    String group = '10',
    GroupRole role = GroupRole.member,
    bool admin = true,
    bool add = true,
    bool check = false,
    String? version,
  }) async => rpc(who, check ? 'groupAssignmentCheck' : 'groupAssignment', {
    'groupId': group,
    'role': role.name,
    'admin': admin,
    'add': add,
    'reference': reference,
    'revision': version ?? await revision(who),
  });
  Future<String> publishers(
    AccessPilot actor, {
    String label = 'Publishers',
  }) async {
    final old = await revision(actor);
    final created = await asPilot(
      actor,
      (s) => endpoint.groupCreate(s, label, '1' * 32, old),
    );
    expect(created.status, AccessStatus.ok);
    final group = created.groupId!;
    final granted = await asPilot(
      actor,
      (s) => endpoint.groupRight(
        s,
        group,
        'static-data.admin',
        true,
        created.revision!,
      ),
    );
    expect(granted.status, AccessStatus.ok);
    return group;
  }

  Future<AccessStatus> assign(
    AccessPilot actor,
    int character, {
    String group = '1',
    GroupRole role = GroupRole.administrator,
    bool add = true,
    bool admin = true,
  }) async {
    final reference = add
        ? await selection(
            actor,
            character,
            group: group,
            role: role,
            admin: admin,
          )
        : await removal(actor, character, group: group, role: role);
    final old = await revision(actor);
    return (await asPilot(
      actor,
      (s) =>
          endpoint.groupAssignment(s, group, role, admin, add, reference, old),
    )).status;
  }

  /// The membership revision stored for [character].
  Future<int> membership(int character) => db(
    (s) async =>
        (await s.db.unsafeQuery(
              'SELECT "membershipRevision" FROM esi_identity WHERE "characterId"=@c',
              parameters: QueryParameters.named({'c': character}),
            )).single.single
            as int,
  );

  Future<String> revision(AccessPilot who) async =>
      (await asPilot(who, (s) => endpoint.groupIndex(s, null, null))).revision!;

  Future<AccessSummary> summary(AccessPilot who) =>
      asPilot(who, endpoint.summary);

  Future<int> assignments(String group) => db(
    (s) async =>
        (await s.db.unsafeQuery(
              '''
    SELECT (SELECT count(*) FROM access_group_grant WHERE "groupId" = @group::bigint)
         + (SELECT count(*) FROM access_group_member WHERE "groupId" = @group::bigint)
         + (SELECT count(*) FROM access_group_manager WHERE "groupId" = @group::bigint)
    ''',
              parameters: QueryParameters.named({'group': int.parse(group)}),
            )).single.single
            as int,
  );
}
