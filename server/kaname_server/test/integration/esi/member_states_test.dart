import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:jose/jose.dart';
import 'package:kaname_core/kaname_core.dart';
import 'package:kaname_esi_sso/kaname_esi_sso.dart';
import 'package:kaname_server/src/affiliation/member_state_reader.dart';
import 'package:kaname_server/src/esi/esi_call_log_store.dart';
import 'package:kaname_server/src/esi/member_accounts.dart';
import 'package:kaname_server/src/esi/member_roster_endpoint.dart';
import 'package:kaname_server/src/esi/sso_sessions.dart';
import 'package:kaname_server/src/generated/protocol.dart';
import 'package:kaname_server/src/kaname_serverpod.dart';
import 'package:kaname_server/src/privacy/privacy_scope.dart';
import 'package:serverpod/serverpod.dart';
import 'package:test/test.dart';

import '../support/account_change.dart';
import '../support/observed_database_session.dart';
import '../support/opener.dart' show testStore;
import '../support/scratch_database.dart';
import '../support/unlink_snapshot.dart';

const _rules = 'KANAME_MEMBER_STATE_RULES';
const _tree = 'KANAME_ORG_TREE';
const _defaultPolicy = {_tree: 'corporation:40', _rules: 'tree=member'};
const _hangGuard = Timeout(Duration(minutes: 3));

