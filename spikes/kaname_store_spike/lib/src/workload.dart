/// The steps that both candidates run (design D2).
library;

import 'dart:async';

import 'data.dart';
import 'result.dart';
import 'store.dart';

/// What the page hands to another tab, or to itself across a reload.
typedef WorkloadState = ({String database, Set<SpikeStep> applied});

/// Runs the steps against one candidate and keeps track of what the database
/// should hold.
///
/// A step that fails leaves the database in doubt. The next step then starts
/// with a new version 2 database that holds what the passed steps left, so one
/// fault does not look like many.
final class Workload {
  /// Creates a workload whose databases all have names that start with
  /// [_prefix].
  Workload(this.candidate, this._prefix) : _database = _prefix, _applied = {};

  /// Creates a workload on the database that another workload prepared.
  ///
  /// [tab] keeps the databases that two tabs make after a failure apart.
  Workload.attach(this.candidate, WorkloadState state, {required String tab})
    : _prefix = '${state.database}_$tab',
      _database = state.database,
      _applied = {...state.applied};

  /// The longest a step may take. It only stops a hang.
  static const Duration hangGuard = Duration(minutes: 5);

  /// The candidate under test.
  final SpikeCandidate candidate;

  final String _prefix;
  final Set<SpikeStep> _applied;
  String _database;
  SpikeStore? _store;
  int _restarts = 0;

  /// The database in use and the steps whose data it holds.
  WorkloadState get state => (database: _database, applied: {..._applied});

  /// The open store. The first call opens the database.
  Future<SpikeStore> store() async =>
      _store ??= await candidate.open(_database);

  /// Closes the store if it is open.
  Future<void> close() async {
    final store = _store;
    _store = null;
    await store?.close();
  }

  /// Runs [body] as [step] and records how it went.
  Future<StepResult> _step(
    SpikeStep step,
    Future<Map<String, Object?>> Function() body,
  ) async {
    final watch = Stopwatch()..start();
    try {
      final details = await body().timeout(hangGuard);
      _applied.add(step);
      return StepResult(
        label: step.label,
        title: step.title,
        passed: true,
        milliseconds: watch.elapsedMilliseconds,
        details: details,
      );
    } on Object catch (error, stack) {
      final result = StepResult(
        label: step.label,
        title: step.title,
        passed: false,
        milliseconds: watch.elapsedMilliseconds,
        error: error is CheckFailed
            ? 'check failed: $error'
            : '${error.runtimeType}: $error\n'
                  '${stack.toString().split('\n').take(12).join('\n')}',
      );
      await _startOver();
      return result;
    }
  }

  Future<void> _startOver() async {
    // The old store may be the thing that hangs, so nothing waits for it.
    unawaited(close().catchError((Object _) {}));
    _restarts++;
    _database = '${_prefix}_restart$_restarts';
    try {
      final fresh = await candidate.open(_database).timeout(hangGuard);
      await SpikeContents.after(_applied).writeTo(fresh).timeout(hangGuard);
      _store = fresh;
    } on Object {
      // The next step opens the database again and reports what goes wrong.
      _store = null;
    }
  }

  /// Compares the whole database, as the open store shows it, with what the
  /// passed steps left.
  Future<void> compareEverything() async {
    final actual = await SpikeContents.read(await store());
    final difference = SpikeContents.after(_applied).difference(actual);
    check(difference == null, 'The database differs: $difference');
  }

  /// W1: creates a version 1 database and opens it as version 2.
  Future<StepResult> upgrade() => _step(SpikeStep.w1, () async {
    await candidate.createVersion1(_database, versionOneRecords());
    final actual = await (await store()).records();
    final difference = lineDifference(
      [for (final record in versionOneRecords()) record.line],
      [for (final record in actual) record.line],
    );
    check(difference == null, 'The upgraded records differ: $difference');
    return {'records': actual.length};
  });

