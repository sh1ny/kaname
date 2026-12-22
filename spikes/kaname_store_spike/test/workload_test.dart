import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kaname_store_spike/src/data.dart';
import 'package:kaname_store_spike/src/drift/drift_store.dart';
import 'package:kaname_store_spike/src/native/run_native.dart';
import 'package:kaname_store_spike/src/native/second_writer.dart';
import 'package:kaname_store_spike/src/result.dart';
import 'package:kaname_store_spike/src/serverpod/serverpod_store.dart';
import 'package:kaname_store_spike/src/store.dart';
import 'package:kaname_store_spike/src/workload.dart';
import 'package:path/path.dart' as p;

import 'fake_stores.dart';

/// Only stops a hang; a step has its own, shorter limit.
const _hangGuard = Timeout(Duration(minutes: 20));

Future<void> _deleteByHand(SpikeStore store, SpikeRecord record) async {
  final where = "title = '${record.title}'";
  switch (store) {
    case DriftStore(:final database):
      await database.customStatement('DELETE FROM records WHERE $where');
    case ServerpodStore(:final session):
      await session.db.unsafeExecute('DELETE FROM spike_record WHERE $where');
    default:
      throw ArgumentError.value(store, 'store');
  }
}

void main() {
  late Directory directory;
  setUp(() {
    directory = Directory.systemTemp.createTempSync('store-spike-workload-');
  });
  tearDown(() => directory.deleteSync(recursive: true));

  for (final candidate in candidates) {
    group(candidate.name, () {
      test('passes every step', timeout: _hangGuard, () async {
        final results = await runNative(candidate, directory);
        expect(
          [for (final r in results) '${r.label} ${r.error ?? 'passed'}'],
          [for (final step in SpikeStep.values) '${step.label} passed'],
        );
      });

      test(
        'W6 fails when an earlier row is gone',
        timeout: _hangGuard,
        () async {
          final workload = Workload(
            candidate,
            p.join(directory.path, 'missing-row.db'),
          );
          await workload.upgrade();
          final result = await workload.twoWriters((store) async {
            await writeFromTwoIsolates(store, workload.state.database);
            await _deleteByHand(store, recordOf(3));
          });
          await workload.close();
          expect(result.error, contains(recordOf(3).id));
        },
      );

      test(
        'a failing first writer ends the second one',
        timeout: _hangGuard,
        () async {
          final database = p.join(directory.path, 'failing-writer.db');
          final store = await candidate.open(database);
          // Writer a cannot add its first entry, because it is there already.
          final taken = writerEntries('a').first;
          await store.addOutboxEntry(taken);
          await expectLater(
            writeFromTwoIsolates(store, database),
            throwsA(anything),
          );
          final entries = [for (final e in await store.outbox()) e.line];
          await store.close();
          expect(entries, [taken.line, writerEntries('b').first.line]);
        },
      );
    });
  }

  test(
    'each step fails by its own check on a store that keeps nothing',
    () async {
      final workload = Workload(EmptyCandidate(), 'empty');
      final results = [
        await workload.upgrade(),
        await workload.editWithOutbox(),
        await workload.unusualText(),
        await workload.page(),
        await workload.replaceStaticData(),
        await workload.twoWriters((_) async {}),
        await workload.reopen(),
      ];
      expect(
        [for (final r in results) r.error?.split(':').take(2).join(':')],
        [
          'check failed: The upgraded records differ',
          startsWith('check failed: The failing transaction ended with null'),
          'check failed: The text differs',
          startsWith('check failed: The page has 0 IDs'),
          'check failed: The active build has no rows',
          'check failed: The database differs',
          'check failed: The database differs',
        ],
      );
    },
  );

  test('a failed step does not stop the later ones', () async {
    final results = <StepResult>[];
    final workload = Workload(MemoryCandidate(failUpgrade: true), 'memory');
    results
      ..add(await workload.upgrade())
      ..add(await workload.editWithOutbox())
      ..add(await workload.unusualText())
      ..add(await workload.page());
    expect([for (final r in results) r.passed], [false, true, true, true]);
    expect(results.first.error, contains('upgrade refused'));
  });

  test('a reader that sees a mix fails W5', () async {
    final workload = Workload(MemoryCandidate(mixBuilds: true), 'memory');
    await workload.upgrade();
    final result = await workload.replaceStaticData();
    expect(result.error, contains('A reader saw a mix'));
  });
}
