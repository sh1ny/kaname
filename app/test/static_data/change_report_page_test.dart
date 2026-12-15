import 'dart:async';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:kaname_app/settings/settings_sections.dart';
import 'package:kaname_app/settings/ui/change_report_page.dart';
import 'package:kaname_app/shell/ui/shell_keys.dart';
import 'package:kaname_app/static_data/data/report_client.dart';
import 'package:kaname_client/kaname_client.dart';
import 'package:material_ui/material_ui.dart';

import '../support/install_admin_harness.dart';
import '../support/pump_shell.dart';

class _Client implements StaticDataReportClient {
  _Client(this.answers);
  final List<ReportRead> answers;
  int reads = 0;
  @override
  Future<ReportRead> read() async =>
      answers[(reads++).clamp(0, answers.length - 1)];
}

class _StallingClient implements StaticDataReportClient {
  final first = Completer<ReportRead>();
  int reads = 0;

  @override
  Future<ReportRead> read() {
    reads++;
    return reads == 1 ? first.future : Future.value(_ready(_file()));
  }
}

StaticDataReportChanges _changes(
  int count,
  List<String> keys, {
  bool cutOff = false,
}) => StaticDataReportChanges(count: count, keys: keys, cutOff: cutOff);

StaticDataReportFile _file({
  String name = 'types',
  List<String> keys = const ['key-1'],
  int count = 3,
  bool cutOff = false,
  String field = 'volume',
  bool fieldsCutOff = false,
}) => StaticDataReportFile(
  file: name,
  status: StaticDataReportFileStatus.both,
  added: _changes(2, ['added-1', 'added-2']),
  removed: _changes(1, ['removed-1']),
  changed: _changes(count, keys, cutOff: cutOff),
  changedFields: {field: 3},
  changedFieldCount: 1,
  changedFieldsCutOff: fieldsCutOff,
);

ReportRead _ready(StaticDataReportFile file) => ReportReceived(
  StaticDataChangeReport(
    outcome: StaticDataReportOutcome.reportReady,
    activeBuild: 12,
    fromBuild: 11,
    toBuild: 12,
    files: [file],
  ),
);

Future<ShellHarness> _pump(
  WidgetTester tester,
  StaticDataReportClient client, {
  Size size = const Size(800, 900),
}) async {
  late ShellHarness result;
  await withInstallAdmin(
    tester,
    location: adminStaticDataReportPath,
    grants: ['static-data.admin'],
    size: size,
    reportClient: client,
    run: (fixture) async {
      result = fixture.shell;
    },
  );
  return result;
}

Future<void> _open(WidgetTester tester, String file) async {
  await tester.tap(find.text(file));
  await tester.pumpAndSettle();
}

