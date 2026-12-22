/// Runs the workload inside the Flutter app of a native target.
library;

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../result.dart';
import 'handover.dart';
import 'run_native.dart';

/// Runs both candidates in the app's own data folder.
///
/// Gives [print] a line for each step and each candidate's report for the
/// host. Returns the failed steps.
Future<List<String>> runInApp(void Function(String line) print) async {
  final support = await getApplicationSupportDirectory();
  support.createSync(recursive: true);
  final databases = support.createTempSync('store-spike-');
  final failures = <String>[];
  try {
    for (final candidate in candidates) {
      final steps = await runNative(
        candidate,
        databases,
        onStep: (step) {
          final line =
              '${candidate.name} ${step.label}: ${step.error ?? 'passed'}';
          print(line);
          if (!step.passed) failures.add(line);
        },
      );
      reportLines(
        runReport(
          candidate: candidate.name,
          buildMode: kReleaseMode
              ? 'release'
              : kProfileMode
              ? 'profile'
              : 'debug',
          device: deviceFacts(),
          steps: steps,
        ),
      ).forEach(print);
    }
  } finally {
    try {
      databases.deleteSync(recursive: true);
    } on FileSystemException catch (error) {
      // Windows refuses while a failed step still has a database open.
      print('Could not delete the databases: $error');
    }
  }
  return failures;
}
