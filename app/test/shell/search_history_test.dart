@TestOn('vm')
library;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kaname_app/access_control/logic/connected_access.dart';
import 'package:kaname_app/settings/data/theme_choice.dart';
import 'package:kaname_app/settings/settings_module.dart';
import 'package:kaname_app/shell/ui/shell_icon_button.dart';
import 'package:kaname_app/static_data/ui/quick_search_keys.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_browser_history.dart';
import '../support/fake_capabilities.dart';
import '../support/fake_theme_store.dart';
import '../support/manual_static_data.dart';
import '../support/pump_shell.dart';
import '../support/test_sessions.dart';

const _phone = Size(390, 800);
const _wide = Size(1280, 800);

final _licences = QuickSearchKeys.page('licences');
final _signIn = QuickSearchKeys.command('account.sign-in');

/// A phone-width shell in a browser, with the account and static data under
/// the test's control.
final class _Browser {
  _Browser(this.tester);

  final WidgetTester tester;
  late final FakeBrowserHistory history = FakeBrowserHistory(tester);
  final FakeThemePreferenceStore store = FakeThemePreferenceStore();
  late ShellHarness harness;

  Future<void> pump({String location = settingsPath}) async {
    harness = await pumpShell(
      tester,
      size: _phone,
      location: location,
      store: store,
      browserHistory: history,
      extraOverrides: [
        manualStaticDataOverride(readyBundle()),
        ...testAccountOverrides,
        fakeCapabilitiesOverride,
      ],
    );
  }

  String get location =>
      harness.router.routeInformationProvider.value.uri.toString();

  TestAccount get account =>
      harness.container.read(testAccountProvider.notifier);

  /// Opens the search and types [query], letting the browser record the
  /// search's entry.
  Future<void> openAndType(String query) async {
    await tester.tap(find.byKey(QuickSearchKeys.openButton));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(QuickSearchKeys.field), query);
    await tester.pump();
  }

  /// Opens the search and types [query] in the frame that shows it, before
  /// the browser has recorded the search's entry.
  Future<void> openAndTypeBeforeRecording(String query) async {
    await tester.tap(find.byKey(QuickSearchKeys.openButton));
    // One frame: the field is built and the router reports the marked
    // entry; the bar's check that the browser recorded it has not run.
    await tester.pump();
    await tester.showKeyboard(find.byKey(QuickSearchKeys.field));
    tester.testTextInput.updateEditingValue(
      TextEditingValue(
        text: query,
        selection: TextSelection.collapsed(offset: query.length),
      ),
    );
    await tester.pump();
  }

  bool get searchOpen =>
      find.byKey(QuickSearchKeys.field).evaluate().isNotEmpty;

  bool get searchButtonFocused => tester
      .widget<ShellIconButton>(find.byKey(QuickSearchKeys.openButton))
      .focusNode!
      .hasPrimaryFocus;

  /// Whether focus is on the page: in the main column, not the top bar.
  bool get focusOnPage {
    final focus = FocusManager.instance.primaryFocus;
    if (focus == null) return false;
    return [
      focus,
      ...focus.ancestors,
    ].any((node) => node.debugLabel == 'main column');
  }
}

