import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kaname_app/esi_sso/data/account_types.dart';
import 'package:kaname_app/esi_sso/logic/member_roster.dart';
import 'package:kaname_app/server/data/server_address.dart';
import 'package:kaname_app/shell/ui/shell_keys.dart';
import 'package:kaname_client/kaname_client.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/pump_shell.dart';
import 'gate_support.dart';
import 'ordered_account.dart';
import 'web_session_support.dart';

/// The real connected shell with independent signing and main characters.
final class CharacterShell {
  CharacterShell(
    this.t, {
    this.signer = 2,
    this.total = 7,
    Set<int> rejected = const {},
    int? local,
  }) {
    server
      ..accountVersion = 1
      ..signIn(
        refOf('a'),
        characterId: '$signer',
        name: signer == 1 ? 'Aster Vey' : 'Pilot $signer',
      );
    OrderedCharacter card(int id) =>
        accountCard(id, rejected: rejected.contains(id), device: id == local);
    first = accountBatch(
      1,
      total: total,
      signer: signer,
      renewals: rejected.length,
      card: card,
    );
    server.routes[orderedPath] = (request) => json(
      (request.body.contains('one.51')
              ? accountBatch(
                  51,
                  total: total,
                  signer: signer,
                  renewals: rejected.length,
                  card: card,
                )
              : first)
          .toJson(),
    );
    server.routes['/auth/esi/character-access'] = (request) {
      final id = int.parse(
        (jsonDecode(request.body) as Map<String, Object?>)['characterId']!
            as String,
      );
      return json({
        'characterId': '$id',
        'characterName': card(id).name,
        'blocked': false,
        'phase': 'serverHeld',
        'generation': '5',
        'revision': '0',
        'permission': rejected.contains(id) ? 'renew' : 'saved',
        'policy': 'optional',
        'canAllow': true,
        'canMove': !rejected.contains(id),
        'canRead': !rejected.contains(id),
        'canRemove': true,
      });
    };
  }
  final WidgetTester t;
  final int signer, total;
  final rig = GateRig();
  FakeBrowserServer get server => rig.server;
  late OrderedRosterPage first;
  late ShellHarness app;
  Finder get chip => find.byKey(ShellKeys.chip);
  String get label => t.getSemantics(chip).label;
  Future<void> start({
    bool phone = false,
    bool settle = true,
    String location = '/',
  }) async {
    app = await pumpShell(
      t,
      location: location,
      size: phone ? const Size(390, 844) : const Size(1440, 900),
      target: ConfiguredServer(webServerBase),
      health: rig.health,
      extraOverrides: [
        ...rig.overrides,
        rosterLocalProvider.overrideWithValue(
          (_, _) async => (
            phase: LocalPhase.reserved,
            assignment: 5,
            revision: 1,
            generation: 4,
            canRemove: true,
            needsApproval: true,
          ),
        ),
      ],
      realGate: true,
      settle: settle,
    );
  }

  Future<void> tap(Finder item) async {
    await t.ensureVisible(item);
    await t.tap(item);
    await t.pumpAndSettle();
  }

  Future<void> menu() => tap(chip);
  Future<void> replace() async {
    server.signIn(refOf('b'), characterId: '$signer', name: 'Pilot $signer');
    rig.platform.wakeups.focusWindow();
    await t.pumpAndSettle();
  }

  Future<void> refresh() async {
    await app.container.read(memberRosterProvider.notifier).refresh();
    await t.pumpAndSettle();
  }
}
