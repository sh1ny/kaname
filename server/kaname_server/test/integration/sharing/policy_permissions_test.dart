import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:kaname_esi_sso/kaname_esi_sso.dart';
import 'package:kaname_server/server.dart' show serve;
import 'package:kaname_server/src/esi/sso_sessions.dart';
import 'package:kaname_server/src/generated/protocol.dart';
import 'package:kaname_server/src/kaname_serverpod.dart';
import 'package:kaname_server/src/sharing/sharing_policy_store.dart';
import 'package:kaname_server/src/sharing/sharing_rules.dart';
import 'package:serverpod/serverpod.dart';
import 'package:test/test.dart';

import '../support/character_fixture.dart';
import '../support/observe_postgres_lock.dart';
import '../support/ordered_account.dart';
import '../support/scratch_database.dart';

/// Every wait below is for an event; this only stops a hung test.
const _hang = Timeout(Duration(minutes: 10));

/// A value of the server setting, as an operator writes it.
String _setting(String level, {int revision = 37}) =>
    '{"revision":$revision,"enabledModules":["personalSkills"],'
    '"classes":{"characterSkills":"$level"}}';

/// The fingerprints the release before this change stored with a permission,
/// taken from that build. Real permissions hold them, so they are literals.
const _stored = {
  (1, SharingLevel.required):
      '4e5d6f97407d8133139f3825590b75c818f7c5ab08bbd91f0e6170ffef086f3c',
  (37, SharingLevel.required):
      '39adbe103fa93397e52ce5f6507d9adf3fa2df4025d4f4505df6c3c90e1efba7',
  (37, SharingLevel.optional):
      '6065a0aa756be6e199e387bf55b1e7d151cca123685c52ce34209b5d052dc99e',
};