Future<void> _scrollTo(WidgetTester tester, Finder target) async {
  await tester.scrollUntilVisible(
    target,
    400,
    scrollable: find
        .descendant(
          of: find.byType(CustomScrollView),
          matching: find.byType(Scrollable),
        )
        .last,
    maxScrolls: 300,
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Report shown', (tester) async {
    final client = _Client([_ready(_file())]);
    await _pump(tester, client);
    expect(
      find.text('Build 11 compared with build 12, the active one.'),
      findsOneWidget,
    );
    expect(find.text('types'), findsOneWidget);
    expect(find.text('2'), findsWidgets);
    expect(find.text('1'), findsWidgets);
    expect(find.text('3'), findsWidgets);
    await _open(tester, 'types');
    await _scrollTo(tester, find.text('volume'));
    expect(find.text('volume'), findsOneWidget);
    await _scrollTo(tester, find.text('key-1'));
    expect(find.text('key-1'), findsOneWidget);
    expect(client.reads, 1);
  });

  testWidgets('The report contains a corporation record change', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    try {
      final client = _Client([
        ReportReceived(
          StaticDataChangeReport(
            outcome: StaticDataReportOutcome.reportReady,
            activeBuild: 11,
            fromBuild: 11,
            toBuild: 12,
            files: [
              _file(
                name: 'npcCorporations.jsonl',
                keys: ['98000003'],
                field: 'description',
              ),
              _file(name: 'alliances.jsonl', keys: ['99000009']),
              _file(keys: ['12345']),
            ],
          ),
        ),
      ]);
      await _pump(tester, client, size: const Size(1440, 900));
      expect(
        find.text('Build 11, the active one, compared with build 12.'),
        findsOneWidget,
      );
      for (final (file, id) in [
        ('npcCorporations', '98000003'),
        ('alliances', '99000009'),
      ]) {
        await tester.tap(find.text(file));
        await tester.pumpAndSettle();
        expect(
          find.text(
            "These records are corporations or alliances. Kaname counts them but doesn't list their numbers.",
          ),
          findsOneWidget,
        );
        expect(
          find.text(file == 'npcCorporations' ? 'description' : 'volume'),
          findsOneWidget,
        );
        expect(find.text(id), findsNothing);
        expect(find.bySemanticsLabel(id), findsNothing);
        await tester.tap(find.byTooltip('Close'));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('types'));
      await tester.pumpAndSettle();
      await _scrollTo(tester, find.text('12345'));
      expect(find.text('12345'), findsOneWidget);
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('Keys cut off', (tester) async {
    final keys = List.generate(1000, (i) => 'changed-key-$i');
    await _pump(
      tester,
      _Client([
        _ready(
          _file(keys: keys, count: 5000, cutOff: true, fieldsCutOff: true),
        ),
      ]),
    );
    expect(find.text('5,000'), findsOneWidget);
    await _open(tester, 'types');
    expect(find.text('Only some changed fields are listed.'), findsOneWidget);
    await _scrollTo(tester, find.text('Changed keys (5000)'));
    expect(
      find.text('Only the first 1,000 record numbers are listed.'),
      findsOneWidget,
    );
    await _scrollTo(tester, find.text('changed-key-999'));
    expect(find.text('changed-key-999'), findsOneWidget);
  });

  testWidgets('No report', (tester) async {
    for (final (outcome, message) in [
      (StaticDataReportOutcome.noPreviousBuild, 'Nothing to compare yet'),
      (StaticDataReportOutcome.reportMissing, 'No report was saved'),
      (StaticDataReportOutcome.comparisonFailed, 'The comparison failed'),
      (
        StaticDataReportOutcome.reportTooLarge,
        'The report is too large to show',
      ),
    ]) {
      await _pump(
        tester,
        _Client([
          ReportReceived(
            StaticDataChangeReport(
              outcome: outcome,
              reason: PublicReason.timedOut,
            ),
          ),
        ]),
      );
      expect(find.text(message), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('Server unreachable', (tester) async {
    for (final answer in [
      const ReportUnavailable(),
      ReportReceived(
        StaticDataChangeReport(outcome: StaticDataReportOutcome.reportBusy),
      ),
    ]) {
      final client = _Client([answer, _ready(_file())]);
      await _pump(tester, client);
      expect(find.text("Kaname couldn't load the report."), findsOneWidget);
      expect(find.text('No report was saved'), findsNothing);
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('types'), findsOneWidget);
      expect(client.reads, 2);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('Narrow window', (tester) async {
    final name = 'f' * 120;
    final field = 'v' * 120;
    await _pump(
      tester,
      _Client([_ready(_file(name: name, field: field))]),
      size: const Size(390, 800),
    );
    await _open(tester, name);
    await _scrollTo(tester, find.text(field));
    expect(tester.takeException(), isNull);
    expect(
      tester
          .widgetList<Scrollable>(find.byType(Scrollable))
          .every((s) => s.axis == Axis.vertical),
      isTrue,
    );
  });

  testWidgets('Long key lists', (tester) async {
    final keys = List.generate(20000, (i) => 'long-key-$i');
    await _pump(
      tester,
      _Client([_ready(_file(keys: keys, count: keys.length))]),
    );
    expect(find.text('20,000'), findsOneWidget);
    await _open(tester, 'types');
    expect(find.text('long-key-19999'), findsNothing);
    await _scrollTo(tester, find.text('Changed keys (20000)'));
    expect(find.text('long-key-19999'), findsNothing);
    await _scrollTo(tester, find.text('long-key-0'));
    expect(find.text('long-key-0'), findsOneWidget);
  });

  testWidgets('Report request stalls', (tester) async {
    final client = _StallingClient();
    await _pump(tester, client);
    expect(find.text('Loading the report'), findsOneWidget);
    client.first.complete(const ReportUnavailable());
    await tester.pumpAndSettle();
    expect(find.text("Kaname couldn't load the report."), findsOneWidget);
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('types'), findsOneWidget);
    expect(client.reads, 2);
  });

  for (final (caption, size) in [
    ('beside', const Size(1440, 900)),
    ('over', const Size(390, 844)),
  ]) {
    testWidgets(
      'A file opens $caption the report and restores keyboard focus on close',
      (tester) async {
        final harness = await _pump(
          tester,
          _Client([_ready(_file())]),
          size: size,
        );
        final row = tester.getRect(find.text('types'));
        await _open(tester, 'types');
        final headings = find.text('types');
        if (caption == 'beside') {
          expect(headings, findsNWidgets(2));
          expect(tester.getTopLeft(headings.last).dx, greaterThan(row.left));
        } else {
          expect(headings, findsOneWidget);
          expect(find.text('File'), findsNothing);
        }
        expect(
          harness.router.routerDelegate.currentConfiguration.uri.path,
          adminStaticDataReportPath,
        );
        await tester.tap(find.byTooltip('Close'));
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(
          find.byTooltip('Close'),
          findsOneWidget,
          reason: 'Close returns to the file row',
        );
      },
    );
  }

  testWidgets(
    'Opened by its address, the report marks Static data as current',
    (tester) async {
      final client = _Client([_ready(_file())]);
      await withInstallAdmin(
        tester,
        location: adminStaticDataReportPath,
        grants: ['static-data.admin'],
        reportClient: client,
        run: (f) async {
          await tester.pumpAndSettle();
          final parent = find.byKey(const ValueKey(adminStaticDataPath));
          expect(
            find.ancestor(
              of: parent,
              matching: find.byWidgetPredicate(
                (w) => w is Semantics && w.properties.selected == true,
              ),
            ),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey(adminStaticDataReportPath)),
            findsNothing,
          );
          expect(client.reads, 1);
          expect(f.status.calls, isEmpty);
          await tester.tap(parent);
          await tester.pumpAndSettle();
          expect(
            f.shell.router.routerDelegate.state.uri.path,
            adminStaticDataPath,
          );
          expect(f.status.calls, hasLength(1));
        },
      );
    },
  );

  testWidgets(
    'Phone report has one focused title and a full-size file target',
    (tester) async {
      await _pump(
        tester,
        _Client([_ready(_file())]),
        size: const Size(390, 844),
      );
      expect(find.text('What changed'), findsOneWidget);
      final title = find.byKey(ShellKeys.pageTitle);
      expect(Focus.of(tester.element(title)).hasPrimaryFocus, isTrue);
      final file = find.byKey(const ValueKey('types'));
      expect(tester.getSize(file).height, greaterThanOrEqualTo(48));
      await _open(tester, 'types');
      final close = find.byTooltip('Close');
      expect(tester.getSize(close).height, greaterThanOrEqualTo(48));
    },
  );

  testWidgets('Back from the report on a phone opens and refreshes builds', (
    tester,
  ) async {
    final client = _Client([_ready(_file())]);
    await withInstallAdmin(
      tester,
      location: adminStaticDataReportPath,
      grants: ['static-data.admin'],
      reportClient: client,
      size: const Size(390, 844),
      run: (f) async {
        await tester.pumpAndSettle();
        expect(f.status.calls, isEmpty);
        await tester.tap(find.text('Back to Static data'));
        await tester.pumpAndSettle();
        expect(
          f.shell.router.routerDelegate.state.uri.path,
          adminStaticDataPath,
        );
        expect(f.status.calls, hasLength(1));
      },
    );
  });

  testWidgets('A previous viewer cannot repopulate the change report', (
    tester,
  ) async {
    final client = _StallingClient();
    await withInstallAdmin(
      tester,
      location: adminStaticDataReportPath,
      grants: ['static-data.admin'],
      reportClient: client,
      run: (fixture) async {
        expect(client.reads, 1);
        await fixture.replaceViewer();
        await tester.pumpAndSettle();
        expect(find.text('types'), findsOneWidget);
        expect(client.reads, 2);
        client.first.complete(_ready(_file(name: 'Earlier file')));
        await tester.pumpAndSettle();
        expect(find.text('Earlier file'), findsNothing);
        expect(find.text('types'), findsOneWidget);
      },
    );
  });

  testWidgets('The old bookmark needs a confirmed static-data grant', (
    tester,
  ) async {
    final client = _Client([_ready(_file())]);
    final harness = await pumpShell(
      tester,
      location: legacyStaticDataReportPath,
      size: const Size(1440, 900),
      reportClient: client,
    );
    expect(
      harness.router.routeInformationProvider.value.uri.path,
      adminStaticDataReportPath,
    );
    expect(find.byType(ChangeReportPage), findsNothing);
    expect(client.reads, 0);
  });
}
