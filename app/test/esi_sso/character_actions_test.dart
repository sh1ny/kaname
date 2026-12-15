import 'dart:async';
import 'dart:convert';

import 'package:flutter/gestures.dart' show PointerDeviceKind;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kaname_app/esi_sso/logic/account.dart';
import 'package:kaname_app/esi_sso/logic/account_actions.dart';
import 'package:kaname_app/esi_sso/logic/character_access.dart';
import 'package:kaname_app/server/data/server_address.dart';
import 'package:kaname_client/kaname_client.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump_shell.dart';
import 'support/gate_support.dart';
import 'support/ordered_account.dart';
import 'support/session_entries.dart';
import 'support/web_session_support.dart';

const _account = '/settings/account';
const _add = 'Add a character';
const _list = '/auth/esi/sessions';

Future<void> _press(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

void main() {
  late GateRig rig;
  late FakeBrowserServer server;
  late OrderedRosterPage first;
  late ShellHarness app;
  Future<void> start(
    WidgetTester t, {
    String location = _account,
    bool phone = false,
  }) async {
    app = await pumpShell(
      t,
      location: location,
      size: phone ? const Size(390, 844) : const Size(1440, 960),
      target: ConfiguredServer(webServerBase),
      health: rig.health,
      extraOverrides: [
        ...rig.overrides,
        characterClockProvider.overrideWithValue(t.binding.clock.now),
        activeTimeProvider.overrideWithValue(
          () => Duration(
            microseconds: t.binding.clock.now().microsecondsSinceEpoch,
          ),
        ),
      ],
      realGate: true,
    );
  }

  setUp(() {
    rig = GateRig();
    server = rig.server
      ..accountVersion = 1
      ..signIn(refOf('a'), characterId: '1');
    first = accountBatch(1, total: 2);
    server.routes[orderedPath] = (_) => json(first.toJson());
    server.routes[_list] = (_) => json(signIns([signInRow(0)]));
  });

  const undo = '/auth/esi/undo-link',
      collect = '/auth/esi/link-result',
      remove = '/api/memberAccount/removeCharacter',
      make = '/api/memberAccount/chooseMain';
  Future<void> tap(WidgetTester t, String label) =>
      _press(t, find.text(label).last);
  Future<void> add(
    WidgetTester t, {
    String status = 'added',
    String outcome = 'linked',
    bool unknown = false,
  }) async {
    server.routes[collect] = (_) => json({
      'status': status,
      'characterId': '3',
      'characterName': 'Nila',
      if (status != 'alreadyLinked') ...{
        'undoProof': 'c' * 43,
        'expiresAt': t.binding.clock
            .now()
            .toUtc()
            .add(const Duration(minutes: 5))
            .toIso8601String(),
      },
    });
    await tap(t, _add);
    expect(
      find.textContaining('choose Switch character first.'),
      findsOneWidget,
    );
    expect(rig.attempts.begins, isEmpty);
    await tap(t, 'Sign in with EVE Online');
    expect(rig.attempts.begins.single['link'], true);
    rig.attempts.answerWith(
      unknown ? json({'status': 'unknown'}) : settled(outcome, name: 'Nila'),
    );
    rig.platform.wakeups.focusWindow();
    await t.pumpAndSettle();
  }

  void freshDetails({
    int id = 2,
    String rank = 'member',
    String remaining = 'member',
    String phase = 'serverHeld',
  }) {
    server.routes['/auth/esi/character-access'] = (_) => json({
      'characterId': '$id',
      'characterName': id == 1 ? 'Aster Vey' : 'Pilot $id',
      'blocked': false,
      'phase': phase,
      'generation': '1',
      'revision': '2',
      'permission': 'saved',
      'policy': 'optional',
      'canAllow': phase == 'serverHeld',
      'canMove': phase == 'serverHeld',
      'canRead': phase == 'serverHeld',
      'canRemove': true,
      'rank': rank,
      'remainingRank': remaining,
      if (rank == 'member' && remaining == 'guest')
        'remainingName': 'Other guest',
    });
  }

  Future<void> details(WidgetTester t, {int id = 2}) async {
    await start(t);
    await _press(
      t,
      find.byTooltip('More for ${id == 1 ? 'Aster Vey' : 'Pilot $id'}'),
    );
  }

  testWidgets('Link a new alt', (t) async {
    await start(t);
    first = accountBatch(
      1,
      total: 3,
      card: (id) => id == 3 ? accountCard(3, name: 'Nila') : accountCard(id),
    );
    await add(t);
    expect(find.text('Nila added'), findsOneWidget);
    expect(find.text('Nila'), findsOneWidget);
    expect(find.text('Undo'), findsOneWidget);
    expect(rig.attempts.begins.single['accountVersion'], 1);
    await t.pump(const Duration(seconds: 8));
    expect(find.text('Undo'), findsNothing);
  });
  testWidgets('An eligible standalone account closes', (t) async {
    await start(t);
    await add(t, status: 'absorbed');
    expect(
      find.textContaining('its own Kaname account was closed.'),
      findsOneWidget,
    );
    server.routes[undo] = (_) => json({'status': 'undone'});
    await tap(t, 'Undo');
    expect(
      find.textContaining('Its old Kaname account stays closed.'),
      findsOneWidget,
    );
  });
  testWidgets('Earlier server reports link success', (t) async {
    server.accountVersion = null;
    server.routes[legacyPath] = (_) => json(
      MemberRosterPage(
        status: MemberRosterStatus.ok,
        accountId: '55',
        main: MemberCharacter(
          characterId: '1',
          name: 'Aster Vey',
          blocked: false,
        ),
        signing: MemberCharacter(
          characterId: '1',
          name: 'Aster Vey',
          blocked: false,
        ),
        characters: [
          MemberCharacter(characterId: '1', name: 'Aster Vey', blocked: false),
        ],
      ).toJson(),
    );
    await start(t);
    await add(t);
    expect(
      find.text('The character you chose is on your account.'),
      findsOneWidget,
    );
    expect(find.text('Undo'), findsNothing);
    expect(server.to(collect), isEmpty);
    await t.pump(const Duration(milliseconds: 2600));
    expect(
      find.text('The character you chose is on your account.'),
      findsNothing,
    );
  });
  for (final (outcome, words) in [
    ('linked', 'Nila is already on this account.'),
    ('onAnotherAccount', 'Nila is linked to another Kaname account.'),
    ('ownershipChanged', 'Nila changed EVE accounts'),
  ]) {
    testWidgets('Existing, ineligible or transferred character: $outcome', (
      t,
    ) async {
      await start(t);
      await add(t, status: 'alreadyLinked', outcome: outcome);
      expect(find.textContaining(words), findsOneWidget);
      if (outcome == 'linked') {
        expect(
          find.textContaining('choose Switch character on EVE Online.'),
          findsOneWidget,
        );
      }
      expect(find.text('Undo'), findsNothing);
      expect(find.text('Close'), findsWidgets);
    });
  }
  testWidgets('Undo before the notice expires', (t) async {
    await start(t);
    await add(t);
    final button = find.text('Undo');
    final pointer = await t.createGesture(kind: PointerDeviceKind.mouse);
    await pointer.addPointer(location: t.getCenter(button));
    addTearDown(pointer.removePointer);
    await t.pump();
    await t.pump(const Duration(seconds: 9));
    await t.sendKeyEvent(LogicalKeyboardKey.tab);
    await t.pump();
    expect(Focus.of(t.element(button)).hasFocus, isTrue);
    await pointer.moveTo(Offset.zero);
    await t.pump();
    await t.pump(const Duration(seconds: 9));
    final reply = Completer<http.Response>();
    server.routes[undo] = (_) => reply.future;
    await tap(t, 'Undo');
    await t.pump(const Duration(seconds: 12));
    expect(find.textContaining('Taking Nila off'), findsOneWidget);
    expect(rig.platform.markers.value, refOf('a'));
    expect(jsonDecode(server.to(undo).single.body), {
      'characterId': '3',
      'proof': 'c' * 43,
    });
    reply.complete(json({'status': 'undone'}));
    await t.pumpAndSettle();
    expect(find.text('Nila is off your account again'), findsOneWidget);
    expect(rig.platform.markers.value, isNull);
  });
  for (final outcome in ['expired', 'undone']) {
    testWidgets('Only the server clock decides Undo: $outcome', (t) async {
      await start(t);
      await add(t);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await t.pump(const Duration(minutes: 5));
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpAndSettle();
      server.routes[undo] = (_) => json({'status': outcome});
      await tap(t, 'Undo');
      expect(server.to(undo), hasLength(1));
      expect(
        find.textContaining(
          outcome == 'expired'
              ? "It's too late to undo"
              : 'Nila is off your account again',
        ),
        findsOneWidget,
      );
    });
  }
  testWidgets('Refused or late Undo against a changed roster', (t) async {
    await start(t);
    await add(t);
    server.routes[undo] = (_) => json({'status': 'refused'});
    final before = server.to(orderedPath).length;
    await tap(t, 'Undo');
    expect(find.textContaining("Kaname couldn't undo that."), findsOneWidget);
    expect(server.to(orderedPath).length, before + 1);
    expect(find.text('Undo'), findsNothing);
  });
  testWidgets('Unconfirmed Undo', (t) async {
    await start(t);
    await add(t);
    server.routes[undo] = (_) => json({}, 503);
    await tap(t, 'Undo');
    expect(server.ended, [refOf('a')]);
    expect(find.text('Pilot 2'), findsNothing);
    expect(
      find.textContaining("couldn't confirm that Nila was taken off."),
      findsOneWidget,
    );
  });
  testWidgets('Choosing a main from details', (t) async {
    freshDetails();
    final reply = Completer<http.Response>();
    server.routes[make] = (_) => reply.future;
    await details(t);
    await tap(t, 'Make main');
    expect(find.text('Making main…'), findsOneWidget);
    expect(jsonDecode(server.to(make).single.body), {
      'characterId': '2',
      'revision': '2',
      'expectedMain': '1',
    });
    first
      ..main = accountCard(2)
      ..characters = [accountCard(2), accountCard(1)];
    reply.complete(
      json(
        MemberAccountMutation(status: MemberAccountStatus.mainChanged).toJson(),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Pilot 2 is your main now'), findsOneWidget);
    expect(find.textContaining('This is your main.'), findsOneWidget);
    expect(
      app.container.read(accountProvider).connected!.pilot.characterId,
      '1',
    );
  });
  testWidgets('A reload after Make main', (t) async {
    freshDetails();
    await details(t);
    server.routes[make] = (_) => json({}, 503);
    server.routes[orderedPath] = (_) => json({}, 503);
    await tap(t, 'Make main');
    expect(
      find.text(
        "Kaname couldn't confirm your new main. Your characters couldn't be reloaded either, so Kaname can't say who your main is.",
      ),
      findsOneWidget,
    );
    expect(find.text('Nothing changed on your account.'), findsNothing);
    first
      ..main = accountCard(3)
      ..characters = [accountCard(3), accountCard(2), accountCard(1)]
      ..total = 3;
    server.routes[orderedPath] = (_) => json(first.toJson());
    await tap(t, 'Check again');
    expect(
      find.text(
        "Kaname couldn't confirm your new main. Your main is Pilot 3 now.",
      ),
      findsOneWidget,
    );
    expect(server.to(make), hasLength(1));
  });
  for (final detached in [false, true]) {
    testWidgets(
      'Confirmed main, failed reload, then another change (removed: $detached)',
      (t) async {
        freshDetails();
        await details(t);
        server.routes[make] = (_) => json(
          MemberAccountMutation(status: MemberAccountStatus.mainChanged)
              .toJson(),
        );
        server.routes[orderedPath] = (_) => json({}, 503);
        await tap(t, 'Make main');
        expect(find.text('Pilot 2 is your main now'), findsOneWidget);
        expect(
          find.text("Kaname couldn't load your characters."),
          findsWidgets,
        );
        expect(find.text('Nothing changed on your account.'), findsNothing);
        await t.pump(const Duration(seconds: 3));
        expect(find.text('Check again').last, findsOneWidget);
        first
          ..main = accountCard(3)
          ..characters = [
            accountCard(3),
            if (!detached) accountCard(2),
            accountCard(1),
          ]
          ..total = detached ? 2 : 3;
        server.routes[orderedPath] = (_) => json(first.toJson());
        await tap(t, 'Check again');
        expect(find.textContaining('Your main is Pilot 3'), findsOneWidget);
        expect(
          find.textContaining('It is no longer on your account.'),
          detached ? findsOneWidget : findsNothing,
        );
        expect(find.textContaining("couldn't make"), findsNothing);
        expect(find.textContaining("couldn't change"), findsNothing);
        expect(server.to(make), hasLength(1));
      },
    );
  }
  for (final result in ['refused', 'lost', 'new']) {
    testWidgets('Main reload after $result answer', (t) async {
      freshDetails();
      await details(t);
      server.routes[make] = (_) {
        if (result == 'new') {
          first
            ..main = accountCard(2)
            ..characters = [accountCard(2), accountCard(1)];
        }
        return result == 'refused'
            ? json(
                MemberAccountMutation(status: MemberAccountStatus.refused)
                    .toJson(),
              )
            : json({}, 503);
      };
      await tap(t, 'Make main');
      expect(
        find.text(switch (result) {
          'new' => 'Pilot 2 is your main now',
          'lost' =>
            "Kaname couldn't confirm your new main. Your main is Aster Vey.",
          _ => "Kaname couldn't change your main. It's still Aster Vey.",
        }),
        findsOneWidget,
      );
      expect(server.to(make), hasLength(1));
    });
  }
  testWidgets('Only the main remains', (t) async {
    freshDetails(id: 1);
    first = accountBatch(1, total: 1);
    await details(t, id: 1);
    expect(find.textContaining('is the only character'), findsOneWidget);
    expect(find.text('Make main'), findsNothing);
  });
  for (final (rank, remaining, text) in [
    ('member', 'member', ''),
    ('member', 'guest', 'You stay a guest through Other guest.'),
    ('guest', 'none', 'Without it your guest status ends.'),
  ]) {
    testWidgets(
      'Removing the last contributor of a rank: $rank to $remaining',
      (t) async {
        freshDetails(rank: rank, remaining: remaining);
        await details(t);
        await tap(t, 'Remove from account');
        expect(find.text('Remove Pilot 2 from your account?'), findsOneWidget);
        if (text.isEmpty) {
          expect(find.textContaining('Only Pilot 2'), findsNothing);
        } else {
          expect(find.textContaining(text), findsOneWidget);
        }
        server.routes[remove] = (_) => json(
          MemberAccountMutation(status: MemberAccountStatus.refused).toJson(),
        );
        await tap(t, 'Remove Pilot 2');
        final body =
            jsonDecode(server.to(remove).single.body) as Map<String, Object?>;
        expect(body['rank'], rank);
        expect(body['remainingRank'], remaining);
        expect(body['expectedMain'], '1');
        expect(find.text('Try again'), findsWidgets);
      },
    );
  }
  for (final phase in ['toDevice', 'serverHeld']) {
    testWidgets('Removal feedback depends on what could be erased: $phase', (
      t,
    ) async {
      freshDetails(phase: phase);
      await details(t);
      await tap(t, 'Remove from account');
      server.routes[remove] = (_) {
        first = accountBatch(1, total: 1);
        return json(
          MemberAccountMutation(status: MemberAccountStatus.unlinked).toJson(),
        );
      };
      await tap(t, 'Remove Pilot 2');
      expect(
        find.textContaining('Pilot 2 removed from your account.'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Its EVE permissions were removed too.'),
        phase == 'serverHeld' ? findsOneWidget : findsNothing,
      );
    });
  }
  testWidgets('The signer is removed', (t) async {
    server.signIn(refOf('a'), characterId: '2', name: 'Pilot 2');
    first = accountBatch(1, total: 2, signer: 2);
    freshDetails();
    await details(t);
    await tap(t, 'Remove from account');
    expect(
      find.textContaining('Removing it signs you out here.'),
      findsOneWidget,
    );
    server.routes[remove] = (_) {
      server.cookie = null;
      return json(
        MemberAccountMutation(status: MemberAccountStatus.selfUnlinked)
            .toJson(),
      );
    };
    await tap(t, 'Remove and sign out');
    expect(
      find.textContaining('Pilot 2 was removed from the account'),
      findsOneWidget,
    );
    expect(find.text('Aster Vey'), findsNothing);
    rig.platform.wakeups.focusWindow();
    await t.pumpAndSettle();
    expect(
      find.textContaining('Pilot 2 was removed from the account'),
      findsOneWidget,
    );

    first = accountBatch(1, total: 1);
    server.signIn(refOf('b'), characterId: '1');
    rig.platform.wakeups.focusWindow();
    await t.pumpAndSettle();
    expect(
      app.container.read(accountProvider).connected?.pilot.characterId,
      '1',
    );
    expect(find.textContaining('Pilot 2'), findsNothing);
  });
}
