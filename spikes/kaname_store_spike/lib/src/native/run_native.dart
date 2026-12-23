/// Runs the whole workload on a native target.
library;

import 'dart:io';

import 'package:path/path.dart' as p;

import '../data.dart';
import '../drift/drift_store.dart';
import '../result.dart';
import '../serverpod/serverpod_store.dart';
import '../store.dart';
import '../workload.dart';
import 'second_writer.dart';

/// Both candidates.
const List<SpikeCandidate> candidates = [
  DriftCandidate(),
  ServerpodCandidate(),
];

/// Runs every step for [candidate] with databases in [directory].
///
/// Calls [onStep] after each step, so that a crash still leaves a trace.
Future<List<StepResult>> runNative(
  SpikeCandidate candidate,
  Directory directory, {
  void Function(StepResult result)? onStep,
}) async {
  final workload = Workload(
    candidate,
    p.join(directory.path, '${candidate.name}.db'),
  );
  final steps = <Future<StepResult> Function()>[
    workload.upgrade,
    workload.editWithOutbox,
    workload.unusualText,
    workload.page,
    workload.replaceStaticData,
    () => workload.twoWriters(
      (store) => writeFromTwoIsolates(store, workload.state.database),
    ),
    workload.reopen,
    () => workload.watch(
      SpikeStep.w8,
      watchedEntry,
      (store) => store.addOutboxEntry(watchedEntry),
    ),
    () => workload.watch(
      SpikeStep.w8b,
      otherWatchedEntry,
      (store) => addFromOtherIsolate(
        store,
        workload.state.database,
        otherWatchedEntry,
      ),
    ),
    workload.timings,
  ];
  final results = <StepResult>[];
  try {
    for (final step in steps) {
      final result = await step();
      results.add(result);
      onStep?.call(result);
    }
    return results;
  } finally {
    await workload.close();
  }
}

/// What the program can say about the device it runs on.
Map<String, Object?> deviceFacts() => {
  'operatingSystem': Platform.operatingSystem,
  'operatingSystemVersion': Platform.operatingSystemVersion,
  'processors': Platform.numberOfProcessors,
  'dart': Platform.version,
};
