import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:kaname_app/access_control/logic/access_visibility.dart';
import 'package:kaname_app/access_control/logic/connected_access.dart';
import 'package:kaname_app/server/data/server_address.dart';
import 'package:kaname_app/settings/data/theme_choice.dart';
import 'package:kaname_app/settings/settings_module.dart';
import 'package:kaname_app/settings/ui/settings_screen.dart';
import 'package:kaname_app/shell/ui/shell_keys.dart';
import 'package:kaname_app/static_data/ui/quick_search_keys.dart';
import 'package:kaname_client/kaname_client.dart';
import 'package:material_ui/material_ui.dart';

import '../server/fake_server_health.dart';
import '../support/fake_theme_store.dart';
import '../support/install_admin_harness.dart';
import '../support/manual_static_data.dart';
import '../support/pump_shell.dart';
import '../support/test_sessions.dart';

const _wide = Size(1440, 900);
const _phone = Size(390, 800);

final _server = ConfiguredServer(Uri.parse('https://kaname.test/'));

AccessReady _ready({
  required bool managesGroups,
  List<String> grants = const [],
}) => AccessReady(
  AccessSummary(
    status: AccessStatus.ok,
    accountId: '4',
    capabilityIds: grants,
    managesGroups: managesGroups,
    ordinaryCapabilities: const [],
  ),
);

Override _access(ConnectedAccessState state) =>
    connectedAccessProvider.overrideWithBuild((ref, _) => state);

Future<ShellHarness> _pump(
  WidgetTester tester, {
  Size size = _wide,
  String location = settingsPath,
  ServerTarget target = const NoServer(),
  FakeThemePreferenceStore? store,
  FakeServerHealth? health,
  List<Override> overrides = const [],
}) => pumpShell(
  tester,
  health: health,
  size: size,
  location: location,
  target: target,
  store: store,
  extraOverrides: [
    manualStaticDataOverride(readyBundle()),
    ...testAccountOverrides,
    ...overrides,
  ],
);

Future<void> _type(WidgetTester tester, String text) async {
  await tester.tap(find.byKey(QuickSearchKeys.field));
  await tester.pump();
  await tester.enterText(find.byKey(QuickSearchKeys.field), text);
  await tester.pump(const Duration(milliseconds: 150));
  await tester.pumpAndSettle();
}

Finder _inPanel(Finder finder) =>
    find.descendant(of: find.byKey(QuickSearchKeys.panel), matching: finder);

bool _fieldHasFocus(WidgetTester tester) => tester
    .widget<EditableText>(
      find.descendant(
        of: find.byKey(QuickSearchKeys.field),
        matching: find.byType(EditableText),
      ),
    )
    .focusNode
    .hasPrimaryFocus;

Future<void> _ctrlK(WidgetTester tester) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pumpAndSettle();
}

/// Moves focus with Tab onto a control of the Settings page.
Future<void> _focusSettingsControl(WidgetTester tester) async {
  final page = tester.element(find.byType(SettingsScreen));
  bool onPage() {
    final context = FocusManager.instance.primaryFocus?.context;
    if (context == null) return false;
    var found = false;
    context.visitAncestorElements((element) {
      found = identical(element, page);
      return !found;
    });
    return found;
  }

  for (var presses = 0; !onPage(); presses++) {
    if (presses == 60) fail('Tab never reached a Settings control');
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
  }
}

Uri _uri(ShellHarness harness) =>
    harness.router.routeInformationProvider.value.uri;

