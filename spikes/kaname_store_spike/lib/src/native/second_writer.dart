/// The second writer of W6 and W8b on native targets: another isolate.
library;

import 'dart:async';
import 'dart:isolate';

import 'package:drift/isolate.dart';

import '../data.dart';
import '../drift/drift_store.dart';
import '../drift/spike_database.dart';
import '../serverpod/serverpod_store.dart';
import '../store.dart';
import '../workload.dart';

/// Opens the store inside the other isolate.
typedef StoreOpener = Future<SpikeStore> Function();

/// How another isolate reaches [database], which [store] has open here.
///
/// Drift documents a connection that sends the other isolate's statements to
/// the one owner. Serverpod's session is opened again on the same file, which
/// sqlite_async supports from several isolates.
Future<StoreOpener> openerFor(SpikeStore store, String database) async =>
    switch (store) {
      DriftStore(database: final drift) => _driftOpener(
        await drift.serializableConnection(),
      ),
      ServerpodStore() => _serverpodOpener(database),
      _ => throw ArgumentError.value(store, 'store', 'has no second isolate'),
    };

// These are separate functions so that the closures sent to the isolate hold
// nothing else.
StoreOpener _driftOpener(DriftIsolate isolate) =>
    () async => DriftStore(SpikeDatabase(await isolate.connect()));

StoreOpener _serverpodOpener(String database) =>
    () => const ServerpodCandidate().open(database);

/// Adds the entries of writer a here and those of writer b in another isolate.
///
/// Each writer saves one entry and waits for the other's first entry before it
/// goes on. Completes, also with an error, once neither writes any more and the
/// other isolate has closed its store.
Future<void> writeFromTwoIsolates(SpikeStore store, String database) async {
  final writer = await _SecondIsolate.start(
    await openerFor(store, database),
    writerEntries('b'),
  );
  writer.go();
  final writerA = writeAfterMeeting(store, writerEntries('a'), () async {
    await writer.firstSaved;
    writer.go();
  });
  try {
    await Future.wait([writer.done, writerA], eagerError: true);
  } on Object {
    writer.stop();
    await writer.exited;
    await writerA.then((_) {}, onError: (Object _) {});
    rethrow;
  }
}

/// Adds [entry] from another isolate.
Future<void> addFromOtherIsolate(
  SpikeStore store,
  String database,
  OutboxEntry entry,
) async {
  final writer = await _SecondIsolate.start(await openerFor(store, database), [
    entry,
  ]);
  writer
    ..go()
    ..go();
  await writer.done;
}

/// Another isolate that has the store open and waits to be told to go on.
final class _SecondIsolate {
  _SecondIsolate._(this._goOn, this.firstSaved, this.done, this.exited);

  final SendPort _goOn;

  /// Completes when its first entry is saved.
  final Future<void> firstSaved;

  /// Completes when all its entries are saved and its store is closed.
  final Future<void> done;

  /// Completes when it has ended, whether it failed or not.
  final Future<void> exited;

  /// Lets it pass its next stop: before the first entry, then after it.
  void go() => _goOn.send(true);

  /// Makes it close its store and end at its next stop.
  void stop() => _goOn.send(false);

  static Future<_SecondIsolate> start(
    StoreOpener open,
    List<OutboxEntry> entries,
  ) async {
    final messages = ReceivePort();
    final ready = Completer<SendPort>();
    final firstSaved = Completer<void>()..future.ignore();
    final done = Completer<void>()..future.ignore();
    final exited = Completer<void>();
    messages.listen((message) {
      switch (message) {
        case final SendPort port:
          ready.complete(port);
        case 'first saved':
          firstSaved.complete();
        // The isolate's exit message, or [error, stack] from an error.
        case null:
          messages.close();
          exited.complete();
          if (!done.isCompleted) done.complete();
        case [final Object error, final Object? stack]:
          final trace = StackTrace.fromString('$stack');
          final failure = RemoteError('$error', '$trace');
          for (final waiting in <Completer<Object?>>[ready, firstSaved, done]) {
            if (!waiting.isCompleted) waiting.completeError(failure, trace);
          }
      }
    });
    await Isolate.spawn(
      _run,
      (open: open, entries: entries, reply: messages.sendPort),
      onError: messages.sendPort,
      onExit: messages.sendPort,
      debugName: 'second writer',
    );
    return _SecondIsolate._(
      await ready.future,
      firstSaved.future,
      done.future,
      exited.future,
    );
  }

  static Future<void> _run(
    ({StoreOpener open, List<OutboxEntry> entries, SendPort reply}) job,
  ) async {
    final goOn = ReceivePort();
    final stops = StreamIterator(goOn);
    Future<void> waitForGo() async {
      await stops.moveNext();
      if (stops.current == false) throw StateError('The first writer failed');
    }

    final store = await job.open();
    try {
      job.reply.send(goOn.sendPort);
      await waitForGo();
      await writeAfterMeeting(store, job.entries, () async {
        job.reply.send('first saved');
        await waitForGo();
      });
    } finally {
      await store.close();
      goOn.close();
    }
  }
}
