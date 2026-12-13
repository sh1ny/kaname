import 'dart:async';
import 'dart:convert';

import 'package:kaname_esi_sso/kaname_esi_sso.dart';
import 'package:kaname_server/src/esi/member_roster_endpoint.dart';
import 'package:kaname_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../support/character_fixture.dart';
import '../support/observed_database_session.dart';
import '../support/ordered_account.dart';

void main() {
  late CharacterFixture f;
  setUp(() async {
    f = CharacterFixture();
    await f.start(policy: ScopePolicy.personalSkills);
    await f.pad();
  });
  test('The roster spans more than one page', () async {
    final first = await f.ordered(bearer: f.alt, generated: true);
    expect(first['total'], 101);
    expect(first.cards, hasLength(50));
    expect(first.field('main')['characterId'], '409');
    expect(first.field('signing')['characterId'], '410');
    final more = await f.ordered(bearer: f.alt, after: first.next);
    expect(more.ids, isNot(contains('409')));
    expect(more.field('main')['characterId'], '409');
  });
  test('Three pages with tied names and a signing alt', () async {
    await f.seed(id: 409);
    await f.sql("UPDATE esi_token_vault SET status='dead'");
    final first = await f.ordered(bearer: f.alt);
    final second = await f.ordered(bearer: f.alt, after: first.next);
    final last = await f.ordered(bearer: f.alt, after: second.next);
    expect(first['renewals'], 1);
    expect(last['next'], isNull);
    expect(
      [...first.ids, ...second.ids, ...last.ids],
      ['409', for (var i = 411; i <= 509; i++) '$i', '410'],
    );
  });
  test(
    'An unseen character moves forward or a visible one moves back',
    () async {
      final old = await f.ordered();
      await f.seed();
      await f.sql("UPDATE esi_token_vault SET status='dead'");
      expect(
        (await f.ordered(after: old.next, status: 'restart')).cards,
        isEmpty,
      );
      final fresh = await f.ordered();
      expect(fresh.ids.take(2), ['409', '410']);
      await f.sql("UPDATE esi_token_vault SET status='active'");
      expect(
        (await f.ordered(after: fresh.next, status: 'restart')).cards,
        isEmpty,
      );
    },
  );
  test('An affiliation sweep refreshes unchanged facts', () async {
    await f.affiliation(411, 40);
    final old = await f.ordered();
    f.now = f.now.add(const Duration(hours: 1));
    await f.affiliation(411, 40);
    final page = await f.ordered(after: old.next);
    expect(page.ids.first, '460');
    await f.affiliation(411, 41);
    expect(
      (await f.ordered(after: old.next, status: 'restart')).cards,
      isEmpty,
    );
  });
  test('Busy, malformed or foreign continuation', () async {
    final first = await f.ordered();
    final foreign = await f.ordered(
      after: first.next,
      bearer: f.alt,
      status: 'denied',
    );
    expect(foreign.cards, isEmpty);
    for (final body in [
      '{"after":"a","after":"b"}',
      '{"after":"!"}',
      '{"after":1}',
      '{"account":"1"}',
    ]) {
      expect((await f.requestRoster(body: body)).statusCode, 400);
    }
    expect(
      (await f.requestRoster(path: 'memberRoster/ordered?after=1')).statusCode,
      400,
    );
    expect(
      (await f.requestRoster(
        path: 'memberRoster?method=page',
        body: '{"method":"ordered"}',
      )).statusCode,
      400,
    );
  });
  test('an ordered read and a legacy read share account admission', () async {
    final entered = Completer<void>(), release = Completer<void>();
    final endpoint = MemberRosterEndpoint();
    final first = f.use((s) async {
      s.updateAuthenticated(await f.sessions.authenticate(s, f.main));
      final observed = ObservedDatabaseSession(
        s,
        afterFirstRead: () async {
          entered.complete();
          await release.future;
        },
      );
      try {
        return await endpoint.page(observed, null);
      } finally {
        await observed.close();
      }
    });
    try {
      await Future.any([
        entered.future,
        first.then((_) => fail('reader skipped session check')),
      ]);
      await f.use((s) async {
        s.updateAuthenticated(await f.sessions.authenticate(s, f.alt));
        expect(
          (await endpoint.ordered(s, null)).status,
          OrderedRosterStatus.busy,
        );
      });
    } finally {
      release.complete();
      await first;
    }
  });
  test(
    'prior boot restarts; a revoked session cannot resume its continuation',
    () async {
      final first = await f.ordered();
      final old =
          'previousboot${first.next.substring(first.next.indexOf('.'))}';
      expect((await f.ordered(after: old, status: 'restart')).cards, isEmpty);
      await f.sql('DELETE FROM esi_session WHERE "accountId"=${f.account}');
      expect(
        (await f.requestRoster(body: jsonEncode({'after': first.next})))
            .statusCode,
        401,
      );
    },
  );
  test('Mixed versions', () async {
    final legacy = await f.requestRoster(path: 'memberRoster/page');
    final page = jsonDecode(legacy.body) as Map<String, Object?>;
    expect(page.ids.take(2), ['409', '410']);
    expect(page.next, '458');
    expect((await f.ordered()).ids.take(2), ['409', '411']);
  });
}
