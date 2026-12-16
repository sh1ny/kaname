import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kaname_app/esi_sso/data/account_types.dart';
import 'package:kaname_app/esi_sso/data/character_access.dart';
import 'package:kaname_app/esi_sso/logic/account.dart';
import 'package:kaname_app/esi_sso/logic/character_access.dart';
import 'package:kaname_app/esi_sso/logic/session_platform.dart';
import 'package:kaname_app/esi_sso/logic/sign_in.dart';
import 'package:kaname_app/server/data/server_address.dart';
import 'package:kaname_app/server/logic/server_target.dart';

import 'support/character_server.dart';
import 'support/gate_support.dart';
import 'support/native_browser.dart' show Browser;
import 'support/web_session_support.dart';

void main() {
  late GateRig rig;
  late ProviderContainer container;
  late CharacterAccessNotifier access;
  late SignInNotifier signIn;
  late DateTime clock;
  late String revision;
  late bool saved;
  late bool denied;
  const alt = '456';
  const main = '123';
  CharacterAccessState getState() => container.read(characterAccessProvider);
  http.Response details(http.Request request) {
    final id =
        (jsonDecode(request.body) as Map<String, Object?>)['characterId']!
            as String;
    if (denied && id == alt) return json({'status': 'notAuthorized'}, 403);
    return json({
      'characterId': id,
      'characterName': id == alt ? 'Alt' : 'Main',
      'revision': revision,
      'blocked': false,
      'policy': 'optional',
      'permission': saved ? 'saved' : 'none',
      'generation': '2',
      'phase': 'serverHeld',
      'canAllow': true,
      'canRemove': saved,
      'canRead': saved,
      'canMove': saved,
    });
  }

  Future<void> start() async {
    rig = GateRig()..server.signIn(refOf('a'), characterId: main);
    rig.server.routes['/auth/esi/character-access'] = details;
    rig.server.routes['/auth/esi/character-skills'] = (_) =>
        json({'skillCount': 3, 'totalSp': 600});
    rig.server.routes['/auth/esi/character-remove'] = (_) {
      saved = false;
      revision = '3';
      return json({'status': 'removed'});
    };
    container = ProviderContainer.test(
      overrides: [
        ...webTabOverrides(rig.platform, rig.timers),
        signInChannelProvider.overrideWithValue(rig.channel),
        characterClockProvider.overrideWithValue(() => clock),
      ],
    );
    await container.read(accountProvider.notifier).checkViewer();
    signIn = container.read(signInProvider.notifier);
    await signIn.check();
    access = container.read(characterAccessProvider.notifier);
    await access.open(alt);
  }

  setUp(() async {
    clock = DateTime.utc(2026, 12, 12);
    revision = '2';
    saved = true;
    denied = false;
    await start();
  });
  Future<void> allow() => access.allowWeb(rig.opener.open());
  Future<void> finish(http.Response outcome) async {
    rig.attempts.answerWith(outcome);
    await signIn.check();
  }

  List<http.Request> calls(String action) =>
      rig.server.to('/auth/esi/character-$action');
  test('Authority changes before dispatch admission', () async {
    rig.server.routes['/auth/esi/character-skills'] = (_) =>
        json({'status': 'staleTarget'}, 403);
    saved = false;
    revision = '4';
    await access.readSkills();
    expect(getState().details!.canRead, false);
    expect(getState().last, null);
    expect(jsonDecode(calls('skills').single.body), {
      'characterId': alt,
      'revision': '2',
    });
    expect(rig.server.to('/auth/esi/skills'), isEmpty);
  });
  test('Pending removal immediately hides the previous read', () async {
    await access.readSkills();
    expect(getState().last?.stats.totalSp, 600);
    final entered = Completer<void>();
    final release = Completer<void>();
    final remove = rig.server.routes['/auth/esi/character-remove']!;
    rig.server.routes['/auth/esi/character-remove'] = (request) async {
      entered.complete();
      await release.future;
      return remove(request);
    };
    final result = access.remove();
    await entered.future;
    try {
      expect(getState().last, isNull);
    } finally {
      release.complete();
      await result;
    }
    expect(getState().details?.canRead, false);
  });
  test('Removal overtakes an admitted read', () async {
    final entered = Completer<void>();
    final held = Completer<http.Response>();
    rig.server.routes['/auth/esi/character-skills'] = (_) {
      entered.complete();
      return held.future;
    };
    final read = access.readSkills();
    await entered.future;
    await access.remove();
    held.complete(json({'skillCount': 4, 'totalSp': 700}));
    await read;
    expect(getState().last, isNull);
    expect(getState().details?.canRead, false);
    expect(getState().result, AccessResult.removed);
    expect(calls('remove'), hasLength(1));
  });
  for (final action in ['access', 'skills', 'remove', 'allow']) {
    test('A different session replaces the actor: $action', () async {
      final entered = Completer<void>();
      final held = Completer<void>();
      final path = '/auth/esi/character-$action';
      final original = rig.server.routes[path]!;
      rig.server.routes[path] = (req) async {
        entered.complete();
        await held.future;
        return original(req);
      };
      final pending = switch (action) {
        'access' => access.refresh(),
        'skills' => access.readSkills(),
        'remove' => access.remove(),
        _ => allow(),
      };
      await entered.future;
      rig.server.signIn(refOf('b'), characterId: main);
      await container.read(accountProvider.notifier).checkViewer();
      held.complete();
      await pending;
      expect(getState().character, isNull);
      expect(getState().last, isNull);
      expect(calls(action).length, action == 'access' ? 2 : 1);
      expect(rig.opener.log, isNot(contains('navigate')));
    });
  }
  test('A temporary failure after a successful read', () async {
    await access.readSkills();
    final first = getState().last!;
    expect(first.stats, (count: 3, totalSp: 600));
    expect(first.at, clock);
    clock = clock.add(const Duration(hours: 2));
    rig.server.routes['/auth/esi/character-skills'] = (_) =>
        json({'status': 'busy'}, 429);
    await access.readSkills();
    await access.readSkills();
    expect(getState().last, first);
    final until = clock.add(const Duration(minutes: 7));
    rig.server.routes['/auth/esi/character-skills'] = (_) => json({
      'status': 'refused',
      'reason': 'stateRecovering',
      'retryAt': until.millisecondsSinceEpoch,
    }, 503);
    await access.readSkills();
    expect(getState().last, first);
    expect(getState().retryAt, until);
    await access.readSkills();
    expect(calls('skills'), hasLength(4));
    clock = until;
    rig.server.routes['/auth/esi/character-skills'] = (_) =>
        json({'skillCount': 5, 'totalSp': 1200});
    await access.readSkills();
    expect(getState().last!.at, until);
    expect(getState().last!.stats.totalSp, 1200);
  });
  test('No success in the current context', () async {
    await access.readSkills();
    expect(getState().last, isNotNull);
    await access.open(main);
    expect(getState().last, isNull);
    await start();
    rig.server.routes['/auth/esi/character-skills'] = (_) => json({}, 503);
    await access.readSkills();
    expect(getState().last, isNull);
  });
  test('Access ends while a read is outstanding', () async {
    await access.readSkills();
    final entered = Completer<void>();
    final held = Completer<http.Response>();
    rig.server.routes['/auth/esi/character-skills'] = (_) {
      entered.complete();
      return held.future;
    };
    final read = access.readSkills();
    await entered.future;
    denied = true;
    await access.refresh();
    held.complete(json({'skillCount': 5, 'totalSp': 1200}));
    await read;
    expect(getState().last, isNull);
    expect(getState().details, isNull);
  });
  test("An alt's permission finishes in a second tab", () async {
    await allow();
    await access.open(main);
    await finish(settled('granted'));
    expect(getState().character, main);
    expect(getState().result, AccessResult.none);
    expect(container.read(accountProvider).connected!.pilot.characterId, main);
    expect(jsonDecode(calls('access').last.body), {'characterId': alt});
    expect(calls('skills'), isEmpty);
  });
  test(
    'Cancel then sign out adopts the replacement on the late permission reply',
    () async {
      saved = false;
      await access.refresh();
      await allow();
      access.dismissApproval();
      expect(container.read(signInProvider).attempt?.shown, false);
      await container.read(accountProvider.notifier).signOut();
      expect(rig.server.ended, [refOf('a')]);
      rig.server.signIn(refOf('b'), name: 'Next pilot', characterId: '701');
      await finish(settled('notGranted'));
      expect(
        container.read(accountProvider).connected?.pilot.name,
        'Next pilot',
      );
      expect(container.read(signInProvider).attempt, isNull);
      expect(container.read(signInProvider).notice, isNull);
      expect(getState().details, isNull);
      expect(getState().result, AccessResult.none);
    },
  );
  test('The tab stops waiting before approval', () async {
    saved = false;
    await access.refresh();
    await allow();
    access.dismissApproval();
    saved = true;
    revision = '3';
    await finish(settled('granted'));
    expect(getState().details!.canRead, true);
    expect(getState().result, AccessResult.none);
    expect(calls('allow'), hasLength(1));
    expect(calls('skills'), isEmpty);
  });
  test(
    "A completion may have changed another linked character's membership",
    () async {
      final before = container.read(membershipEpochProvider);
      await allow();
      denied = true;
      await finish(settled('ownershipChanged'));
      expect(container.read(membershipEpochProvider), greaterThan(before));
      expect(
        container.read(accountProvider).connected!.pilot.characterId,
        main,
      );
      expect(getState().details, isNull);
      expect(calls('allow'), hasLength(1));
    },
  );
  test('An uncertain permission outcome', () async {
    await allow();
    rig.server.routes['/auth/esi/character-access'] = (_) => json({}, 503);
    await finish(lost());
    expect(getState().result, AccessResult.unknown);
    expect(getState().details, isNull);
    rig.server.routes['/auth/esi/character-access'] = details;
    await access.refresh();
    expect(getState().result, AccessResult.reloaded);
    expect(getState().details!.revision, '2');
    expect(calls('allow'), hasLength(1));
  });
  test('A different character approved on EVE', () async {
    rig.server.routes['/auth/esi/character-mismatch'] = (_) =>
        json({'status': 'wrongCharacter', 'characterName': 'Known'});
    await allow();
    await finish(settled('wrongCharacter', name: 'Untrusted'));
    expect(getState().approvedName, 'Known');
    expect(getState().result, AccessResult.wrongCharacter);
    rig.server.routes['/auth/esi/character-mismatch'] = (_) =>
        json({'status': 'notAuthorized'}, 403);
    await allow();
    await finish(settled('wrongCharacter', name: 'Untrusted'));
    expect(getState().approvedName, isNull);
    expect(getState().result, AccessResult.wrongCharacter);
    expect(calls('mismatch'), hasLength(2));
  });

  for (final returning in [false, true]) {
    test(returning ? 'An approval fails after the computer gives control back' : 'A native server approval returns the wrong character or too little access', () async {
      final browser = Browser();
      var controls = returning;
      var releases = 0;
      var begins = 0;
      var submits = 0;
      final desktop = _ReturningComputer();
      final session = await characterLogin((request) async {
        final body = jsonDecode(request.body) as Map<String, Object?>;
        switch (request.url.pathSegments.last) {
          case 'character-access':
            return json({
              'characterId': alt,
              'characterName': 'Alt',
              'revision': controls ? '2' : '3',
              'blocked': false,
              'policy': 'optional',
              'permission': 'none',
              'generation': '2',
              'phase': controls ? 'deviceReserved' : 'serverReserved',
              'canAllow': !controls,
              'canRead': false,
              'canMove': false,
              'canRemove': false,
            });
          case 'character-move':
            if (body['action'] != 'release') return json({}, 403);
            controls = false;
            desktop.returned = true;
            releases++;
            return json({'status': 'released'});
          case 'native-return':
            return json({'nativeReturn': 1});
          case 'character-allow':
            begins++;
            return json({
              'attemptId': 'a' * 43,
              'delivery': 'desktop',
              'nativeReturn': 1,
              'authorizationUrl': 'https://login.eveonline.com/authorize',
            });
          case 'complete':
            submits++;
            return submits == 1
                ? json({'status': 'wrongCharacter', 'characterName': 'Known'})
                : json({'status': 'missingSkills'});
          default:
            return json({}, 503);
        }
      });
      container = ProviderContainer.test(
        overrides: [
          serverTargetProvider.overrideWithBuild(
            (_, _) => ConfiguredServer(Uri.parse(session.origin)),
          ),
          accountProvider.overrideWithBuild(
            (_, _) => AccountIdle(connected: session),
          ),
          desktopAccountProvider.overrideWith((_) async => desktop),
          desktopListenerProvider.overrideWithValue(browser),
          nativeLauncherProvider.overrideWithValue(browser.open),
        ],
      );
      access = container.read(characterAccessProvider.notifier);
      await access.open(alt);
      if (returning) await access.giveBack();
      await access.allowNative();
      await browser.answer(attempt: 'a' * 43);
      expect(getState().result, AccessResult.wrongCharacter);
      expect(getState().approvedName, 'Known');
      expect(getState().returned, returning);
      expect(browser.armed, isNull);
      await access.allowNative();
      await browser.answer(attempt: 'a' * 43);
      expect(getState().result, AccessResult.missingSkills);
      expect(getState().approvedName, isNull);
      expect(getState().returned, returning);
      expect(releases, returning ? 1 : 0);
      expect(begins, 2);
      expect(submits, 2);
    });
  }
}

final class _ReturningComputer implements CharacterDesktop {
  bool returned = false;
  @override
  Future<LocalReading> localReading(String origin, String character) async => (
    phase: returned ? LocalPhase.absent : LocalPhase.reserved,
    assignment: returned ? null : 2,
    revision: 0,
    generation: null,
    canRemove: false,
    needsApproval: false,
  );
  @override
  Future<AccountNotice> returnTo(HolderRemote remote) =>
      remote.release('a' * 43, '2');
  @override
  bool permitsServerGrant(String characterId) => true;
  @override
  Object? noSuchMethod(Invocation invocation) =>
      throw StateError('Unexpected desktop command: ${invocation.memberName}');
}
