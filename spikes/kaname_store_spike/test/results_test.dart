import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kaname_store_spike/src/data.dart';
import 'package:kaname_store_spike/src/native/handover.dart';
import 'package:kaname_store_spike/src/native/run_native.dart';
import 'package:kaname_store_spike/src/result.dart';

import '../tool/src/results.dart';
import 'fake_stores.dart';

const _host = (
  commit: 'abc',
  runUrl: 'https://example.com/runs/1',
  machine: 'a machine',
  packages: {'drift': '1.0.0'},
);

void main() {
  late Directory directory;
  setUp(() {
    directory = Directory.systemTemp.createTempSync('store-spike-results-');
  });
  tearDown(() => directory.deleteSync(recursive: true));

  test('a failed step still leaves a file that lists the later ones', () async {
    final report = runReport(
      candidate: 'memory',
      buildMode: 'debug',
      device: deviceFacts(),
      steps: await runNative(MemoryCandidate(failUpgrade: true), directory),
    );
    final reader = ReportReader();
    expect(reader.add('a line of the test'), isFalse);
    // A device log puts its own text in front.
    reportLines(report).map((line) => 'I/flutter: $line').forEach(reader.add);
    final received = reader.reports['memory']!;
    final file = writeResultFile(
      directory,
      report: received,
      target: 'here',
      command: 'run it',
      host: _host,
    );

    final written = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
    expect(written.values, everyElement(isNotNull));
    final steps = [
      for (final step in written['steps']! as List<Object?>)
        StepResult.fromJson(step! as Map<String, Object?>),
    ];
    expect(
      [for (final step in steps) step.label],
      [
        for (final step in SpikeStep.values)
          if (step != SpikeStep.timings) step.label,
      ],
    );
    expect(steps.first.error, contains('upgrade refused'));
    expect(steps[1].passed, isTrue);
    expect(allPassed(received), isFalse);
    expect(
      (written['timings']! as Map<String, Object?>)['recordPage'],
      hasLength(5),
    );
  });

  test('a report with a missing part counts as none', () {
    final lines = reportLines({'candidate': 'drift', 'text': 'x' * 2000});
    final reader = ReportReader();
    lines.skip(1).forEach(reader.add);
    expect(reader.reports, isEmpty);
    reader.add(lines.first);
    expect(reader.reports.keys, ['drift']);
  });

  test('package versions come from the lock file', () {
    final lock = StringBuffer('packages:\n');
    for (final (index, name) in reportedPackages.indexed) {
      lock.write('  $name:\n    version: "$index.0.0"\n');
    }
    expect(packageVersions('$lock')['drift_dev'], '1.0.0');
    expect(() => packageVersions('packages: {}'), throwsFormatException);
  });

  test('W9 needs a right answer where the browser saves and where not', () {
    Map<String, Object?> run(
      bool says,
      List<bool?> found, {
      String? openError,
    }) => {
      'canSave': says,
      'openError': openError,
      'writeError': null,
      'afterReload': [
        for (final found in found)
          found == null ? {'error': 'timeout'} : {'found': found},
      ],
    };
    final saved = run(true, [true, true]);
    final lost = run(false, [false, false]);
    final refused = run(false, [null, null], openError: 'SecurityError: no');
    for (final blocked in [lost, refused]) {
      expect(savingVerdict(normal: saved, blocked: blocked), SavingVerdict.met);
    }
    // A miss after either reload counts, also when the other found the row.
    for (final found in [
      [false, false],
      [false, true],
      [true, false],
    ]) {
      final wrong = run(true, found);
      expect(savingVerdict(normal: wrong, blocked: lost), SavingVerdict.notMet);
      expect(
        savingVerdict(normal: saved, blocked: wrong),
        SavingVerdict.notMet,
      );
    }
    for (final blocked in [
      null,
      saved,
      run(false, [true, true]),
      // Nothing was written, so the missing row proves nothing.
      run(false, [false, false], openError: 'LinkError: no such import'),
      run(false, [null, null]),
    ]) {
      expect(
        savingVerdict(normal: saved, blocked: blocked),
        SavingVerdict.unproven,
      );
    }
    expect(
      savingVerdict(normal: run(true, [null, true]), blocked: lost),
      SavingVerdict.unproven,
    );
  });
}
