import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kaname_app/esi_sso/data/account_types.dart';
import 'package:kaname_app/esi_sso/data/connected_account.dart';
import 'package:kaname_app/esi_sso/data/desktop_platform.dart';
import 'package:kaname_app/esi_sso/logic/account.dart';
import 'package:kaname_app/esi_sso/logic/character_access.dart';
import 'package:kaname_app/esi_sso/ui/account_page.dart';
import 'package:kaname_app/esi_sso/ui/esi_account_section.dart';
import 'package:kaname_app/esi_sso/ui/native_waiting_sheet.dart';
import 'package:kaname_app/l10n/generated/app_localizations.dart';
import 'package:kaname_app/server/data/server_address.dart';
import 'package:kaname_app/server/logic/server_status.dart';
import 'package:kaname_app/settings/settings_sections.dart';
import 'package:kaname_client/kaname_client.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump_shell.dart';
import 'support/gate_support.dart' show AnsweringHealth;
import 'support/native_browser.dart' show Browser;
import 'support/web_session_support.dart';

const _allow = 'Allow on EVE Online';
const _give = 'Let your Kaname server read it';
const _take = 'Move reading to this computer';
const _unknown = "Kaname couldn't confirm the change.";
const _code = 'Code shown in your browser';
const _partial =
    'No approval was saved. This computer has already given control back to your Kaname server.';

final class _Computer implements CharacterDesktop {
  _Computer(this.scene);
  final _Scene scene;
  LocalPhase phase = LocalPhase.absent;
  LocalPhase? stopFailure;
  bool takePending = false;
  String? wrong;
  bool saved = false;
  @override
  String? clientId = 'installed';
  @override
  AccountPilot? pilot;
  int? assignment = 2;
  bool refuse = false;
  @override
  bool permitsServerGrant(String characterId) => phase == LocalPhase.absent;
  @override
  bool ownsReservationFor(String origin, String characterId) => false;
  @override
  Future<LocalReading> localReading(String origin, String character) async => (
    phase: phase,
    assignment: assignment,
    revision: 0,
    generation: saved ? 4 : null,
    canRemove: saved,
    needsApproval: false,
  );
  @override
  Future<AccountNotice> removeLocal(
    String origin,
    String character,
    LocalReading expected,
  ) async {
    scene.events.add('local erase');
    saved = false;
    return AccountNotice.none;
  }

  @override
  Future<AccountNotice> take(HolderRemote remote) async {
    scene.events.add('take');
    if (takePending) {
      phase = LocalPhase.taking;
      scene.phase = 'toDevice';
      return AccountNotice.takeUnconfirmed;
    }
    scene.phase = 'deviceReserved';
    scene.permission = 'none';
    phase = LocalPhase.reserved;
    return AccountNotice.none;
  }

  @override
  Future<LocalApproval> allowLocal(SavedTakeSource source) async {
    scene.events.add('local allow');
    if (wrong != null) {
      return (
        notice: AccountNotice.blocked,
        wrongCharacter: wrong,
        missingSkills: false,
      );
    }
    saved = true;
    phase = LocalPhase.active;
    return (
      notice: AccountNotice.none,
      wrongCharacter: null,
      missingSkills: false,
    );
  }

  @override
  Future<AccountNotice> returnTo(HolderRemote remote) async {
    scene.events.add('give back');
    if (stopFailure case final next?) {
      phase = next;
      return refuse ? AccountNotice.blocked : AccountNotice.unavailable;
    }
    scene.phase = 'serverReserved';
    phase = LocalPhase.absent;
    scene.permission = 'none';
    return AccountNotice.none;
  }

  @override
  Object? noSuchMethod(Invocation invocation) =>
      throw StateError('Unexpected desktop command: ${invocation.memberName}');
}