void main() {
  late _Install install;
  setUpAll(() async {
    install = _Install(await ScratchDatabase.create());
    addTearDown(install.database.drop);
  });
  setUp(() async {
    install.now = DateTime.utc(2026, 11, 29, 10);
    await install.start(_defaultPolicy);
    addTearDown(install.stop);
    await install.db(
      (s) => s.db.unsafeExecute(
        'TRUNCATE esi_identity, member_account RESTART IDENTITY CASCADE',
      ),
    );
  });

  test('restart applies new rules to the same observation', () async {
    await install.start({
      _tree: 'alliance:90',
      _rules: 'tree=member,alliance:90=guest,corporation:40=none',
    });
    final pilot = await install.signIn(1);
    await install.observe(_row(1, 40, 90));
    expect((await install.roster(pilot))['accountState'], 'none');
    final observation = install.now;
    await install.start({
      _tree: 'alliance:90',
      _rules: 'tree=member,alliance:90=guest',
    });
    final guest = await install.roster(pilot);
    expect(guest['accountState'], 'guest');
    expect(
      _observation(guest, 'main')['observedAt'],
      observation.toIso8601String(),
    );
    await install.start({_tree: 'alliance:90', _rules: 'tree=member'});
    expect((await install.roster(pilot))['accountState'], 'member');
  });

  test('unset or empty rules preserve sign-in and affiliation without assigning state', () async {
    for (final policy in [
      const {_tree: 'corporation:40'},
      const {_tree: 'corporation:40', _rules: ''},
    ]) {
      await install.start(policy);
      final admin = await install.signIn(1);
      expect(admin.admin, isFalse);
      final ordinary = await install.signIn(2);
      expect(ordinary.admin, isFalse);
      await install.refresh(
        (ids) async => const AffiliationReply([_rowOne, _rowTwo]),
      );
      final reply = await install.roster(ordinary);
      expect(reply['accountState'], 'none');
      expect(_observation(reply, 'main')['corporationId'], '40');
      expect(await install.db((s) => SsoIdentityRow.db.count(s)), 2);
    }
  });

  test(
    'an in-tree rule matches corporation, alliance and coalition trees',
    () async {
      final pilot = await install.signIn(1);
      await install.observe(_row(1, 40, 90));
      final other = await install.signIn(2);
      await install.observe(_row(2, 41, 92));
      for (final tree in ['corporation:40', 'alliance:90', 'coalition:89,90']) {
        await install.start({_tree: tree, _rules: 'tree=member'});
        expect(
          (await install.roster(pilot))['accountState'],
          'member',
          reason: tree,
        );
        expect(
          (await install.roster(other))['accountState'],
          'none',
          reason: tree,
        );
      }
    },
  );

  test('matching rules do not determine sign-in eligibility', () async {
    await install.start({
      _tree: 'corporation:40',
      _rules: 'tree=member,corporation:41=guest',
    });
    final beforeGuest = await install.signIn(1);
    final beforeOutsider = await install.signIn(2);
    await install.observe(_row(1, 41));
    await install.observe(_row(2, 42));
    final guest = await install.signIn(1);
    final outsider = await install.signIn(2);
    expect(guest.accountId, beforeGuest.accountId);
    expect(outsider.accountId, beforeOutsider.accountId);
    expect(guest.bearer, isNot(beforeGuest.bearer));
    expect(outsider.bearer, isNot(beforeOutsider.bearer));
    expect((await install.roster(guest))['accountState'], 'guest');
    expect((await install.roster(outsider))['accountState'], 'none');
  });

  test('outside member rules do not fall through to guest', () async {
    await install.start({
      _tree: 'alliance:91',
      _rules: 'alliance:90=guest,corporation:40=member',
    });
    final pilot = await install.signIn(1);
    await install.observe(_row(1, 40, 90));
    expect((await install.roster(pilot))['accountState'], 'none');
  });

  test('without a tree an exact guest rule still applies', () async {
    await install.start({_rules: 'tree=member,alliance:90=guest'});
    final guest = await install.signIn(1);
    final outside = await install.signIn(2);
    expect((await install.roster(guest))['accountState'], 'none');
    await install.observe(_row(1, 40, 90));
    await install.observe(_row(2, 40));
    expect((await install.roster(guest))['accountState'], 'guest');
    expect((await install.roster(outside))['accountState'], 'none');
  });

  test(
    'failed or omitted refresh keeps state until the character leaves the tree',
    () async {
      final pilot = await install.signIn(1);
      await install.observe(_row(1, 40, 90));
      final original = await install.roster(pilot);
      expect(original['accountState'], 'member');
      for (final result in [
        const AffiliationLookupFailed(),
        const AffiliationReply([]),
      ]) {
        install.advance();
        await install.refresh((_) async => result);
        final page = await install.roster(pilot);
        expect(page['accountState'], 'member');
        expect(_observation(page, 'main'), _observation(original, 'main'));
      }
      install.advance();
      await install.observe(_row(1, 41));
      final changed = await install.roster(pilot);
      expect(changed['accountState'], 'none');
      expect(
        _observation(changed, 'main'),
        containsPair('corporationId', '41'),
      );
      expect(_observation(changed, 'main')['allianceId'], isNull);
    },
  );

  test('main, signer and page do not limit the account state', () async {
    await install.start({
      _tree: 'corporation:40',
      _rules: 'tree=member,corporation:41=guest',
    });
    final main = await install.signIn(1);
    await install.link(main, 2);
    final signer = await install.signIn(2);
    await install.link(main, 3);
    await install.observe(_row(3, 41));
    await install.addRosterRows(main, 4, 53);
    await install.observe(_row(1, 43));
    await install.observe(_row(2, 44));
    await install.observe(_row(53, 40));
    final page = await install.roster(signer);
    expect(page['accountState'], 'member');
    expect(_characters(page), hasLength(50));
    expect(
      _characters(page)
          .map((row) => (row as Map<String, Object?>)['characterId']),
      isNot(contains('53')),
    );
    final later = await install.roster(signer, after: page['next']! as String);
    expect(later['accountState'], 'member');
    expect(_observation(later, 'main')['corporationId'], '43');
    expect(_observation(later, 'signing')['corporationId'], '44');
    final laterRows = _characters(later).cast<Map<String, Object?>>();
    final contributor = laterRows.singleWhere(
      (row) => row['characterId'] == '53',
    );
    final observed = contributor['affiliation'] as Map<String, Object?>;
    expect(observed['corporationId'], '40');
    expect(observed['observedAt'], install.now.toIso8601String());
    expect(await install.makeMain(main, 2), MemberAccountStatus.mainChanged);
    expect((await install.roster(main))['accountState'], 'member');
    expect((await install.roster(signer))['accountState'], 'member');
  });

  test('blocking, unlinking, transfer and refresh remove the last member contributor', () async {
    await install.start({
      _tree: 'corporation:40',
      _rules: 'tree=member,corporation:41=guest',
    });
    final main = await install.signIn(1);
    await install.observe(_row(1, 41));
    await install.link(main, 2);
    final alt = await install.signIn(2);
    await install.observe(_row(2, 40));
    Future<void> expectState(String state) async =>
        expect((await install.roster(main))['accountState'], state);
    await expectState('member');
    await install.block(2, true);
    await expectState('guest');
    await install.block(2, false);
    await expectState('member');
    await install.observe(_row(2, 42));
    await expectState('guest');
    await install.observe(_row(2, 40));
    expect(await install.unlink(main, 2), MemberAccountStatus.unlinked);
    await expectState('guest');
    await install.link(main, 2);
    await expectState('member');
    final signedAgain = await install.signIn(2);
    final buyer = await install.signIn(2, owner: 'different-owner');
    expect(buyer.accountId, isNot(main.accountId));
    await expectState('guest');
    expect((await install.roster(buyer))['accountState'], 'member');
    expect(
      _observation(await install.roster(buyer), 'main')['corporationId'],
      '40',
    );
    for (final revoked in [alt, signedAgain]) {
      await install.expectDenied(revoked);
    }
  });

  test('blocked and empty accounts have no eligible contributors', () async {
    final main = await install.signIn(1);
    await install.link(main, 2);
    await install.observe(_row(2, 40));
    await install.block(2, true);
    expect((await install.roster(main))['accountState'], 'none');
    final solo = await install.signIn(3);
    await install.observe(_row(3, 40));
    expect((await install.roster(solo))['accountState'], 'member');
    final buyer = await install.signIn(3, owner: 'different-owner');
    final empty = await install.db(
      (s) => s.db.transaction(
        (tx) =>
            MemberStateReader.forPod(s.serverpod)
                .readAccount(Opener.forTest(s, tx), solo.accountId),
      ),
    );
    expect(empty, MemberState.none);
    await install.expectDenied(solo);
    expect((await install.roster(buyer))['accountState'], 'member');
  });

  test(
    'state and affiliation share the snapshot across a refresh commit',
    () async {
      final pilot = await install.signIn(1);
      await install.observe(_row(1, 40, 90));
      final old = install.now;
      final checked = Completer<void>();
      final release = Completer<void>();
      final reply = install.db((s) async {
        s.updateAuthenticated(
          await install.sessions.authenticate(s, pilot.bearer),
        );
        final held = ObservedDatabaseSession(
          s,
          afterFirstRead: () async {
            checked.complete();
            await release.future;
          },
        );
        try {
          return (await MemberRosterEndpoint().page(held, null)).toJson();
        } finally {
          await held.close();
        }
      });
      try {
        await Future.any([
          checked.future,
          reply.then((_) => fail('roster returned without its viewer lookup')),
        ]);
        install.advance();
        await install.observe(_row(1, 41));
      } finally {
        release.complete();
      }
      final admitted = await reply;
      expect(admitted['accountState'], 'member');
      expect(
        _observation(admitted, 'main'),
        containsPair('corporationId', '40'),
      );
      expect(
        _observation(admitted, 'main')['observedAt'],
        old.toIso8601String(),
      );
      final fresh = await install.roster(pilot);
      expect(fresh['accountState'], 'none');
      expect(_observation(fresh, 'main')['corporationId'], '41');
      expect(
        _observation(fresh, 'main')['observedAt'],
        install.now.toIso8601String(),
      );
    },
    timeout: _hangGuard,
  );

  test(
    'an older response cannot change the roster observation or its time',
    () async {
      final pilot = await install.signIn(1);
      final entered = Completer<void>();
      final older = Completer<AffiliationLookupResult>();
      final pending = install.refresh((_) {
        entered.complete();
        return older.future;
      });
      late final DateTime stored;
      try {
        await Future.any([
          entered.future,
          pending.then((_) => fail('old lookup did not enter')),
        ]);
        install.advance();
        await install.observe(_row(1, 40, 90));
        stored = install.now;
        install.advance();
      } finally {
        older.complete(AffiliationReply([_row(1, 41)]));
        await pending;
      }
      final reply = await install.roster(pilot);
      expect(reply['accountState'], 'member');
      expect(_observation(reply, 'main')['corporationId'], '40');
      expect(_observation(reply, 'main')['allianceId'], '90');
      expect(
        _observation(reply, 'main')['observedAt'],
        stored.toIso8601String(),
      );
    },
    timeout: _hangGuard,
  );

  test('a foreign cursor and account capabilities do not widen an exact-session roster', () async {
    final admin = await install.signIn(1);
    final outsider = await install.signIn(2);
    expect(admin.admin, isFalse);
    await install.link(outsider, 3);
    await install.link(admin, 100);
    final survivingSigner = await install.signIn(100);
    await install.observe(_row(1, 41));
    await install.observe(_row(100, 42));
    await install.observe(_row(2, 40));
    await install.observe(_row(3, 40));
    await install.addRosterRows(outsider, 6, 54);
    final foreign = await install.roster(outsider);
    expect(foreign['accountState'], 'member');
    final reply = await install.roster(admin, after: foreign['next'] as String);
    expect(reply['accountState'], 'none');
    expect(_observation(reply, 'main')['corporationId'], '41');
    expect(_observation(reply, 'signing')['corporationId'], '41');
    final row = _characters(reply).single as Map<String, Object?>;
    expect(row['characterId'], '100');
    expect((row['affiliation'] as Map<String, Object?>)['corporationId'], '42');
    final auth = await install.db(
      (s) => install.sessions.authenticate(s, admin.bearer),
    );
    expect(auth?.scopes, isEmpty);
    await install.db((s) => install.sessions.signOut(s, admin.bearer));
    await install.expectDenied(admin);
    final alreadyAuthenticated = await install.db((s) {
      s.updateAuthenticated(auth);
      return MemberRosterEndpoint().page(s, null);
    });
    expect(alreadyAuthenticated.status, MemberRosterStatus.denied);
    expect(alreadyAuthenticated.accountState, isNull);
    expect(alreadyAuthenticated.main, isNull);
    expect(alreadyAuthenticated.characters, isEmpty);
    expect((await install.roster(survivingSigner))['accountState'], 'none');
  });
}

