import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kaname_app/esi_sso/logic/account.dart';
import 'package:kaname_app/esi_sso/logic/member_roster.dart';
import 'package:kaname_client/kaname_client.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump_shell.dart';
import 'support/gate_support.dart';
import 'support/ordered_account.dart';
import 'support/session_entries.dart';
import 'support/web_session_support.dart';

const _account = '/settings/account';
const _copy = 'Copy account ID';
const _list = '/auth/esi/sessions';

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

  List<Object?> clipboard(WidgetTester t, {Future<void> Function()? send}) {
    final calls = <Object?>[];
    final channel = t.binding.defaultBinaryMessenger;
    channel.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        calls.add(call.arguments);
        await send?.call();
      }
      return null;
    });
    addTearDown(
      () => channel.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    return calls;
  }

  void hidden() {
    expect(find.textContaining('9007199254740993'), findsNothing);
    expect(find.bySemanticsLabel(RegExp('9007199254740993')), findsNothing);
  }

  testWidgets(
    'the signer and main remain distinct without an ID or clipboard control',
    (t) async {
      final copies = clipboard(
        t,
        send: () async => throw PlatformException(code: 'denied'),
      );
      first.access!
        ..groups = ['Science']
        ..groupCount = 1;
      await start(t);
      for (final signer in [1, 2]) {
        if (signer == 2) {
          first = accountBatch(1, total: 2, signer: 2);
          first.access!
            ..groups = ['Science']
            ..groupCount = 1;
          server.signIn(refOf('b'), characterId: '2', name: 'Pilot 2');
          await app.container.read(accountProvider.notifier).checkViewer();
          await t.pumpAndSettle();
        }
        expect(
          app.container.read(accountProvider).connected!.pilot.characterId,
          '$signer',
        );
        expect(find.text('Aster Vey'), findsWidgets);
        expect(find.text('Pilot 2'), findsWidgets);
        expect(find.text('Science'), findsOneWidget);
        hidden();
        expect(find.text(_copy, skipOffstage: false), findsNothing);
        expect(
          find.bySemanticsLabel(RegExp('account ID', caseSensitive: false)),
          findsNothing,
        );
        await t.sendKeyEvent(LogicalKeyboardKey.tab);
        await t.pumpAndSettle();
        expect(find.byIcon(Icons.copy), findsNothing);
      }
      expect(copies, isEmpty);
    },
  );
  testWidgets(
    'failed explanation cannot reuse the previous viewer or offer identifier exchange',
    (t) async {
      first.access!
        ..groups = ['Former team']
        ..groupCount = 1;
      await start(t, phone: true);
      expect(find.text('Former team'), findsOneWidget);
      server.signIn(refOf('b'), characterId: '1', memberId: '424242');
      first.access = null;
      await app.container.read(accountProvider.notifier).checkViewer();
      await t.pumpAndSettle();
      expect(find.text('Former team'), findsNothing);
      expect(find.textContaining('424242'), findsNothing);
      expect(find.text(_copy), findsNothing);
      hidden();
    },
  );
  Future<void> scrollToAccess(WidgetTester t) async {
    final heading = find.textContaining('Your access', skipOffstage: false);
    await t.ensureVisible(heading);
    await t.pumpAndSettle();
    expect(heading.hitTestable(), findsOneWidget);
  }

  MemberCharacter who(int id, String name, [String? corp]) => MemberCharacter(
    characterId: '$id',
    name: name,
    blocked: false,
    affiliation: corp == null
        ? null
        : MemberAffiliation(
            corporationId: corp,
            observedAt: DateTime.utc(2025),
          ),
  );
  OrganisationLabel label(String id, String name) => OrganisationLabel(
    alliance: false,
    subject: id,
    name: name,
    ticker: 'ABC',
  );
  testWidgets("Main and signer do not supply the account's rank", (t) async {
    first = accountBatch(
      1,
      total: 51,
      signer: 2,
      card: (id) => accountCard(id)..state = MemberState.none,
    );
    server.signIn(refOf('a'), characterId: '2');
    first.access!.contributors = [who(51, 'Mira Kade', '20')];
    first.labels = [label('20', 'Lamplight Holdings')];
    await start(t);
    await scrollToAccess(t);
    expect(
      find.text('Your access in Lamplight Holdings').hitTestable(),
      findsOneWidget,
    );
    expect(
      find.textContaining('through Mira Kade').hitTestable(),
      findsOneWidget,
    );
    expect(find.textContaining('through Pilot 2'), findsNothing);
  });
  testWidgets('Bounded explanation and older removal check', (t) async {
    first = accountBatch(1, total: 12);
    first.access!
      ..contributorCount = 12
      ..corporationCount = 4
      ..contributors = [
        who(1, 'Aster Vey'),
        who(2, 'Ines Sarro'),
        who(3, 'Kell Dorrin'),
      ];
    await start(t);
    await scrollToAccess(t);
    expect(
      find
          .textContaining(
            'Aster Vey, Ines Sarro, Kell Dorrin and 9 more characters, in 4 corporations.',
          )
          .hitTestable(),
      findsOneWidget,
    );
  });
  testWidgets('retry restores focus to Your access without a copy action', (
    t,
  ) async {
    first.access = null;
    await start(t);
    expect(find.text("Kaname couldn't load your access."), findsOneWidget);
    expect(find.text(_copy), findsNothing);
    first = accountBatch(1, total: 2);
    await _press(t, find.text('Try again'));
    _focused(t, find.text('Your access'));
  });
  testWidgets('An explicit guest without an organisation', (t) async {
    first.access!
      ..rank = MemberState.guest
      ..tree = 'unconfigured'
      ..treeId = null
      ..contributors = [who(2, 'Mira Kade', '44')];
    first.labels = [label('44', 'Outer Lantern Trading')];
    await start(t);
    expect(
      find.textContaining('through Mira Kade, in Outer Lantern Trading.'),
      findsOneWidget,
    );
    expect(find.textContaining('so nobody can be a member.'), findsOneWidget);
    expect(find.text('Guest'), findsWidgets);
  });
  testWidgets('Coalition, unavailable name or no contributor', (t) async {
    first.access!
      ..tree = 'coalition'
      ..treeId = null
      ..contributorCount = 2
      ..contributors = [who(1, 'Aster Vey', '20'), who(2, 'Tovan Liss', '20')];
    first.labels = [label('20', 'Lamplight Holdings')];
    await start(t, phone: true);
    expect(find.text('Your access in your coalition'), findsOneWidget);
    expect(find.textContaining('both in Lamplight Holdings.'), findsOneWidget);
    first.access!
      ..tree = 'corporation'
      ..treeId = '982920';
    await app.container.read(memberRosterProvider.notifier).refresh();
    await t.pumpAndSettle();
    expect(find.textContaining('982920'), findsNothing);
    expect(find.textContaining("Kaname doesn't know the name"), findsOneWidget);
    first.access!
      ..rank = MemberState.none
      ..contributors = []
      ..contributorCount = 0
      ..corporationCount = 0
      ..treeId = '20';
    await app.container.read(memberRosterProvider.notifier).refresh();
    await t.pumpAndSettle();
    expect(find.text('Not a member of Lamplight Holdings.'), findsOneWidget);
  });
  testWidgets('An account belongs to and manages different groups', (t) async {
    first.access!
      ..groupCount = 2
      ..groups = ['Science', 'Directors'];
    await start(t);
    expect(find.text('Science'), findsOneWidget);
    expect(find.text('Directors'), findsOneWidget);
    expect(find.text('Your groups'), findsOneWidget);
  });
  testWidgets('Ten active memberships', (t) async {
    first.access!
      ..groupCount = 10
      ..groups = [for (var i = 1; i <= 6; i++) 'Division $i'];
    await start(t, phone: true);
    expect(find.text('Division 6'), findsOneWidget);
    expect(find.text('and 4 more groups'), findsOneWidget);
  });
  testWidgets('Membership changes during a refresh', (t) async {
    await start(t);
    final old = Completer<http.Response>();
    final read = Completer<void>();
    server.routes[orderedPath] = (_) {
      read.complete();
      return old.future;
    };
    final reader = app.container.read(memberRosterProvider.notifier);
    final pending = reader.refresh();
    await read.future;
    first.access!
      ..groups = ['New']
      ..groupCount = 1;
    server.routes[orderedPath] = (_) => json(first.toJson());
    await reader.refresh();
    await t.pumpAndSettle();
    first.access!.groups = ['Earlier'];
    old.complete(json(first.toJson()));
    await pending;
    await t.pumpAndSettle();
    expect(find.text('New'), findsOneWidget);
    expect(find.text('Earlier'), findsNothing);
  });
}