final class _Scene {
  late final computer = _Computer(this);
  String phase = 'serverHeld', permission = 'saved', policy = 'optional';
  bool blocked = false,
      noComputer = false,
      loseRemoval = false,
      failReload = false;
  int? error;
  int reads = 0;
  DateTime now = DateTime(2026, 12, 13, 10);
  bool failRead = false;
  bool staleGrant = false;
  final events = <String>[];
  http.Response? approval;
  Completer<void>? details, beginHold, codeHold;
  final requests = <Map<String, Object?>>[];
  Future<http.Response> call(http.Request request) async {
    const signed = {
      'characterId': '1',
      'characterName': 'Signer',
      'memberId': '123456789',
      'admin': false,
    };
    final main = MemberCharacter(
      characterId: '1',
      name: 'Signer',
      blocked: false,
    );
    final alt = MemberCharacter(
      characterId: '2',
      name: 'Alt',
      blocked: blocked,
    );
    final action = request.url.pathSegments.last;
    if (action.startsWith('character-')) {
      events.add(action);
      final args = jsonDecode(request.body) as Map<String, Object?>;
      expect(args['characterId'], '2');
      requests.add(args);
    }
    switch (action) {
      case 'native-return':
        return json({'nativeReturn': 1});
      case 'begin':
      case 'character-allow':
        await beginHold?.future;
        return json({
          'attemptId': 'a' * 43,
          'nativeReturn': 1,
          'delivery': 'code',
          'authorizationUrl': 'https://login.eveonline.com/authorize',
        });
      case 'complete':
        if (jsonDecode(request.body) case {'scoped': true}) {
          events.add('approve');
          await codeHold?.future;
          if (failReload) error = 503;
          if (approval != null) return approval!;
          phase = 'serverHeld';
          permission = 'saved';
          return json({'status': 'authorized'});
        }
        return json({...signed, 'session': 'b' * 43});
      case 'viewer':
        return json(signed);
      case 'page':
        return json(
          MemberRosterPage(
            status: MemberRosterStatus.ok,
            accountId: '123456789',
            main: main,
            signing: main,
            characters: [main, alt],
          ).toJson(),
        );
      case 'character-access':
        await details?.future;
        if (error case final status?) {
          return json({'status': 'signInFailed'}, status);
        }
        final allow =
            !blocked &&
            ['required', 'optional'].contains(policy) &&
            !['deviceReserved', 'toDevice'].contains(phase);
        final read =
            allow &&
            !staleGrant &&
            phase == 'serverHeld' &&
            permission == 'saved';
        return json({
          'characterId': '2',
          'characterName': 'Alt',
          'blocked': blocked,
          'phase': phase,
          'generation': phase == 'unassigned' ? '0' : '2',
          'revision': '8',
          'permission': permission,
          'policy': policy,
          'canAllow': allow,
          'canMove': read,
          'canRead': read,
          'canRemove': permission != 'none',
        });
      case 'character-mismatch':
        expect(requests.last['approvedCharacter'], '1');
        return json({'status': 'wrongCharacter', 'characterName': 'Signer'});
      case 'character-remove':
        if (loseRemoval) throw http.ClientException('unknown');
        permission = 'none';
        return json({'status': 'removed'});
      case 'character-skills':
        reads++;
        if (failRead) {
          return json({
            'status': 'refused',
            'reason': 'budget',
            'retryAt': now
                .add(const Duration(minutes: 5))
                .millisecondsSinceEpoch,
          }, 503);
        }
        return json({'skillCount': 212, 'totalSp': 48310442});
      default:
        throw StateError('unexpected ${request.url.path}');
    }
  }

