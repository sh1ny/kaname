import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kaname_app/esi_sso/data/account_types.dart';
import 'package:kaname_app/esi_sso/data/connected_account.dart';
import 'package:kaname_app/esi_sso/logic/account.dart';
import 'package:kaname_app/esi_sso/ui/gate_page.dart';
import 'package:kaname_app/esi_sso/ui/member_roster_panel.dart';
import 'package:kaname_app/l10n/generated/app_localizations.dart';
import 'package:kaname_app/server/data/server_address.dart';
import 'package:kaname_app/server/logic/server_status.dart';
import 'package:kaname_client/kaname_client.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import 'support/web_session_support.dart';

const _choice = 'Also remove its EVE permissions';
const _remove = 'Remove Alt';
const _title = 'Remove Alt from your account?';

final class _Computer implements CharacterDesktop {
  LocalPhase phase = LocalPhase.absent;
  int? assignment = 2;
  @override
  String get clientId => 'configured';
  @override
  AccountPilot get pilot => const AccountPilot(
    characterId: '2',
    name: 'Alt',
    holder: 'solo',
    desktopSkills: DesktopSkills.authorized,
  );
  bool canErase = true;
  bool erased = false;
  Completer<void>? release;
  final events = <String>[];
  @override
  Future<LocalReading> localReading(String origin, String character) async => (
    phase: phase,
    assignment: assignment,
    revision: erased ? 2 : 1,
    generation: erased ? null : 7,
    canRemove: phase == LocalPhase.active && !erased,
    needsApproval: false,
  );
  @override
  Future<bool> withUnlink(
    String origin,
    String character,
    LocalReading expected, {
    required bool erase,
    required Future<void> Function() send,
  }) async {
    if (expected != await localReading(origin, character)) return false;
    if (erase) {
      events.add('erase');
      if (!canErase) return false;
      await release?.future;
      erased = true;
      phase = LocalPhase.reserved;
    }
    await send();
    return true;
  }

  @override
  Object? noSuchMethod(Invocation invocation) =>
      throw StateError('Unexpected desktop command: ${invocation.memberName}');
}

final class _Scene {
  final computer = _Computer();
  bool self = false, blocked = false, removed = false, lose = false;
  String phase = 'serverHeld', permission = 'saved';
  int? error;
  int checks = 0;
  Completer<void>? barrier;
  MemberAccountStatus answer = MemberAccountStatus.unlinked;
  final writes = <Map<String, Object?>>[];
  Future<http.Response> call(http.Request request) async {
    final main = MemberCharacter(
      characterId: '1',
      name: 'Main',
      blocked: false,
    );
    final alt = MemberCharacter(
      characterId: '2',
      name: 'Alt',
      blocked: blocked,
    );
    final signer = self ? alt : main;
    switch (request.url.pathSegments.last) {
      case 'begin':
        return json({
          'attemptId': 'a' * 43,
          'nativeReturn': 1,
          'delivery': 'code',
          'authorizationUrl': 'https://login.eveonline.com/authorize',
        });
      case 'complete':
      case 'viewer':
        return json({
          'characterId': signer.characterId,
          'characterName': signer.name,
          'memberId': '1',
          'admin': false,
          'session': 'b' * 43,
        });
      case 'page':
        return json(
          MemberRosterPage(
            status: MemberRosterStatus.ok,
            accountId: '1',
            main: main,
            signing: signer,
            characters: [main, if (!removed) alt],
          ).toJson(),
        );
      case 'character-access':
        checks++;
        await barrier?.future;
        if (error case final status?) {
          return json({'status': 'signInFailed'}, status);
        }
        return json({
          'characterId': '2',
          'characterName': 'Alt',
          'blocked': blocked,
          'phase': phase,
          'generation': '2',
          'revision': '8',
          'permission': permission,
          'policy': 'optional',
          'canAllow': false,
          'canMove': false,
          'canRead': false,
          'canRemove': permission != 'none',
        });
      case 'unlinkCharacter':
      case 'unlink':
        computer.events.add(request.url.pathSegments.last);
        writes.add(jsonDecode(request.body) as Map<String, Object?>);
        if (lose) throw http.ClientException('reply lost');
        removed =
            answer == MemberAccountStatus.unlinked ||
            answer == MemberAccountStatus.selfUnlinked;
        return json(MemberAccountMutation(status: answer).toJson());
      case 'sign-out':
        return json({'status': 'signedOut'});
      default:
        throw StateError('unexpected ${request.url.path}');
    }
  }