const AffiliationRow _rowOne = (
  characterId: 1,
  corporationId: 40,
  allianceId: null,
  factionId: null,
);
const AffiliationRow _rowTwo = (
  characterId: 2,
  corporationId: 40,
  allianceId: null,
  factionId: null,
);

AffiliationRow _row(int id, int corporation, [int? alliance]) => (
  characterId: id,
  corporationId: corporation,
  allianceId: alliance,
  factionId: null,
);

Map<String, Object?> _observation(Map<String, Object?> page, String role) =>
    (page[role] as Map<String, Object?>)['affiliation'] as Map<String, Object?>;

List<Object?> _characters(Map<String, Object?> page) =>
    page['characters']! as List<Object?>;

typedef _Pilot = ({int accountId, String bearer, bool admin});

final class _Install {
  _Install(this.database);

  final ScratchDatabase database;
  final _key = JsonWebKey.generate('RS256', keyBitLength: 2048);
  final _sessionTime = DateTime.utc(2026, 11, 29, 10);
  late final CcpJwtVerifier _verifier = CcpJwtVerifier(
    now: () => _sessionTime,
    loadKeys: () async => [
      {
        'kty': 'RSA',
        'kid': 'member-test',
        'use': 'sig',
        'alg': 'RS256',
        'e': (_key.toJson()['e'] as String).replaceAll('=', ''),
        'n': (_key.toJson()['n'] as String).replaceAll('=', ''),
      },
    ],
  );
  KanameServerpod? _pod;
  late SsoSessions sessions;
  DateTime now = DateTime.utc(2026, 11, 29, 10);

