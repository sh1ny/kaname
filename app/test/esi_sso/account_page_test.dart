import 'dart:async';

import 'package:flutter/gestures.dart' show PointerScrollEvent;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kaname_app/esi_sso/logic/account_destination.dart';
import 'package:kaname_app/esi_sso/logic/member_roster.dart';
import 'package:kaname_client/kaname_client.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump_shell.dart';
import 'support/gate_support.dart';
import 'support/ordered_account.dart';
import 'support/session_entries.dart';
import 'support/web_session_support.dart';

const _account = '/settings/account';
const _title = 'Account and characters';
const _list = '/auth/esi/sessions';
const _heading = "Where you're signed in";
Future<void> _press(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

void _focused(WidgetTester t, Finder f) => expect(
  Focus.of(t.element(f)).hasFocus,
  isTrue,
  reason: FocusManager.instance.primaryFocus.toString(),
);

Future<void> _scrollTo(WidgetTester t, Finder target) async {
  await t.scrollUntilVisible(
    target,
    380,
    scrollable: find
        .ancestor(
          of: find.byKey(
            const ValueKey('account-heading'),
            skipOffstage: false,
          ),
          matching: find.byType(Scrollable, skipOffstage: false),
        )
        .first,
    maxScrolls: 150,
  );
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
    app = await rig.pump(
      t,
      location: location,
      size: phone ? const Size(390, 844) : const Size(1440, 960),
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
  testWidgets('A linked alt opens Settings', (t) async {
    server.signIn(refOf('a'), characterId: '2', name: 'Pilot 2');
    first = accountBatch(1, total: 2, signer: 2);
    await start(t, location: '/settings#account');
    expect(server.to(_list), isEmpty);
    expect(find.text(_heading), findsNothing);
    await _press(t, find.text(_title));
    expect(find.text('Main'), findsOneWidget);
    expect(find.text('Signed in'), findsOneWidget);
    expect(find.text('Add a character'), findsOneWidget);
    expect(find.text(_heading), findsOneWidget);
    expect(server.to(orderedPath), hasLength(1));
  });
  testWidgets('Wheel input beside a wide roster reaches the access section', (
    t,
  ) async {
    first = accountBatch(1, total: 12);
    app = await rig.pump(t, location: _account, size: const Size(1920, 960));
    final access = find.textContaining('Your access');
    expect(access.hitTestable(), findsNothing);
    await t.sendEventToBinding(
      const PointerScrollEvent(
        position: Offset(1840, 480),
        scrollDelta: Offset(0, 800),
      ),
    );
    await t.pumpAndSettle();
    expect(access.hitTestable(), findsOneWidget);
  });
  testWidgets('The devices link reaches the section below a lazy roster', (
    t,
  ) async {
    first = accountBatch(1, total: 51);
    await start(t, phone: true, location: '$_account#devices');
    final heading = find.text(_heading);
    expect(heading.hitTestable(), findsOneWidget);
    _focused(t, heading);
  });
  testWidgets('The old section and the devices address', (t) async {
    server.routes[orderedPath] = (_) => json({}, 503);
    await start(t, location: '/settings#account');
    await _press(t, find.text(_title));
    expect(find.text("Kaname couldn't load your characters."), findsOneWidget);
    app.router.pop();
    await t.pumpAndSettle();
    _focused(t, find.text(_title));
    app.router.go('$_account#devices');
    await t.pumpAndSettle();
    _focused(t, find.text(_heading));
  });
  testWidgets('Open a character from outside Settings', (t) async {
    await start(t, location: '/');
    app.container
        .read(accountDestinationProvider.notifier)
        .select(
          MemberCharacter(characterId: '2', name: 'Pilot 2', blocked: false),
        );
    app.router.go(_account);
    await t.pumpAndSettle();
    expect(app.router.routeInformationProvider.value.uri.toString(), _account);
    expect(find.byTooltip('Close'), findsOneWidget);
    expect(server.to('/auth/esi/character-access'), hasLength(1));
    await _press(t, find.byTooltip('Close'));
    _focused(t, find.byKey(const ValueKey('account-heading')));
  });
  testWidgets('Opening an account address without a viewer', (t) async {
    server.cookie = null;
    await start(t);
    expect(find.text('Sign in with EVE Online'), findsOneWidget);
    expect(server.to(orderedPath), isEmpty);
    expect(server.to(_list), isEmpty);
  });
  testWidgets('Linked characters have different roles', (t) async {
    first.characters.last.state = MemberState.guest;
    await start(t, phone: true);
    expect(find.text('Guest'), findsOneWidget);
    expect(find.text('Member'), findsWidgets);
    expect(
      find.text('These characters share one Kaname account.'),
      findsOneWidget,
    );
    expect(server.to('/auth/esi/character-skills'), isEmpty);
    expect(find.bySemanticsLabel(RegExp('More for Pilot 2')), findsOneWidget);
    first = accountBatch(1, total: 1);
    await app.container.read(memberRosterProvider.notifier).refresh();
    await t.pumpAndSettle();
    expect(
      find.text('Add your other characters and any of them signs you in here.'),
      findsOneWidget,
    );
  });
  for (final phone in [false, true]) {
    testWidgets('Open and close details: phone $phone', (t) async {
      await start(t, phone: phone);
      server.routes['/auth/esi/character-access'] = (_) => json({
        'characterId': '2',
        'characterName': 'Pilot 2',
        'revision': '0',
        'blocked': false,
        'policy': 'optional',
        'permission': 'none',
        'generation': '5',
        'phase': 'serverHeld',
        'canAllow': true,
        'canRemove': false,
        'canRead': false,
        'canMove': false,
      });
      final more = find.byTooltip('More for Pilot 2').last;
      await _press(t, phone ? find.text('Pilot 2').last : more);
      expect(find.byTooltip('Close'), findsOneWidget);
      expect(server.to('/auth/esi/character-access'), hasLength(1));
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await t.pumpAndSettle();
      expect(find.byTooltip('Close'), findsNothing);
      _focused(t, more);
    });
  }
  testWidgets(
    'The roster spans more than one page: Three pages with tied names and a signing alt',
    (t) async {
      server.signIn(refOf('a'), characterId: '101');
      server.routes[orderedPath] = (_) => json(
        accountBatch(
          1 + (server.to(orderedPath).length - 1) * 50,
          signer: 101,
          card: (id) => accountCard(id, name: 'Same'),
        ).toJson(),
      );
      await start(t);
      await _scrollTo(t, find.text('Show more'));
      expect(find.text('Showing 50 of 101 characters'), findsOneWidget);
      await _press(t, find.text('Show more'));
      await _scrollTo(t, find.text('Show more'));
      expect(find.text('Showing 100 of 101 characters'), findsOneWidget);
      await _press(t, find.text('Show more'));
      await _scrollTo(t, find.text('Showing all 101 characters'));
      expect(find.text('Showing all 101 characters'), findsOneWidget);
      expect(
        (app.container.read(memberRosterProvider) as MemberRosterReady)
            .page
            .characters
            .map((c) => c.characterId),
        [for (var i = 1; i <= 101; i++) '$i'],
      );
      expect(find.byIcon(Icons.more_horiz), findsWidgets);
      expect(find.text('Show more'), findsNothing);
    },
  );
  testWidgets('Only the viewport and its cache request character cards', (
    t,
  ) async {
    first = accountBatch(1, total: 101);
    await start(t, phone: true);
    expect(find.byTooltip('More for Pilot 2'), findsOneWidget);
    expect(
      find.byTooltip('More for Pilot 49', skipOffstage: false),
      findsNothing,
    );
    server.routes[orderedPath] = (_) =>
        json(accountBatch(51, total: 101).toJson());
    await _scrollTo(t, find.text('Show more'));
    await _press(t, find.text('Show more'));
    final added = find.text('Pilot 51');
    expect(added, findsOneWidget);
    expect(
      find.ancestor(
        of: added,
        matching: find.byWidget(
          FocusManager.instance.primaryFocus!.context!.widget,
        ),
      ),
      findsOneWidget,
    );
    expect(
      find.byTooltip('More for Pilot 2', skipOffstage: false),
      findsNothing,
    );
    expect(
      find.byTooltip('More for Pilot 99', skipOffstage: false),
      findsNothing,
    );
  });
  testWidgets('An ordinary rebuild fails or the list changes again', (t) async {
    first = accountBatch(1, total: 51);
    await start(t);
    server.routes[orderedPath] = (_) => json(
      OrderedRosterPage(
        status: OrderedRosterStatus.restart,
        characters: [],
      ).toJson(),
    );
    await _scrollTo(t, find.text('Show more'));
    await _press(t, find.text('Show more'));
    expect(find.text('Pilot 50'), findsOneWidget);
    expect(
      find.textContaining(
        'These cards are from before the change.',
        skipOffstage: false,
      ),
      findsOneWidget,
    );
    server.routes[orderedPath] = (_) =>
        json(accountBatch(1, total: 1).toJson());
    await _press(t, find.text('Try again'));
    _focused(t, find.textContaining('Something on your account changed,'));
    expect(find.text('Pilot 50'), findsNothing);
  });
  testWidgets('Load failure and retry', (t) async {
    final reply = Completer<http.Response>();
    server.routes[orderedPath] = (_) => reply.future;
    await start(t);
    expect(find.text('Add a character'), findsNothing);
    expect(find.text(_heading), findsOneWidget);
    await t.pump(const Duration(seconds: 2));
    expect(find.bySemanticsLabel('Loading your characters'), findsOneWidget);
    reply.complete(json({}, 503));
    await t.pumpAndSettle();
    server.routes[orderedPath] = (_) =>
        json(accountBatch(1, total: 51).toJson());
    await _press(t, find.text('Try again'));
    server.routes[orderedPath] = (_) => json({}, 503);
    await _scrollTo(t, find.text('Show more'));
    await _press(t, find.text('Show more'));
    expect(find.text('Pilot 50'), findsOneWidget);
    _focused(t, find.text('Try again'));
  });
  testWidgets('An older server omits the member-state fields', (t) async {
    server.accountVersion = null;
    final pilot = MemberCharacter(
      characterId: '1',
      name: 'First',
      blocked: false,
    );
    server.routes[legacyPath] = (_) => json(
      MemberRosterPage(
        status: MemberRosterStatus.ok,
        main: pilot,
        signing: pilot,
        characters: [pilot],
      ).toJson(),
    );
    await start(t);
    expect(find.textContaining('It also has no Undo'), findsOneWidget);
    expect(find.text('First'), findsWidgets);
    expect(find.text('Member'), findsNothing);
    expect(find.text('Affiliation unknown'), findsNothing);
    expect(find.text('Add a character'), findsOneWidget);
  });
  testWidgets('Partial public data or picture failure', (t) async {
    first.characters.first.affiliation = MemberAffiliation(
      corporationId: '718254809',
      allianceId: '981202302',
      observedAt: DateTime.utc(2025),
    );
    first.labels = [
      OrganisationLabel(
        alliance: false,
        subject: '718254809',
        name: 'Lamplight Holdings',
        ticker: 'LAMP',
      ),
    ];
    await start(t);
    expect(find.text('AV'), findsWidgets);
    expect(find.text('LAMP'), findsWidgets);
    expect(find.text('Lamplight Holdings'), findsWidgets);
    expect(find.textContaining('718254809'), findsNothing);
    expect(find.textContaining('981202302'), findsNothing);
    expect(find.textContaining('No alliance'), findsNothing);
  });
  testWidgets('Blocked or externally controlled character', (t) async {
    first = accountBatch(
      1,
      total: 2,
      card: (id) => accountCard(id, device: id == 1),
    );
    first.characters.last.blocked = true;
    await start(t);
    expect(find.text('Managed on that computer'), findsOneWidget);
    expect(find.text('Another computer'), findsOneWidget);
    expect(
      find.text('Pilot 2 is blocked on this Kaname. Ask an admin about it.'),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.more_horiz), findsNWidgets(2));
    expect(find.text('Allow'), findsNothing);
  });
  testWidgets('Limited and interrupted reading', (t) async {
    first = accountBatch(1, total: 3);
    first.characters.first.reading!
      ..phase = 'unassigned'
      ..permission = 'none'
      ..canRead = false;
    first.characters[1].reading!
      ..permission = 'renew'
      ..canRead = false;
    first.characters.last.reading!
      ..phase = 'toDevice'
      ..canRead = false;
    await start(t);
    expect(find.text('Nobody yet'), findsOneWidget);
    expect(find.text('Allow again'), findsOneWidget);
    expect(find.text('Still saved on your Kaname server'), findsOneWidget);
    expect(find.text('Needs signing in again'), findsNothing);
  });
  testWidgets('Some or all reading facts are unavailable', (t) async {
    first.characters.last.reading = null;
    await start(t);
    expect(
      find.text("Kaname couldn't load Pilot 2's details."),
      findsOneWidget,
    );
    expect(find.text('Skills'), findsOneWidget);
    first.characters.first.reading = null;
    await app.container.read(memberRosterProvider.notifier).refresh();
    await t.pumpAndSettle();
    expect(
      find.text(
        "Kaname couldn't load what it may read, or who reads your characters.",
      ),
      findsOneWidget,
    );
    expect(find.text('Try again'), findsOneWidget);
    expect(find.byIcon(Icons.more_horiz), findsNWidgets(2));
  });
}