void main() {
  testWidgets('licen lists Licences under Settings and opens it', (
    tester,
  ) async {
    final harness = await _pump(tester);
    await _type(tester, 'licen');

    final row = find.byKey(QuickSearchKeys.page('licences'));
    expect(_inPanel(row), findsOne);
    expect(find.descendant(of: row, matching: find.text('Licences')), findsOne);
    expect(find.descendant(of: row, matching: find.text('Settings')), findsOne);

    await tester.tap(row);
    await tester.pumpAndSettle();

    expect(_uri(harness).path, licencesPath);
    expect(find.byKey(QuickSearchKeys.panel), findsNothing);
    expect(
      tester
          .widget<TextField>(find.byKey(QuickSearchKeys.field))
          .controller!
          .text,
      isEmpty,
    );
  });

  testWidgets('the arrows and Enter open a highlighted page', (tester) async {
    final harness = await _pump(tester);
    await _type(tester, 'licen');
    expect(_inPanel(find.byKey(QuickSearchKeys.page('licences'))), findsOne);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();

    expect(_uri(harness).path, licencesPath);
    expect(find.byKey(QuickSearchKeys.panel), findsNothing);
  });

  testWidgets('the arrows and Enter run a highlighted command', (tester) async {
    final store = FakeThemePreferenceStore();
    final harness = await _pump(tester, store: store);
    final before = _uri(harness);
    await _type(tester, 'dark');
    expect(
      _inPanel(find.byKey(QuickSearchKeys.command('theme.dark'))),
      findsOne,
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();

    expect(store.saved, [ThemeChoice.dark]);
    expect(find.byKey(QuickSearchKeys.panel), findsNothing);
    expect(_uri(harness), before);
  });

  testWidgets('the on-screen Search key runs a highlighted command', (
    tester,
  ) async {
    final store = FakeThemePreferenceStore();
    await _pump(tester, store: store);
    await _type(tester, 'dark');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();

    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    expect(store.saved, [ThemeChoice.dark]);
    expect(find.byKey(QuickSearchKeys.panel), findsNothing);
  });

  testWidgets('uncertain or ordinary access offers no Corp or Admin result', (
    tester,
  ) async {
    await _pump(tester);
    for (final query in ['access', 'management']) {
      await _type(tester, query);
      expect(
        find.byKey(QuickSearchKeys.page('access-management')),
        findsNothing,
      );
    }
  });

  testWidgets('access management is not listed for confirmed access that '
      'manages no groups', (tester) async {
    await _pump(tester, overrides: [_access(_ready(managesGroups: false))]);
    for (final query in ['access', 'management']) {
      await _type(tester, query);
      expect(
        find.byKey(QuickSearchKeys.page('access-management')),
        findsNothing,
      );
    }
  });

  for (final (label, grants) in [
    ('without access', const <String>[]),
    (
      'with static-data administration',
      [staticDataAdminPermission, accessAdminPermission],
    ),
  ]) {
    testWidgets('Moved pages keep their search wording $label', (tester) async {
      await _pump(
        tester,
        overrides: [_access(_ready(managesGroups: false, grants: grants))],
      );
      await _type(tester, 'game data changes');
      final report = find.byKey(QuickSearchKeys.page('static-data-report'));
      expect(report, grants.isEmpty ? findsNothing : findsOneWidget);
      await _type(tester, 'server');
      final connection = find.byKey(QuickSearchKeys.page('server-connection'));
      final install = find.byKey(QuickSearchKeys.page('install-health'));
      expect(connection, findsOneWidget);
      if (grants.isEmpty) {
        expect(install, findsNothing);
      } else {
        expect(install, findsOneWidget);
        expect(
          tester.getTopLeft(connection).dy,
          lessThan(tester.getTopLeft(install).dy),
        );
      }
    });
  }

  testWidgets(
    'Enter on a highlighted Sign out cannot sign out a replacement viewer',
    (tester) async {
      final earlier = await testSession();
      final replacement = await testSession(token: 'b' * 43);
      final harness = await _pump(tester);
      final viewer = harness.container.read(testAccountProvider.notifier);
      viewer.use(earlier);
      await tester.pumpAndSettle();
      await _type(tester, 'sign out');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      viewer.use(replacement);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(
        harness.container.read(testAccountProvider).session,
        same(replacement),
      );
      expect(harness.container.read(testAccountProvider).signOuts, 0);
      expect(find.byKey(QuickSearchKeys.panel), findsOneWidget);
    },
  );

  testWidgets(
    'a delegated search opens one Corp result for every former alias',
    (tester) async {
      final harness = await _pump(
        tester,
        overrides: [_access(_ready(managesGroups: true))],
      );
      final row = find.byKey(QuickSearchKeys.page('access-management'));
      for (final query in [
        'Corp',
        'Groups and access',
        'access',
        'management',
        'access management',
      ]) {
        await _type(tester, query);
        expect(_inPanel(row), findsOne, reason: 'query: $query');
      }
      expect(find.byKey(QuickSearchKeys.page('install-health')), findsNothing);
      expect(find.byKey(ShellKeys.rail('admin')), findsNothing);
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(_uri(harness).path, corpPath);
    },
  );

  testWidgets(
    'an admin finds one Corp destination and no matching people or groups',
    (t) async {
      await withInstallAdmin(
        t,
        location: settingsPath,
        run: (f) async {
          await t.pumpAndSettle();
          for (final query in [
            'Corp',
            'Groups and access',
            'access management',
          ]) {
            await _type(t, query);
            expect(_inPanel(find.text('Groups and access')), findsOneWidget);
            expect(_inPanel(find.text('Corp')), findsOneWidget);
            expect(_inPanel(find.text('Data team')), findsNothing);
            expect(f.count('groupIndex'), 0);
            expect(f.count('groupSearch'), 0);
          }
        },
      );
    },
  );
  testWidgets(
    'revocation cancels the highlighted Corp choice before activation',
    (t) async {
      await withInstallAdmin(
        t,
        location: settingsPath,
        grants: [],
        run: (f) async {
          await t.pumpAndSettle();
          await _type(t, 'access');
          expect(_inPanel(find.text('Groups and access')), findsOneWidget);
          await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
          await t.pumpAndSettle();
          final waiting = Completer<void>();
          f.summary = () async {
            await waiting.future;
            return f.accessAnswer(manages: false);
          };
          final check = f.shell.container
              .read(connectedAccessProvider.notifier)
              .refresh();
          await t.pumpAndSettle();
          expect(find.byKey(ShellKeys.rail('corp')), findsOneWidget);
          expect(_inPanel(find.text('Groups and access')), findsNothing);
          await t.sendKeyEvent(LogicalKeyboardKey.enter);
          expect(_uri(f.shell).path, settingsPath);
          waiting.complete();
          await check;
          await t.pumpAndSettle();
          expect(_uri(f.shell).path, settingsPath);
          expect(_inPanel(find.text('Groups and access')), findsNothing);
          expect(f.count('groupIndex'), 0);
        },
      );
    },
  );
  testWidgets('no page or command match shows only game data', (tester) async {
    await _pump(tester);
    await _type(tester, 'jita');

    expect(find.byKey(QuickSearchKeys.result(0)), findsOne);
    expect(find.byKey(QuickSearchKeys.pages), findsNothing);
    expect(find.byKey(QuickSearchKeys.commands), findsNothing);
    expect(_inPanel(find.text('Game data')), findsNothing);
  });

  testWidgets('Use dark theme switches, saves and closes the search', (
    tester,
  ) async {
    final store = FakeThemePreferenceStore();
    await _pump(tester, store: store, size: _phone);
    await tester.tap(find.byKey(QuickSearchKeys.openButton));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(QuickSearchKeys.field), 'dark');
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(QuickSearchKeys.command('theme.dark')));
    await tester.pumpAndSettle();

    expect(store.saved, [ThemeChoice.dark]);
    expect(
      Theme.of(tester.element(find.byType(SettingsScreen))).brightness,
      Brightness.dark,
    );
    expect(find.byKey(QuickSearchKeys.field), findsNothing);
  });

  testWidgets('a theme command whose save fails says the choice was not '
      'saved', (tester) async {
    final store = FakeThemePreferenceStore(failSaves: true);
    await _pump(tester, store: store);
    await _type(tester, 'dark');

    await tester.tap(find.byKey(QuickSearchKeys.command('theme.dark')));
    await tester.pumpAndSettle();

    expect(store.saved, isEmpty);
    expect(
      Theme.of(tester.element(find.byType(SettingsScreen))).brightness,
      Brightness.dark,
    );
    expect(find.text('Your theme choice was not saved.'), findsOne);
  });

  testWidgets('signed out lists Sign in, which opens the account section', (
    tester,
  ) async {
    final harness = await _pump(tester);
    await _type(tester, 'sign');

    expect(
      find.byKey(QuickSearchKeys.command('account.sign-out')),
      findsNothing,
    );
    await tester.tap(find.byKey(QuickSearchKeys.command('account.sign-in')));
    await tester.pumpAndSettle();

    expect(_uri(harness).path, '/settings/this-computer');
    expect(_uri(harness).fragment, isEmpty);
    expect(find.byKey(QuickSearchKeys.panel), findsNothing);
  });

  testWidgets('signed in lists Sign out, which signs out', (tester) async {
    final session = await testSession();
    final harness = await _pump(tester);
    harness.container.read(testAccountProvider.notifier).use(session);
    await tester.pumpAndSettle();
    await _type(tester, 'sign');

    expect(
      find.byKey(QuickSearchKeys.command('account.sign-in')),
      findsNothing,
    );
    await tester.tap(find.byKey(QuickSearchKeys.command('account.sign-out')));
    await tester.pumpAndSettle();

    expect(harness.container.read(testAccountProvider).signOuts, 1);
  });

  testWidgets('Enter on a highlighted Sign in does nothing once someone has '
      'signed in, even before the list is rebuilt', (tester) async {
    final session = await testSession();
    final harness = await _pump(tester);
    await _type(tester, 'sign');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();

    // Signed in, and Enter before any frame rebuilds the list.
    harness.container.read(testAccountProvider.notifier).use(session);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();

    expect(_uri(harness).fragment, isEmpty);
    expect(_uri(harness).path, settingsPath);
    expect(harness.container.read(testAccountProvider).signOuts, 0);
  });

  testWidgets('a tap on Sign in does nothing once someone has signed in, '
      'even before the list is rebuilt', (tester) async {
    final session = await testSession();
    final harness = await _pump(tester);
    await _type(tester, 'sign');

    // Signed in, and the tap lands before any frame rebuilds the list.
    harness.container.read(testAccountProvider.notifier).use(session);
    await tester.tap(find.byKey(QuickSearchKeys.command('account.sign-in')));
    await tester.pumpAndSettle();

    expect(_uri(harness).fragment, isEmpty);
    expect(_uri(harness).path, settingsPath);
  });

  testWidgets('Check the server again is hidden with no or an invalid '
      'address', (tester) async {
    await _pump(tester);
    await _type(tester, 'check');
    expect(find.byKey(QuickSearchKeys.command('server.check')), findsNothing);
  });

  testWidgets('Check the server again is hidden with an invalid address', (
    tester,
  ) async {
    await _pump(tester, target: const InvalidServer('not a url'));
    await _type(tester, 'check');
    expect(find.byKey(QuickSearchKeys.command('server.check')), findsNothing);
  });

  testWidgets('Check the server again is listed with a server address, and '
      'choosing it starts a check', (tester) async {
    final health = FakeServerHealth();
    final harness = await _pump(tester, target: _server, health: health);
    // The first check ends, so no timeout timer stays pending.
    health.fail('down');
    await tester.pumpAndSettle();
    await _type(tester, 'check');
    final command = _inPanel(
      find.byKey(QuickSearchKeys.command('server.check')),
    );
    expect(command, findsOne);
    final before = _uri(harness);
    expect(health.calls, 1);

    await tester.tap(command);
    await tester.pump();

    expect(health.calls, 2, reason: 'choosing it starts a new check');
    health.fail('down');
    await tester.pumpAndSettle();
    expect(find.byKey(QuickSearchKeys.panel), findsNothing);
    expect(_uri(harness), before, reason: 'no navigation');
  });

  testWidgets('Sign out is not listed while the account is busy', (
    tester,
  ) async {
    final session = await testSession();
    final harness = await _pump(tester);
    harness.container.read(testAccountProvider.notifier)
      ..use(session)
      ..setBusy(true);
    await tester.pumpAndSettle();
    await _type(tester, 'sign');

    expect(
      find.byKey(QuickSearchKeys.command('account.sign-out')),
      findsNothing,
    );
  });

  testWidgets('Ctrl K focuses the inline field above 760px', (tester) async {
    await _pump(tester);
    await _focusSettingsControl(tester);
    expect(_fieldHasFocus(tester), isFalse);

    await _ctrlK(tester);

    expect(_fieldHasFocus(tester), isTrue);
  });

  testWidgets('Ctrl K focuses the inline field after a click away left no '
      'control focused', (tester) async {
    await _pump(tester);
    await tester.tap(find.byKey(QuickSearchKeys.field));
    await tester.pumpAndSettle();
    expect(_fieldHasFocus(tester), isTrue);
    // What the field does on a click outside it: focus goes back to the
    // enclosing scope.
    FocusManager.instance.primaryFocus!.unfocus();
    await tester.pumpAndSettle();
    expect(FocusManager.instance.primaryFocus, isA<FocusScopeNode>());

    await _ctrlK(tester);

    expect(_fieldHasFocus(tester), isTrue);
  });

  testWidgets('Ctrl K opens the full-width search at 760px and below', (
    tester,
  ) async {
    await _pump(tester, size: const Size(760, 800));
    expect(find.byKey(QuickSearchKeys.field), findsNothing);

    await _ctrlK(tester);

    expect(find.byKey(QuickSearchKeys.closeButton), findsOne);
    expect(_fieldHasFocus(tester), isTrue);
  });

  testWidgets('Ctrl K opens the search on every platform but macOS', (
    tester,
  ) async {
    await _pump(tester, size: const Size(760, 800));

    await _ctrlK(tester);

    expect(find.byKey(QuickSearchKeys.closeButton), findsOne);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('Cmd K, not Ctrl K, opens the search on macOS', (tester) async {
    await _pump(tester, size: const Size(760, 800));

    await _ctrlK(tester);
    expect(find.byKey(QuickSearchKeys.closeButton), findsNothing);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await tester.pumpAndSettle();
    expect(find.byKey(QuickSearchKeys.closeButton), findsOne);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets('Ctrl K does nothing while a dialog is open', (tester) async {
    await _pump(tester);
    final inDialog = FocusNode(debugLabel: 'dialog button');
    addTearDown(inDialog.dispose);
    showDialog<void>(
      context: tester.element(find.byType(SettingsScreen)),
      builder: (_) => AlertDialog(
        content: TextButton(
          focusNode: inDialog,
          autofocus: true,
          onPressed: () {},
          child: const Text('OK'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(inDialog.hasPrimaryFocus, isTrue);

    await _ctrlK(tester);

    expect(inDialog.hasPrimaryFocus, isTrue);
    expect(_fieldHasFocus(tester), isFalse);
    expect(find.byType(AlertDialog), findsOne);
  });

  testWidgets('Ctrl K does nothing while the chip menu is open', (
    tester,
  ) async {
    final session = await testSession();
    final harness = await _pump(tester);
    harness.container.read(testAccountProvider.notifier).use(session);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ShellKeys.chip));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    final focused = FocusManager.instance.primaryFocus;

    await _ctrlK(tester);

    expect(find.byKey(ShellKeys.chipSignOut), findsOne);
    expect(FocusManager.instance.primaryFocus, same(focused));
    expect(_fieldHasFocus(tester), isFalse);
  });

  for (final (name, size) in [('desktop', _wide), ('phone', _phone)]) {
    testWidgets('Ctrl K pressed in the same frame as Enter opens the chip menu '
        'leaves the menu open and takes no focus ($name)', (tester) async {
      final session = await testSession();
      final harness = await _pump(tester, size: size);
      harness.container.read(testAccountProvider.notifier).use(session);
      await tester.pumpAndSettle();
      final chip = Focus.of(
        tester.element(
          find
              .descendant(
                of: find.byKey(ShellKeys.chip),
                matching: find.byType(Text),
              )
              .first,
        ),
      );
      expect(chip.debugLabel, 'character chip');
      chip.requestFocus();
      await tester.pumpAndSettle();

      // No frame between the two presses: the menu is open, but its first
      // item has not taken focus yet.
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();

      expect(find.byKey(ShellKeys.chipSignOut), findsOne);
      expect(
        FocusManager.instance.primaryFocus?.debugLabel,
        'chip menu first item',
      );
      expect(
        find.byKey(QuickSearchKeys.field).hitTestable(),
        size == _wide ? findsOne : findsNothing,
      );
      expect(find.byKey(QuickSearchKeys.closeButton), findsNothing);
    });
  }
}