void main() {
  late CharacterFixture f;
  late List<String> lines;

  setUp(() {
    f = CharacterFixture();
    lines = [];
  });

  /// A server's store that reads [setting] from its environment.
  SharingPolicyStore server(String? setting) =>
      SharingPolicyStore.fromEnvironment(
        {scopePolicySetting: ?setting},
        now: () => f.now,
        report: lines.add,
      );

  Future<List<SharingPolicyVersionRow>> versions() => f.use(
    (s) => SharingPolicyVersionRow.db.find(s, orderBy: (t) => t.version),
  );

  /// The Skills level of [version].
  SharingLevel level(SharingPolicyVersionRow version) => version.rules
      .singleWhere((rule) => rule.kind == SharingKind.skills)
      .level;

  test('a setting beside a saved version is ignored and logged once', () async {
    await f.start();
    await server(_setting('required')).importAtStart(f.pod.pod);
    expect(lines, [
      'sharing policy: $scopePolicySetting was copied to version 1 '
          'and can be removed',
    ]);
    for (final later in [
      _setting('required'),
      _setting('never', revision: 38),
    ]) {
      lines.clear();
      await server(later).importAtStart(f.pod.pod);
      expect(lines, [
        'sharing policy: version 1 is in use; '
            '$scopePolicySetting is ignored and can be removed',
      ]);
    }
    final only = (await versions()).single;
    expect(only.source, SharingPolicySource.imported);
    expect((only.esiRevision, level(only)), (37, SharingLevel.required));

    lines.clear();
    await server(null).importAtStart(f.pod.pod);
    expect(lines, isEmpty);

    // The version decides, whatever the setting beside it says.
    server(_setting('never', revision: 38)).bind(f.pod.pod);
    expect((await f.details())['policy'], 'required');
  });

  test(
    'a malformed setting saves nothing and its value is not logged',
    () async {
      await f.start();
      const secret = '{"revision":0,"note":"do-not-print"}';
      await server(secret).importAtStart(f.pod.pod);
      expect(await versions(), isEmpty);
      expect(lines.single, contains('$scopePolicySetting is invalid'));
      expect(lines.single, isNot(contains('do-not-print')));

      lines.clear();
      await server(null).importAtStart(f.pod.pod);
      expect(await versions(), isEmpty);
      expect(lines.single, contains('none exists'));
    },
  );

  test('a refused copy leaves the setting in charge and a later read copies '
      'it', () async {
    await f.start();
    await f.sql('''
      CREATE FUNCTION refuse_copy() RETURNS trigger LANGUAGE plpgsql AS
        \$\$ BEGIN RAISE EXCEPTION 'refused'; END \$\$;
    ''');
    await f.sql('''
      CREATE TRIGGER refuse_copy BEFORE INSERT ON sharing_policy_version
        FOR EACH ROW EXECUTE FUNCTION refuse_copy();
    ''');
    final store = server(_setting('required'));
    await store.importAtStart(f.pod.pod);
    expect(await versions(), isEmpty);
    expect(
      lines.single,
      allOf(contains('could not confirm'), contains('keep it set')),
    );
    store.bind(f.pod.pod);
    expect((await f.details())['policy'], 'required');

    await f.sql('DROP TRIGGER refuse_copy ON sharing_policy_version');
    lines.clear();
    final read = await f.use(
      (s) => s.db.transaction((tx) => store.ensureImported(s, tx)),
    );
    expect((read.imported, read.current?.version), (true, 1));
    expect((await versions()).single.esiRevision, 37);
  });

  test('two imports at once make one version 1', () async {
    await f.start();
    final first = server(_setting('required'));
    final second = server(_setting('required'));
    await withPostgresWaitBarrier(() async {
      late final Future<({SharingPolicyVersionRow? current, bool imported})>
      waiting;
      final won = await f.use(
        (s) => s.db.transaction((tx) async {
          final pid =
              (await s.db.unsafeQuery(
                    'SELECT pg_backend_pid()',
                    transaction: tx,
                  )).single.single!
                  as int;
          final done = await first.ensureImported(s, tx);
          waiting = f.use(
            (s) => s.db.transaction((tx) => second.ensureImported(s, tx)),
          );
          await f.use((s) => observePostgresLock(s, pid, waiting));
          return done;
        }),
      );
      final lost = await waiting;
      expect((won.imported, won.current?.version), (true, 1));
      expect((lost.imported, lost.current?.version), (false, 1));
    });
    expect(await versions(), hasLength(1));
  }, timeout: _hang);

  /// Starts the new build beside a permission for character 410 that the
  /// release before it stored under the setting [skills] and [revision].
  ///
  /// The setting isn't copied yet.
  Future<void> upgraded(SharingLevel skills, {int revision = 37}) async {
    f.refreshes = true;
    final setting = ScopePolicy.parse(
      _setting(skills.name, revision: revision),
    );
    await f.start(policy: setting);
    await f.seed(
      requiredPolicy: skills == SharingLevel.required ? setting : null,
    );
    final fingerprint = _stored[(revision, skills)]!;
    await f.sql('''
      UPDATE esi_scope_opt_in SET "policyFingerprint"='$fingerprint'
    ''');
    await f.sql('''
      UPDATE esi_holder_assignment SET "grantFingerprint"='$fingerprint' ||
        COALESCE(':' || (SELECT id FROM esi_scope_opt_in)::text, '')
    ''');
  }

  Future<void> copySetting() =>
      SharingPolicyStore.forPod(f.pod.pod)!.importAtStart(f.pod.pod);

  /// Saves the next version: Skills at [skills], [others] as given and every
  /// other kind at Never.
  Future<void> change(
    SharingLevel skills, {
    bool everyMember = false,
    List<SharingRule> others = const [],
  }) => f.signedIn((s) async {
    final base = await s.db.transaction(
      (tx) => SharingPolicyStore.current(s, tx),
    );
    final result = await SharingPolicyStore.forPod(f.pod.pod)!.save(
      s,
      base?.version ?? 0,
      completeSharingRules([
        SharingRule(
          kind: SharingKind.skills,
          level: skills,
          administrators: everyMember,
          everyMember: everyMember,
          groupIds: [],
        ),
        ...others,
      ]),
    );
    expect(result, isA<SharingSaved>());
  });

  void expireToken() => f.now = f.now.add(const Duration(hours: 2));

  Future<EsiTokenVaultRow> credential() =>
      f.use((s) async => (await EsiTokenVaultRow.db.findFirstRow(s))!);

  Future<SsoHolderRow> holder() =>
      f.use((s) async => (await SsoHolderRow.db.findFirstRow(s))!);

  /// Asks for the skills of 410 and returns the status with its reason.
  Future<(int, Object?)> skills() async {
    final revision = (await f.details())['revision']! as String;
    final reply = await f.readSkills(revision: revision);
    final body = jsonDecode(reply.body) as Map<String, Object?>;
    return (reply.statusCode, body['status']);
  }

  const refused = (403, 'holderOrScopeRequired');

  Matcher ok() =>
      isA<(int, Object?)>().having((reply) => reply.$1, 'status', 200);

  Future<http.Response> allow() async => f.post('character-allow', {
    'characterId': '410',
    'revision': (await f.details())['revision'],
    'permission': 'skills',
    'proofDigest': ssoDigest('proof'),
    'native': true,
    'nativeReturn': 1,
    'delivery': 'code',
  });

  test(
    'Never refuses a skills read and an Allow without an EVE request',
    () async {
      await upgraded(SharingLevel.required);
      await copySetting();
      expect(await skills(), ok());
      final wires = f.wires.length;

      await change(SharingLevel.never);
      expect(await skills(), refused);
      expect((await allow()).statusCode, 403);
      final details = await f.details();
      expect(details['policy'], 'disabled');
      expect((details['canRead'], details['canAllow']), (false, false));
      expect((f.wires.length, f.exchanges), (wires, 0));
      expect((await credential()).status, 'active');

      // Before the admission transaction the change decides; after it the
      // admitted read may finish.
      await change(SharingLevel.required);
      f.afterSkillsViewer = () => change(SharingLevel.never);
      expect(await skills(), refused);
      f.afterSkillsViewer = null;
      await change(SharingLevel.required);
      f.beforeWireReply = () => change(SharingLevel.never);
      expect(await skills(), ok());
      f.beforeWireReply = null;
      expect(await skills(), refused);
    },
  );

  for (final (given, other) in [
    (SharingLevel.required, SharingLevel.optional),
    (SharingLevel.optional, SharingLevel.required),
  ]) {
    test('a permission stops at another level and works again at its own: '
        '${given.name}', () async {
      await upgraded(given);
      await copySetting();
      final held = (await holder()).toJson();
      for (final level in [other, SharingLevel.never]) {
        await change(level);
        expect(await skills(), refused);
        expect((await f.details())['canRead'], false);
        final card = (await f.ordered()).cards.last.field('reading');
        expect(card['canRead'], false);
        expect(
          card['policy'],
          level == SharingLevel.never ? 'disabled' : level.name,
        );
      }
      await change(given);
      expect(await skills(), ok());
      expect((await f.details())['canRead'], true);
      final card = (await f.ordered()).cards.last.field('reading');
      expect((card['policy'], card['canRead']), (given.name, true));
      expect((await holder()).toJson(), held);
    });
  }

  test('other kinds and audiences keep the Skills permission', () async {
    await upgraded(SharingLevel.required);
    await copySetting();
    await change(
      SharingLevel.required,
      everyMember: true,
      others: [
        for (final kind in SharingKind.values)
          if (kind != SharingKind.skills)
            SharingRule(
              kind: kind,
              level: SharingLevel.optional,
              administrators: true,
              everyMember: false,
              groupIds: [],
            ),
      ],
    );
    expect((await versions()).last.version, 2);
    expect(await skills(), ok());
    expireToken();
    expect(await skills(), ok());
    expect(f.exchanges, 1);
  });

  test(
    'an approval from before a level change is refused and not saved',
    () async {
      await f.start(policy: ScopePolicy.parse(_setting('optional')));
      await copySetting();
      final approval = await f.begin();
      f.beforeExchange = () => change(SharingLevel.required);
      await f.callback(approval);
      f.beforeExchange = null;
      expect(await f.outcome(approval), 'notGranted');
      expect(f.exchanges, 1);
      expect(await f.use((s) => EsiTokenVaultRow.db.count(s)), 0);
      expect(await f.use((s) => SsoOptInRow.db.count(s)), 0);
      expect(await f.use((s) => SsoHolderRow.db.count(s)), 0);

      // An approval that commits beside a change is kept for its own level.
      final second = await f.begin();
      f.beforeGrantCommit = () => change(SharingLevel.never);
      await f.callback(second);
      f.beforeGrantCommit = null;
      expect(await f.outcome(second), 'granted');
      expect(await skills(), refused);
      await change(SharingLevel.required);
      expect(await skills(), ok());
    },
  );

  test(
    'a new EVE owner is recorded even when the level changed meanwhile',
    () async {
      await f.start(policy: ScopePolicy.parse(_setting('optional')));
      await copySetting();
      final approval = await f.begin();
      f
        ..approvedOwner = 'another-owner'
        ..beforeExchange = () => change(SharingLevel.required);
      await f.callback(approval);
      f.beforeExchange = null;
      expect(await f.outcome(approval), 'ownershipChanged');
      expect(await f.use((s) => EsiTokenVaultRow.db.count(s)), 0);
      expect(await f.use((s) => SsoHolderRow.db.count(s)), 0);
      final moved = await f.use(
        (s) async => (await SsoIdentityRow.db.findFirstRow(
          s,
          where: (t) => t.characterId.equals(410),
        ))!,
      );
      expect((moved.owner, moved.awaitingSignIn), ('another-owner', true));
      expect((await f.post('viewer', {}, bearer: f.alt)).statusCode, 401);
    },
  );

  test(
    'an old app opts in under the level in force when it is saved',
    () async {
      await f.start(policy: ScopePolicy.parse(_setting('never')));
      await copySetting();
      f.afterCharacterLock = (_) async {
        f.afterCharacterLock = null;
        await change(SharingLevel.optional);
      };
      final reply = await f.post('opt-in', {'enabled': true});
      expect(reply.statusCode, 200);
      final saved = await f.use(
        (s) async => (await SsoOptInRow.db.find(s)).single,
      );
      expect(saved.policyFingerprint, _stored[(37, SharingLevel.optional)]);
    },
  );

  test('a level change during a refresh keeps the credential and counts no '
      'rejection', () async {
    await upgraded(SharingLevel.required);
    await copySetting();
    expireToken();
    final before = await credential();

    // Before the pin: EVE isn't asked and the saved token stays.
    f.beforeRefresh = () => change(SharingLevel.never);
    expect(await skills(), (503, 'unavailable'));
    f.beforeRefresh = null;
    expect(f.exchanges, 0);
    final kept = await credential();
    expect(
      (kept.status, kept.generation, kept.sealedCredential, kept.leaseUntil),
      ('active', before.generation, before.sealedCredential, null),
    );

    // During the exchange: the token EVE changed is stored and the admitted
    // read finishes, while the next one is refused.
    await change(SharingLevel.required);
    f.beforeExchange = () => change(SharingLevel.never);
    expect(await skills(), ok());
    f.beforeExchange = null;
    final rotated = await credential();
    expect(rotated.status, 'active');
    expect(rotated.sealedCredential, isNot(before.sealedCredential));
    expect(await skills(), refused);

    await change(SharingLevel.required);
    expect(await skills(), ok());
    expect(f.exchanges, 1);
  });

  test('a lost opt-in at the refresh pin keeps the credential', () async {
    await upgraded(SharingLevel.optional);
    await copySetting();
    expireToken();
    f.beforeRefresh = () => f.sql('DELETE FROM esi_scope_opt_in');
    expect(await skills(), (503, 'unavailable'));
    expect((f.exchanges, (await credential()).status), (0, 'active'));
  });

  test('a handover closed during the exchange keeps the new token', () async {
    await upgraded(SharingLevel.required);
    await copySetting();
    expireToken();
    f.beforeExchange = () => f.sql('''
      UPDATE esi_holder_assignment SET "takeClosures"="takeClosures"+1,
        "lastTakeClosureAt"='${f.now.toIso8601String()}'
    ''');
    expect(await skills(), ok());
    f.beforeExchange = null;
    expect((await holder()).takeClosures, 4);
    expect(await skills(), ok());
    expect(f.exchanges, 1);
  });

  for (final (label, statement) in [
    ('block', 'UPDATE esi_identity SET blocked=TRUE WHERE "characterId"=410'),
    (
      'new scope',
      '''
      UPDATE esi_holder_assignment SET "requestedScopes"='[]'
    ''',
    ),
    (
      'new grant',
      'UPDATE esi_holder_assignment SET "grantFingerprint"=\'other\'',
    ),
  ]) {
    test('a $label during the exchange still refuses the new token', () async {
      await upgraded(SharingLevel.required);
      await copySetting();
      expireToken();
      f.beforeExchange = () => f.sql(statement);
      expect(await skills(), (403, 'esiReauthorize'));
      expect((await credential()).status, 'dead');
    });
  }

  test('a token EVE rejects still counts as rejected', () async {
    await upgraded(SharingLevel.required);
    await copySetting();
    expireToken();
    f
      ..rejectsRefresh = true
      ..beforeExchange = () => change(SharingLevel.never);
    expect(await skills(), (403, 'esiReauthorize'));
    expect((await credential()).status, 'dead');
  });

  group('a handover', () {
    final proof = 'a' * 43;
    Future<http.Response> move(String action, {int id = 410, String? owner}) =>
        f.post('character-move', {
          'action': action,
          'characterId': '$id',
          'revision': '0',
          if (action == 'start') ...{'proof': proof, 'sourceEpoch': '10'},
          'ownerFingerprint': ?owner,
        }, bearer: owner == null ? null : f.alt);

    test('starts only while the level allows the permission', () async {
      await upgraded(SharingLevel.required);
      await copySetting();
      f.afterMoveLookup = () => change(SharingLevel.optional);
      expect((await move('prepare')).statusCode, 403);
      f.afterMoveLookup = null;
      await change(SharingLevel.required);
      expect((await move('prepare')).statusCode, 200);

      f.afterMoveLookup = () => change(SharingLevel.never);
      expect((await move('start')).statusCode, 202);
      f.afterMoveLookup = null;
      final row = await holder();
      expect((row.phase, row.generation), ('serverHeld', 7));

      // One that started isn't stopped halfway.
      await change(SharingLevel.required);
      f.beforeReservation = () => change(SharingLevel.never);
      expect((await move('start')).statusCode, 200);
      expect((await holder()).phase, 'deviceReserved');
    });

    test('by the signing character itself follows the level too', () async {
      await upgraded(SharingLevel.required);
      await copySetting();
      Future<http.Response> take(Map<String, Object?> body) =>
          f.post('take-intent', body, bearer: f.alt);
      Future<http.Response> start() =>
          take({'action': 'start', 'proof': proof, 'sourceEpoch': '10'});

      await change(SharingLevel.never);
      expect((await take({'action': 'prepare'})).statusCode, 403);
      expect((await start()).statusCode, 202);
      final row = await holder();
      expect((row.phase, row.generation), ('serverHeld', 7));
      expect((await credential()).status, 'active');

      await change(SharingLevel.required);
      expect((await take({'action': 'prepare'})).statusCode, 200);
      // One that started isn't stopped halfway.
      f.beforeReservation = () => change(SharingLevel.never);
      expect((await start()).statusCode, 200);
      expect((await holder()).phase, 'deviceReserved');
    });

    test('to this server is offered only while Skills is asked for', () async {
      await f.start(policy: ScopePolicy.parse(_setting('required')));
      await copySetting();
      final owner = await f.use(
        (s) async => (await SsoIdentityRow.db.findFirstRow(
          s,
          where: (t) => t.characterId.equals(409),
        ))!.owner,
      );
      Future<int> check() async => (await move(
        'checkJoin',
        id: 409,
        owner: ssoDigest('409:$owner'),
      )).statusCode;
      expect(await check(), 200);
      f.afterMoveLookup = () => change(SharingLevel.never);
      expect(await check(), 403);
      f.afterMoveLookup = null;
      expect(await check(), 403);
      await change(SharingLevel.optional);
      expect(await check(), 200);
    });
  });

  test('no version and no setting sign in and request nothing', () async {
    await f.start();
    await copySetting();
    expect(await versions(), isEmpty);
    expect((await allow()).statusCode, 403);
    expect((await f.details())['policy'], 'unavailable');

    final proof = newOAuthProof();
    final started = await f.post('begin', {
      'proofDigest': ssoDigest(proof),
      'native': false,
    }, custom: f.headers()..remove('authorization'));
    final body = jsonDecode(started.body) as Map<String, Object?>;
    final url = Uri.parse(body['authorizationUrl']! as String);
    expect(url.queryParameters.containsKey('scope'), isFalse);
    f.skills = false;
    final Approval attempt = (
      attempt: body['attemptId']! as String,
      proof: proof,
      state: url.queryParameters['state']!,
      cookie: started.headers['set-cookie']?.split(';').first,
    );
    expect((await f.callback(attempt)).statusCode, 200);
    final settled = await f.post('complete', {
      'attemptId': attempt.attempt,
      'proof': proof,
    }, custom: f.headers()..remove('authorization'));
    expect((jsonDecode(settled.body) as Map)['outcome'], 'signedIn');
  });

  for (final (revision, level) in _stored.keys) {
    final name = '${level.name} at revision $revision';

    test('the setting becomes version 1 and permissions from the release '
        'before it still read and refresh: $name', () async {
      await upgraded(level, revision: revision);
      await copySetting();
      final only = (await versions()).single;
      expect(
        (only.source, only.esiRevision),
        (SharingPolicySource.imported, revision),
      );
      // Read through the version, not the setting: this one permits nothing.
      SharingPolicyStore(ScopePolicy.parse(_setting('never', revision: 99)))
          .bind(f.pod.pod);
      final held = (await holder()).toJson();
      expect(await skills(), ok());
      expect(f.exchanges, 0);
      expireToken();
      expect(await skills(), ok());
      expect(f.exchanges, 1);
      expect((await holder()).toJson(), held);
      expect((await f.details())['canRead'], true);
    });

    test('version 1 keeps earlier permissions working without the setting: '
        '$name', () async {
      await upgraded(level, revision: revision);
      await copySetting();
      SharingPolicyStore(null).bind(f.pod.pod);
      expect(await skills(), ok());
      expireToken();
      expect(await skills(), ok());
      expect(f.exchanges, 1);
    });
  }

  test('the start path copies the setting of its own environment', () async {
    final database = await ScratchDatabase.create();
    addTearDown(database.drop);
    final environment = {scopePolicySetting: _setting('required')};
    final pod = KanameServerpod(
      ['--mode', 'test', '--apply-migrations'],
      environment: environment,
      configOverride: (config) => config.copyWith(
        database: (config.database! as PostgresDatabaseConfig).withName(
          database.name,
        ),
      ),
    );
    addTearDown(() => pod.shutdown(exitProcess: false));
    await serve(pod, environment: environment);
    final only = await pod.withSession(
      (s) async => (await SharingPolicyVersionRow.db.find(s)).single,
      enableLogging: false,
    );
    expect(
      (only.version, only.source, only.esiRevision, level(only)),
      (1, SharingPolicySource.imported, 37, SharingLevel.required),
    );
  }, timeout: _hang);
}
