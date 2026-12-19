@Timeout(Duration(minutes: 4))
library;

import 'dart:async';
import 'dart:convert';

import 'package:kaname_server/src/esi/esi_call_log_store.dart';
import 'package:kaname_server/src/esi/member_accounts.dart';
import 'package:kaname_server/src/esi/sso_sessions.dart';
import 'package:kaname_server/src/generated/protocol.dart';
import 'package:kaname_server/src/privacy/privacy_scope.dart';
import 'package:serverpod/serverpod.dart';
import 'package:test/test.dart';

import '../support/account_change.dart';
import '../support/cookie_session_pod.dart';
import '../support/observe_postgres_lock.dart';
import '../support/observed_database_session.dart';
import '../support/unlink_snapshot.dart';

typedef _Json = Map<String, Object?>;

void main() {
  late CookiePod pod;
  late CookiePilot actor;
  setUp(() async {
    pod = await CookiePod.start();
    addTearDown(pod.stop);
    addTearDown(pod.close);
    actor = await pod.signIn(410);
  });

  Future<T> db<T>(Future<T> Function(Session) action) =>
      pod.pod.pod.withSession(action, enableLogging: false);

  Future<void> sql(String query, [Map<String, Object?>? values]) async {
    await db(
      (s) => s.db.unsafeExecute(
        query,
        parameters: values == null ? null : QueryParameters.named(values),
      ),
    );
  }

  Future<CookiePilot> addAlt() async {
    await sql(
      '''INSERT INTO esi_identity ("accountId", "characterId", owner, "characterName", blocked)
      VALUES (@account, 411, 'owner', 'Pilot 411', false)''',
      {'account': actor.accountId},
    );
    return pod.signIn(411);
  }

  Future<String> key(CookiePilot pilot) => db(
    (s) async =>
        (await s.db.unsafeQuery(
              'SELECT "entryKey"::text FROM esi_session WHERE digest = @digest',
              parameters: QueryParameters.named({
                'digest': ssoDigest(pilot.bearer),
              }),
            )).single.single
            as String,
  );

  Map<String, List<String>> native(CookiePilot pilot) =>
      pod.browserHeaders(null)
        ..remove(cookieMarker)
        ..remove('origin')
        ..['authorization'] = ['Bearer ${pilot.bearer}'];

  Future<CookieReply> call(
    String route, {
    String body = '{}',
    Map<String, List<String>>? headers,
    CookiePilot? asPilot,
  }) async {
    final reply = await pod.send(
      'auth/esi/$route',
      body: body,
      headers: headers ?? pod.browserHeaders(asPilot ?? actor),
    );
    expect(reply.headers, isNot(contains('set-cookie')));
    expect(reply.headers['cache-control'], contains('no-store'));
    return reply;
  }

  _Json ok(CookieReply reply) {
    expect(reply.status, 200, reason: reply.body);
    return jsonDecode(reply.body) as _Json;
  }

  Future<CookieReply> revoke(
    String entry, {
    CookiePilot? asPilot,
    bool app = false,
  }) => call(
    'revoke-session',
    body: jsonEncode({'entry': entry}),
    asPilot: asPilot,
    headers: app ? native(asPilot ?? actor) : null,
  );

  Future<_Json> page({String? after, CookiePilot? asPilot}) async {
    final reply = await call(
      'sessions',
      body: jsonEncode({'after': ?after}),
      asPilot: asPilot,
    );
    expect(utf8.encode(reply.body).length, lessThanOrEqualTo(8192));
    final result = ok(reply);
    expect(result['status'], 'ok');
    return result;
  }

  List<_Json> rows(_Json page) =>
      (page['entries'] as List<Object?>).cast<_Json>();

  // Wait for the second backend to queue for the first backend's account
  // lock. Only the test sessions replace the production lock deadlines.
  Future<(T, U)> race<T extends Object, U extends Object>(
    Future<T> Function() first,
    Future<U> Function() second,
  ) async {
    final held = Completer<int>();
    final release = Completer<void>();
    var armed = true;
    pod.observe = (s) {
      final pause = armed;
      armed = false;
      return ObservedDatabaseSession(
        s,
        unboundedFirstLock: true,
        afterAccountLock: pause
            ? (tx) async {
                final pid = await s.db.unsafeQuery(
                  'SELECT pg_backend_pid()',
                  transaction: tx,
                );
                held.complete(pid.single.single as int);
                await release.future;
              }
            : null,
      );
    };
    final a = first();
    late Future<U> b;
    try {
      final holder = await Future.any([
        held.future,
        a.then<int>((_) => fail('Did not lock the account')),
      ]);
      b = second();
      await db((s) => observePostgresLock(s, holder, b));
    } finally {
      release.complete();
      pod.observe = null;
    }
    return (a, b).wait;
  }

  Future<CookieReply> bulk({CookiePilot? asPilot}) =>
      call('revoke-others', asPilot: asPilot);
  const done = {'status': 'revokedOthers'};

  test('Sign out everywhere else from a browser', () async {
    final other = await pod.signIn(410);
    for (final headers in [
      pod.browserHeaders(actor, named: other.ref),
      pod.browserHeaders(null, named: actor.ref),
      pod.browserHeaders(actor)..remove(cookieMarker),
      pod.browserHeaders(actor)..['authorization'] = ['Bearer ${other.bearer}'],
      native(actor)..['cookie'] = ['$cookieName=${other.bearer}'],
    ]) {
      expect(
        (await call('revoke-others', headers: headers)).status,
        isIn([400, 401, 409]),
      );
    }
    for (final body in [
      'null',
      '[]',
      '{"account":1}',
      '{"entry":null}',
      '{"after":"unknown:${await key(other)}"}',
    ]) {
      expect((await call('revoke-others', body: body)).status, 400);
    }
    expect(await pod.sessionExists(other), isTrue);
    expect(ok(await bulk()), done);
    expect(await pod.sessionExists(other), isFalse);
    expect(await pod.sessionExists(actor), isTrue);
  });

  test('Confirm with several characters and pages', () async {
    final alt = await addAlt();
    final foreign = await pod.signIn(412);
    final targets = [
      actor,
      for (var i = 0; i < 7; i++) await pod.signIn(410),
      await pod.signIn(411),
    ];
    actor = alt;
    await sql('UPDATE esi_session SET ref=NULL WHERE ref=@ref', {
      'ref': targets.first.ref,
    });
    await sql(
      '''INSERT INTO esi_scope_opt_in ("identityId",owner,"scopeClass","policyFingerprint")
      SELECT id,owner,'skills','policy' FROM esi_identity WHERE "characterId"=410''',
    );
    await sql('''INSERT INTO esi_token_vault ("characterId","holderKind","holderId",generation,status,"sealedCredential",fence)
      VALUES (410,'server','fixture',1,'active','sealed',1)''');
    expect((await page())['next'], isNotNull);
    expect(ok(await call('revoke-others', headers: native(actor))), done);
    for (final target in targets) {
      expect((await call('sessions', asPilot: target)).status, 401);
    }
    expect(await pod.sessionExists(foreign), isTrue);
    expect(rows(await page()).single['entry'], await key(alt));
    final authority = await db(
      (s) => s.db.unsafeQuery('''
      SELECT v."sealedCredential",o."policyFingerprint" FROM esi_token_vault v
      JOIN esi_identity i ON v."characterId"=i."characterId"
      JOIN esi_scope_opt_in o ON o."identityId"=i.id WHERE v."characterId"=410
    '''),
    );
    expect(authority.single.toList(), ['sealed', 'policy']);
  });

  test('A single sign-out is still pending', () async {
    for (final singleFirst in [true, false]) {
      final row = await key(await pod.signIn(410));
      final extra = await pod.signIn(410);
      final (one, two) = singleFirst
          ? await race(() => revoke(row), bulk)
          : await race(bulk, () => revoke(row));
      expect(ok(singleFirst ? one : two), {
        'status': singleFirst ? 'revoked' : 'absent',
      });
      expect(ok(singleFirst ? two : one), done);
      expect(await pod.sessionExists(extra), isFalse);
      expect(rows(await page()), hasLength(1));
    }
  });

  test('Another sign-in finishes before acceptance', () async {
    final (newer, result) = await race(() => pod.signIn(410), bulk);
    expect(ok(result), done);
    expect(await pod.sessionExists(newer), isFalse);
    expect(await pod.sessionExists(actor), isTrue);
  });

  test('Another sign-in finishes after acceptance', () async {
    final other = await pod.signIn(410);
    final (result, newer) = await race(bulk, () => pod.signIn(410));
    expect(ok(result), done);
    expect(await pod.sessionExists(other), isFalse);
    expect(await pod.sessionExists(newer), isTrue);
    expect(rows(await page()).last['entry'], await key(newer));
  });

  test('Another session ends first', () async {
    final target = await pod.signIn(410);
    await pod.end(target);
    expect(ok(await bulk()), done);
    expect(await pod.sessionExists(actor), isTrue);
  });

  test('A server error interrupts deletion', () async {
    final second = await pod.signIn(410);
    final third = await addAlt();
    await sql(r'''
      CREATE FUNCTION fail_bulk() RETURNS trigger LANGUAGE plpgsql AS $$
      BEGIN RAISE EXCEPTION 'rollback'; END
      $$
    ''');
    await sql(
      'CREATE TRIGGER refuse_delete AFTER DELETE ON esi_session FOR EACH STATEMENT EXECUTE FUNCTION fail_bulk()',
    );
    expect((await bulk()).status, 503);
    for (final pilot in [actor, second, third]) {
      expect(await pod.sessionExists(pilot), isTrue);
    }
    await sql('DROP TRIGGER refuse_delete ON esi_session');
    expect(ok(await bulk()), done);
  });

  test(
    'Competing bulk sign-outs preserve exactly the admitted actor',
    () async {
      final rival = await addAlt();
      final (won, lost) = await race(bulk, () => bulk(asPilot: rival));
      expect(ok(won), done);
      expect(lost.status, 401);
      expect(await pod.sessionExists(actor), isTrue);
      expect(await pod.sessionExists(rival), isFalse);
    },
  );

  test('Expiry at the account lock denies bulk sign-out permanently', () async {
    final start = pod.now;
    pod.now = start.add(const Duration(hours: 1));
    final other = await addAlt();
    pod.observe = (s) => ObservedDatabaseSession(
      s,
      afterAccountLock: (_) async {
        pod.now = start.add(const Duration(days: 30));
      },
    );
    expect((await bulk()).status, 401);
    pod.observe = null;
    pod.now = start;
    expect(await pod.sessionExists(actor), isFalse);
    expect(await pod.sessionExists(other), isTrue);
  });

  test(
    'An unconfirmed commit cannot revoke a replacement on a check',
    () async {
      final other = await pod.signIn(410);
      pod.afterCommit = () async =>
          throw StateError('commit acknowledgment lost');
      expect((await bulk()).status, 503);
      pod.afterCommit = null;
      expect(await pod.sessionExists(other), isFalse);
      final replacement = await pod.signIn(410);
      expect(rows(await page()).last['entry'], await key(replacement));
      expect(await pod.sessionExists(replacement), isTrue);
    },
  );

  test('Another character requests the same list', () async {
    final alt = await addAlt();
    final ready = Completer<void>();
    final release = Completer<void>();
    pod.observe = (s) => ObservedDatabaseSession(
      s,
      transactionNumber: 2,
      beforeCommit: () async {
        if (ready.isCompleted) return;
        ready.complete();
        await release.future;
      },
    );
    final first = call('sessions');
    try {
      await Future.any([
        ready.future,
        first.then<void>((_) => fail('list never read')),
      ]);
      expect((await call('sessions', asPilot: alt)).status, 429);
      expect(ok(await bulk()), done);
    } finally {
      release.complete();
      await first;
      pod.observe = null;
    }
    expect(rows(await page()), hasLength(1));
    pod.observe = (s) => ObservedDatabaseSession(
      s,
      transactionNumber: 2,
      beforeCommit: () async => throw StateError('failed page'),
    );
    expect((await call('sessions')).status, 503);
    pod.observe = null;
    expect(rows(await page()), hasLength(1));
  });

  for (final lists in [0, 12]) {
    test(
      lists == 0 ? 'All capacity is exhausted' : 'List capacity is exhausted',
      () async {
        final target = await key(await pod.signIn(410));
        final release = Completer<void>();
        final requests = <Future<CookieReply>>[];
        var attempts = 0;
        Future<void> hold(Future<CookieReply> Function() send) async {
          final ready = Completer<void>();
          pod.beforeAcquire = () async {
            attempts++;
            ready.complete();
            await release.future;
          };
          final request = send();
          requests.add(request);
          await Future.any([
            ready.future,
            request.then<void>((_) => fail('request not admitted')),
          ]);
          pod.beforeAcquire = () async {
            attempts++;
            throw StateError('unexpected database access');
          };
        }

        try {
          for (var i = 0; i < lists; i++) {
            await hold(() => call('sessions'));
          }
          if (lists != 0) {
            expect((await call('sessions')).status, 429);
            expect(attempts, lists);
          }
          await hold(() => revoke(target));
          while (requests.length < 16) {
            await hold(bulk);
          }
          for (final send in [
            () => call('sessions'),
            () => revoke(target),
            () => bulk(),
          ]) {
            final busy = await send();
            expect(busy.status, 429);
            expect(jsonDecode(busy.body), {'status': 'busy'});
          }
          expect(attempts, 16);
        } finally {
          pod.beforeAcquire = null;
          release.complete();
          await Future.wait(requests);
        }
        expect(ok(await bulk()), done);
        expect(rows(await page()), hasLength(1));
      },
    );
  }

  test('End a second browser', () async {
    final target = await pod.signIn(410);
    final entry = await key(target);
    final current = await key(actor);
    final before = await page();
    expect(before.keys, unorderedEquals(['status', 'entries', 'next']));
    expect(rows(before), [
      {
        'entry': current,
        'current': true,
        'characterName': 'Pilot 410',
        'client': 'unknown',
        'system': 'unknown',
        'lastUsedAt': pod.now.toIso8601String(),
        'expiresAt': pod.now.add(const Duration(days: 30)).toIso8601String(),
      },
      {
        'entry': entry,
        'current': false,
        'characterName': 'Pilot 410',
        'client': 'unknown',
        'system': 'unknown',
        'lastUsedAt': pod.now.toIso8601String(),
      },
    ]);
    expect(
      (await call(
        'session/end',
        body: jsonEncode({'sessionRef': entry}),
      )).status,
      400,
    );
    expect(ok(await revoke(entry)), {'status': 'revoked'});
    expect(await pod.sessionExists(target), isFalse);
    expect(await pod.sessionExists(actor), isTrue);
    expect((await call('sessions', asPilot: target)).status, 401);
  });

  test('End a browser from an app', () async {
    final target = await addAlt();
    final another = await pod.signIn(411);
    final entry = await key(target);
    final response = ok(await call('sessions', headers: native(actor)));
    expect(
      rows(response).where((e) => e['entry'] == entry).single['characterName'],
      'Pilot 411',
    );
    expect(ok(await revoke(entry, app: true)), {'status': 'revoked'});
    expect((await call('viewer', asPilot: target)).status, 401);
    expect((await call('sessions', asPilot: another)).status, 200);
    expect((await call('sessions', headers: native(actor))).status, 200);
  });

  test('The cookie switched while Settings stayed open', () async {
    final next = await pod.signIn(410);
    final entry = await key(actor);
    for (final (route, body) in [
      ('sessions', '{}'),
      ('revoke-session', '{"entry":"$entry"}'),
    ]) {
      final reply = await call(
        route,
        body: body,
        headers: pod.browserHeaders(next, named: actor.ref),
      );
      expect(reply.status, 409);
      expect(jsonDecode(reply.body), {'status': 'sessionChanged'});
    }
    expect(await pod.sessionExists(actor), isTrue);
    expect(await pod.sessionExists(next), isTrue);
  });

  test('A site or a reference tries to act alone', () async {
    final victim = await pod.signIn(410);
    final entry = await key(victim);
    for (final headers in [
      pod.browserHeaders(null, named: actor.ref),
      pod.browserHeaders(null, named: entry),
      pod.browserHeaders(actor, namePilot: false),
      pod.browserHeaders(actor)..remove(cookieMarker),
      pod.browserHeaders(actor)..remove('origin'),
      pod.browserHeaders(actor)..['origin'] = ['https://other.invalid'],
      pod.browserHeaders(actor)..['authorization'] = ['Bearer ${actor.bearer}'],
      pod.browserHeaders(actor)..[cookieMarker] = ['cookie', 'cookie'],
      pod.browserHeaders(actor)..['x-kaname-session'] = [actor.ref, actor.ref],
      native(actor)
        ..['authorization'] = [
          'Bearer ${actor.bearer}',
          'Bearer ${actor.bearer}',
        ],
      native(actor)..['cookie'] = ['$cookieName=${victim.bearer}'],
    ]) {
      for (final (route, body) in [
        ('sessions', '{}'),
        ('revoke-session', '{"entry":"$entry"}'),
      ]) {
        final reply = await call(route, body: body, headers: headers);
        expect(reply.status, isIn([400, 401, 409]));
        expect(reply.body, isNot(contains('entries')));
      }
    }
    for (final body in [
      '[]',
      '{"entry":"$entry","entry":"$entry"}',
      '{"entry":"${entry.toUpperCase()}"}',
      '{"entry":"${victim.ref}"}',
      '{"entry":"$entry","account":5}',
    ]) {
      expect((await call('revoke-session', body: body)).status, 400);
    }
    for (final body in [
      'null',
      '{"after":null}',
      '{"after":"1:$entry"}',
      '{"after":"-5:$entry"}',
      '{"after":"00:$entry"}',
      '{"after":"99999999999999999999999:$entry"}',
      '{"after":"unknown:$entry","after":"unknown:$entry"}',
    ]) {
      expect((await call('sessions', body: body)).status, 400);
    }
    expect(await pod.sessionExists(victim), isTrue);
  });

  test('More sessions than one page', () async {
    final alt = await addAlt();
    final others = [
      alt,
      for (var i = 0; i < 7; i++) await pod.signIn(410),
      for (var i = 0; i < 7; i++) await pod.signIn(411),
    ];
    await sql(
      'UPDATE esi_session SET "lastUsedAt"=NULL,ref=NULL WHERE "accountId"=@account AND id IN (SELECT id FROM esi_session ORDER BY id DESC LIMIT 8)',
      {'account': actor.accountId},
    );
    await sql('UPDATE esi_identity SET "characterName"=@name', {
      'name': '\u0001' * 128,
    });
    final first = await page();
    expect(await page(), first);
    expect(rows(first), hasLength(6));
    final end = rows(first).last['entry'] as String;
    final seen = [...rows(first)];
    final keys = [
      await key(actor),
      for (final pilot in others) await key(pilot),
    ];
    expect(ok(await revoke(end)), {'status': 'revoked'});
    final second = await page(after: first['next'] as String);
    expect(rows(second), hasLength(6));
    expect(second['next'], startsWith('unknown:'));
    final third = await page(after: second['next'] as String);
    expect(third['next'], isNull);
    seen
      ..addAll(rows(second))
      ..addAll(rows(third));
    expect(seen.map((row) => row['entry']), unorderedEquals(keys));
    expect(
      seen
          .skip(1)
          .every((e) => e['current'] == false && !e.containsKey('expiresAt')),
      isTrue,
    );
    expect(seen.take(8).every((e) => e['lastUsedAt'] != null), isTrue);
    expect(seen.skip(8).every((e) => e['lastUsedAt'] == null), isTrue);
    for (final group in [seen.sublist(1, 8), seen.sublist(8)]) {
      final entries = group.map((e) => e['entry'] as String).toList();
      expect(
        entries,
        orderedEquals(entries.toList()..sort((a, b) => b.compareTo(a))),
      );
    }
  });

  test('Membership or session changes', () async {
    final alt = await addAlt();
    final remote = await key(alt);
    final other = await pod.signIn(410);
    final expired = await key(other);
    final foreign = await pod.signIn(412);
    await sql('UPDATE esi_session SET "expiresAt"=@now WHERE ref=@ref', {
      'now': pod.now,
      'ref': other.ref,
    });
    await sql('UPDATE esi_identity SET blocked=true WHERE "characterId"=411');
    expect(rows(await page()), hasLength(1));
    expect((await call('sessions', asPilot: alt)).status, 401);
    expect(ok(await revoke(remote)), {'status': 'absent'});
    expect(ok(await revoke(expired)), {'status': 'absent'});
    expect(rows(await page(asPilot: foreign)), hasLength(1));
    await sql('UPDATE esi_identity SET blocked=false WHERE "characterId"=411');
    final buyer = await pod.signIn(411, owner: 'new-owner');
    expect(rows(await page()), hasLength(1));
    expect((await call('sessions', asPilot: alt)).status, 401);
    expect(ok(await revoke(remote)), {'status': 'absent'});
    expect(await pod.sessionExists(buyer), isTrue);
    expect((await call('sessions', asPilot: other)).status, 401);
    expect(await pod.sessionExists(other), isFalse);
  });

  test('A session issued after unlink cannot list or revoke the alt', () async {
    final alt = await addAlt();
    final oldKey = await key(alt);
    expect(rows(await page()), hasLength(2));
    await db((s) async {
      final viewer = (await pod.sessions.viewer(s, actor.bearer))!;
      final status = await statusOf(
        MemberAccounts(
          pod.sessions,
          EsiCallLogStore(now: () => pod.now),
        ).unlink(
          s,
          SessionById(LiveViewer.forTest(actor.accountId, viewer.sessionId)),
          411,
          await keepAccess(s, 411),
        ),
      );
      expect(status, MemberAccountStatus.unlinked);
    });
    final next = await pod.signIn(410);
    expect(rows(await page(asPilot: next)).map((row) => row['characterName']), [
      'Pilot 410',
      'Pilot 410',
    ]);
    expect(ok(await revoke(oldKey, asPilot: next)), {'status': 'absent'});
    expect((await call('sessions', asPilot: alt)).status, 401);
  });

  test('The target vanishes or belongs elsewhere', () async {
    final foreign = await pod.signIn(412);
    final old = await pod.signIn(410);
    final lost = await key(old);
    await pod.end(old);
    final replacement = await pod.signIn(410);
    for (final entry in [lost, await key(foreign), await key(actor)]) {
      expect(ok(await revoke(entry)), {'status': 'absent'});
    }
    expect(await pod.sessionExists(replacement), isTrue);
    expect(await pod.sessionExists(foreign), isTrue);
    expect(await pod.sessionExists(actor), isTrue);
  });

  test('The acting session ends before admission', () async {
    final target = await pod.signIn(410);
    final current = await key(actor);
    final other = await key(target);
    final (first, second) = await race(
      () => revoke(current, asPilot: target),
      () => revoke(other),
    );
    expect(ok(first), {'status': 'revoked'});
    expect(second.status, 401);
    expect(await pod.sessionExists(target), isTrue);
    expect(await pod.sessionExists(actor), isFalse);
  });

  for (final revokeFirst in [true, false]) {
    test(
      'Ninth sign-in and remote sign-out: revoke first $revokeFirst',
      () async {
        final oldest = actor;
        final others = [for (var i = 0; i < 7; i++) await pod.signIn(410)];
        actor = others.last;
        final entry = await key(oldest);
        final (reply, newest) = revokeFirst
            ? await race(() => revoke(entry), () => pod.signIn(410))
            : await race(
                () => pod.signIn(410),
                () => revoke(entry),
              ).then((r) => (r.$2, r.$1));
        expect(ok(reply), {'status': revokeFirst ? 'revoked' : 'absent'});
        expect(await pod.sessionExists(oldest), isFalse);
        expect(await pod.sessionExists(newest), isTrue);
        for (final pilot in others) {
          expect(await pod.sessionExists(pilot), isTrue);
        }
      },
    );
  }
}