  Future<void> open(
    WidgetTester t,
    Future<void> Function(ProviderContainer) run,
  ) async {
    await http.runWithClient(() async {
      final c = ProviderContainer.test(
        overrides: [
          desktopAccountProvider.overrideWith((_) async => computer),
          serverTargetProvider.overrideWithBuild(
            (_, _) => ConfiguredServer(Uri.parse('https://kaname.test/api/')),
          ),
        ],
      );
      final a = c.read(accountProvider.notifier);
      await a.complete(
        (await a.reserve(delivery: NativeDelivery.code)).$2!,
        code: '',
      );
      await t.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: MaterialApp(
            theme: EmberTheme.dark(),
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: SingleChildScrollView(
                child: Consumer(
                  builder: (context, ref, _) =>
                      switch (ref.watch(accountProvider)) {
                        AccountIdle(sessionEnded: true) => SignInPage(
                          location: Uri.parse('/'),
                        ),
                        _ => const MemberRosterPanel(canEdit: true),
                      },
                ),
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('Unlink'));
      await t.pump();
      if (barrier == null) await t.pumpAndSettle();
      await run(c);
    }, () => MockClient(call));
  }
}

Future<void> _press(WidgetTester t, String label) async {
  final finder = find.text(label);
  await t.ensureVisible(finder);
  await t.tap(finder);
  await t.pumpAndSettle();
}

void main() {
  testWidgets('Check before unlink', (t) async {
    final s = _Scene()
      ..permission = 'none'
      ..barrier = Completer<void>();
    await s.open(t, (c) async {
      expect(find.text('Checking its EVE permissions…'), findsOneWidget);
      await _press(t, 'Cancel');
      s.barrier!.complete();
      await t.pumpAndSettle();
      expect(find.text(_title), findsNothing);
      s.error = 503;
      await _press(t, 'Unlink');
      expect(find.textContaining("couldn't check"), findsOneWidget);
      expect(find.text(_remove), findsNothing);
      s.error = null;
      await _press(t, 'Try again');
      expect(s.checks, 3);
      expect(find.text(_choice), findsNothing);
      await _press(t, 'Cancel');
      expect(s.writes, isEmpty);
    });
  });
  testWidgets('Self-unlink', (t) async {
    final s = _Scene()
      ..self = true
      ..answer = MemberAccountStatus.selfUnlinked;
    await s.open(t, (c) async {
      expect(
        find.textContaining('Removing it signs you out here.'),
        findsOneWidget,
      );
      await _press(t, 'Remove and sign out');
      expect(c.read(accountProvider).connected, isNull);
    });
  });
  testWidgets('Blocked target', (t) async {
    final s = _Scene()..blocked = true;
    await s.open(t, (c) async {
      expect(find.textContaining('while it is blocked'), findsOneWidget);
      await _press(t, _remove);
      expect(s.writes.single, {
        'characterId': '2',
        'revision': '8',
        'assignmentGeneration': '2',
        'phase': 'serverHeld',
        'removePermissions': true,
      });
      expect(
        find.textContaining('Its EVE permissions were removed too.'),
        findsOneWidget,
      );
    });
  });
  testWidgets('The pilot changes the default', (t) async {
    final s = _Scene();
    await s.open(t, (c) async {
      expect(
        find.textContaining('deletes its saved permission'),
        findsOneWidget,
      );
      await _press(t, _choice);
      expect(
        find.textContaining('Nobody on this account can use or remove it.'),
        findsOneWidget,
      );
      await _press(t, _remove);
      expect(s.writes.single['removePermissions'], false);
      expect(find.text('Alt removed from your account.'), findsOneWidget);
    });
  });
  _Scene assigned(LocalPhase phase) {
    final s = _Scene()
      ..phase = 'deviceReserved'
      ..permission = 'none';
    s.computer.phase = phase;
    return s;
  }

  testWidgets('Another computer controls the grant', (t) async {
    final s = assigned(LocalPhase.absent);
    await s.open(t, (c) async {
      expect(find.textContaining('Another computer controls'), findsOneWidget);
      expect(find.text(_choice), findsNothing);
      await _press(t, _remove);
      expect(s.writes.single['removePermissions'], false);
    });
  });
  testWidgets('The original computer controls the grant', (t) async {
    final s = assigned(LocalPhase.active);
    await s.open(t, (c) async {
      expect(find.textContaining('This computer deletes'), findsOneWidget);
      await _press(t, _remove);
      expect(s.computer.events, ['erase', 'unlinkCharacter']);
      expect(s.writes.single['removePermissions'], false);
    });
  });
  testWidgets('Keep control on the original computer', (t) async {
    final s = assigned(LocalPhase.active);
    await s.open(t, (c) async {
      expect(find.textContaining('give the reading back'), findsOneWidget);
      await _press(t, _choice);
      await _press(t, _remove);
      expect(s.computer.events, ['unlinkCharacter']);
      expect(s.computer.phase, LocalPhase.active);
    });
  });
  testWidgets('Unlink during an unresolved local move', (t) async {
    final s = _Scene()..phase = 'toDevice';
    s.computer.phase = LocalPhase.taking;
    await s.open(t, (c) async {
      expect(
        find.textContaining("move to this computer isn't confirmed"),
        findsOneWidget,
      );
      expect(find.text(_choice), findsNothing);
      await _press(t, _remove);
      expect(s.writes.single['removePermissions'], false);
      expect(s.computer.events, ['unlinkCharacter']);
    });
  });
  testWidgets('Server access remains while parking', (t) async {
    final s = _Scene()..phase = 'toDevice';
    await s.open(t, (c) async {
      expect(find.textContaining('only the access saved'), findsOneWidget);
      await _press(t, _remove);
      expect(find.text('Alt removed from your account.'), findsOneWidget);
      expect(s.writes.single['removePermissions'], true);
    });
  });
  testWidgets('a saved choice without an approval', (t) async {
    final s = _Scene()..permission = 'consent';
    await s.open(t, (c) async {
      expect(
        find.textContaining('no current EVE Online approval'),
        findsOneWidget,
      );
      await _press(t, _remove);
      expect(s.writes.single['removePermissions'], true);
    });
  });
  for (final phase in [LocalPhase.standalone, LocalPhase.otherOrigin]) {
    testWidgets(
      'Removing a character leaves independent access intact: $phase',
      (t) async {
        final s = _Scene();
        s.computer
          ..phase = phase
          ..assignment = null;
        await s.open(t, (c) async {
          expect(
            find.textContaining('It keeps any permission saved here'),
            findsOneWidget,
          );
          expect(
            find.textContaining('Disable solo skills'),
            phase == LocalPhase.standalone ? findsOneWidget : findsNothing,
          );
          expect(
            find.textContaining(
              'deletes only the access saved on your Kaname server',
            ),
            findsOneWidget,
          );
          await _press(t, _remove);
          expect(s.writes.single['removePermissions'], true);
          expect(s.computer.events, ['unlinkCharacter']);
          expect(s.computer.phase, phase);
          expect(find.text('Alt removed from your account.'), findsOneWidget);
        });
      },
    );
  }
  testWidgets('A stopped join has no assignment or permission choice', (
    t,
  ) async {
    final s = _Scene();
    s.computer
      ..phase = LocalPhase.stopped
      ..assignment = null;
    await s.open(t, (c) async {
      expect(
        find.textContaining(
          "couldn't confirm that your Kaname server took over",
        ),
        findsOneWidget,
      );
      expect(find.textContaining('Giving the reading back'), findsNothing);
      expect(find.text(_choice), findsNothing);
      await _press(t, _remove);
      expect(s.writes.single['removePermissions'], false);
    });
  });
  for (final phase in [LocalPhase.stopped, LocalPhase.stopping]) {
    testWidgets('The local stop or release is unconfirmed: $phase', (t) async {
      final s = assigned(phase);
      await s.open(t, (c) async {
        expect(
          find.textContaining(
            phase == LocalPhase.stopped
                ? 'has stopped reading'
                : 'may go on reading',
          ),
          findsOneWidget,
        );
        expect(find.text(_choice), findsNothing);
        await _press(t, 'Cancel');
        expect(s.computer.phase, phase);
        expect(s.writes, isEmpty);
      });
    });
  }
  testWidgets('Local retirement is uncertain', (t) async {
    final s = assigned(LocalPhase.active);
    s.computer.canErase = false;
    await s.open(t, (c) async {
      await _press(t, _remove);
      expect(find.textContaining("didn't send the removal"), findsOneWidget);
      expect(s.writes, isEmpty);
      await _press(t, 'Try again');
      await _press(t, _choice);
      await _press(t, _remove);
      expect(s.checks, 2);
      expect(s.computer.events, ['erase', 'unlinkCharacter']);
    });
  });
  testWidgets('A refusal after local retirement', (t) async {
    final s = assigned(LocalPhase.active)..answer = MemberAccountStatus.refused;
    await s.open(t, (c) async {
      await _press(t, _remove);
      expect(find.textContaining('already deleted'), findsOneWidget);
      expect(find.textContaining('Nothing changed.'), findsNothing);
      await _press(t, 'Try again');
      expect(s.checks, 2);
      expect(find.text(_choice), findsNothing);
    });
  });
  for (final local in [true, false]) {
    testWidgets(
      'Denied unlink reports completed local deletion: local=$local',
      (t) async {
        final s = (local ? assigned(LocalPhase.active) : _Scene())
          ..answer = MemberAccountStatus.denied;
        await s.open(t, (c) async {
          await _press(t, _remove);
          expect(s.computer.erased, local);
          expect(find.text("You've been signed out."), findsOneWidget);
          expect(
            find.textContaining('already deleted its EVE permission'),
            local ? findsOneWidget : findsNothing,
          );
          expect(find.textContaining('Alt'), findsNothing);
          expect(find.text('Try again'), findsNothing);
          final account = c.read(accountProvider.notifier);
          await account.complete(
            (await account.reserve(delivery: NativeDelivery.code)).$2!,
            code: '',
          );
          await t.pumpAndSettle();
          expect(
            find.textContaining('already deleted its EVE permission'),
            findsNothing,
          );
          expect(find.text('Unlink'), findsOneWidget);
        });
      },
    );
  }
  for (final replace in [false, true]) {
    testWidgets(
      'Another call ends the session during local deletion: replace=$replace',
      (t) async {
        final s = assigned(LocalPhase.active);
        final hold = s.computer.release = Completer<void>();
        await s.open(t, (c) async {
          await _press(t, _remove);
          expect(s.computer.events, ['erase']);
          final owner = c.read(accountProvider.notifier);
          owner.rejectConnected(c.read(accountProvider).connected!);
          await t.pumpAndSettle();
          if (replace) {
            await owner.complete(
              (await owner.reserve(delivery: NativeDelivery.code)).$2!,
              code: '',
            );
            await t.pumpAndSettle();
          }
          hold.complete();
          await t.pumpAndSettle();
          expect(s.writes, isEmpty);
          expect(s.computer.erased, isTrue);
          const alert =
              'Your sign-in ended. This computer had already deleted its EVE permission for one character. Sign in again to check your characters.';
          expect(find.text(alert), replace ? findsNothing : findsOneWidget);
          expect(
            find.bySemanticsLabel(RegExp(RegExp.escape(alert))),
            replace ? findsNothing : findsOneWidget,
          );
          if (!replace) {
            expect(find.textContaining('Alt'), findsNothing);
            expect(find.text('Try again'), findsNothing);
          }
        });
      },
    );
  }
  testWidgets('A lost unlink response', (t) async {
    final s = _Scene()..lose = true;
    await s.open(t, (c) async {
      await _press(t, _remove);
      expect(c.read(accountProvider), isA<AccountUnlinkRecovery>());
      expect(find.text('Alt'), findsNothing);
      expect(s.computer.events, ['unlinkCharacter']);
      expect(
        (c.read(accountProvider) as AccountUnlinkRecovery).removal?.server,
        true,
      );
    });
  });
  testWidgets(
    'The pilot confirms removal on a server that predates permission choices',
    (t) async {
      final s = _Scene()..error = 404;
      await s.open(t, (c) async {
        expect(
          find.textContaining("can't remove EVE permissions"),
          findsOneWidget,
        );
        expect(find.text(_choice), findsNothing);
        await _press(t, _remove);
        expect(s.computer.events, ['unlink']);
        expect(s.writes.single, {'characterId': '2'});
      });
    },
  );
  testWidgets('a stale snapshot must be checked again', (t) async {
    final s = _Scene()..answer = MemberAccountStatus.refused;
    await s.open(t, (c) async {
      await _press(t, _remove);
      expect(find.textContaining("couldn't remove Alt"), findsOneWidget);
      expect(s.computer.events, ['unlinkCharacter']);
      s.answer = MemberAccountStatus.mainRequired;
      await _press(t, 'Try again');
      await _press(t, _remove);
      expect(
        c.read(accountProvider),
        isA<AccountIdle>().having(
          (v) => v.notice,
          'new main',
          AccountNotice.memberMainRequired,
        ),
      );
      expect(s.checks, 2);
    });
  });
}