  /// W2: saves an edit with its outbox entry, then one that fails.
  Future<StepResult> editWithOutbox() => _step(SpikeStep.w2, () async {
    final store = await this.store();
    await store.editRecord(editedRecord(), editEntry);

    const deliberate = CheckFailed('thrown on purpose');
    Object? thrown;
    try {
      await store.editRecord(
        editedRecord(title: 'Must not be saved'),
        droppedEntry,
        failWith: deliberate,
      );
    } on Object catch (error) {
      thrown = error;
    }
    check(
      '$thrown'.contains(deliberate.message),
      'The failing transaction ended with $thrown',
    );

    final records = await store.records();
    final edited = records.where((r) => r.id == editedRecord().id).toList();
    check(
      edited.length == 1 && edited.single.line == editedRecord().line,
      'The edited record is ${[for (final r in edited) r.line]}',
    );
    final difference = lineDifference(
      [editEntry.line],
      [for (final entry in await store.outbox()) entry.line],
    );
    check(difference == null, 'The outbox differs: $difference');
    return {};
  });

  /// W3: saves unusual text and reads it back.
  Future<StepResult> unusualText() => _step(SpikeStep.w3, () async {
    final store = await this.store();
    await store.insertRecords(textRecords);
    final difference = lineDifference(
      [for (final record in textRecords) record.line],
      [
        for (final record in await store.records())
          if (record.owner == textRecords.first.owner) record.line,
      ],
    );
    check(difference == null, 'The text differs: $difference');
    return {};
  });

  /// W4: reads one page of one owner's records, newest first.
  Future<StepResult> page() => _step(SpikeStep.w4, () async {
    final candidates = [
      for (final record in SpikeContents.after(_applied).records)
        if (record.owner == pageOwner && record.deletedAt == null) record,
    ]..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    final expected = [for (final r in candidates.take(pageSize)) r.id];
    final actual = await (await store()).recordPage(
      owner: pageOwner,
      limit: pageSize,
    );
    check(
      actual.join('\n') == expected.join('\n'),
      'The page has ${actual.length} IDs that differ from the '
      '${expected.length} expected',
    );
    return {'matching': candidates.length, 'page': actual.length};
  });

  /// W5: replaces the active build while readers look, then fails to.
  Future<StepResult> replaceStaticData() => _step(SpikeStep.w5, () async {
    final store = await this.store();
    await store.importBuild(1, buildRows(1));
    check(await _readBuild(store) == 1, 'Build 1 is not active');

    final during = await _importWhileReading(store, 2);
    check(await _readBuild(store) == 2, 'Build 2 is not active');

    const deliberate = CheckFailed('import stopped on purpose');
    Object? thrown;
    int? duringFailed;
    try {
      await _importWhileReading(
        store,
        3,
        failWith: deliberate,
        onRead: (build) => duringFailed = build,
      );
    } on Object catch (error) {
      thrown = error;
    }
    check(
      '$thrown'.contains(deliberate.message),
      'The failing import ended with $thrown',
    );
    check(
      duringFailed == 2,
      'During the failed import a reader saw build $duringFailed',
    );
    check(await _readBuild(store) == 2, 'The failed import changed the build');
    return {'readDuringImport': during};
  });

  /// Reads the active build and checks that its rows are all of one build.
  Future<int> _readBuild(SpikeStore store) async {
    final rows = await store.activeBuildRows();
    check(rows.isNotEmpty, 'The active build has no rows');
    final build = rows.first.buildId;
    final difference = lineDifference(
      [for (final row in buildRows(build)) row.line],
      [for (final row in rows) row.line],
    );
    check(difference == null, 'A reader saw a mix: $difference');
    return build;
  }

  /// Imports [build] and starts a read once half of its rows are written.
  ///
  /// The read starts outside the transaction. It may finish before the import
  /// does or wait for it.
  Future<int> _importWhileReading(
    SpikeStore store,
    int build, {
    Object? failWith,
    void Function(int build)? onRead,
  }) async {
    final halfway = Completer<void>();
    final reading = Completer<void>();
    final import = store.importBuild(
      build,
      buildRows(build),
      halfway: () async {
        halfway.complete();
        await reading.future;
      },
      failWith: failWith,
    );
    // An import that fails before halfway must not leave this waiting.
    await Future.any([halfway.future, import]);
    final read = _readBuild(store);
    reading.complete();
    // Either may fail; both must be finished before the next step.
    final readResult = await read.then<Object>((b) => b, onError: _asFailure);
    final importResult = await import.then<Object?>(
      (_) => null,
      onError: _asFailure,
    );
    if (readResult is _Failure) readResult.rethrowIt();
    onRead?.call(readResult as int);
    if (importResult is _Failure) importResult.rethrowIt();
    check(
      readResult == build || readResult == build - 1,
      'During the import a reader saw build $readResult',
    );
    return readResult as int;
  }

