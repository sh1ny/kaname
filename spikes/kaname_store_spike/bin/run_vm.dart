/// Runs the workload in plain Dart, without Flutter (requirement H9).
///
///     dart run bin/run_vm.dart
library;

import 'dart:io';

import 'package:kaname_store_spike/src/native/run_native.dart';
import 'package:kaname_store_spike/src/result.dart';
import 'package:path/path.dart' as p;

import '../tool/src/results.dart';

Future<void> main() async {
  final package = p.dirname(p.dirname(p.fromUri(Platform.script)));
  final host = await readHostFacts(package);
  final databases = Directory.systemTemp.createTempSync('store-spike-vm-');
  try {
    for (final candidate in candidates) {
      stdout.writeln(candidate.name);
      final steps = await runNative(
        candidate,
        databases,
        onStep: (step) =>
            stdout.writeln('  ${step.label}: ${step.error ?? 'passed'}'),
      );
      final report = runReport(
        candidate: candidate.name,
        buildMode: 'dart run (JIT)',
        device: deviceFacts(),
        steps: steps,
      );
      final file = writeResultFile(
        Directory(p.join(package, 'results')),
        report: report,
        target: 'vm-${Platform.operatingSystem}',
        command: 'dart run bin/run_vm.dart',
        host: host,
      );
      stdout.writeln('  wrote ${p.relative(file.path)}');
      if (!allPassed(report)) exitCode = 1;
    }
  } finally {
    databases.deleteSync(recursive: true);
  }
}