  void advance() => now = now.add(const Duration(hours: 1));

  Future<void> start(Map<String, String> env) async {
    await stop();
    sessions = SsoSessions(now: () => _sessionTime, bootstrapCharacters: {1});
    final pod = _pod = KanameServerpod(
      ['--mode', 'test', '--apply-migrations'],
      environment: env,
      authenticationHandler: sessions.authenticate,
      configOverride: (config) => config.copyWith(
        database: (config.database! as PostgresDatabaseConfig).withName(
          database.name,
        ),
        redis: RedisConfig(enabled: false, host: 'localhost', port: 8091),
        futureCallExecutionEnabled: false,
      ),
    );
    sessions.bind(pod);
    await pod.start(runInGuardedZone: false);
  }

  Future<void> stop() async {
    final pod = _pod;
    _pod = null;
    await pod?.shutdown(exitProcess: false);
  }

  Future<T> db<T>(Future<T> Function(Session) run) =>
      _pod!.withSession(run, enableLogging: false);

  Future<CcpVerifiedIdentity> _claims(int id, String owner) async {
    final signer = JsonWebSignatureBuilder()
      ..stringContent = jsonEncode({
        'iss': 'login.eveonline.com',
        'aud': ['fixture-app', 'EVE Online'],
        'sub': 'CHARACTER:EVE:$id',
        'name': 'Pilot $id',
        'owner': owner,
        'exp':
            _sessionTime.add(const Duration(hours: 1)).millisecondsSinceEpoch ~/
            1000,
      })
      ..addRecipient(
        JsonWebKey.fromJson({..._key.toJson(), 'kid': 'member-test'}),
        algorithm: 'RS256',
      );
    return await _verifier.verify(
      signer.build().toCompactSerialization(),
      clientId: 'fixture-app',
    ) as CcpVerifiedIdentity;
  }

