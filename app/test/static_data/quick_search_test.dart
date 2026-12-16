@TestOn('vm')
library;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:kaname_app/l10n/generated/app_localizations.dart';
import 'package:kaname_app/server/data/server_address.dart';
import 'package:kaname_app/settings/logic/theme_choice_notifier.dart';
import 'package:kaname_app/settings/settings_module.dart';
import 'package:kaname_app/shell/data/browser_history.dart';
import 'package:kaname_app/shell/logic/area_registry.dart';
import 'package:kaname_app/shell/logic/palette.dart';
import 'package:kaname_app/shell/ui/shell_icon_button.dart';
import 'package:kaname_app/shell/ui/shell_keys.dart';
import 'package:kaname_app/static_data/data/bundle_announcements.dart';
import 'package:kaname_app/static_data/data/bundle_store.dart';
import 'package:kaname_app/static_data/logic/quick_search.dart';
import 'package:kaname_app/static_data/logic/static_data_state.dart';
import 'package:kaname_app/static_data/ui/quick_search_keys.dart';
import 'package:kaname_app/static_data/ui/quick_search_panel.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:kaname_static_data_bundle/kaname_static_data_bundle.dart';
import 'package:material_ui/material_ui.dart';

import '../server/fake_server_health.dart';
import '../support/fake_browser_history.dart';
import '../support/pump_shell.dart';
import '../support/state_probe.dart';
import '../support/test_sessions.dart';
import 'support/bundle_fixture.dart';
import 'support/static_data_fakes.dart';

const _wide = Size(1280, 800);
const _narrow = Size(390, 800);

final _server = ConfiguredServer(Uri.parse('http://secret-host.example:8080/'));

/// What a search runs against: the fakes behind the static data.
final class Rig {
  Rig({BundleCopy? kept, this.target = const NoServer()})
    : store = FakeBundleStore(kept: kept);

  final ServerTarget target;
  final FakeBundleStore store;
  final FakeAnnouncementSource source = FakeAnnouncementSource();
  final FakeBundleDownloader downloader = FakeBundleDownloader();
  final FakeServerHealth health = FakeServerHealth();

  Future<ShellHarness> pump(
    WidgetTester tester, {
    Size size = _wide,
    String location = '/home',
    BrowserHistory? browserHistory,
    bool settle = true,
    List<ShellModule>? modules,
    List<Override> extraOverrides = const [],
  }) async {
    final harness = await pumpShell(
      tester,
      location: location,
      browserHistory: browserHistory,
      size: size,
      settle: settle,
      target: target,
      health: health,
      bundleStore: store,
      bundleSource: source,
      bundleDownloader: downloader,
      modules: modules ?? probeModules(),
      extraOverrides: extraOverrides,
    );
    // The status bar's health check ends, so no timeout timer stays pending.
    if (health.calls > 0) health.fail('down');
    if (settle) await tester.pumpAndSettle();
    return harness;
  }
}

/// Types [text] into the focused search field and waits out the debounce.
Future<void> typeQuery(WidgetTester tester, String text) async {
  await tester.enterText(find.byKey(QuickSearchKeys.field), text);
  await tester.pump(const Duration(milliseconds: 150));
  await tester.pumpAndSettle();
}

Finder inPanel(Finder finder) =>
    find.descendant(of: find.byKey(QuickSearchKeys.panel), matching: finder);

/// Lets the shell report no overflow in a window too short for it, the
/// search panel being the subject; an overflow in the panel still fails.
void ignoreShellOverflow() {
  final reported = FlutterError.onError;
  FlutterError.onError = (details) {
    final text = details.toString();
    if (text.contains('overflowed') &&
        !text.contains('quick_search_panel.dart')) {
      return;
    }
    reported?.call(details);
  };
  addTearDown(() => FlutterError.onError = reported);
}

/// Whether the search field's editable text holds primary focus.
bool fieldHasFocus(WidgetTester tester) => tester
    .widget<EditableText>(find.byType(EditableText))
    .focusNode
    .hasPrimaryFocus;