  Future<void> open(
    WidgetTester t,
    Future<void> Function(ProviderContainer) run, {
    double width = 1140,
    bool light = false,
    double scale = 1,
  }) async {
    await t.binding.setSurfaceSize(Size(width, 860));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await http.runWithClient(() async {
      final c = ProviderContainer.test(
        overrides: [
          desktopListenerProvider.overrideWithValue(Browser()..blocked = true),
          nativeLauncherProvider.overrideWithValue((_) async => true),
          desktopAccountProvider.overrideWith(
            (_) async => noComputer ? null : computer,
          ),
          characterClockProvider.overrideWithValue(() => now),
          serverTargetProvider.overrideWithBuild(
            (_, _) => ConfiguredServer(Uri.parse('https://kaname.test/api/')),
          ),
        ],
      );
      final account = c.read(accountProvider.notifier);
      await account.complete(
        (await account.reserve(delivery: NativeDelivery.code)).$2!,
        code: '',
      );
      await t.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: MaterialApp(
            theme: light ? EmberTheme.light() : EmberTheme.dark(),
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(scale)),
              child: NativeFlowHost(child: child!),
            ),
            home: const Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: [
                    EsiAccountSection(),
                    CustomScrollView(
                      shrinkWrap: true,
                      primary: false,
                      physics: NeverScrollableScrollPhysics(),
                      slivers: [AccountCharacters()],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      final row = find.text('Details').last;
      await t.ensureVisible(row);
      await t.tap(row);
      await t.pumpAndSettle();
      await run(c);
      await t.pumpWidget(const SizedBox.shrink());
      await t.pumpAndSettle();
    }, () => MockClient(call));
  }
}

Future<void> _press(WidgetTester t, String label) async {
  final finder = find.text(label).last;
  await t.ensureVisible(finder);
  await t.tap(finder);
  await t.pumpAndSettle();
  if (find
      .widgetWithText(FilledButton, 'Use a code instead')
      .evaluate()
      .isNotEmpty) {
    await _press(t, 'Use a code instead');
  }
}

Future<void> _codePress(WidgetTester t) async {
  await t.enterText(find.widgetWithText(TextField, _code), 'a' * 22);
  await _press(t, 'Finish sign-in');
}

Future<void> _allowPress(WidgetTester t) async {
  await _press(t, 'Allow');
  await _press(t, _allow);
  await _codePress(t);
}

Future<void> _remove(WidgetTester t) async {
  await _press(t, 'Remove');
  await _press(t, 'Remove Skills');
}

_Scene _assigned(LocalPhase phase) {
  final s = _Scene()
    ..phase = 'deviceReserved'
    ..permission = 'none';
  s.computer.phase = phase;
  s.computer.saved = phase == LocalPhase.active || phase == LocalPhase.blocked;
  return s;
}

_Scene _solo() {
  final s = _Scene()
    ..phase = 'unassigned'
    ..permission = 'none';
  s.computer
    ..phase = LocalPhase.standalone
    ..assignment = null;
  return s;
}

void main() {
  for (final light in [false, true]) {
    for (final width in [390.0, 1140.0]) {
      testWidgets('Open and close details: $width light $light', (t) async {
        final s = _Scene();
        await s.open(
          t,
          (c) async {
            expect(find.text('Kaname may read'), findsOneWidget);
            expect(find.text('kaname.test'), findsOneWidget);
            expect(
              find.descendant(
                of: find
                    .ancestor(
                      of: find.text('Kaname may read'),
                      matching: find.byType(SingleChildScrollView),
                    )
                    .first,
                matching: find.text('123456789'),
              ),
              findsNothing,
            );
            expect(find.text('Read by'), findsOneWidget);
            expect(
              Focus.of(t.element(find.text('Alt').last)).hasPrimaryFocus,
              true,
            );
            await _press(t, 'Remove');
            expect(
              Focus.of(t.element(find.text('Cancel').last)).hasFocus,
              true,
            );
            await t.sendKeyEvent(LogicalKeyboardKey.escape);
            await t.pumpAndSettle();
            expect(s.events, ['character-access']);
            await t.sendKeyEvent(LogicalKeyboardKey.escape);
            await t.pumpAndSettle();
            expect(find.text('Kaname may read'), findsNothing);
            expect(c.read(characterAccessProvider).details, isNull);
            expect(find.bySemanticsLabel('Details for Alt'), findsOneWidget);
          },
          width: width,
          light: light,
          scale: 1.75,
        );
      });
    }
  }
  testWidgets('Details unavailable', (t) async {
    final s = _Scene()..error = 503;
    await s.open(t, (c) async {
      expect(find.textContaining("couldn't load Alt"), findsOneWidget);
      expect(find.text('Remove'), findsNothing);
      s.error = 404;
      await _press(t, 'Try again');
      expect(
        find.textContaining("can't show each character's permissions yet"),
        findsOneWidget,
      );
      expect(find.textContaining('Open a character to see'), findsNothing);
      expect(find.text('Try again'), findsNothing);
    });
  });
  testWidgets('A new owner opens a transferred character', (t) async {
    final s = _Scene()
      ..blocked = true
      ..permission = 'none';
    await s.open(t, (c) async {
      expect(find.textContaining('at some point'), findsOneWidget);
      expect(find.text('Allow'), findsNothing);
      expect(find.text(_take), findsNothing);
    });
  });
  testWidgets('A blocked character still has saved server access', (t) async {
    final s = _Scene()..blocked = true;
    await s.open(t, (c) async {
      expect(find.text('Read skills'), findsNothing);
      await _remove(t);
      expect(s.events.where((x) => x == 'character-remove'), hasLength(1));
      expect(find.text('Remove'), findsNothing);
    });
  });
  for (final (testName, rule, saved, words) in [
    (
      'An existing grant outlives the policy',
      'unavailable',
      'saved',
      "hasn't chosen which EVE permissions",
    ),
    (
      'Rules missing on a server with no saved permission',
      'unavailable',
      'none',
      "hasn't chosen which EVE permissions",
    ),
    (
      'A valid policy disables Skills',
      'disabled',
      'saved',
      'has Skills switched off',
    ),
  ]) {
    testWidgets(testName, (t) async {
      final s = _Scene()
        ..policy = rule
        ..permission = saved;
      await s.open(t, (c) async {
        expect(find.textContaining(words), findsOneWidget);
        expect(find.text('Read skills'), findsNothing);
        expect(find.text('Allow'), findsNothing);
        expect(
          find.text('Remove'),
          saved == 'saved' ? findsOneWidget : findsNothing,
        );
      });
    });
  }
  testWidgets('the account page says no permissions were chosen', (t) async {
    final s = _Scene()
      ..policy = 'unavailable'
      ..permission = 'none';
    await s.open(t, (c) async {
      expect(
        find.text(
          "This Kaname hasn't chosen which EVE permissions to ask for, so nothing can be allowed or read yet.",
        ),
        findsOneWidget,
      );
      expect(find.text('Allow'), findsNothing);
    });
  });
  testWidgets('Consent exists without a grant', (t) async {
    final s = _Scene()..permission = 'consent';
    await s.open(t, (c) async {
      expect(
        find.textContaining('no current EVE Online approval'),
        findsOneWidget,
      );
      expect(find.text('Allow'), findsOneWidget);
      await _press(t, 'Remove');
      expect(
        find.textContaining('no current EVE Online approval').last,
        findsOneWidget,
      );
      await _press(t, 'Remove Skills');
      expect(s.permission, 'none');
    });
  });
  testWidgets('Control returned without a new approval', (t) async {
    final s = _Scene()
      ..permission = 'none'
      ..phase = 'serverReserved';
    await s.open(t, (c) async {
      expect(find.text('Controlled by'), findsOneWidget);
      expect(find.text('Remove'), findsNothing);
      expect(find.text('Allow'), findsOneWidget);
    });
  });
  testWidgets('Approval and removal are separate actions', (t) async {
    final s = _Scene()..permission = 'none';
    await s.open(
      t,
      (c) async {
        await _press(t, 'Allow');
        expect(find.textContaining('Switch character'), findsOneWidget);
        await _press(t, 'Not now');
        expect(s.events, ['character-access']);
        await _allowPress(t);
        expect(s.reads, 0);
        expect(find.text('Read skills'), findsOneWidget);
        expect(s.requests[1]['permission'], 'skills');
        expect(s.requests[1]['revision'], '8');
        await _press(t, 'Read skills');
        expect(
          find.text('212 skills, 48,310,442 skill points'),
          findsOneWidget,
        );
        s.now = s.now.add(const Duration(minutes: 12));
        s.failRead = true;
        await _press(t, 'Read again');
        expect(
          find.textContaining('Last good read 12 min ago'),
          findsOneWidget,
        );
        expect(find.textContaining('5 minutes'), findsOneWidget);
        await _remove(t);
        expect(find.textContaining('48,310,442'), findsNothing);
        expect(s.reads, 2);
        expect(s.permission, 'none');
      },
      width: 390,
      scale: 1.4,
    );
  });
  testWidgets('Confirm removing required Skills', (t) async {
    final s = _Scene()..policy = 'required';
    await s.open(t, (c) async {
      await _press(t, 'Remove');
      expect(find.textContaining('requires this permission'), findsOneWidget);
      await _press(t, 'Remove Skills');
      expect(
        find.textContaining('Not allowed. Your Kaname server requires it.'),
        findsOneWidget,
      );
    });
  });
  for (final (name, code, known, words) in [
    (
      'The connected app approved the wrong alt',
      'wrongCharacter',
      'Other',
      'You approved as Other',
    ),
    (
      'The approved character is outside this account',
      'wrongCharacter',
      null,
      'You approved as another character',
    ),
    (
      'Approval with too little access',
      'missingSkills',
      null,
      'left out Skills',
    ),
    ('EVE returns too little access', 'missingSkills', null, 'nothing changed'),
  ]) {
    testWidgets(name, (t) async {
      final s = _Scene()
        ..permission = 'none'
        ..approval = json({'status': code, 'characterName': ?known});
      await s.open(t, (c) async {
        await _allowPress(t);
        expect(find.textContaining(words), findsOneWidget);
        expect(s.reads, 0);
        expect(s.permission, 'none');
        expect(
          find.textContaining('Switch character'),
          code == 'wrongCharacter' ? findsOneWidget : findsNothing,
        );
      });
    });
  }
  for (final policy in ['required', 'optional']) {
    testWidgets(
      'A saved permission invalidated by policy needs approval again: $policy',
      (t) async {
        final s = _Scene()
          ..policy = policy
          ..staleGrant = true;
        await s.open(t, (c) async {
          expect(
            find.textContaining('Needs your approval again'),
            findsOneWidget,
          );
          expect(find.textContaining('Not allowed.'), findsNothing);
          expect(find.text('Read skills'), findsNothing);
          expect(find.text('Remove'), findsOneWidget);
          await _press(t, 'Allow again');
          await _press(t, _allow);
          s.staleGrant = false;
          await _codePress(t);
          expect(find.text('Read skills'), findsOneWidget);
        });
      },
    );
  }
  testWidgets('Native approval explains a verified transfer', (t) async {
    final s = _Scene()
      ..permission = 'none'
      ..approval = json({'status': 'ownershipChanged'});
    await s.open(t, (c) async {
      await _press(t, 'Allow');
      await _press(t, _allow);
      s.error = 403;
      await _codePress(t);
      expect(find.textContaining('Alt changed EVE accounts'), findsOneWidget);
      expect(
        find.textContaining('Its owner must first sign in'),
        findsOneWidget,
      );
      expect(find.text('Read skills'), findsNothing);
    });
  });
  testWidgets(
    'wrong code stays selected for correction without another request',
    (t) async {
      final s = _Scene()
        ..permission = 'none'
        ..approval = json({'status': 'invalidCode'}, 400);
      await s.open(t, (c) async {
        await _allowPress(t);
        expect(find.textContaining("code doesn't match"), findsOneWidget);
        final field = t.widget<TextField>(
          find.widgetWithText(TextField, _code),
        );
        expect(
          field.controller!.selection.textInside(field.controller!.text),
          'a' * 22,
        );
        s.approval = null;
        await _codePress(t);
        expect(s.events.where((e) => e == 'character-allow'), hasLength(1));
        expect(s.permission, 'saved');
      });
    },
  );
  for (final parking in [false, true]) {
    testWidgets(
      parking
          ? 'The server removal reply is lost during parking'
          : 'A removal does not receive a definite answer',
      (t) async {
        final s = _Scene()..loseRemoval = true;
        if (parking) s.phase = 'toDevice';
        await s.open(t, (c) async {
          await _press(t, 'Remove');
          if (parking) {
            expect(
              find.textContaining('only the access saved'),
              findsOneWidget,
            );
          }
          await _press(t, 'Remove Skills');
          expect(
            find.textContaining("couldn't confirm the removal"),
            findsOneWidget,
          );
          await _press(t, 'Check again');
          expect(s.events.where((e) => e == 'character-remove'), hasLength(1));
          expect(s.phase, parking ? 'toDevice' : 'serverHeld');
        });
      },
    );
  }
  testWidgets('Another computer controls reading', (t) async {
    final s = _assigned(LocalPhase.absent);
    await s.open(t, (c) async {
      expect(find.text('Another computer'), findsOneWidget);
      expect(find.text('Remove'), findsNothing);
      expect(find.text('Read skills'), findsNothing);
      expect(find.text(_give), findsNothing);
    });
  });
  testWidgets('An unfinished move is known', (t) async {
    final s = _Scene()..phase = 'toDevice';
    await s.open(t, (c) async {
      expect(
        find.textContaining('Only that computer can continue'),
        findsOneWidget,
      );
      await _remove(t);
      expect(
        find.textContaining('Not saved on your Kaname server'),
        findsOneWidget,
      );
      expect(find.text('Allow'), findsNothing);
      expect(s.phase, 'toDevice');
    });
  });
  testWidgets(
    'A blocked character\'s assignment is viewed on another computer',
    (t) async {
      final s = _assigned(LocalPhase.absent)..blocked = true;
      await s.open(t, (c) async {
        expect(
          find.textContaining('Only that computer can stop'),
          findsOneWidget,
        );
        expect(find.text('Remove'), findsNothing);
        expect(find.text(_give), findsNothing);
      });
    },
  );
  testWidgets('Blocked target controlled by a computer', (t) async {
    final s = _assigned(LocalPhase.active)..blocked = true;
    await s.open(t, (c) async {
      expect(find.text(_give), findsNothing);
      await _remove(t);
      expect(s.events, contains('local erase'));
      expect(
        find.textContaining('once Alt is no longer blocked'),
        findsOneWidget,
      );
      expect(find.text('Allow'), findsNothing);
    });
  });
  testWidgets(
    'Remove a saved permission that is blocked only on the computer',
    (t) async {
      final s = _assigned(LocalPhase.blocked);
      await s.open(t, (c) async {
        await _remove(t);
        expect(s.events, contains('local erase'));
        expect(find.textContaining('Blocked on this computer'), findsOneWidget);
        expect(find.text(_give), findsOneWidget);
        expect(find.text('Remove'), findsNothing);
        expect(find.text('Allow'), findsNothing);
      });
    },
  );
  testWidgets('A connected desktop pilot needs local registration', (t) async {
    final s = _Scene()..computer.clientId = null;
    await http.runWithClient(() async {
      final app = await pumpShell(
        t,
        location: accountPath,
        size: const Size(1440, 900),
        target: ConfiguredServer(Uri.parse('https://kaname.test/api/')),
        health: AnsweringHealth(),
        extraOverrides: [
          desktopAccountProvider.overrideWith((_) async => s.computer),
        ],
      );
      final account = app.container.read(accountProvider.notifier);
      await account.complete(
        (await account.reserve(delivery: NativeDelivery.code)).$2!,
        code: '',
      );
      await t.pumpAndSettle();
      await _press(t, 'Details');
      expect(find.text(_take), findsNothing);
      await _press(t, 'Enter the client ID');

      expect(
        app.router.routeInformationProvider.value.uri.path,
        thisComputerPath,
      );
      final field = t.widget<TextField>(
        find.byWidgetPredicate(
          (widget) =>
              widget is TextField &&
              widget.decoration?.labelText == 'Native SSO client ID',
        ),
      );
      expect(field.focusNode!.hasFocus, isTrue);
      expect(
        find.text(
          'When the client ID is saved, open the character again and choose Move reading to this computer.',
        ),
        findsOne,
      );
      expect(s.events, isNot(contains('local approval')));
    }, () => MockClient(s.call));
  }, skip: !hasDesktopHolder);
  testWidgets('the keyring is locked', (t) async {
    final s = _Scene()..noComputer = true;
    await s.open(t, (c) async {
      expect(
        find.descendant(
          of: find
              .ancestor(
                of: find.text('Kaname may read'),
                matching: find.byType(SingleChildScrollView),
              )
              .first,
          matching: find.textContaining('Unlock the system keyring'),
        ),
        findsOneWidget,
      );
      expect(find.text(_take), findsNothing);
    });
  }, skip: !hasDesktopHolder);
  for (final (policy, block, local, words) in [
    (
      'unavailable',
      false,
      LocalPhase.standalone,
      "hasn't chosen which EVE permissions",
    ),
    ('disabled', false, LocalPhase.standalone, 'has Skills switched off'),
    ('optional', true, LocalPhase.standalone, 'blocked on this Kaname server'),
    (
      'optional',
      false,
      LocalPhase.standaloneBlocked,
      'Blocked on this computer',
    ),
  ]) {
    testWidgets(
      'No join when the destination or local owner is blocked: $words',
      (t) async {
        final s = _solo()
          ..policy = policy
          ..blocked = block;
        s.computer.phase = local;
        await s.open(t, (c) async {
          expect(find.textContaining(words), findsOneWidget);
          expect(find.text(_give), findsNothing);
          expect(find.text('Allow'), findsNothing);
          if (policy != 'optional') {
            expect(
              find.textContaining("can't take over reading of Alt"),
              findsOneWidget,
            );
            expect(
              find.textContaining('Nothing can be allowed or read'),
              findsNothing,
            );
          }
        });
      },
    );
  }
  for (final refused in [true, false]) {
    testWidgets('A failed check leaves solo reading alone: refused=$refused', (
      t,
    ) async {
      final s = _solo();
      s.computer
        ..stopFailure = LocalPhase.standalone
        ..refuse = refused;
      await s.open(t, (c) async {
        await _press(t, _give);
        if (!refused) {
          s.error = 503;
        }
        await _press(t, 'Stop reading here');
        expect(
          find.textContaining("Reading on this computer wasn't stopped"),
          findsOneWidget,
        );
        expect(
          find.textContaining(
            refused ? "can't take over reading of Alt" : "couldn't check this",
          ),
          findsOneWidget,
        );
        expect(find.text('Try again'), refused ? findsNothing : findsOneWidget);
        expect(s.computer.phase, LocalPhase.standalone);
        if (refused) {
          await _press(t, 'Close');
          expect(find.text(_give), findsOneWidget);
        } else {
          s.error = null;
          s.computer.stopFailure = null;
          await _press(t, 'Try again');
          expect(find.text(_allow), findsOneWidget);
        }
      });
    });
  }
  testWidgets('A stopped join and a failed approval never describe a Return', (
    t,
  ) async {
    final s = _solo()..approval = json({'status': 'missingSkills'});
    s.computer.stopFailure = LocalPhase.stopped;
    await s.open(t, (c) async {
      await _press(t, _give);
      s.error = 503;
      await _press(t, 'Stop reading here');
      expect(find.textContaining('no way to reset it yet'), findsOneWidget);
      expect(find.textContaining('given back'), findsNothing);
      await _press(t, 'Close');
      s.error = null;
      s.computer.stopFailure = null;
      await _press(t, 'Try again');
      await _press(t, _allow);
      await _codePress(t);
      expect(
        find.textContaining('your Kaname server now controls it'),
        findsOneWidget,
      );
      expect(find.textContaining('given control back'), findsNothing);
    });
  });
  for (final selected in ['1', '2']) {
    testWidgets(
      'Solo control elsewhere points only to the selected pilot: $selected',
      (t) async {
        final s = _assigned(LocalPhase.standalone);
        s.computer
          ..assignment = null
          ..pilot = AccountPilot(
            characterId: selected,
            name: 'Pilot',
            holder: 'solo',
            desktopSkills: DesktopSkills.authorized,
          );
        await s.open(t, (c) async {
          expect(
            find.textContaining('Only that computer can give'),
            findsOneWidget,
          );
          expect(
            find.textContaining('because another computer already controls'),
            findsOneWidget,
          );
          expect(
            find.textContaining('press Disable solo skills in Settings'),
            selected == '2' ? findsOneWidget : findsNothing,
          );
          expect(find.text(_give), findsNothing);
        });
      },
    );
  }
  testWidgets('Another origin with no server access has no reader line', (
    t,
  ) async {
    final s = _solo();
    s.computer.phase = LocalPhase.otherOrigin;
    await s.open(t, (c) async {
      expect(find.text('Read by'), findsNothing);
      expect(
        find.textContaining('sign in to the other server with this app first'),
        findsOneWidget,
      );
      expect(find.text(_give), findsNothing);
      expect(find.text('Allow'), findsNothing);
    });
  });
  testWidgets('A standalone computer joins before approving on the server', (
    t,
  ) async {
    final s = _solo();
    await s.open(t, (c) async {
      expect(find.text('Allow'), findsNothing);
      expect(
        find.textContaining('Managed on this computer, in Settings.'),
        findsOneWidget,
      );
      await _press(t, _give);
      expect(
        find.textContaining('only if you move the reading back here'),
        findsOneWidget,
      );
      await _press(t, 'Cancel');
      expect(s.events, isNot(contains('give back')));
      await _press(t, _give);
      await _press(t, 'Stop reading here');
      expect(s.events, isNot(contains('character-allow')));
      await _press(t, _allow);
      await _codePress(t);
      expect(
        s.events,
        containsAllInOrder(['give back', 'character-allow', 'approve']),
      );
      expect(find.text('Read skills'), findsOneWidget);
    });
  });
  for (final phase in [LocalPhase.standalone, LocalPhase.otherOrigin]) {
    testWidgets(
      'A local conflict preserves server access without another approval: $phase',
      (t) async {
        final s = _Scene();
        s.computer.phase = phase;
        await s.open(t, (c) async {
          expect(find.text(_give), findsNothing);
          expect(find.text(_take), findsNothing);
          await _press(t, 'Read skills');
          expect(s.reads, 1);
          expect(
            find.textContaining(
              phase == LocalPhase.standalone
                  ? 'because that server already controls'
                  : 'set up with another Kaname server',
            ),
            findsOneWidget,
          );
          await _press(t, 'Remove');
          expect(
            find.textContaining('This computer keeps any permission'),
            findsOneWidget,
          );
          await _press(t, 'Remove Skills');
          expect(
            find.textContaining(
              'Skills permission removed from your Kaname server',
            ),
            findsOneWidget,
          );
          expect(find.text('Allow'), findsNothing);
          expect(find.text(_give), findsNothing);
          expect(s.events, isNot(contains('give back')));
          expect(s.computer.phase, phase);
        });
      },
    );
  }
  for (final phase in [
    LocalPhase.taking,
    LocalPhase.stopping,
    LocalPhase.stopped,
  ]) {
    testWidgets('Try again inside the sheet resumes the same move: $phase', (
      t,
    ) async {
      final take = phase == LocalPhase.taking;
      final s = take ? _Scene() : _assigned(LocalPhase.active);
      if (take) {
        s.computer.takePending = true;
      } else {
        s.computer.stopFailure = phase;
      }
      await s.open(t, (c) async {
        await _press(t, take ? _take : _give);
        await _press(t, take ? 'Move reading' : 'Stop reading here');
        s.computer.takePending = false;
        s.computer.stopFailure = null;
        await _press(t, 'Try again');
        expect(
          s.events.where((e) => e == (take ? 'take' : 'give back')),
          hasLength(2),
        );
        expect(find.text(_allow), findsOneWidget);
      });
    });
  }
  for (final step in ['begin', 'invalid', 'success']) {
    testWidgets(
      'Escape cancels before submission but not during checking: $step',
      (t) async {
        final s = _Scene()..permission = 'none';
        final hold = Completer<void>();
        await s.open(t, (c) async {
          if (step == 'begin') {
            s.beginHold = hold;
          } else {
            s.codeHold = hold;
          }
          if (step == 'invalid') {
            s.approval = json({'status': 'invalidCode'}, 400);
          }
          await _press(t, 'Allow');
          await _press(t, _allow);
          if (step != 'begin') {
            await t.enterText(find.widgetWithText(TextField, _code), 'a' * 22);
            await t.tap(find.text('Finish sign-in'));
            // Settling the busy indicator would advance the fake deadline.
            await t.pump();
            expect(s.events, contains('approve'));
          }
          expect(c.read(characterAccessProvider).work, AccessWork.authorizing);
          await t.sendKeyEvent(LogicalKeyboardKey.escape);
          await t.pump();
          if (step != 'begin') {
            expect(
              c.read(characterAccessProvider).work,
              AccessWork.authorizing,
            );
          }
          hold.complete();
          await t.pumpAndSettle();
          if (step == 'invalid') {
            expect(find.textContaining("code doesn't match"), findsOneWidget);
            await t.sendKeyEvent(LogicalKeyboardKey.escape);
            await t.pumpAndSettle();
          }
          expect(find.widgetWithText(TextField, _code), findsNothing);
          expect(c.read(characterAccessProvider).work, AccessWork.idle);
          if (step == 'success') {
            expect(find.text('Read skills'), findsOneWidget);
          } else {
            await _press(t, 'Allow');
            await _press(t, _allow);
            expect(find.widgetWithText(TextField, _code), findsOneWidget);
          }
        });
      },
    );
  }
  testWidgets('Move uses a separate local approval with no typed code', (
    t,
  ) async {
    final s = _Scene();
    await s.open(t, (c) async {
      await _press(t, _take);
      await _press(t, 'Move reading');
      expect(s.events, contains('take'));
      expect(find.text(_code), findsNothing);
      await _press(t, _allow);
      expect(s.events, contains('local allow'));
      expect(find.text('This computer only'), findsOneWidget);
      expect(find.text(_give), findsOneWidget);
    });
  });
  testWidgets(
    'A local approval names a verified linked signer and retries without another Take',
    (t) async {
      final s = _Scene();
      s.computer.wrong = '1';
      await s.open(t, (c) async {
        await _press(t, _take);
        await _press(t, 'Move reading');
        await _press(t, _allow);
        expect(find.textContaining('You approved as Signer'), findsOneWidget);
        expect(s.computer.saved, isFalse);
        s.computer.wrong = null;
        await _press(t, 'Try again as Alt');
        expect(s.events.where((e) => e == 'take'), hasLength(1));
        expect(find.text('This computer only'), findsOneWidget);
      });
    },
  );
  testWidgets('An approval fails after the computer gives control back', (
    t,
  ) async {
    final s = _assigned(LocalPhase.active)
      ..approval = json({'status': 'missingSkills'});
    await s.open(t, (c) async {
      await _press(t, _give);
      await _press(t, 'Stop reading here');
      await _press(t, _allow);
      await _codePress(t);
      expect(find.textContaining(_partial), findsOneWidget);
      expect(find.textContaining('Nothing changed.'), findsNothing);
      await _press(t, 'Try again');
      expect(s.events.where((e) => e == 'give back'), hasLength(1));
      expect(s.events.where((e) => e == 'character-allow'), hasLength(2));
    });
  });
  for (final check in [false, true]) {
    testWidgets(
      check
          ? 'The later check succeeds'
          : 'An approval result and the following reload are both missing',
      (t) async {
        final s = _Scene()
          ..permission = 'none'
          ..approval = json({}, 503)
          ..failReload = true;
        await s.open(t, (c) async {
          await _allowPress(t);
          expect(find.textContaining(_unknown), findsOneWidget);
          expect(find.textContaining('have been reloaded'), findsNothing);
          if (check) {
            s.error = null;
            await _press(t, 'Check again');
            expect(find.textContaining('have been reloaded'), findsOneWidget);
            expect(s.events.where((e) => e == 'approve'), hasLength(1));
          }
        });
      },
    );
  }
  for (final (testName, phase) in [
    ('The computer parked but missed the reply', LocalPhase.stopped),
    (
      'The computer proves parking but loses the server reply',
      LocalPhase.stopped,
    ),
    ('The local park fails or cannot be verified', LocalPhase.stopping),
  ]) {
    testWidgets(testName, (t) async {
      final s = _assigned(LocalPhase.active);
      s.computer.stopFailure = phase;
      await s.open(t, (c) async {
        await _press(t, _give);
        await _press(t, 'Stop reading here');
        expect(
          find
              .textContaining(
                phase == LocalPhase.stopped
                    ? 'may already have taken over'
                    : 'may still read it',
              )
              .last,
          findsOneWidget,
        );
        await _press(t, 'Close');
        expect(find.text('Not confirmed'), findsOneWidget);
        expect(find.text('Allow'), findsNothing);
        expect(s.events.where((e) => e == 'give back'), hasLength(1));
      });
    });
  }
}