  Future<_Pilot> signIn(int id, {String owner = 'owner'}) async {
    final claims = await _claims(id, owner);
    final reply = await db(
      (s) => sessions.signIn(
        s,
        claims,
        claims.expiresAt,
        sessions.registerBrowserAttempt(),
      ),
    );
    return (
      accountId: int.parse(reply!['memberId']! as String),
      bearer: reply['session']! as String,
      admin: reply['admin']! as bool,
    );
  }

  Future<MemberActor> _actor(Session s, _Pilot pilot) async {
    final current = (await sessions.viewer(s, pilot.bearer))!;
    return (
      account: current.accountId,
      session: current.sessionId,
      character: current.identity.characterId,
      live: LiveViewer.forTest(current.accountId, current.sessionId),
    );
  }

  Future<void> link(_Pilot pilot, int id) async {
    final claims = await _claims(id, 'owner');
    final linked = await db(
      (s) async => linkOf(
        linkAs(
          MemberAccounts(sessions, EsiCallLogStore()),
          s,
          await _actor(s, pilot),
          claims,
          claims.expiresAt,
          () => _sessionTime,
          sessions.registerBrowserAttempt(),
        ),
      ),
    );
    expect(linked, isA<Linked>());
  }

  Future<MemberAccountStatus> makeMain(_Pilot pilot, int id) => db(
    (s) async => statusOf(
      MemberAccounts(
        sessions,
        EsiCallLogStore(),
      ).makeMain(s, byId(await _actor(s, pilot)), id),
    ),
  );

  Future<MemberAccountStatus> unlink(_Pilot pilot, int id) => db(
    (s) async => statusOf(
      MemberAccounts(
        sessions,
        EsiCallLogStore(),
      ).unlink(s, byId(await _actor(s, pilot)), id, await keepAccess(s, id)),
    ),
  );

  Future<void> block(int id, bool blocked) => db((s) async {
    final row = (await SsoIdentityRow.db.findFirstRow(
      s,
      where: (t) => t.characterId.equals(id),
    ))!;
    await SsoIdentityRow.db.updateRow(
      s,
      row.copyWith(blocked: blocked),
      columns: (t) => [t.blocked],
    );
  });

  Future<void> addRosterRows(_Pilot pilot, int from, int through) async {
    await db(
      (s) => s.db.unsafeExecute(
        '''
      INSERT INTO esi_identity ("characterId", owner, "characterName", blocked, "accountId")
      SELECT n, 'owner', 'Pilot ' || n, false, @account::bigint
      FROM generate_series(@first::bigint, @last::bigint) AS n
      ''',
        parameters: QueryParameters.named({
          'account': pilot.accountId,
          'first': from,
          'last': through,
        }),
      ),
    );
  }

  Future<void> observe(AffiliationRow row) async {
    final identity = await db(
      (s) => SsoIdentityRow.db.findFirstRow(
        s,
        where: (t) => t.characterId.equals(row.characterId),
      ),
    );
    await refresh((ids) async {
      expect(ids, [row.characterId]);
      return AffiliationReply([row]);
    }, identityId: identity!.id!);
  }

  Future<AffiliationJobResult> refresh(
    Future<AffiliationLookupResult> Function(List<int>) lookup, {
    int? identityId,
  }) => db(
    (s) => AffiliationJob(
      registry: testStore(s),
      lookup: lookup,
      now: () => now,
      isStopping: () => false,
      onIssue: (issue, _) => expect(issue, isNot(AffiliationIssue.writeFailed)),
      identityId: identityId,
    ).run(),
  );

  Future<http.Response> _request(_Pilot pilot, String? after) => http.post(
    Uri.parse('http://127.0.0.1:${_pod!.server.port}/memberRoster/page'),
    headers: {
      'authorization': 'Bearer ${pilot.bearer}',
      'content-type': 'application/json',
    },
    body: jsonEncode({'after': after}),
  );

  Future<Map<String, Object?>> roster(_Pilot pilot, {String? after}) async {
    final response = await _request(pilot, after);
    expect(response.statusCode, 200, reason: response.body);
    return jsonDecode(response.body) as Map<String, Object?>;
  }

  Future<void> expectDenied(_Pilot pilot) async {
    final response = await _request(pilot, null);
    expect(response.statusCode, anyOf(401, 403));
    expect(response.body, isNot(contains('accountState')));
    expect(response.body, isNot(contains('affiliation')));
  }
}
