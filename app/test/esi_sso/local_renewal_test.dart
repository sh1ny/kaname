import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kaname_app/esi_sso/data/account_types.dart';
import 'package:kaname_app/esi_sso/logic/account.dart';
import 'package:kaname_app/esi_sso/logic/account_reading.dart';
import 'package:kaname_app/esi_sso/logic/character_access.dart';
import 'package:kaname_app/esi_sso/logic/member_roster.dart';

import 'support/ordered_account.dart';
import 'support/web_session_support.dart';

final class _Journal implements CharacterDesktop {
  LocalReading report = (
    phase: LocalPhase.absent,
    assignment: null,
    revision: 0,
    generation: null,
    canRemove: false,
    needsApproval: false,
  );
  @override
  Future<LocalReading> localReading(String origin, String character) async =>
      report;
  @override
  Object? noSuchMethod(Invocation invocation) =>
      throw StateError('Unexpected command: $invocation');
}

void main() {
  late FakeBrowserServer server;
  late ProviderContainer container;
  late DateTime clock;
  late _Journal journal;
  late Future<LocalReading?> Function(String origin, String id) read;
  const rejected = (
    phase: LocalPhase.reserved,
    assignment: 5,
    revision: 1,
    generation: 4,
    canRemove: true,
    needsApproval: true,
  );
  MemberRosterReady cards() =>
      container.read(memberRosterProvider) as MemberRosterReady;
  Future<void> start() async {
    container.listen(memberRosterProvider, (_, _) {});
    await settle();
  }

  setUp(() async {
    clock = DateTime.utc(2026);
    server = accountServer();
    journal = _Journal();
    read = (_, _) async => rejected;
    container = ProviderContainer.test(
      overrides: [
        ...webTabOverrides(
          FakeWebPlatform(server),
          FakeTimers(),
          desktop: journal,
        ),
        characterClockProvider.overrideWithValue(() => clock),
        rosterLocalProvider.overrideWithValue((origin, id) => read(origin, id)),
      ],
    );
    await container.read(accountProvider.notifier).checkViewer();
  });
  test('A slow journal holds one of four slots until it settles', () async {
    final held = <String, Completer<LocalReading?>>{};
    read = (_, id) => (held[id] = Completer<LocalReading?>()).future;
    server.routes[orderedPath] = (_) => json(
      accountBatch(
        1,
        total: 5,
        card: (id) => accountCard(id, device: true),
      ).toJson(),
    );
    await start();
    expect(held.keys, ['1', '2', '3', '4']);
    held['3']!.complete(rejected);
    await settle();
    expect(held.keys.last, '5');
    for (final entry in held.values) {
      if (!entry.isCompleted) entry.complete(null);
    }
    await settle();
    expect(cards().renewals, 1);
    expect(cards().needsRenewal('3'), true);
  });
  test('The original computer observes rejection beyond page one', () async {
    final calls = <String>[];
    read = (_, id) async {
      calls.add(id);
      return rejected;
    };
    server.routes[orderedPath] = (_) => json(
      accountBatch(
        server.to(orderedPath).length == 1 ? 1 : 51,
        total: 51,
        card: (id) => accountCard(id, device: id == 51),
      ).toJson(),
    );
    await start();
    expect(cards().renewals, 0);
    expect(calls, isEmpty);
    await container.read(memberRosterProvider.notifier).next();
    await settle();
    expect(cards().renewals, 1);
    expect(cards().needsRenewal('51'), true);
    expect(calls, ['51']);
    expect(server.to(orderedPath).last.body, isNot(contains('characterId')));
  });
  test('Local check fails or returns too late', () async {
    final delayed = Completer<LocalReading?>();
    read = (_, id) =>
        id == '2' ? delayed.future : Future.error(StateError('locked'));
    var generation = '5';
    server.routes[orderedPath] = (_) => json(
      accountBatch(
        1,
        total: 2,
        card: (id) => accountCard(id, device: true, generation: generation),
      ).toJson(),
    );
    await start();
    expect(cards().local['1']!.phase, LocalPhase.inaccessible);
    expect(cards().renewals, 0);
    generation = '6';
    await container.read(memberRosterProvider.notifier).refresh();
    delayed.complete(rejected);
    await settle();
    expect(cards().renewals, 0);
  });
  for (final (phase, expected) in [
    (LocalPhase.inaccessible, CardReading.unavailable),
    (LocalPhase.taking, CardReading.taking),
    (LocalPhase.stopping, CardReading.stopping),
    (LocalPhase.stopped, CardReading.stopped),
    (LocalPhase.blocked, CardReading.blockedHere),
  ]) {
    test('Closing details preserves this computer’s $phase evidence', () async {
      final blocked = phase == LocalPhase.blocked;
      final serverPhase = blocked || phase == LocalPhase.inaccessible
          ? 'deviceReserved'
          : 'toDevice';
      final page = accountBatch(
        1,
        total: 2,
        card: (id) => accountCard(id, device: id == 2),
      );
      page.characters.last.blocked = blocked;
      page.characters.last.reading!.phase = serverPhase;
      server.routes[orderedPath] = (_) => json(page.toJson());
      server.routes['/auth/esi/character-access'] = (_) => json({
        'characterId': '2',
        'characterName': 'Pilot 2',
        'revision': '0',
        'blocked': blocked,
        'policy': 'optional',
        'permission': 'none',
        'generation': '5',
        'phase': serverPhase,
        'canAllow': false,
        'canRemove': false,
        'canRead': false,
        'canMove': false,
      });
      journal.report = (
        phase: phase,
        assignment: 5,
        revision: 0,
        generation: null,
        canRemove: false,
        needsApproval: false,
      );
      read = journal.localReading;
      await start();
      CardReading card() =>
          CardReading.of(cards().ordered!.characters.last, cards().local['2']);
      expect(card(), expected);
      final details = container.read(characterAccessProvider.notifier);
      await details.open('2');
      expect(container.read(characterAccessProvider).local?.phase, phase);
      details.close();
      expect(card(), expected);
      expect(cards().renewals, 0);
    });
  }
  test('Another device or independent reading', () async {
    server.routes[orderedPath] = (_) => json(
      accountBatch(
        1,
        total: 3,
        card: (id) => accountCard(id, device: true, generation: '7'),
      ).toJson(),
    );
    read = (_, id) async => id == '1'
        ? rejected
        : (
            phase: id == '2' ? LocalPhase.otherOrigin : LocalPhase.standalone,
            assignment: 7,
            revision: 1,
            generation: 4,
            canRemove: true,
            needsApproval: true,
          );
    await start();
    expect(cards().renewals, 0);
    expect(server.requests.map((r) => r.url.path), [
      '/auth/esi/viewer',
      orderedPath,
    ]);
  });
  test('The main is not the affected character', () async {
    server.routes[orderedPath] = (_) => json(
      accountBatch(
        1,
        total: 2,
        renewals: 1,
        card: (id) => accountCard(id, rejected: id == 2),
      ).toJson(),
    );
    await start();
    expect(cards().needsRenewal('1'), false);
    expect(cards().needsRenewal('2'), true);
    expect(cards().renewals, 1);
  });
  test(
    'Policy drift, unavailable evidence or a temporary EVE failure',
    () async {
      final page = accountBatch(1, total: 2);
      page.characters.last.reading!
        ..permission = 'renew'
        ..canRead = false;
      server.routes[orderedPath] = (_) => json(page.toJson());
      await start();
      expect(cards().renewals, 0);
    },
  );
  for (final currentPolicy in [false, true]) {
    test(
      'reopening a changed grant distinguishes current rules: $currentPolicy',
      () async {
        server.routes[orderedPath] = (_) =>
            json(accountBatch(1, total: 2).toJson());
        await start();
        server.routes['/auth/esi/character-access'] = (_) => json({
          'characterId': '2',
          'characterName': 'Pilot 2',
          'revision': '0',
          'blocked': false,
          'policy': 'optional',
          'permission': 'renew',
          'generation': '5',
          'phase': 'serverHeld',
          'canAllow': true,
          'canRemove': true,
          'canRead': false,
          'canMove': false,
          'needsRenewal': currentPolicy,
        });
        container.listen(characterAccessProvider, (_, _) {});
        await container.read(characterAccessProvider.notifier).open('2');
        expect(cards().renewals, currentPolicy ? 1 : 0);
        expect(cards().needsRenewal('2'), currentPolicy);
      },
    );
  }
  test('EVE rejects a previously successful grant', () async {
    server.routes[orderedPath] = (_) =>
        json(accountBatch(1, total: 2).toJson());
    await start();
    var expired = false;
    server.routes['/auth/esi/character-access'] = (_) => json({
      'characterId': '2',
      'characterName': 'Pilot',
      'revision': '0',
      'blocked': false,
      'policy': 'optional',
      'permission': expired ? 'renew' : 'saved',
      'generation': '5',
      'phase': 'serverHeld',
      'canAllow': true,
      'canRemove': true,
      'canRead': !expired,
      'canMove': !expired,
    });
    server.routes['/auth/esi/character-skills'] = (_) => expired
        ? json({'status': 'esiReauthorize'}, 403)
        : json({'skillCount': 3, 'totalSp': 600});
    container.listen(characterAccessProvider, (_, _) {});
    final access = container.read(characterAccessProvider.notifier);
    await access.open('2');
    await access.readSkills();
    final first = container.read(characterAccessProvider).last!;
    clock = clock.add(const Duration(hours: 1));
    expired = true;
    await access.readSkills();
    final state = container.read(characterAccessProvider);
    expect(state.last, isNull);
    expect(state.lastGoodAt, first.at);
    access.close();
    await access.open('2');
    expect(cards().successes['2'], first.at);
    expect(cards().needsRenewal('2'), true);
    expect(container.read(characterAccessProvider).last, isNull);
    await access.open('1');
    expect(container.read(characterAccessProvider).lastGoodAt, isNull);
  });
}
