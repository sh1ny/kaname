import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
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

  Future<void> start(
    WidgetTester t, {
    String location = _account,
    bool phone = false,
  }) async {
    await pumpShell(
      t,
      location: location,
      size: phone ? const Size(390, 844) : const Size(1440, 960),
      target: ConfiguredServer(webServerBase),
      health: rig.health,
      extraOverrides: [
        ...rig.overrides,
        characterClockProvider.overrideWithValue(t.binding.clock.now),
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

  const undo = '/auth/esi/undo-link', collect = '/auth/esi/link-result';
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

  testWidgets('Another sign-in replaces the cookie before collection', (
    t,
  ) async {
    await start(t);
    await tap(t, _add);
    await tap(t, 'Sign in with EVE Online');
    server.routes[collect] = (_) {
      server.signIn(refOf('b'), characterId: '1');
      return json({}, 409);
    };
    rig.attempts.answerWith(settled('linked', name: 'Nila'));
    rig.platform.wakeups.focusWindow();
    await t.pumpAndSettle();
    expect(server.to(collect), hasLength(1));
    expect(find.textContaining('Nila'), findsNothing);
    expect(find.text('Undo'), findsNothing);
  });
  testWidgets('Uncertain Undo while the browser changes sessions', (t) async {
    await start(t);
    await add(t);
    final lost = Completer<http.Response>();
    server.routes[undo] = (_) => lost.future;
    await tap(t, 'Undo');
    expect(rig.platform.markers.value, refOf('a'));
    expect(find.text('Pilot 2'), findsNothing);
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump();
    server.signIn(refOf('b'), characterId: '1');
    final reloaded = await WebTab.open(
      server,
      markers: rig.platform.markers,
      check: false,
    );
    await t.pumpAndSettle();

    expect(server.ended, [refOf('a')]);
    expect(server.cookie, refOf('b'));
    expect(reloaded.shownRef, refOf('b'));
    expect(rig.platform.markers.value, isNull);
    lost.complete(json({}, 503));
    await t.pumpAndSettle();
    expect(server.to(undo), hasLength(1));
  });
  testWidgets('Add outcome unconfirmed', (t) async {
    await start(t);
    server.routes[orderedPath] = (_) => json({}, 503);
    await add(t, unknown: true);
    expect(
      find.textContaining("can't say whether one was added."),
      findsOneWidget,
    );
    server.routes[orderedPath] = (_) => json(first.toJson());
    await tap(t, 'Check again');
    expect(
      find.textContaining('Your account has been reloaded.'),
      findsOneWidget,
    );
    expect(rig.attempts.begins, hasLength(1));
    expect(find.text('Undo'), findsNothing);
  });
}
