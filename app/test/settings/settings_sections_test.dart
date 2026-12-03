@TestOn('vm')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:kaname_app/server/data/server_address.dart';
import 'package:kaname_app/settings/settings_module.dart';
import 'package:kaname_app/settings/settings_sections.dart';
import 'package:kaname_app/settings/ui/settings_screen.dart';
import 'package:kaname_app/shell/ui/not_found_screen.dart';
import 'package:kaname_app/shell/ui/shell_keys.dart';
import 'package:kaname_app/static_data/ui/quick_search_keys.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_browser_history.dart';
import '../support/manual_static_data.dart';
import '../support/pump_shell.dart';
import '../support/test_sessions.dart';

/// Short enough that the server section starts below the fold.
const _short = Size(1280, 520);
const _phone = Size(390, 640);

/// An address that does not parse, so the server problem is listed.
const _invalid = InvalidServer('not a url');

Future<ShellHarness> _pump(
  WidgetTester tester, {
  String location = settingsPath,
  Size size = _short,
  FakeBrowserHistory? history,
}) => pumpShell(
  tester,
  size: size,
  location: location,
  target: _invalid,
  browserHistory: history,
  extraOverrides: [
    manualStaticDataOverride(readyBundle()),
    ...testAccountOverrides,
  ],
);

String _location(ShellHarness harness) =>
    harness.router.routeInformationProvider.value.uri.toString();

String? _focus() => FocusManager.instance.primaryFocus?.debugLabel;

/// The Settings page's scroll offset.
double _offset(WidgetTester tester) => tester
    .state<ScrollableState>(
      find
          .descendant(
            of: find.byType(SettingsScreen),
            matching: find.byType(Scrollable),
          )
          .first,
    )
    .position
    .pixels;

/// Whether [title]'s heading lies wholly inside the main column.
bool _inView(WidgetTester tester, String title) {
  final main = tester.getRect(find.byKey(ShellKeys.mainFocus));
  final heading = tester.getRect(
    find.descendant(
      of: find.byType(SettingsScreen),
      matching: find.text(title),
    ),
  );
  return heading.top >= main.top && heading.bottom <= main.bottom;
}

/// Scrolls Settings back to its top and moves focus off the section.
Future<void> _resetToTop(WidgetTester tester) async {
  tester
      .state<ScrollableState>(
        find
            .descendant(
              of: find.byType(SettingsScreen),
              matching: find.byType(Scrollable),
            )
            .first,
      )
      .position
      .jumpTo(0);
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
  expect(_offset(tester), 0);
}