  /// W6: lets [writeTogether] add the entries of both writers, then compares
  /// the whole database.
  ///
  /// [writeTogether] returns once both writers are done.
  Future<StepResult> twoWriters(
    Future<void> Function(SpikeStore store) writeTogether,
  ) => _step(SpikeStep.w6, () async {
    final store = await this.store();
    await writeTogether(store);
    _applied.add(SpikeStep.w6);
    try {
      await compareEverything();
    } on Object {
      _applied.remove(SpikeStep.w6);
      rethrow;
    }
    final writers = [
      for (final entry in await store.outbox())
        if (entry.writer case 'a' || 'b') entry.writer,
    ];
    return {
      'entries': writers.length,
      // How often the other writer's entry came next. It shows the overlap;
      // no check depends on it.
      'writerChanges': [
        for (var i = 1; i < writers.length; i++)
          if (writers[i] != writers[i - 1]) i,
      ].length,
    };
  });

  /// W7: opens the database again and compares all of it.
  Future<StepResult> reopen() => _step(SpikeStep.w7, () async {
    await close();
    await compareEverything();
    return {
      'comparedAfter': [for (final step in _applied) step.label],
    };
  });

  /// W8 and W8b: watches the outbox while [add] adds [entry].
  Future<StepResult> watch(
    SpikeStep step,
    OutboxEntry entry,
    Future<void> Function(SpikeStore store) add,
  ) => _step(step, () async {
    final store = await this.store();
    final watching = Completer<void>();
    final seen = Completer<void>();
    void fail(Object error, StackTrace stack) {
      if (!watching.isCompleted) watching.completeError(error, stack);
      if (!seen.isCompleted) seen.completeError(error, stack);
    }

    // A failure of the watch while `add` runs is reported by `seen` below.
    seen.future.ignore();
    final subscription = store.watchOutbox().listen((entries) {
      if (!watching.isCompleted) watching.complete();
      final found = entries.any((e) => e.entryId == entry.entryId);
      if (found && !seen.isCompleted) seen.complete();
    }, onError: fail);
    try {
      await watching.future;
      await add(store);
      await seen.future;
    } finally {
      await subscription.cancel();
    }
    return {};
  });

  /// Measures the import, the page query and single-row transactions.
  ///
  /// Each is measured five times after one warm-up, in a database of its own.
  /// Nothing here can fail for being slow.
  Future<StepResult> timings() => _step(SpikeStep.timings, () async {
    final store = await candidate.open('${_prefix}_timings');
    try {
      await store.insertRecords(versionOneRecords());
      Future<List<int>> measure(Future<void> Function(int run) body) async {
        final times = <int>[];
        for (var run = 0; run < 6; run++) {
          final watch = Stopwatch()..start();
          await body(run);
          if (run > 0) times.add(watch.elapsedMicroseconds);
        }
        return times;
      }

      final builds = [for (var b = 1; b <= 6; b++) buildRows(b)];
      return {
        'unit': 'microseconds',
        'importBuild': await measure(
          (run) => store.importBuild(run + 1, builds[run]),
        ),
        'recordPage': await measure(
          (_) => store.recordPage(owner: pageOwner, limit: pageSize),
        ),
        'singleRowTransactions': await measure((run) async {
          for (var n = 0; n < 100; n++) {
            await store.addOutboxEntry(outboxEntryOf('time', run * 100 + n));
          }
        }),
      };
    } finally {
      await store.close();
    }
  });
}

/// Adds [entries] so that the first is saved before the other writer goes on.
///
/// Calls [firstSaved] after the first entry and goes on when it completes.
Future<void> writeAfterMeeting(
  SpikeStore store,
  List<OutboxEntry> entries,
  Future<void> Function() firstSaved,
) async {
  await store.addOutboxEntry(entries.first);
  await firstSaved();
  for (final entry in entries.skip(1)) {
    await store.addOutboxEntry(entry);
  }
}

final class _Failure {
  const _Failure(this.error, this.stack);

  final Object error;
  final StackTrace stack;

  Never rethrowIt() => Error.throwWithStackTrace(error, stack);
}

_Failure _asFailure(Object error, StackTrace stack) => _Failure(error, stack);
