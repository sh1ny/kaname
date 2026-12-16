import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kaname_app/esi_sso/logic/member_roster.dart';
import 'package:kaname_client/kaname_client.dart';

import 'support/ordered_account.dart';
import 'support/web_session_support.dart';

void main() {
  late FakeBrowserServer server;
  late WebTab tab;
  final changed = OrderedRosterPage(
    status: OrderedRosterStatus.restart,
    characters: [],
  );
  setUp(() async {
    server = accountServer();
    tab = await WebTab.open(
      server,
      overrides: [rosterJitterProvider.overrideWithValue((limit) => limit - 1)],
    );
  });
  test('Three pages with tied names and a signing alt', () async {
    server.signIn(refOf('b'), characterId: '101');
    await tab.notifier.checkViewer();
    server.routes[orderedPath] = (r) {
      final after = (jsonDecode(r.body) as Map<String, Object?>)['after'];
      final start = switch (after) {
        null => 1,
        'one.51' => 51,
        'one.101' => 101,
        _ => fail('wrong continuation'),
      };
      return json(
        accountBatch(
          start,
          signer: 101,
          card: (id) => accountCard(id, name: 'Same'),
        ).toJson(),
      );
    };
    await tab.startRoster();
    await tab.reader.next();
    await tab.reader.next();
    expect(tab.loaded.page.characters.map((e) => e.characterId), [
      for (var i = 1; i <= 101; i++) '$i',
    ]);
    expect(tab.loaded.ordered!.signing!.characterId, '101');
    await tab.notifier.checkViewer();
    await settle();
    expect(server.to(orderedPath), hasLength(3));
    tab.reader.leave();
    expect(tab.loaded.page.characters, hasLength(50));
    expect(tab.loaded.page.next, 'one.51');
  });
  test(
    'An unseen character moves forward or a visible one moves back',
    () async {
      final entered = Completer<void>(), release = Completer<void>();
      var reads = 0;
      server.routes[orderedPath] = (r) async {
        switch (++reads) {
          case 1:
            return json(accountBatch(1).toJson());
          case 2:
            return json(changed.toJson());
          case 3:
            return json(
              accountBatch(
                1,
                run: 'new',
                card: (i) => accountCard(i, name: 'New $i'),
              ).toJson(),
            );
          default:
            entered.complete();
            await release.future;
            return json(
              accountBatch(
                51,
                run: 'new',
                card: (i) => accountCard(i, name: 'New $i'),
              ).toJson(),
            );
        }
      };
      await tab.startRoster();
      final next = tab.reader.next();
      await Future.any([entered.future, next]);
      expect(
        entered.isCompleted,
        isTrue,
        reason: 'Load the requested page as well',
      );
      expect(tab.loaded.page.characters.first.name, 'Aster Vey');
      expect(tab.loaded.rebuilding, true);
      release.complete();
      await next;
      expect(tab.loaded.page.characters.last.name, 'New 100');
      expect(tab.loaded.page.characters.first.name, 'New 1');
      expect(tab.loaded.replaced, true);
    },
  );
  test('An ordinary rebuild fails or the list changes again', () async {
    var reads = 0;
    server.routes[orderedPath] = (_) => json(
      (++reads % 2 == 0 ? changed : accountBatch(1, run: 'run$reads')).toJson(),
    );
    await tab.startRoster();
    await tab.reader.next();
    expect(reads, 6);
    expect(tab.loaded.stale, true);
    expect(tab.loaded.page.next, 'run1.51');
    server.signIn(refOf('b'), characterId: '2');
    server.routes[orderedPath] = (_) => json({}, 503);
    await tab.notifier.checkViewer();
    await settle();
    expect(tab.roster, isA<MemberRosterFailed>());
  });
  test('Busy, malformed or foreign continuation', () async {
    server.routes[orderedPath] = (_) => json(accountBatch(1).toJson());
    await tab.startRoster();
    await tab.reader.next();
    expect(tab.loaded.page.characters, hasLength(50));
    expect(tab.loaded.moreFailed, true);
    server.routes[orderedPath] = (_) => json({'status': 'busy'}, 429);
    await tab.reader.next();
    expect(tab.timers.waiting, isEmpty);
    expect(tab.loaded.moreFailed, true);
  });
  test('Load failure and retry', () async {
    server.routes[orderedPath] = (_) => json({'status': 'other'}, 429);
    await tab.startRoster();
    expect(tab.roster, isA<MemberRosterFailed>());
    expect(tab.timers.waiting, isEmpty);
    server.routes[orderedPath] = (_) =>
        json(accountBatch(1, total: 2).toJson());
    await tab.reader.refresh();
    expect(tab.loaded.page.characters.last.name, 'Pilot 2');
  });
  test('Two sessions load the same account together', () async {
    var calls = 0;
    server.routes[orderedPath] = (_) => ++calls == 1
        ? json({'status': 'busy'}, 429)
        : json(
            OrderedRosterPage(
              status: OrderedRosterStatus.busy,
              characters: [],
            ).toJson(),
          );
    await tab.startRoster();
    expect(tab.timers.waiting.single.inMilliseconds, 450);
    tab.timers.fire();
    await settle();
    expect(tab.timers.waiting.single.inMilliseconds, 1200);
    tab.timers.fire();
    await settle();
    expect(tab.roster, isA<MemberRosterFailed>());
    expect(calls, 3);
    final loading = tab.reader.refresh();
    await settle();
    expect(tab.timers.waiting, hasLength(1));
    server.cookie = null;
    await tab.notifier.checkViewer();
    await settle();
    await loading;
    expect(tab.timers.waiting, isEmpty);
    expect(calls, 4);
  });
  test('Cold summary labels survive returning to the first page', () async {
    final first = accountBatch(1)..labelRequest = 'summary';
    MemberAffiliation org(String id) =>
        MemberAffiliation(corporationId: id, observedAt: DateTime.utc(2026));
    first.main!.affiliation = org('2');
    first.signing!.affiliation = org('3');
    first.access!.contributors.single.affiliation = org('4');
    first.access!.tree = 'alliance';
    server.routes[orderedPath] = (_) => json(first.toJson());
    server.routes['/api/memberRoster/labels'] = (_) => json([
      for (final id in ['2', '3', '4', '20', '99'])
        OrganisationLabel(
          alliance: id == '20',
          subject: id,
          name: 'Label $id',
          ticker: 'X',
        ).toJson(),
    ]);
    await tab.startRoster();
    tab.reader.leave();
    expect(
      tab.loaded.labels.values.map((l) => l.name),
      unorderedEquals(['Label 2', 'Label 3', 'Label 4', 'Label 20']),
    );
  });
  test(
    'A rebuild collects each cold page before publishing the replacement',
    () async {
      const labels = '/api/memberRoster/labels';
      final entered = Completer<void>(), release = Completer<void>();
      server.routes[orderedPath] = (_) async {
        switch (server.to(orderedPath).length) {
          case 1:
            return json(accountBatch(1).toJson());
          case 2:
            return json(changed.toJson());
          case 3:
            return json(
              (accountBatch(1, run: 'new')..labelRequest = 'page-one').toJson(),
            );
          default:
            entered.complete();
            await release.future;
            return json(
              (accountBatch(
                51,
                run: 'new',
              )..labelRequest = 'page-two').toJson(),
            );
        }
      };
      server.routes[labels] = (_) => json([
        OrganisationLabel(
          alliance: false,
          subject: '20',
          name: 'New label',
          ticker: 'ORG',
        ).toJson(),
      ]);
      await tab.startRoster();
      final next = tab.reader.next();
      await entered.future;
      await settle();
      expect(server.to(labels), hasLength(1));
      expect(tab.loaded.labels, isEmpty);
      release.complete();
      await next;
      await settle();
      expect(server.to(labels), hasLength(2));
      expect(tab.loaded.labels.values.single.name, 'New label');
    },
  );
  for (final reset in [false, true]) {
    test('A first-page name arrives after leaving (new run: $reset)', () async {
      const labels = '/api/memberRoster/labels';
      final release = Completer<void>();
      final first = accountBatch(1, total: 1)..labelRequest = 'first';
      first.characters.first.affiliation = MemberAffiliation(
        corporationId: '7',
        observedAt: DateTime.utc(2026),
      );
      server.routes[orderedPath] = (_) => json(first.toJson());
      server.routes[labels] = (_) async {
        await release.future;
        return json([
          OrganisationLabel(
            alliance: false,
            subject: '7',
            name: 'Lamplight Holdings',
            ticker: 'LAMP',
          ).toJson(),
        ]);
      };
      await tab.startRoster();
      expect(server.to(labels), hasLength(1));
      tab.reader.leave();
      if (reset) {
        first.labelRequest = null;
        await tab.reader.refresh();
      }
      release.complete();
      await settle();
      expect(
        tab.loaded.labels[(alliance: false, subject: '7')]?.name,
        reset ? isNull : 'Lamplight Holdings',
      );
      expect(server.to(labels), hasLength(1));
    });
  }
  test('Back drops a label still in flight for the extra page', () async {
    final entered = Completer<void>();
    final release = Completer<void>();
    final more = accountBatch(51, total: 51)..labelRequest = 'more';
    more.characters.single.affiliation = MemberAffiliation(
      corporationId: '7',
      observedAt: DateTime.utc(2026),
    );
    server.routes[orderedPath] = (_) => json(
      (server.to(orderedPath).length == 1 ? accountBatch(1, total: 51) : more)
          .toJson(),
    );
    server.routes['/api/memberRoster/labels'] = (_) async {
      entered.complete();
      await release.future;
      return json([
        OrganisationLabel(
          alliance: false,
          subject: '7',
          name: 'Later',
          ticker: 'LAST',
        ).toJson(),
      ]);
    };
    await tab.startRoster();
    await tab.reader.next();
    await entered.future;
    expect(server.to('/api/memberRoster/labels'), hasLength(1));
    tab.reader.leave();
    release.complete();
    await settle();
    expect(tab.loaded.labels, isEmpty);
    expect(tab.loaded.page.characters.last.characterId, '50');
  });
  test('No automatic downgrade', () async {
    server.routes[orderedPath] = (_) => json({}, 404);
    await tab.startRoster();
    expect(tab.roster, isA<MemberRosterFailed>());
    expect(server.to(legacyPath), isEmpty);
  });
  test('Mixed versions', () async {
    server.accountVersion = null;
    await tab.notifier.checkViewer();
    server.routes[legacyPath] = (_) => json(
      MemberRosterPage(
        status: MemberRosterStatus.ok,
        characters: [
          MemberCharacter(characterId: '1', name: 'Legacy', blocked: false),
        ],
      ).toJson(),
    );
    await tab.startRoster();
    expect(tab.loaded.page.characters.single.name, 'Legacy');
    expect(tab.loaded.ordered, isNull);
    expect(server.to(orderedPath), isEmpty);
  });
}