void main() {
  testWidgets('a page choice replaces the search entry; Back returns to the '
      'page under the search and Forward to the chosen page', (tester) async {
    final browser = _Browser(tester);
    await browser.pump();
    await browser.openAndType('licen');
    expect(browser.history.entries, [settingsPath, '$settingsPath?search']);

    await tester.tap(find.byKey(_licences));
    await tester.pumpAndSettle();

    expect(browser.history.entries, [settingsPath, licencesPath]);
    expect(browser.location, licencesPath);
    expect(browser.searchOpen, isFalse);
    expect(browser.focusOnPage, isTrue);

    await browser.history.pressBack();
    await tester.pumpAndSettle();
    expect(browser.location, settingsPath);
    expect(browser.searchOpen, isFalse);

    await browser.history.pressForward();
    await tester.pumpAndSettle();
    expect(browser.location, licencesPath);
    expect(browser.searchOpen, isFalse);
  });

  testWidgets('a choice made before the browser records the search entry '
      'waits for it, then replaces it', (tester) async {
    final browser = _Browser(tester);
    await browser.pump();
    await browser.openAndTypeBeforeRecording('licen');
    await tester.tap(find.byKey(_licences));
    await tester.pump();
    expect(browser.location, '$settingsPath?search', reason: 'still waiting');

    await tester.pumpAndSettle();

    expect(browser.history.entries, [settingsPath, licencesPath]);
    expect(browser.location, licencesPath);
    expect(browser.searchOpen, isFalse);
    await browser.history.pressBack();
    await tester.pumpAndSettle();
    expect(browser.location, settingsPath);
  });

  testWidgets('Escape before the entry is recorded cancels the choice', (
    tester,
  ) async {
    final browser = _Browser(tester);
    await browser.pump();
    await browser.openAndTypeBeforeRecording('licen');
    await tester.tap(find.byKey(_licences));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    expect(browser.location, settingsPath);
    expect(browser.history.current, settingsPath);
    expect(browser.history.entries, isNot(contains(licencesPath)));
    expect(browser.searchOpen, isFalse);
    expect(browser.searchButtonFocused, isTrue);
  });

  testWidgets('a browser Back before the entry is recorded cancels the '
      'choice', (tester) async {
    final browser = _Browser(tester);
    await browser.pump();
    await browser.openAndTypeBeforeRecording('licen');
    await tester.tap(find.byKey(_licences));
    await browser.history.pressBack();
    await tester.pumpAndSettle();

    expect(browser.location, settingsPath);
    expect(browser.history.entries, isNot(contains(licencesPath)));
    expect(browser.searchOpen, isFalse);
  });

  testWidgets('widening the window before the entry is recorded cancels the '
      'choice', (tester) async {
    final browser = _Browser(tester);
    await browser.pump();
    await browser.openAndTypeBeforeRecording('licen');
    await tester.tap(find.byKey(_licences));
    setWindowSize(tester, _wide);
    // The resize's frame, before the browser's recording is checked.
    await tester.pump();
    await tester.pumpAndSettle();

    expect(browser.location, settingsPath);
    expect(browser.history.entries, isNot(contains(licencesPath)));
  });

  testWidgets('an app navigation before the entry is recorded cancels the '
      'choice', (tester) async {
    final browser = _Browser(tester);
    await browser.pump(location: '/settings#server');
    await browser.openAndTypeBeforeRecording('licen');
    await tester.tap(find.byKey(_licences));
    browser.harness.router.go('/settings/keyboard');
    await tester.pumpAndSettle();

    expect(browser.location, '/settings/keyboard');
    expect(browser.history.entries, isNot(contains(licencesPath)));
  });

  testWidgets('an app navigation away and back before the entry is recorded '
      'still cancels the choice', (tester) async {
    final browser = _Browser(tester);
    await browser.pump(location: '/settings#server');
    await browser.openAndTypeBeforeRecording('licen');
    await tester.tap(find.byKey(_licences));
    browser.harness.router.go('/settings/keyboard?search');
    browser.harness.router.go('/settings?search#server');
    await tester.pumpAndSettle();

    expect(browser.history.entries, isNot(contains(licencesPath)));
    expect(browser.location, isNot(licencesPath));
  });

  testWidgets('Capabilities change during a phone search navigation', (
    tester,
  ) async {
    final browser = _Browser(tester);
    await browser.pump();
    final grants = browser.harness.container.read(
      fakeCapabilitiesProvider.notifier,
    );
    grants.set({staticDataAdminPermission});
    await tester.pumpAndSettle();
    await browser.openAndTypeBeforeRecording('game data changes');
    final report = find.byKey(QuickSearchKeys.page('static-data-report'));
    expect(report, findsOneWidget);
    await tester.tap(report);
    grants.set(null);
    await tester.pumpAndSettle();
    expect(browser.location, '$settingsPath?search');
    expect(browser.searchOpen, isTrue);
    expect(report, findsNothing);
    expect(browser.history.entries, [settingsPath, '$settingsPath?search']);
  });

  testWidgets('a Sign in chosen before the entry is recorded is dropped when '
      'someone signs in first, and the search stays open', (tester) async {
    final session = await testSession();
    final browser = _Browser(tester);
    await browser.pump();
    await browser.openAndTypeBeforeRecording('sign');
    await tester.tap(find.byKey(_signIn));
    browser.account.use(session);
    await tester.pumpAndSettle();

    expect(browser.location, '$settingsPath?search');
    expect(browser.searchOpen, isTrue);
    expect(find.byKey(_signIn), findsNothing);
    expect(find.byKey(QuickSearchKeys.command('account.sign-out')), findsOne);
  });

  testWidgets('Sign in is a page choice: it replaces the search entry with '
      'the account section', (tester) async {
    final browser = _Browser(tester);
    await browser.pump();
    browser.harness.router.go(licencesPath);
    await tester.pumpAndSettle();
    await browser.openAndType('sign');
    await tester.tap(find.byKey(_signIn));
    await tester.pumpAndSettle();

    expect(browser.history.entries, [
      settingsPath,
      licencesPath,
      '/settings/this-computer',
    ]);
    expect(browser.searchOpen, isFalse);
    await browser.history.pressBack();
    await tester.pumpAndSettle();
    expect(browser.location, licencesPath);
    expect(browser.searchOpen, isFalse);
  });

  testWidgets('choosing the page already shown closes the search, adds no '
      'entry and moves focus to the page', (tester) async {
    final browser = _Browser(tester);
    await browser.pump();
    browser.harness.router.go(licencesPath);
    await tester.pumpAndSettle();
    await browser.openAndType('licen');
    await tester.tap(find.byKey(_licences));
    await tester.pumpAndSettle();

    expect(browser.searchOpen, isFalse);
    expect(browser.location, licencesPath);
    expect(browser.history.current, licencesPath);
    expect(browser.history.entries, [
      settingsPath,
      licencesPath,
      '$licencesPath?search',
    ]);
    expect(browser.focusOnPage, isTrue);
    expect(browser.searchButtonFocused, isFalse);
  });

  testWidgets('Sign in over the account section closes the search and adds '
      'no entry', (tester) async {
    final browser = _Browser(tester);
    await browser.pump(location: '/settings#account');
    await browser.openAndType('sign');
    await tester.tap(find.byKey(_signIn));
    await tester.pumpAndSettle();

    expect(browser.searchOpen, isFalse);
    expect(browser.location, '/settings/this-computer');
    expect(browser.history.current, '/settings/this-computer');
    // As after Escape: the original entry is current, and the search's own
    // entry, stepped back off, is the only one after it. No entry was added
    // for the section, so Back leaves the page instead of reopening the
    // search.
    expect(browser.history.entries, [
      '/settings/this-computer',
      '/settings/this-computer?search',
    ]);
    expect(browser.history.currentTagged, isFalse);
  });

  testWidgets('a theme command runs at once and closes the search like '
      'Escape, leaving history as it was', (tester) async {
    final browser = _Browser(tester);
    await browser.pump();
    browser.harness.router.go(licencesPath);
    await tester.pumpAndSettle();
    await browser.openAndTypeBeforeRecording('dark');
    await tester.tap(find.byKey(QuickSearchKeys.command('theme.dark')));
    await tester.pump();
    expect(browser.store.saved, [ThemeChoice.dark], reason: 'not deferred');

    await tester.pumpAndSettle();
    expect(browser.searchOpen, isFalse);
    expect(browser.location, licencesPath);
    expect(browser.history.current, licencesPath);
    expect(browser.searchButtonFocused, isTrue);

    await browser.history.pressBack();
    await tester.pumpAndSettle();
    expect(browser.location, settingsPath);
  });

  testWidgets('a session change while the search is open swaps Sign in for '
      'Sign out and leaves history alone', (tester) async {
    final session = await testSession();
    final browser = _Browser(tester);
    await browser.pump();
    await browser.openAndType('sign');
    final before = browser.history.entries;

    browser.account.use(session);
    await tester.pumpAndSettle();

    expect(find.byKey(_signIn), findsNothing);
    expect(find.byKey(QuickSearchKeys.command('account.sign-out')), findsOne);
    expect(browser.history.entries, before);
    expect(browser.searchOpen, isTrue);
  });
}
