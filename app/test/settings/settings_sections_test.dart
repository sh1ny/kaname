@TestOn('vm')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:kaname_app/esi_sso/logic/account.dart';
import 'package:kaname_app/server/data/server_address.dart';
import 'package:kaname_app/settings/settings_sections.dart';
import 'package:kaname_app/shell/ui/shell_keys.dart';
import 'package:kaname_app/static_data/ui/quick_search_keys.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_browser_history.dart';
import '../support/pump_shell.dart';

String _location(ShellHarness harness) =>
    harness.router.routeInformationProvider.value.uri.toString();

String? _focus() => FocusManager.instance.primaryFocus?.debugLabel;

void main() {
  testWidgets(
    'a legacy server link preserves the query, focuses the new heading',
    (tester) async {
      final harness = await pumpShell(
        tester,
        location: '/settings?pane=one#server',
      );
      expect(_location(harness), '$serverSectionLocation?pane=one');
      expect(_focus(), 'settings section ');
      expect(find.text('Server connection'), findsWidgets);
    },
  );

  testWidgets(
    'choosing the same connection problem focuses its heading again',
    (tester) async {
      final harness = await pumpShell(
        tester,
        target: const InvalidServer('not a url'),
        size: const Size(1280, 600),
      );
      Future<void> choose() async {
        await tester.tap(find.byKey(ShellKeys.problemCount));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(ShellKeys.problem('server.invalid-address')),
        );
        await tester.pumpAndSettle();
      }

      await choose();
      expect(_location(harness), serverSectionLocation);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();
      await choose();
      expect(_location(harness), serverSectionLocation);
      expect(_focus(), 'settings section ');
    },
  );

  testWidgets('an unknown old fragment opens Appearance, not a second page', (
    tester,
  ) async {
    final harness = await pumpShell(tester, location: '/settings?x=1#nothing');
    expect(_location(harness), '$settingsPath?x=1');
    expect(find.text('How Kaname looks on this device.'), findsOne);
  });

  testWidgets(
    'A legacy game-data bookmark retains its heading and repeated query values',
    (tester) async {
      final harness = await pumpShell(
        tester,
        location: '/settings?pane=one&pane=two#game-data',
      );
      expect(
        _location(harness),
        '$serverSectionLocation?pane=one&pane=two#game-data',
      );
      expect(_focus(), 'settings section game-data');
    },
  );

  testWidgets(
    'Back and Forward restore game data and About on their own pages',
    (tester) async {
      final history = FakeBrowserHistory(tester);
      final harness = await pumpShell(
        tester,
        location: gameDataSectionLocation,
        browserHistory: history,
      );
      expect(_focus(), 'settings section game-data');
      harness.router.go(aboutPath);
      await tester.pumpAndSettle();
      expect(find.text('The packages and fonts Kaname uses'), findsOne);
      await history.pressBack();
      await tester.pumpAndSettle();
      expect(_location(harness), gameDataSectionLocation);
      expect(_focus(), 'settings section game-data');
      await history.pressForward();
      await tester.pumpAndSettle();
      expect(_location(harness), aboutPath);
      expect(find.text('The packages and fonts Kaname uses'), findsOne);
    },
  );

  testWidgets(
    'choosing the current Settings page on narrow search adds no history entry',
    (tester) async {
      final history = FakeBrowserHistory(tester);
      final harness = await pumpShell(
        tester,
        location: serverSectionLocation,
        size: const Size(390, 750),
        browserHistory: history,
      );
      await tester.tap(find.byKey(QuickSearchKeys.openButton));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(QuickSearchKeys.field),
        'Server connection',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(QuickSearchKeys.page('server-connection')));
      await tester.pumpAndSettle();
      expect(_location(harness), serverSectionLocation);
      expect(history.current, serverSectionLocation);
      expect(find.byKey(QuickSearchKeys.field), findsNothing);
      expect(_focus(), 'settings section ');
    },
  );

  testWidgets(
    'a standalone phone does not offer desktop registration or sign-in',
    (tester) async {
      await pumpShell(
        tester,
        location: '/settings#account',
        size: const Size(390, 750),
        extraOverrides: [
          desktopHolderSupportedProvider.overrideWithValue(false),
        ],
      );
      expect(find.text('This page is only in the desktop app'), findsWidgets);
      expect(find.byKey(ShellKeys.chip), findsNothing);
      expect(find.text('Standalone'), findsOne);
      expect(find.text('Native SSO client ID'), findsNothing);
      await tester.tap(find.byKey(QuickSearchKeys.openButton));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(QuickSearchKeys.field), 'sign in');
      await tester.pumpAndSettle();
      expect(
        find.byKey(QuickSearchKeys.command('account.sign-in')),
        findsNothing,
      );
    },
  );
}
