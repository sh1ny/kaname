import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kaname_app/esi_sso/data/account_types.dart';
import 'package:kaname_app/esi_sso/data/connected_account.dart';
import 'package:kaname_app/esi_sso/data/desktop_platform.dart';
import 'package:kaname_app/esi_sso/logic/account.dart';
import 'package:kaname_app/esi_sso/ui/account_page.dart';
import 'package:kaname_app/l10n/generated/app_localizations.dart';
import 'package:kaname_app/server/data/server_address.dart';
import 'package:kaname_app/server/logic/server_status.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

const _take = 'Try again';
const _return = 'Let your Kaname server read it';

void main() {
  testWidgets(
    'Settings offers a new Take after the original take did not go through',
    (tester) async {
      final desktop = _RecoveringDesktop(AccountNotice.takeNotAccepted);
      await http.runWithClient(() async {
        await _openSettings(tester, desktop);
        await tester.tap(find.text(_take));
        await tester.pumpAndSettle();
        expect(desktop.takes, 1);
        expect(find.textContaining("move didn't go through"), findsOneWidget);
        expect(_liveRegionHolds("didn't go through"), isTrue);
        await tester.tap(find.text('Close').last);
        await tester.pumpAndSettle();
        expect(find.text('Move reading to this computer'), findsOneWidget);
        expect(find.text(_return), findsNothing);
      }, _viewerClient);
    },
    skip: !hasDesktopHolder,
  );

  testWidgets('Settings explains that retry may not settle a pending take', (
    tester,
  ) async {
    final desktop = _RecoveringDesktop(AccountNotice.takeUnconfirmed);
    await http.runWithClient(() async {
      await _openSettings(tester, desktop);
      await tester.tap(find.text(_take));
      await tester.pumpAndSettle();
      expect(desktop.takes, 1);
      expect(_liveRegionHolds('no way to reset'), isTrue);
      await tester.tap(find.text('Close').last);
      await tester.pumpAndSettle();
      expect(
        find.textContaining("couldn't confirm the move to this computer"),
        findsOneWidget,
      );
      expect(find.text(_take), findsOneWidget);
      expect(find.text(_return), findsNothing);
    }, _viewerClient);
  }, skip: !hasDesktopHolder);

  testWidgets('Settings offers Return for a blocked saved reservation', (
    tester,
  ) async {
    final desktop = _RecoveringDesktop(AccountNotice.blocked, reserved: true);
    await http.runWithClient(() async {
      await _openSettings(tester, desktop);
      expect(find.text(_return), findsOneWidget);
    }, () => _viewerClient(holder: 'deviceReserved'));
  }, skip: !hasDesktopHolder);
}

/// Serves sign-in and viewer refreshes for a server-held pilot.
http.Client _viewerClient({String holder = 'serverHeld'}) {
  final pilot = {
    'characterId': '410',
    'characterName': 'Pilot',
    'memberId': '1',
    'admin': false,
    'holder': holder,
  };
  final client = MockClient((request) async {
    if (request.url.pathSegments case [..., 'memberRoster', 'page']) {
      return http.Response(
        '{"status":"ok","characters":[{"characterId":"410","name":"Pilot","blocked":false}]}',
        200,
      );
    }
    switch (request.url.pathSegments.last) {
      case 'character-access':
        final saved = holder == 'serverHeld';
        return http.Response(
          jsonEncode({
            'characterId': '410',
            'characterName': 'Pilot',
            'revision': '0',
            'generation': '1',
            'phase': holder,
            'policy': 'optional',
            'permission': saved ? 'saved' : 'none',
            'blocked': false,
            'canRemove': saved,
            'canRead': saved,
            'canMove': saved,
            'canAllow': saved,
          }),
          200,
        );
      case 'begin':
        return http.Response(
          jsonEncode({
            'attemptId': 'a' * 43,
            'nativeReturn': 1,
            'delivery': 'code',
            'authorizationUrl': 'https://login.eveonline.com/authorize',
          }),
          200,
        );
      case 'complete':
        return http.Response(jsonEncode({...pilot, 'session': 'b' * 43}), 200);
      case 'viewer':
        return http.Response(jsonEncode(pilot), 200);
      default:
        fail('unexpected request');
    }
  });
  addTearDown(client.close);
  return client;
}

/// Opens Settings and signs in, leaving the Take control visible.
Future<void> _openSettings(
  WidgetTester tester,
  _RecoveringDesktop desktop,
) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        serverTargetProvider.overrideWithBuild(
          (_, _) => ConfiguredServer(Uri.parse('https://kaname.test/api/')),
        ),
        desktopAccountProvider.overrideWith((_) async => desktop),
      ],
      child: MaterialApp(
        theme: EmberTheme.dark(),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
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
  await tester.pumpAndSettle();
  final scope = ProviderScope.containerOf(
    tester.element(find.byType(Scaffold)),
  );
  final account = scope.read(accountProvider.notifier);
  await account.complete(
    (await account.reserve(delivery: NativeDelivery.code)).$2!,
    code: '123456',
  );
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text('Details'));
  await tester.tap(find.text('Details'));
  await tester.pumpAndSettle();
}

bool _liveRegionHolds(String text) => find
    .ancestor(
      of: find.textContaining(text),
      matching: find.byWidgetPredicate(
        (widget) => widget is Semantics && widget.properties.liveRegion == true,
      ),
    )
    .evaluate()
    .isNotEmpty;

/// A desktop account whose take returns one fixed recovery notice.
final class _RecoveringDesktop implements CharacterDesktop {
  @override
  Future<LocalReading> localReading(String origin, String character) async => (
    phase: reserved
        ? LocalPhase.blocked
        : pilot == null
        ? LocalPhase.absent
        : LocalPhase.taking,
    assignment: 1,
    revision: 0,
    generation: null,
    canRemove: false,
    needsApproval: false,
  );
  @override
  Object? noSuchMethod(Invocation invocation) =>
      throw StateError('unexpected ${invocation.memberName}');
  _RecoveringDesktop(this._notice, {this.reserved = false});

  final AccountNotice _notice;
  final bool reserved;
  var takes = 0;

  /// The local take the user retries, left by an earlier attempt.
  AccountPilot? _pilot = const AccountPilot(
    characterId: '410',
    name: 'Pilot',
    holder: 'taking',
  );

  @override
  String? get clientId => 'fixture-native';

  @override
  AccountPilot? get pilot => reserved
      ? const AccountPilot(characterId: '410', name: 'Pilot', holder: 'blocked')
      : _pilot;

  @override
  bool permitsServerGrant(String characterId) => true;

  @override
  bool ownsReservationFor(String origin, String characterId) =>
      reserved && origin == 'https://kaname.test' && characterId == '410';

  @override
  Future<AccountNotice> take(HolderRemote remote) async {
    takes++;
    // A committed rollback removes the temporary row; a pending take keeps
    // it.
    if (_notice == AccountNotice.takeNotAccepted) _pilot = null;
    return _notice;
  }

  @override
  Future<AccountNotice> returnTo(HolderRemote remote) =>
      fail('Return must not run');

  @override
  DesktopRegistrationResult configure(String clientId) =>
      fail('unexpected configure');

  @override
  Future<AccountNotice> identify() => fail('unexpected identify');

  @override
  Future<AccountNotice> authorizeSkills({SavedTakeSource? source}) =>
      fail('unexpected authorize');

  @override
  Future<AccountNotice> disableSkills() => fail('unexpected disable');

  @override
  Future<SkillsRead> skills() => fail('unexpected skills read');

  @override
  void cancel() {}

  @override
  Future<void> close() async {}
}