Future<void> _chooseServerProblem(WidgetTester tester) async {
  await tester.tap(find.byKey(ShellKeys.problemCount));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(ShellKeys.problem('server.invalid-address')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a cold link to /settings#server keeps the address, scrolls '
      'and focuses the heading', (tester) async {
    final harness = await _pump(tester, location: serverSectionLocation);

    expect(_location(harness), serverSectionLocation);
    expect(_offset(tester), greaterThan(0));
    expect(_inView(tester, 'Server'), isTrue);
    expect(_focus(), 'settings section server');
  });

  testWidgets('choosing the same problem again scrolls and focuses the '
      'section again', (tester) async {
    final harness = await _pump(tester);
    await _chooseServerProblem(tester);
    expect(_location(harness), serverSectionLocation);
    expect(_inView(tester, 'Server'), isTrue);
    expect(_focus(), 'settings section server');

    await _resetToTop(tester);
    await _chooseServerProblem(tester);

    expect(_location(harness), serverSectionLocation);
    expect(_offset(tester), greaterThan(0));
    expect(_inView(tester, 'Server'), isTrue);
    expect(_focus(), 'settings section server');
  });

  testWidgets('an unknown fragment opens Settings at its top', (tester) async {
    final harness = await _pump(tester, location: '/settings#nothing');

    expect(find.byType(SettingsScreen), findsOne);
    expect(_offset(tester), 0);
    expect(_location(harness), '/settings#nothing');
    expect(tester.takeException(), isNull);
  });

  for (final target in ['/settings#nothing', settingsPath]) {
    testWidgets('leaving a section for $target returns Settings to its top', (
      tester,
    ) async {
      final harness = await _pump(tester, location: accountSectionLocation);
      expect(_offset(tester), greaterThan(0));

      harness.router.go(target);
      await tester.pumpAndSettle();

      expect(_location(harness), target);
      expect(_offset(tester), 0);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a fragment on a Settings child page is not answered for '
      'Settings', (tester) async {
    final harness = await _pump(tester, location: '$licencesPath#server');

    harness.router.go(serverSectionLocation);
    await tester.pumpAndSettle();

    expect(_location(harness), serverSectionLocation);
    expect(_inView(tester, 'Server'), isTrue);
    expect(_focus(), 'settings section server');
  });

  testWidgets('Back from /settings#server returns to the licences page', (
    tester,
  ) async {
    final history = FakeBrowserHistory(tester);
    final harness = await _pump(tester, history: history);
    harness.router.go(licencesPath);
    await tester.pumpAndSettle();
    await _chooseServerProblem(tester);
    expect(history.entries, [
      settingsPath,
      licencesPath,
      serverSectionLocation,
    ]);

    await history.pressBack();
    await tester.pumpAndSettle();

    expect(_location(harness), licencesPath);
    expect(find.byType(LicensePage), findsOne);
  });

  testWidgets('Back from the licences page to /settings#server shows the '
      'section again after the person scrolled away', (tester) async {
    final history = FakeBrowserHistory(tester);
    final harness = await _pump(
      tester,
      location: serverSectionLocation,
      history: history,
    );
    await _resetToTop(tester);
    harness.router.go(licencesPath);
    await tester.pumpAndSettle();

    await history.pressBack();
    await tester.pumpAndSettle();

    expect(_location(harness), serverSectionLocation);
    expect(_offset(tester), greaterThan(0));
    expect(_inView(tester, 'Server'), isTrue);
    expect(_focus(), 'settings section server');
  });

  for (final target in [settingsPath, '/settings#nothing']) {
    testWidgets('going from the licences page to $target opens Settings at '
        'its top after the person scrolled down', (tester) async {
      final harness = await _pump(tester, location: target);
      tester
          .state<ScrollableState>(
            find
                .descendant(
                  of: find.byType(SettingsScreen),
                  matching: find.byType(Scrollable),
                )
                .first,
          )
          .position
          .jumpTo(400);
      await tester.pumpAndSettle();
      expect(_offset(tester), greaterThan(0));
      harness.router.go(licencesPath);
      await tester.pumpAndSettle();

      harness.router.go(target);
      await tester.pumpAndSettle();

      expect(_location(harness), target);
      expect(_offset(tester), 0);
    });
  }

  testWidgets('Back to another area and Forward to /settings#server shows '
      'the section again after the person scrolled away', (tester) async {
    final history = FakeBrowserHistory(tester);
    final harness = await _pump(tester, location: '/nowhere', history: history);
    expect(find.byType(NotFoundScreen), findsOne);
    await _chooseServerProblem(tester);
    expect(_location(harness), serverSectionLocation);
    await _resetToTop(tester);

    await history.pressBack();
    await tester.pumpAndSettle();
    expect(find.byType(NotFoundScreen), findsOne);
    await history.pressForward();
    await tester.pumpAndSettle();

    expect(_location(harness), serverSectionLocation);
    expect(_offset(tester), greaterThan(0));
    expect(_inView(tester, 'Server'), isTrue);
    expect(_focus(), 'settings section server');
  });

  testWidgets('the server problem chosen with the phone search open over '
      '/settings#server leaves focus on the section heading', (tester) async {
    final harness = await _pump(
      tester,
      location: serverSectionLocation,
      size: _phone,
      history: FakeBrowserHistory(tester),
    );
    await tester.tap(find.byKey(QuickSearchKeys.openButton));
    await tester.pumpAndSettle();
    expect(find.byKey(QuickSearchKeys.closeButton), findsOne);

    await _chooseServerProblem(tester);

    expect(find.byKey(QuickSearchKeys.closeButton), findsNothing);
    expect(_location(harness), serverSectionLocation);
    expect(_inView(tester, 'Server'), isTrue);
    expect(_focus(), 'settings section server');
  });

  testWidgets('Back and Forward between sections show each section again', (
    tester,
  ) async {
    final history = FakeBrowserHistory(tester);
    final harness = await _pump(
      tester,
      location: serverSectionLocation,
      history: history,
    );
    harness.router.go(accountSectionLocation);
    await tester.pumpAndSettle();
    expect(_focus(), 'settings section account');

    await history.pressBack();
    await tester.pumpAndSettle();
    expect(_location(harness), serverSectionLocation);
    expect(_inView(tester, 'Server'), isTrue);
    expect(_focus(), 'settings section server');

    await history.pressForward();
    await tester.pumpAndSettle();
    expect(_location(harness), accountSectionLocation);
    expect(_focus(), 'settings section account');
  });

  testWidgets('the chip\'s Sign in on the licences page opens the account '
      'section with its heading focused', (tester) async {
    final harness = await _pump(tester, location: licencesPath);
    await tester.tap(find.byKey(ShellKeys.chip));
    await tester.pumpAndSettle();

    expect(_location(harness), accountSectionLocation);
    expect(_focus(), 'settings section account');
  });

  testWidgets('Sign in from the inline search over the account section '
      'focuses its heading again', (tester) async {
    final harness = await _pump(
      tester,
      location: accountSectionLocation,
      size: const Size(1280, 800),
    );
    await _resetToTop(tester);
    await tester.tap(find.byKey(QuickSearchKeys.field));
    await tester.pump();
    await tester.enterText(find.byKey(QuickSearchKeys.field), 'sign');
    await tester.pump();
    await tester.tap(find.byKey(QuickSearchKeys.command('account.sign-in')));
    await tester.pumpAndSettle();

    expect(_location(harness), accountSectionLocation);
    expect(_focus(), 'settings section account');
  });

  testWidgets('Sign in from the inline search on another page focuses the '
      'account heading', (tester) async {
    final harness = await _pump(
      tester,
      location: licencesPath,
      size: const Size(1280, 800),
    );
    await tester.tap(find.byKey(QuickSearchKeys.field));
    await tester.pump();
    await tester.enterText(find.byKey(QuickSearchKeys.field), 'sign');
    await tester.pump();
    await tester.tap(find.byKey(QuickSearchKeys.command('account.sign-in')));
    await tester.pumpAndSettle();

    expect(_location(harness), accountSectionLocation);
    expect(_focus(), 'settings section account');
  });

  testWidgets('Sign in from the search over the account section focuses its '
      'heading again and adds no entry', (tester) async {
    final history = FakeBrowserHistory(tester);
    final harness = await _pump(
      tester,
      location: accountSectionLocation,
      size: _phone,
      history: history,
    );
    await _resetToTop(tester);
    await tester.tap(find.byKey(QuickSearchKeys.openButton));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(QuickSearchKeys.field), 'sign');
    await tester.pump();
    await tester.tap(find.byKey(QuickSearchKeys.command('account.sign-in')));
    await tester.pumpAndSettle();

    expect(find.byKey(QuickSearchKeys.field), findsNothing);
    expect(_location(harness), accountSectionLocation);
    expect(history.current, accountSectionLocation);
    expect(_focus(), 'settings section account');
    expect(_offset(tester), greaterThan(0));
  });
}