void main() {
  final copyN = fixtureBundle(
    100,
    extraTypes: {600: 'Rifter Navy Issue', 601: 'Drifter'},
  );

  testWidgets('offline search finds Jita and sends no request', (tester) async {
    final rig = Rig(kept: copyN, target: _server);
    await rig.pump(tester);
    // The kept bundle is the one the server announces: nothing to download.
    rig.source.current.emit(
      BundleAnnounced(
        epoch: 'E1',
        revision: 1,
        bundle: copyN.identity,
        size: copyN.bytes.length,
        formatMajor: bundleFormatMajor,
      ),
    );
    await tester.pumpAndSettle();

    await typeQuery(tester, 'Jita');

    expect(inPanel(find.text('Jita')), findsOneWidget);
    expect(inPanel(find.text('The Forge')), findsOneWidget);
    expect(inPanel(find.text('Solar system')), findsOneWidget);
    expect(rig.downloader.started, isEmpty);
    expect(rig.source.subscribes, 1);
  });

  testWidgets('results wait 150 ms after the last keystroke', (tester) async {
    await (Rig(kept: copyN)).pump(tester);

    await tester.enterText(find.byKey(QuickSearchKeys.field), 'jit');
    await tester.pump(const Duration(milliseconds: 149));
    expect(find.byKey(QuickSearchKeys.panel), findsNothing);
    await tester.enterText(find.byKey(QuickSearchKeys.field), 'jita');
    await tester.pump(const Duration(milliseconds: 149));
    expect(find.byKey(QuickSearchKeys.panel), findsNothing);
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump();

    expect(inPanel(find.text('Jita')), findsOneWidget);
  });

  testWidgets('no bundle shows localised reason without exception text', (
    tester,
  ) async {
    final rig = Rig(target: _server);
    await rig.pump(tester);
    rig.source.current.fail(
      'SocketException: refused by secret-host.example:8080',
    );
    await tester.pumpAndSettle();

    await typeQuery(tester, 'jita');

    expect(find.text('Static data not loaded yet'), findsOneWidget);
    expect(find.text('The server could not be reached.'), findsOneWidget);
    expect(find.textContaining('SocketException'), findsNothing);
    expect(find.textContaining('secret-host'), findsNothing);
    expect(find.textContaining('8080'), findsNothing);
    // The message is the whole panel: no empty result list.
    expect(find.text('No matches'), findsNothing);
    expect(find.byKey(QuickSearchKeys.result(0)), findsNothing);
  });

  testWidgets('every no-bundle reason has its own localised message', (
    tester,
  ) async {
    const reasons = <NoBundleReason, String>{
      Starting(): 'Starting up. Static data will load in a moment.',
      Downloading(): 'Static data is downloading.',
      NoServerConfigured(): 'No server is configured.',
      ServerUnreachable(): 'The server could not be reached.',
      ServerHasNoBundle(): 'The server has no static data yet.',
      BundleRefusedReason(): 'The downloaded static data could not be used.',
      AppUpdateNeededReason(): 'Update the app to load the latest static data.',
    };
    for (final MapEntry(:key, :value) in reasons.entries) {
      await tester.pumpWidget(
        MaterialApp(
          theme: EmberTheme.dark(),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: QuickSearchPanel(state: SearchNotLoaded(key))),
        ),
      );
      expect(find.text('Static data not loaded yet'), findsOneWidget);
      expect(find.text(value), findsOneWidget, reason: '$key');
    }
  });

  testWidgets('app update notice shows while search still returns results', (
    tester,
  ) async {
    final rig = Rig(kept: copyN, target: _server);
    await rig.pump(tester);
    rig.source.current.emit(
      BundleAnnounced(
        epoch: 'E1',
        revision: 1,
        bundle: BundleIdentity(build: 101, sha256: 'ab' * 32),
        size: 10,
        formatMajor: bundleFormatMajor + 1,
      ),
    );
    await tester.pumpAndSettle();

    await typeQuery(tester, 'jita');

    expect(inPanel(find.text('Jita')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(QuickSearchKeys.notice),
        matching: find.textContaining('app'),
      ),
      findsOneWidget,
    );
    expect(rig.downloader.started, isEmpty);
  });

  testWidgets('a swap keeps the shown results until the next keystroke', (
    tester,
  ) async {
    final copyN1 = fixtureBundle(
      101,
      extraTypes: {600: 'Rifter Navy Issue', 601: 'Drifter', 602: 'Rifter Two'},
    );
    final rig = Rig(kept: copyN, target: _server);
    await rig.pump(tester);
    rig.source.current.emit(
      BundleAnnounced(
        epoch: 'E1',
        revision: 1,
        bundle: copyN.identity,
        size: copyN.bytes.length,
        formatMajor: bundleFormatMajor,
      ),
    );
    await tester.pumpAndSettle();
    await typeQuery(tester, 'rifter');
    expect(inPanel(find.text('Rifter Navy Issue')), findsOneWidget);
    expect(inPanel(find.text('Rifter Two')), findsNothing);

    // Build N+1 is announced, downloaded and swapped in while the results
    // of build N are shown.
    rig.source.current.emit(
      BundleAnnounced(
        epoch: 'E1',
        revision: 2,
        bundle: copyN1.identity,
        size: copyN1.bytes.length,
        formatMajor: bundleFormatMajor,
      ),
    );
    await tester.pumpAndSettle();
    rig.downloader.last.complete(copyN1.bytes);
    await tester.pumpAndSettle();

    expect(inPanel(find.text('Rifter Navy Issue')), findsOneWidget);
    expect(inPanel(find.text('Rifter Two')), findsNothing);

    await typeQuery(tester, 'rifter ');
    expect(inPanel(find.text('Rifter Two')), findsOneWidget);
  });

  testWidgets('crossing the breakpoint and back clears the query and its '
      'results together', (tester) async {
    await Rig(kept: copyN).pump(tester, size: _narrow);
    await tester.tap(find.byKey(QuickSearchKeys.openButton));
    await tester.pumpAndSettle();
    await typeQuery(tester, 'rifter');
    expect(inPanel(find.text('Rifter')), findsOneWidget);

    setWindowSize(tester, _wide);
    await tester.pumpAndSettle();
    setWindowSize(tester, _narrow);
    await tester.pumpAndSettle();

    // The narrow search is closed, as every query was cleared with the
    // field that held it.
    expect(find.byKey(QuickSearchKeys.openButton), findsOneWidget);
    expect(find.byKey(QuickSearchKeys.panel), findsNothing);
    await tester.tap(find.byKey(QuickSearchKeys.openButton));
    await tester.pumpAndSettle();
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).controller.text,
      isEmpty,
    );
    expect(find.byKey(QuickSearchKeys.panel), findsNothing);
  });

  testWidgets('keyboard search lists Rifter and arrows move', (tester) async {
    final semantics = tester.ensureSemantics();
    await Rig(kept: copyN).pump(tester);

    // From the inspector toggle, Shift+Tab reaches the search field.
    tester
        .widget<ShellIconButton>(find.byKey(ShellKeys.inspectorToggle))
        .focusNode!
        .requestFocus();
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pump();
    expect(fieldHasFocus(tester), isTrue);
    tester.testTextInput.enterText('rifter');
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pumpAndSettle();

    expect(inPanel(find.text('Rifter')), findsOneWidget);
    expect(inPanel(find.text('Frigate')), findsWidgets);
    bool selected(int index) =>
        isSelectedNode(tester, find.byKey(QuickSearchKeys.result(index)));
    expect(selected(0), isFalse);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect([selected(0), selected(1)], [true, false]);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect([selected(0), selected(1)], [false, true]);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pump();
    expect([selected(0), selected(1)], [true, false]);
    // Focus stays in the field while the arrows move.
    expect(fieldHasFocus(tester), isTrue);
    semantics.dispose();
  });

  testWidgets('after a narrower query replaces the list, Arrow Up moves '
      'from the row shown highlighted', (tester) async {
    await Rig(kept: copyN).pump(tester);
    await tester.tap(find.byKey(QuickSearchKeys.field));
    await tester.pump();
    int shown() {
      var count = 0;
      while (find.byKey(QuickSearchKeys.result(count)).evaluate().isNotEmpty) {
        count++;
      }
      return count;
    }

    bool selected(int index) =>
        isSelectedNode(tester, find.byKey(QuickSearchKeys.result(index)));
    tester.testTextInput.enterText('i');
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pumpAndSettle();
    final wide = shown();

    // The narrower query waits for its debounce while the arrows still move
    // over the wide list, past the end of the narrow one.
    tester.testTextInput.enterText('jita');
    await tester.pump();
    for (var i = 0; i < wide; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    }
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pumpAndSettle();
    expect(shown(), 1);
    expect(wide, greaterThan(2));
    expect(selected(0), isTrue, reason: 'the last row shown is highlighted');

    // One step up from the first row leaves the list, as from any first
    // row; a stale index past the end would clamp back onto it.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pump();

    expect(selected(0), isFalse);
  });

  // Pre-ship round 39: the Many matches scenario's visible notice.
  // Pre-ship round 47: keyboard users reach the notice too.
  testWidgets('arrows to the last hit of a truncated list bring the '
      'more-matches notice into view, and a full list has none', (
    tester,
  ) async {
    final notice = find.text(
      lookupAppLocalizations(const Locale('en')).searchMoreMatches,
    );
    final many = fixtureBundle(
      100,
      extraTypes: {for (var i = 0; i < 60; i++) 700 + i: 'Rifter $i'},
    );
    await Rig(kept: many).pump(tester, size: _narrow);
    await tester.tap(find.byKey(QuickSearchKeys.openButton));
    await tester.pumpAndSettle();

    await typeQuery(tester, 'rifter 1');
    expect(find.byKey(QuickSearchKeys.result(0)), findsOneWidget);
    expect(notice, findsNothing, reason: 'a few matches fit the list');

    await typeQuery(tester, 'rifter');
    Rect panel() => tester.getRect(find.byKey(QuickSearchKeys.panel));

    // Arrows to the last hit bring it into view, with no scroll gesture.
    for (var i = 0; i < 50; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(notice, findsOneWidget);
    expect(panel().contains(tester.getCenter(notice)), isTrue);
    final last = tester.getRect(find.byKey(QuickSearchKeys.result(49)));
    expect(last.bottom, lessThanOrEqualTo(tester.getRect(notice).top));

    // One more press stops on the notice, highlighting no row, and Up
    // returns to the last hit.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(panel().contains(tester.getCenter(notice)), isTrue);
    expect(
      isSelectedNode(tester, find.byKey(QuickSearchKeys.result(49))),
      isFalse,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    expect(
      isSelectedNode(tester, find.byKey(QuickSearchKeys.result(49))),
      isTrue,
    );
  });

  // Pre-ship round 48: a footer that wraps never takes the results' room.
  testWidgets('a truncated list keeps a result in view when large text '
      'wraps the more-matches notice in a short panel', (tester) async {
    final results = SearchResults([
      for (var i = 0; i < 50; i++)
        SearchHit(
          kind: SearchKind.type,
          id: 700 + i,
          name: 'Rifter $i',
          context: 'Frigate',
        ),
    ], more: true);
    // The room a keyboard leaves in a narrow landscape window.
    const room = Size(240, 160);
    await tester.pumpWidget(
      MaterialApp(
        theme: EmberTheme.dark(),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: MediaQuery(
          data: const MediaQueryData(
            size: room,
            textScaler: TextScaler.linear(3),
          ),
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: room.width,
              child: QuickSearchPanel(
                state: SearchFound(results),
                top: () => 0,
              ),
            ),
          ),
        ),
      ),
    );

    final panel = tester.getRect(find.byKey(QuickSearchKeys.panel));
    final first = tester.getRect(find.byKey(QuickSearchKeys.result(0)));
    expect(panel.height, lessThanOrEqualTo(room.height));
    expect(first.top, greaterThanOrEqualTo(panel.top));
    expect(
      first.top,
      lessThan(panel.bottom),
      reason: 'the first result is in view, not pushed out by the footer',
    );

    // The arrow stop after the last hit (pre-ship round 49) shows the
    // notice, though it does not fit beside a row.
    Widget panelAt(int active) => MaterialApp(
      theme: EmberTheme.dark(),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: MediaQuery(
        data: const MediaQueryData(
          size: room,
          textScaler: TextScaler.linear(3),
        ),
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: room.width,
            child: QuickSearchPanel(
              state: SearchFound(results),
              top: () => 0,
              active: active,
            ),
          ),
        ),
      ),
    );
    final notice = find.text(
      lookupAppLocalizations(const Locale('en')).searchMoreMatches,
    );
    await tester.pumpWidget(panelAt(49));
    await tester.pumpAndSettle();
    await tester.pumpWidget(panelAt(50));
    await tester.pumpAndSettle();
    expect(notice, findsOneWidget);
    final shown = tester.getRect(find.byKey(QuickSearchKeys.panel));
    expect(shown.contains(tester.getTopLeft(notice)), isTrue);
  });

  // PR #15: a notice above the results moves them without changing the
  // highlighted index, and the last row of a full list cannot be moved past.
  testWidgets('the highlighted last row stays in view when an update notice '
      'appears above the results', (tester) async {
    final results = SearchResults([
      for (var i = 0; i < 30; i++)
        SearchHit(
          kind: SearchKind.type,
          id: 700 + i,
          name: 'Rifter $i',
          context: 'Frigate',
        ),
    ], more: false);
    const room = Size(320, 240);
    Widget panel(QuickSearchState state) => MaterialApp(
      theme: EmberTheme.dark(),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: MediaQuery(
        data: const MediaQueryData(size: room),
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: room.width,
            child: QuickSearchPanel(state: state, top: () => 0, active: 29),
          ),
        ),
      ),
    );
    final last = find.byKey(QuickSearchKeys.result(29));
    void expectLastInView() {
      final shown = tester.getRect(find.byKey(QuickSearchKeys.panel));
      final row = tester.getRect(last);
      expect(row.top, greaterThanOrEqualTo(shown.top));
      expect(row.bottom, lessThanOrEqualTo(shown.bottom));
    }

    await tester.pumpWidget(panel(const SearchBlank()));
    await tester.pumpWidget(panel(SearchFound(results)));
    await tester.pumpAndSettle();
    expectLastInView();

    await tester.pumpWidget(
      panel(SearchFound(results, notice: const AppUpdateNeeded())),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(QuickSearchKeys.notice), findsOneWidget);
    expectLastInView();
  });

  group('the highlight stays in view when the rows around it change', () {
    const room = Size(320, 240);
    final area = AreaRegistry(
      modules: [
        ShellModule(
          id: 'test.many',
          area: BuiltInArea.market,
          pages: [
            for (var i = 0; i < 12; i++)
              ShellPage(
                id: 'page$i',
                path: '/page$i',
                label: (_) => 'Page $i',
                builder: (_) => const SizedBox(),
              ),
          ],
        ),
      ],
    ).areas.single;
    final pages = [for (final page in area.pages) PalettePage(area, page)];
    SearchResults hits(String name) => SearchResults([
      for (var i = 0; i < 30; i++)
        SearchHit(
          kind: SearchKind.type,
          id: 700 + i,
          name: '$name $i',
          context: 'Frigate',
        ),
    ], more: false);
    Widget panel(
      QuickSearchState state, {
      List<PaletteItem> items = const [],
      int activeItem = -1,
      int active = -1,
    }) => MaterialApp(
      theme: EmberTheme.dark(),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: MediaQuery(
        data: const MediaQueryData(size: room),
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: room.width,
            child: QuickSearchPanel(
              state: state,
              items: items,
              activeItem: activeItem,
              active: active,
              top: () => 0,
            ),
          ),
        ),
      ),
    );
    void expectInView(WidgetTester tester, Finder row) {
      final shown = tester.getRect(find.byKey(QuickSearchKeys.panel));
      final rect = tester.getRect(row);
      expect(rect.top, greaterThanOrEqualTo(shown.top));
      expect(rect.bottom, lessThanOrEqualTo(shown.bottom));
    }

    testWidgets('a highlighted page stays in view when new game-data results '
        'arrive', (tester) async {
      await tester.pumpWidget(panel(SearchFound(hits('Rifter')), items: pages));
      // The arrows move the highlight to the last page, which scrolls.
      await tester.pumpWidget(
        panel(SearchFound(hits('Rifter')), items: pages, activeItem: 11),
      );
      await tester.pumpAndSettle();
      final last = find.byKey(QuickSearchKeys.page('page11'));
      expectInView(tester, last);

      await tester.pumpWidget(
        panel(SearchFound(hits('Slasher')), items: pages, activeItem: 11),
      );
      await tester.pumpAndSettle();
      expectInView(tester, last);
    });

    testWidgets('a highlighted game-data result stays in view when pages are '
        'added above it', (tester) async {
      final results = SearchFound(hits('Rifter'));
      await tester.pumpWidget(panel(results));
      // The arrows move the highlight to the last result, which scrolls.
      await tester.pumpWidget(panel(results, active: 29));
      await tester.pumpAndSettle();
      final last = find.byKey(QuickSearchKeys.result(29));
      expectInView(tester, last);

      await tester.pumpWidget(panel(results, items: pages, active: 29));
      await tester.pumpAndSettle();
      expectInView(tester, last);
    });
  });

  testWidgets('arrows scroll the highlighted row fully into view', (
    tester,
  ) async {
    final many = fixtureBundle(
      100,
      extraTypes: {for (var i = 0; i < 30; i++) 700 + i: 'Rifter $i'},
    );
    await Rig(kept: many).pump(tester, size: _narrow);
    await tester.tap(find.byKey(QuickSearchKeys.openButton));
    await tester.pumpAndSettle();
    await typeQuery(tester, 'rifter');

    for (var i = 0; i < 20; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
    }
    await tester.pumpAndSettle();
    final panel = tester.getRect(find.byKey(QuickSearchKeys.panel));
    final row = tester.getRect(find.byKey(QuickSearchKeys.result(19)));
    expect(row.bottom, lessThanOrEqualTo(panel.bottom), reason: 'not clipped');

    for (var i = 0; i < 19; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump();
    }
    await tester.pumpAndSettle();
    final first = tester.getRect(find.byKey(QuickSearchKeys.result(0)));
    expect(first.top, greaterThanOrEqualTo(panel.top));
  });

  testWidgets('a resting pointer does not take the highlight from the '
      'arrows while they scroll', (tester) async {
    final semantics = tester.ensureSemantics();
    final many = fixtureBundle(
      100,
      extraTypes: {for (var i = 0; i < 30; i++) 700 + i: 'Rifter $i'},
    );
    await Rig(kept: many).pump(tester, size: _narrow);
    await tester.tap(find.byKey(QuickSearchKeys.openButton));
    await tester.pumpAndSettle();
    await typeQuery(tester, 'rifter');
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(
      location: tester.getCenter(find.byKey(QuickSearchKeys.result(4))),
    );
    await mouse.moveBy(const Offset(1, 0));
    await tester.pump();
    bool selected(int index) =>
        isSelectedNode(tester, find.byKey(QuickSearchKeys.result(index)));
    expect(selected(4), isTrue, reason: 'moving the pointer highlights');

    for (var i = 0; i < 25; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
    }
    await tester.pumpAndSettle();

    expect(selected(29), isTrue, reason: 'the arrows reach the last row');
    semantics.dispose();
  });

  testWidgets('a new query opens its results at the top', (tester) async {
    final many = fixtureBundle(
      100,
      extraTypes: {for (var i = 0; i < 30; i++) 700 + i: 'Rifter $i'},
    );
    await Rig(kept: many).pump(tester, size: _narrow);
    await tester.tap(find.byKey(QuickSearchKeys.openButton));
    await tester.pumpAndSettle();
    await typeQuery(tester, 'rifter');
    for (var i = 0; i < 20; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(find.byKey(QuickSearchKeys.result(0)), findsNothing);

    await typeQuery(tester, 'rift');

    final panel = tester.getRect(find.byKey(QuickSearchKeys.panel));
    final first = tester.getRect(find.byKey(QuickSearchKeys.result(0)));
    expect(first.top, greaterThanOrEqualTo(panel.top));
  });

  testWidgets('result rows grow with large text, so none clips its name', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await Rig(kept: copyN).pump(tester);
    await tester.tap(find.byKey(QuickSearchKeys.field));
    await tester.pump();
    await typeQuery(tester, 'rifter');

    final row = tester.getSize(find.byKey(QuickSearchKeys.result(0)));
    final name = tester.renderObject<RenderParagraph>(
      inPanel(find.text('Rifter')),
    );
    // The row holds the name's whole line, not a box clamped to the row.
    expect(
      row.height,
      greaterThan(name.getMaxIntrinsicHeight(double.infinity) + 6),
    );
  });

  testWidgets('the keyboard search action keeps the results open', (
    tester,
  ) async {
    await Rig(kept: copyN).pump(tester);
    await tester.tap(find.byKey(QuickSearchKeys.field));
    await tester.pump();
    await typeQuery(tester, 'rifter');

    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    expect(fieldHasFocus(tester), isTrue);
    expect(inPanel(find.text('Rifter')), findsOneWidget);
  });

  testWidgets('narrow window opens full-width search, Escape returns focus', (
    tester,
  ) async {
    await Rig(kept: copyN).pump(tester, size: _narrow);

    expect(find.byKey(QuickSearchKeys.field), findsNothing);
    await tester.tap(find.byKey(QuickSearchKeys.openButton));
    await tester.pumpAndSettle();

    expect(find.byKey(QuickSearchKeys.field), findsOneWidget);
    expect(fieldHasFocus(tester), isTrue);
    expect(
      tester.getSize(find.byKey(QuickSearchKeys.field)).width,
      greaterThan(300),
    );
    await typeQuery(tester, 'jita');
    expect(tester.getSize(find.byKey(QuickSearchKeys.panel)).width, 390);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    expect(find.byKey(QuickSearchKeys.field), findsNothing);
    expect(find.byKey(QuickSearchKeys.panel), findsNothing);
    final button = find.byKey(QuickSearchKeys.openButton);
    expect(button, findsOneWidget);
    expect(
      tester.widget<ShellIconButton>(button).focusNode!.hasPrimaryFocus,
      isTrue,
    );
  });

  testWidgets('the narrow search results stay above the on-screen keyboard '
      'in a short window', (tester) async {
    const short = Size(700, 480);
    const keyboard = 220.0;
    final many = fixtureBundle(
      100,
      extraTypes: {for (var i = 0; i < 30; i++) 700 + i: 'Rifter $i'},
    );
    await Rig(kept: many).pump(tester, size: short);
    tester.view.viewInsets = FakeViewPadding(
      bottom: keyboard * tester.view.devicePixelRatio,
    );
    addTearDown(tester.view.resetViewInsets);
    await tester.tap(find.byKey(QuickSearchKeys.openButton));
    await tester.pumpAndSettle();
    await typeQuery(tester, 'rifter');
    expect(find.byKey(QuickSearchKeys.result(0)), findsOneWidget);

    final panel = tester.getRect(find.byKey(QuickSearchKeys.panel));
    expect(
      panel.bottom,
      lessThanOrEqualTo(short.height - keyboard),
      reason:
          'every result can be scrolled into the part the keyboard '
          'leaves',
    );
  });

  testWidgets('Escape closes the narrow search with focus on the bottom '
      'navigation too, and returns focus to the button', (tester) async {
    await Rig(kept: copyN).pump(tester, size: _narrow);
    await tester.tap(find.byKey(QuickSearchKeys.openButton));
    await tester.pumpAndSettle();
    // Focus moves from the search to a bottom-navigation item.
    final item = tester.element(
      find
          .descendant(
            of: find
                .descendant(
                  of: find.byKey(ShellKeys.bar('settings')),
                  matching: find.byType(Focus),
                )
                .last,
            matching: find.byWidgetPredicate((_) => true),
          )
          .first,
    );
    Focus.of(item, createDependency: false).requestFocus();
    await tester.pump();
    expect(fieldHasFocus(tester), isFalse);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    expect(find.byKey(QuickSearchKeys.field), findsNothing);
    expect(
      tester
          .widget<ShellIconButton>(find.byKey(QuickSearchKeys.openButton))
          .focusNode!
          .hasPrimaryFocus,
      isTrue,
    );
  });

  testWidgets('with less than three rows of room above the keyboard, the '
      'last result still scrolls fully into view', (tester) async {
    const short = Size(700, 375);
    const keyboard = 260.0;
    ignoreShellOverflow();
    final many = fixtureBundle(
      100,
      extraTypes: {for (var i = 0; i < 30; i++) 700 + i: 'Rifter $i'},
    );
    await Rig(kept: many).pump(tester, size: short);
    tester.view.viewInsets = FakeViewPadding(
      bottom: keyboard * tester.view.devicePixelRatio,
    );
    addTearDown(tester.view.resetViewInsets);
    await tester.tap(find.byKey(QuickSearchKeys.openButton));
    await tester.pumpAndSettle();
    await typeQuery(tester, 'rifter');

    for (var i = 0; i < 31; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
    }
    await tester.pumpAndSettle();

    final panel = tester.getRect(find.byKey(QuickSearchKeys.panel));
    expect(panel.bottom, lessThanOrEqualTo(short.height - keyboard));
    final last = find.byKey(QuickSearchKeys.result(30));
    expect(last, findsOneWidget);
    expect(tester.getRect(last).bottom, lessThanOrEqualTo(panel.bottom));
  });

  testWidgets('with little room above the keyboard, the no-bundle reason '
      'scrolls into view and nothing in the panel overflows', (tester) async {
    const short = Size(700, 375);
    const keyboard = 260.0;
    ignoreShellOverflow();
    await Rig().pump(tester, size: short);
    tester.view.viewInsets = FakeViewPadding(
      bottom: keyboard * tester.view.devicePixelRatio,
    );
    addTearDown(tester.view.resetViewInsets);
    await tester.tap(find.byKey(QuickSearchKeys.openButton));
    await tester.pumpAndSettle();
    await typeQuery(tester, 'jita');

    final reason = inPanel(find.text('No server is configured.'));
    expect(reason, findsOneWidget);
    await tester.ensureVisible(reason);
    await tester.pumpAndSettle();
    final panel = tester.getRect(find.byKey(QuickSearchKeys.panel));
    expect(panel.bottom, lessThanOrEqualTo(short.height - keyboard));
    expect(tester.getRect(reason).bottom, lessThanOrEqualTo(panel.bottom));
  });

  bool selectedKey(WidgetTester tester, Key key) =>
      isSelectedNode(tester, find.byKey(key));

  testWidgets('arrows move from pages to commands to game data', (
    tester,
  ) async {
    await Rig(kept: fixtureBundle(100, extraTypes: {602: 'Thermal Lance'}))
        .pump(
          tester,
          location: settingsPath,
          modules: [testAreaModule('thera', 'Thera'), settingsModule],
        );
    await tester.tap(find.byKey(QuickSearchKeys.field));
    await typeQuery(tester, 'the');

    final page = QuickSearchKeys.page('thera');
    final system = QuickSearchKeys.command('theme.system');
    final dark = QuickSearchKeys.command('theme.dark');
    final light = QuickSearchKeys.command('theme.light');
    final forge = QuickSearchKeys.result(0);
    expect(inPanel(find.text('Thermal Lance')), findsOne);
    final order = [page, system, dark, light, forge];
    for (final (index, _) in order.indexed) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(
        [for (final other in order) selectedKey(tester, other)],
        [for (var i = 0; i < order.length; i++) i == index],
        reason: 'press ${index + 1}',
      );
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pump();
    expect(selectedKey(tester, light), isTrue);
    expect(selectedKey(tester, forge), isFalse);
    expect(fieldHasFocus(tester), isTrue);
  });

  testWidgets('with no bundle, sett lists Settings and the reason', (
    tester,
  ) async {
    await Rig().pump(tester, location: settingsPath);
    await tester.tap(find.byKey(QuickSearchKeys.field));
    await typeQuery(tester, 'sett');

    expect(inPanel(find.byKey(QuickSearchKeys.page('settings'))), findsOne);
    expect(inPanel(find.byKey(QuickSearchKeys.notLoaded)), findsOne);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a highlighted Sign in replaced by Sign out clears the '
      'highlight and Enter runs nothing', (tester) async {
    final session = await testSession();
    final harness = await Rig(kept: copyN).pump(
      tester,
      location: licencesPath,
      extraOverrides: testAccountOverrides,
    );
    await tester.tap(find.byKey(QuickSearchKeys.field));
    await typeQuery(tester, 'sign');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(
      selectedKey(tester, QuickSearchKeys.command('account.sign-in')),
      isTrue,
    );

    harness.container.read(testAccountProvider.notifier).use(session);
    await tester.pumpAndSettle();

    final signOut = QuickSearchKeys.command('account.sign-out');
    expect(inPanel(find.byKey(signOut)), findsOne);
    expect(selectedKey(tester, signOut), isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();

    final account = harness.container.read(testAccountProvider);
    expect(account.signOuts, 0);
    expect(account.session, same(session));
    expect(
      harness.router.routeInformationProvider.value.uri.toString(),
      licencesPath,
    );
    expect(inPanel(find.byKey(signOut)), findsOne);
  });

  testWidgets('Sign out highlighted for session A runs nothing after B '
      'replaces A', (tester) async {
    final a = await testSession();
    final b = await testSession(name: 'Bryn Okoro', characterId: '2112000002');
    final harness = await Rig(kept: copyN).pump(
      tester,
      location: settingsPath,
      extraOverrides: testAccountOverrides,
    );
    final account = harness.container.read(testAccountProvider.notifier);
    account.use(a);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(QuickSearchKeys.field));
    await typeQuery(tester, 'sign');
    final signOut = QuickSearchKeys.command('account.sign-out');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(selectedKey(tester, signOut), isTrue);

    account.use(b);
    await tester.pumpAndSettle();
    expect(selectedKey(tester, signOut), isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();

    final state = harness.container.read(testAccountProvider);
    expect(state.signOuts, 0);
    expect(state.session, same(b));
  });

  testWidgets('the more-matches notice under pages and commands, reached by '
      'keyboard in a short panel, scrolls into view and Enter does nothing', (
    tester,
  ) async {
    ignoreShellOverflow();
    final notice = find.text(
      lookupAppLocalizations(const Locale('en')).searchMoreMatches,
    );
    final many = fixtureBundle(
      100,
      extraTypes: {for (var i = 0; i < 60; i++) 700 + i: 'Theme $i'},
    );
    final harness = await Rig(kept: many).pump(
      tester,
      size: const Size(900, 420),
      location: licencesPath,
      modules: [testAreaModule('thera', 'Thera'), settingsModule],
    );
    final store = harness.container;
    await tester.tap(find.byKey(QuickSearchKeys.field));
    await typeQuery(tester, 'the');
    expect(inPanel(find.byKey(QuickSearchKeys.page('thera'))), findsOne);

    // One page, three commands and fifty hits: the fifty-fifth press is the
    // notice, and further presses stay there.
    for (var i = 0; i < 60; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
    }
    await tester.pumpAndSettle();
    Rect panel() => tester.getRect(find.byKey(QuickSearchKeys.panel));
    expect(notice, findsOne);
    expect(panel().contains(tester.getCenter(notice)), isTrue);
    expect(selectedKey(tester, QuickSearchKeys.result(49)), isFalse);

    final themeBefore = store.read(themeChoiceProvider);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(store.read(themeChoiceProvider), themeBefore);
    expect(
      harness.router.routeInformationProvider.value.uri.toString(),
      licencesPath,
    );
    expect(find.byKey(QuickSearchKeys.panel), findsOne);
  });

  testWidgets('empty or blank query shows no list', (tester) async {
    await Rig(kept: copyN).pump(tester);

    expect(find.byKey(QuickSearchKeys.panel), findsNothing);
    await typeQuery(tester, '   ');
    expect(find.byKey(QuickSearchKeys.panel), findsNothing);
    await typeQuery(tester, 'jita');
    expect(find.byKey(QuickSearchKeys.panel), findsOneWidget);
    await tester.enterText(find.byKey(QuickSearchKeys.field), '  ');
    await tester.pump();
    expect(find.byKey(QuickSearchKeys.panel), findsNothing);
  });

  testWidgets('back closes the narrow search over a nested page, returns '
      'focus and leaves the page in place', (tester) async {
    final harness = await Rig(kept: copyN)
        .pump(tester, size: _narrow, location: '/settings/licences');
    String path() => harness.router.routeInformationProvider.value.uri.path;
    expect(path(), '/settings/licences');
    await tester.tap(find.byKey(QuickSearchKeys.openButton));
    await tester.pumpAndSettle();
    await typeQuery(tester, 'jita');

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.byKey(QuickSearchKeys.field), findsNothing);
    expect(find.byKey(QuickSearchKeys.panel), findsNothing);
    expect(
      tester
          .widget<ShellIconButton>(find.byKey(QuickSearchKeys.openButton))
          .focusNode!
          .hasPrimaryFocus,
      isTrue,
    );
    expect(path(), '/settings/licences', reason: 'the page stays');
    expect(
      harness.router.routeInformationProvider.value.uri.toString(),
      '/settings/licences',
      reason: 'the search marker is gone',
    );

    // With search closed, the next Back pops the page as usual.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(path(), '/settings/about');
  });

  group('in a browser', () {
    late FakeBrowserHistory history;
    late ShellHarness harness;
    String location() =>
        harness.router.routeInformationProvider.value.uri.toString();
    bool buttonFocused(WidgetTester tester) => tester
        .widget<ShellIconButton>(find.byKey(QuickSearchKeys.openButton))
        .focusNode!
        .hasPrimaryFocus;

    // Settings, then Licences over it, then the narrow search opened.
    Future<void> openOverLicences(WidgetTester tester) async {
      history = FakeBrowserHistory(tester);
      harness = await Rig(kept: copyN).pump(
        tester,
        size: _narrow,
        location: settingsPath,
        browserHistory: history,
      );
      harness.router.go('/settings/licences');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(QuickSearchKeys.openButton));
      await tester.pumpAndSettle();
      await typeQuery(tester, 'jita');
      expect(history.entries, [
        settingsPath,
        '/settings/licences',
        '/settings/licences?search',
      ], reason: 'opening the search adds its own history entry');
      expect(history.currentTagged, isTrue, reason: 'a reload keeps it');
    }

    testWidgets('the first Back closes the narrow search and returns focus, '
        'the second leaves the page', (tester) async {
      await openOverLicences(tester);

      await history.pressBack();
      await tester.pumpAndSettle();

      expect(find.byKey(QuickSearchKeys.field), findsNothing);
      expect(find.byKey(QuickSearchKeys.panel), findsNothing);
      expect(buttonFocused(tester), isTrue);
      expect(location(), '/settings/licences', reason: 'the page stays');
      expect(find.byType(LicensePage), findsOneWidget);

      await history.pressBack();
      await tester.pumpAndSettle();
      expect(location(), settingsPath);
    });

    testWidgets('Escape steps back over the search entry, so the next Back '
        'leaves the page', (tester) async {
      await openOverLicences(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      expect(find.byKey(QuickSearchKeys.field), findsNothing);
      expect(buttonFocused(tester), isTrue);
      expect(history.backCalls, 1);
      expect(history.current, '/settings/licences');
      expect(location(), '/settings/licences');

      await history.pressBack();
      await tester.pumpAndSettle();
      expect(location(), settingsPath, reason: 'no dead search entry is left');
    });

    testWidgets('two closes before the browser reports Back step back once '
        'and stay on the page', (tester) async {
      await openOverLicences(tester);

      // The close button and Escape both act before the browser answers.
      await tester.tap(find.byKey(QuickSearchKeys.closeButton));
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      expect(history.backCalls, 1);
      expect(find.byKey(QuickSearchKeys.field), findsNothing);
      expect(location(), '/settings/licences');
    });

    testWidgets('Escape right after opening, before the browser records '
        'the search entry, closes the search and stays on the page', (
      tester,
    ) async {
      history = FakeBrowserHistory(tester);
      harness = await Rig(kept: copyN).pump(
        tester,
        size: _narrow,
        location: settingsPath,
        browserHistory: history,
      );
      harness.router.go('/settings/licences');
      await tester.pumpAndSettle();

      // No frame between them: the router has not reported the entry yet.
      await tester.tap(find.byKey(QuickSearchKeys.openButton));
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      expect(find.byKey(QuickSearchKeys.field), findsNothing);
      expect(history.backCalls, 1);
      expect(history.current, '/settings/licences');
      expect(location(), '/settings/licences', reason: 'the page stays');
      expect(find.byType(LicensePage), findsOneWidget);

      // Forward returns to the search entry the close stepped back from. It
      // is tagged, so a reload on it finds a page-and-search pair (D22's
      // reload tests) rather than a shared link it would unmark in place.
      await history.pressForward();
      await tester.pumpAndSettle();
      expect(history.current, '/settings/licences?search');
      expect(history.currentTagged, isTrue);
    });

    // Pre-ship round 41: a reopen between a deferred close and its Back.
    testWidgets('reopening after a close that waits for the entry to be '
        'recorded, before its Back is asked, keeps the search open', (
      tester,
    ) async {
      history = FakeBrowserHistory(tester);
      harness = await Rig(kept: copyN).pump(
        tester,
        size: _narrow,
        location: settingsPath,
        browserHistory: history,
      );
      harness.router.go('/settings/licences');
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(QuickSearchKeys.openButton));
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      // One frame rebuilds the opener; the close's Back is still deferred.
      await tester.pump();
      expect(find.byKey(QuickSearchKeys.openButton), findsOneWidget);
      await tester.tap(find.byKey(QuickSearchKeys.openButton));
      await tester.pumpAndSettle();

      expect(find.byKey(QuickSearchKeys.field), findsOneWidget);
      expect(location(), '/settings/licences?search');
      expect(history.current, '/settings/licences?search');
      await history.pressBack();
      await tester.pumpAndSettle();
      expect(find.byKey(QuickSearchKeys.field), findsNothing);
      expect(location(), '/settings/licences', reason: 'the page stays');
      await history.pressBack();
      await tester.pumpAndSettle();
      expect(location(), settingsPath, reason: 'no repeated page entry');
    });

    testWidgets('opening again while the close\'s Back is still pending '
        'opens a new search entry once the Back arrives', (tester) async {
      await openOverLicences(tester);
      history.holdBacks = true;

      await tester.tap(find.byKey(QuickSearchKeys.closeButton));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(QuickSearchKeys.openButton));
      await tester.pumpAndSettle();
      await history.releaseBacks();
      await tester.pumpAndSettle();

      expect(find.byKey(QuickSearchKeys.field), findsOneWidget);
      expect(location(), '/settings/licences?search');
      expect(history.entries, [
        settingsPath,
        '/settings/licences',
        '/settings/licences?search',
      ], reason: 'one page-and-search pair, no repeated search entry');
      expect(history.currentTagged, isTrue);
      await tester.tap(find.byKey(QuickSearchKeys.closeButton));
      await tester.pumpAndSettle();
      expect(location(), '/settings/licences');
      await history.pressBack();
      await tester.pumpAndSettle();
      expect(location(), settingsPath, reason: 'no repeated page entry');
    });

    // Pre-ship round 39: the reopen that waited for the Back rechecks the
    // layout when it runs.
    testWidgets('a reopen waiting for the close\'s Back adds no entry when '
        'the window widens in the frame that handles the Back', (tester) async {
      await openOverLicences(tester);
      history.holdBacks = true;
      await tester.tap(find.byKey(QuickSearchKeys.closeButton));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(QuickSearchKeys.openButton));
      await tester.pumpAndSettle();

      await history.releaseBacks();
      setWindowSize(tester, _wide);
      await tester.pumpAndSettle();

      expect(location(), '/settings/licences');
      expect(
        history.current,
        '/settings/licences',
        reason: 'no search entry the wide layout cannot close',
      );
      await history.pressBack();
      await tester.pumpAndSettle();
      expect(location(), settingsPath);
    });

    testWidgets('after Back and Forward reopen the search, closing it steps '
        'back, so the next Back leaves the page', (tester) async {
      await openOverLicences(tester);
      await history.pressBack();
      await tester.pumpAndSettle();
      await history.pressForward();
      await tester.pumpAndSettle();
      expect(find.byKey(QuickSearchKeys.field), findsOneWidget);

      await tester.tap(find.byKey(QuickSearchKeys.closeButton));
      await tester.pumpAndSettle();

      expect(find.byKey(QuickSearchKeys.field), findsNothing);
      expect(history.backCalls, 1);
      expect(location(), '/settings/licences');
      await history.pressBack();
      await tester.pumpAndSettle();
      expect(location(), settingsPath, reason: 'no repeated page entry');
    });

    testWidgets('widening the window with the search open steps back over '
        'its entry', (tester) async {
      await openOverLicences(tester);

      setWindowSize(tester, _wide);
      await tester.pumpAndSettle();

      expect(history.backCalls, 1);
      expect(location(), '/settings/licences');
      await history.pressBack();
      await tester.pumpAndSettle();
      expect(location(), settingsPath, reason: 'no repeated page entry');
    });

    // Pre-ship round 38: resizing back and forth before the browser answers
    // keeps the search closed and steps back once.
    testWidgets('widening, narrowing and widening again before the browser '
        'reports the Back steps back once and keeps the page', (tester) async {
      await openOverLicences(tester);
      history.holdBacks = true;

      setWindowSize(tester, _wide);
      await tester.pumpAndSettle();
      setWindowSize(tester, _narrow);
      await tester.pumpAndSettle();
      expect(
        find.byKey(QuickSearchKeys.field),
        findsNothing,
        reason: 'the search stays closed while its Back is pending',
      );
      setWindowSize(tester, _wide);
      await tester.pumpAndSettle();
      await history.releaseBacks();
      await tester.pumpAndSettle();

      expect(history.backCalls, 1);
      expect(location(), '/settings/licences');
      expect(find.byType(LicensePage), findsOneWidget);
      await history.pressBack();
      await tester.pumpAndSettle();
      expect(location(), settingsPath, reason: 'no repeated page entry');
    });

    testWidgets('a branch switched away from with the search open comes '
        'back unmarked, its entry right after the other page', (tester) async {
      await openOverLicences(tester);

      await tester.tap(find.byKey(ShellKeys.bar('home')));
      await tester.pumpAndSettle();
      expect(find.byKey(QuickSearchKeys.field), findsNothing);
      await tester.tap(find.byKey(ShellKeys.bar('settings')));
      await tester.pumpAndSettle();

      expect(location(), '/settings/licences', reason: 'the branch is kept');
      expect(find.byKey(QuickSearchKeys.field), findsNothing);
      expect(history.current, '/settings/licences');
      expect(history.backCalls, 0);
      await history.pressBack();
      await tester.pumpAndSettle();
      expect(location(), '/home');
    });

    // Pre-ship round 42: an unmarking queued for one location report is
    // dropped when another report comes before it runs.
    testWidgets('a Back reported between a branch restore and its next frame '
        'keeps the marked entry it lands on', (tester) async {
      await openOverLicences(tester);
      await tester.tap(find.byKey(ShellKeys.bar('home')));
      await tester.pumpAndSettle();

      // No frame between them: the restore's unmarking is still queued when
      // the browser lands on the original search entry.
      await tester.tap(find.byKey(ShellKeys.bar('settings')));
      await history.pressBack();
      await tester.pumpAndSettle();

      expect(find.byKey(QuickSearchKeys.field), findsOneWidget);
      expect(location(), '/settings/licences?search');
      expect(history.current, '/settings/licences?search');
      await history.pressBack();
      await tester.pumpAndSettle();
      expect(find.byKey(QuickSearchKeys.field), findsNothing);
      expect(location(), '/settings/licences');
      await history.pressBack();
      await tester.pumpAndSettle();
      expect(location(), settingsPath, reason: 'no repeated page entry');
    });

    testWidgets('returning to a branch whose search was open, from a branch '
        'whose search is open, closes the search on the unmarked page', (
      tester,
    ) async {
      await openOverLicences(tester);
      await tester.tap(find.byKey(ShellKeys.bar('home')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(QuickSearchKeys.openButton));
      await tester.pumpAndSettle();
      expect(location(), '/home?search');

      await tester.tap(find.byKey(ShellKeys.bar('settings')));
      await tester.pumpAndSettle();

      expect(find.byKey(QuickSearchKeys.field), findsNothing);
      expect(location(), '/settings/licences');
      expect(history.current, '/settings/licences');
      expect(history.backCalls, 0);
    });

    testWidgets('a marked page loaded on a wide window is unmarked, and '
        'narrowing then opens no search', (tester) async {
      history = FakeBrowserHistory(tester);
      harness = await Rig(
        kept: copyN,
      ).pump(tester, location: '$settingsPath?search', browserHistory: history);
      expect(history.entries, [settingsPath]);

      setWindowSize(tester, _narrow);
      await tester.pumpAndSettle();

      expect(find.byKey(QuickSearchKeys.field), findsNothing);
      expect(history.backCalls, 0);
      expect(location(), settingsPath);
    });

    testWidgets('a shared link with the marker opens the page unmarked with '
        'the search closed, and adds no history entry', (tester) async {
      history = FakeBrowserHistory(tester);
      harness = await Rig(kept: copyN).pump(
        tester,
        size: _narrow,
        location: '$settingsPath?search',
        browserHistory: history,
      );

      expect(find.byKey(QuickSearchKeys.field), findsNothing);
      expect(history.entries, [settingsPath]);
      expect(history.backCalls, 0);
      expect(location(), settingsPath);
    });

    testWidgets('a reloaded page with the search open keeps its history, and '
        'closing the search steps back to the same page', (tester) async {
      history = FakeBrowserHistory(
        tester,
        restored: ['/home', settingsPath, '$settingsPath?search'],
        restoredTagged: true,
      );
      harness = await Rig(kept: copyN).pump(
        tester,
        size: _narrow,
        location: '$settingsPath?search',
        browserHistory: history,
      );
      expect(find.byKey(QuickSearchKeys.field), findsOneWidget);
      expect(history.entries, ['/home', settingsPath, '$settingsPath?search']);
      expect(
        history.currentTagged,
        isTrue,
        reason:
            'the router\'s first report replaced the entry, so the tag '
            'is put back for the next reload',
      );

      await tester.tap(find.byKey(QuickSearchKeys.closeButton));
      await tester.pumpAndSettle();

      expect(find.byKey(QuickSearchKeys.field), findsNothing);
      expect(history.backCalls, 1);
      expect(location(), settingsPath);
      await history.pressBack();
      await tester.pumpAndSettle();
      expect(location(), '/home', reason: 'no repeated page entry');
    });

    testWidgets('a reload of a marked entry the bar did not tag opens the '
        'page unmarked with the search closed', (tester) async {
      history = FakeBrowserHistory(
        tester,
        restored: ['/home', '$settingsPath?search'],
      );
      harness = await Rig(kept: copyN).pump(
        tester,
        size: _narrow,
        location: '$settingsPath?search',
        browserHistory: history,
      );

      expect(find.byKey(QuickSearchKeys.field), findsNothing);
      expect(history.entries, ['/home', settingsPath]);
      await history.pressBack();
      await tester.pumpAndSettle();
      expect(location(), '/home');
    });

    // Pre-ship round 40: the reload's Back is guarded like any other.
    testWidgets('a wide reload whose Back is pending keeps the search closed '
        'through resizing and steps back once', (tester) async {
      history = FakeBrowserHistory(
        tester,
        restored: ['/home', settingsPath, '$settingsPath?search'],
        restoredTagged: true,
      )..holdBacks = true;
      harness = await Rig(
        kept: copyN,
      ).pump(tester, location: '$settingsPath?search', browserHistory: history);
      expect(history.backCalls, 1);

      setWindowSize(tester, _narrow);
      await tester.pumpAndSettle();
      expect(
        find.byKey(QuickSearchKeys.field),
        findsNothing,
        reason: 'the entry is being left',
      );
      setWindowSize(tester, _wide);
      await tester.pumpAndSettle();
      await history.releaseBacks();
      await tester.pumpAndSettle();

      expect(history.backCalls, 1);
      expect(location(), settingsPath);
      expect(history.current, settingsPath);
    });

    // Pre-ship round 46: the bar asks for the frame its deferred work waits
    // for, since nothing else may draw one.
    testWidgets('a wide reload steps back with no other frame drawn', (
      tester,
    ) async {
      history = FakeBrowserHistory(
        tester,
        restored: ['/home', settingsPath, '$settingsPath?search'],
        restoredTagged: true,
      );
      harness = await Rig(kept: copyN).pump(
        tester,
        location: '$settingsPath?search',
        browserHistory: history,
        settle: false,
      );
      // Draws only the frames something asked for, and runs due timers.
      for (var i = 0; i < 20; i++) {
        await tester.pump();
        await tester.binding.delayed(Duration.zero);
      }

      expect(history.backCalls, 1);
      expect(history.current, settingsPath);
    });

    testWidgets('a reloaded page with the search open on a wide window steps '
        'back over its entry', (tester) async {
      history = FakeBrowserHistory(
        tester,
        restored: ['/home', settingsPath, '$settingsPath?search'],
        restoredTagged: true,
      );
      harness = await Rig(
        kept: copyN,
      ).pump(tester, location: '$settingsPath?search', browserHistory: history);

      expect(history.backCalls, 1);
      expect(location(), settingsPath);
      expect(history.current, settingsPath);

      // Pre-ship round 43: Forward returns to the entry left, and a reload
      // there must still find the pair the bar tagged.
      await history.pressForward();
      await tester.pumpAndSettle();
      expect(history.current, '$settingsPath?search');
      expect(
        history.currentTagged,
        isTrue,
        reason:
            'the router\'s first report dropped the tag, so it is put '
            'back before stepping back',
      );
    });
  });

  // Pre-ship round 46: a close waiting for its entry to be recorded belongs
  // to that entry; a browser report onto another one decides instead.
  testWidgets('a close waiting for its entry yields to a browser Back onto '
      'another search entry', (tester) async {
    final history = FakeBrowserHistory(tester);
    final harness = await Rig(kept: copyN)
        .pump(tester, size: _narrow, browserHistory: history);
    // The home page's search entry, then the settings page after it.
    await tester.tap(find.byKey(QuickSearchKeys.openButton));
    await tester.pumpAndSettle();
    harness.router.go(settingsPath);
    await tester.pumpAndSettle();
    expect(history.entries, ['/home', '/home?search', settingsPath]);

    await tester.tap(find.byKey(QuickSearchKeys.openButton));
    // One frame: the field is built and the router reports the push, but
    // the timer that tags the entry has not run.
    await tester.pump();
    expect(history.current, '$settingsPath?search');
    await tester.tap(find.byKey(QuickSearchKeys.closeButton));
    await tester.pump();
    // Before the timer, the browser goes back twice, onto the search entry
    // of the home page.
    await history.pressBack();
    await history.pressBack();
    await tester.pumpAndSettle();

    expect(history.current, '/home?search');
    expect(history.backCalls, 0, reason: 'the stale close steps nowhere');
    expect(find.byKey(QuickSearchKeys.field), findsOneWidget);
  });

  testWidgets('Escape on the close button closes the narrow search and '
      'returns focus', (tester) async {
    await Rig(kept: copyN).pump(tester, size: _narrow);
    await tester.tap(find.byKey(QuickSearchKeys.openButton));
    await tester.pumpAndSettle();
    await typeQuery(tester, 'jita');
    // Focus leaves the field for the close button.
    Focus.of(
      tester.element(
        find.descendant(
          of: find.byKey(QuickSearchKeys.closeButton),
          matching: find.byType(Icon),
        ),
      ),
    ).requestFocus();
    await tester.pumpAndSettle();
    expect(find.byKey(QuickSearchKeys.field), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    expect(find.byKey(QuickSearchKeys.field), findsNothing);
    expect(find.byKey(QuickSearchKeys.panel), findsNothing);
    expect(
      tester
          .widget<ShellIconButton>(find.byKey(QuickSearchKeys.openButton))
          .focusNode!
          .hasPrimaryFocus,
      isTrue,
    );
  });

  testWidgets('Escape clears the inline query and keeps focus', (tester) async {
    await Rig(kept: copyN).pump(tester);
    await typeQuery(tester, 'jita');
    expect(find.byKey(QuickSearchKeys.panel), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    expect(find.byKey(QuickSearchKeys.panel), findsNothing);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      '',
    );
    expect(fieldHasFocus(tester), isTrue);
  });

  testWidgets('field, open button and results have screen-reader names', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await Rig(kept: copyN).pump(tester);
    expect(find.bySemanticsLabel('Search'), findsOneWidget);
    await typeQuery(tester, 'jita');
    expect(find.bySemanticsLabel('Search results'), findsOneWidget);
    expect(find.bySemanticsLabel('1 result'), findsOneWidget);

    await Rig(kept: copyN).pump(tester, size: _narrow);
    expect(find.bySemanticsLabel('Open search'), findsOneWidget);
    await tester.tap(find.byKey(QuickSearchKeys.openButton));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Close search'), findsOneWidget);
    semantics.dispose();
  });
}
