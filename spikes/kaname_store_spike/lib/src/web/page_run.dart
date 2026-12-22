/// The workload in a browser tab, one command at a time (design D4).
library;

import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import '../data.dart';
import '../drift/connection_web.dart';
import '../drift/drift_store.dart';
import '../result.dart';
import '../serverpod/serverpod_store.dart';
import '../store.dart';
import '../workload.dart';

/// Runs the commands that the browser runner gives this tab.
///
/// The first tab is writer a of W6 and does all the checking. The second tab
/// is writer b. The runner starts both before it asks either to write, so
/// each hears what the other says.
final class PageRun {
  late SpikeCandidate _candidate;
  late Workload _workload;
  _OtherTab? _otherTab;

  /// Runs [command] and returns its answer as JSON.
  Future<Map<String, Object?>> run(Map<String, Object?> command) async {
    switch (command) {
      case {'do': 'start', 'candidate': final String candidate}:
        _candidate = switch (candidate) {
          'drift' => const DriftCandidate(),
          'serverpod' => const ServerpodCandidate(),
          _ => throw ArgumentError.value(candidate, 'candidate'),
        };
        await _start(command);
        return {
          'state': _state(),
          'renderer': const bool.fromEnvironment('dart.tool.dart2wasm')
              ? 'wasm'
              : 'JavaScript',
        };
      case {'do': 'ask to save'}:
        return _askToSave();
      case {'do': 'look for the saved row'}:
        final records = await (await _workload.store()).records();
        return {'found': records.any((r) => r.id == recordOf(1).id)};
      case {'do': 'write as b'}:
        final store = await _workload.store();
        await _otherTab!.telling(() async {
          await writeAfterMeeting(store, writerEntries('b'), () async {
            _otherTab!.say('b saved');
            await _otherTab!.hears('a saved');
          });
          _otherTab!.say('b done');
        });
        return {};
      case {'do': 'add when asked'}:
        await _otherTab!.hears('add');
        await _otherTab!.telling(() async {
          await (await _workload.store()).addOutboxEntry(otherWatchedEntry);
          _otherTab!.say('added');
        });
        return {};
      case {'do': 'step', 'step': final String step}:
        final result = await _step(SpikeStep.parse(step));
        return {
          'step': result.toJson(),
          'state': _state(),
          'driftStorage': driftStorage,
        };
      default:
        throw ArgumentError.value(command, 'command');
    }
  }

  Future<void> _start(Map<String, Object?> command) async {
    if (_otherTab case final earlier?) {
      _otherTab = null;
      earlier.close();
      await _workload.close();
    }
    switch (command) {
      case {
        'state': {
          'database': final String database,
          'applied': final List<Object?> applied,
        },
      }:
        _workload = Workload.attach(_candidate, (
          database: database,
          applied: {
            for (final step in applied) SpikeStep.parse(step! as String),
          },
        ));
        // Opened now, so that no tab opens the database while another writes.
        await _workload.store();
        _otherTab = _OtherTab(database);
      case {'prefix': final String prefix}:
        _workload = Workload(_candidate, prefix);
        // A profile that blocks site data blocks the channel as well.
        if (command['alone'] != true) _otherTab = _OtherTab(prefix);
      default:
        throw ArgumentError.value(command, 'command');
    }
  }

  Map<String, Object?> _state() {
    final (:database, :applied) = _workload.state;
    return {
      'database': database,
      'applied': [for (final step in applied) step.label],
    };
  }

  Future<StepResult> _step(SpikeStep step) {
    final otherTab = _otherTab!;
    return switch (step) {
      SpikeStep.w1 => _workload.upgrade(),
      SpikeStep.w2 => _workload.editWithOutbox(),
      SpikeStep.w3 => _workload.unusualText(),
      SpikeStep.w4 => _workload.page(),
      SpikeStep.w5 => _workload.replaceStaticData(),
      SpikeStep.w6 => _workload.twoWriters(
        (store) => otherTab.telling(
          () => Future.wait([
            otherTab.hears('b done'),
            writeAfterMeeting(store, writerEntries('a'), () async {
              otherTab.say('a saved');
              await otherTab.hears('b saved');
            }),
          ], eagerError: true),
        ),
      ),
      SpikeStep.w7 => _workload.reopen(),
      SpikeStep.w8 => _workload.watch(
        step,
        watchedEntry,
        (store) => store.addOutboxEntry(watchedEntry),
      ),
      SpikeStep.w8b => _workload.watch(step, otherWatchedEntry, (_) async {
        otherTab.say('add');
        await otherTab.hears('added');
      }),
      SpikeStep.timings => _workload.timings(),
    };
  }

  /// The first half of W9: asks whether the browser can save, then writes.
  Future<Map<String, Object?>> _askToSave() async {
    SpikeStore? store;
    String? openError;
    try {
      store = await _workload.store();
    } on Object catch (error) {
      openError = '$error';
    }
    final SaveAnswer answer = switch (_candidate) {
      _ when openError != null => (
        canSave: false,
        how: 'the database refused to open',
      ),
      DriftCandidate() => (
        canSave: driftStorage != 'inMemory',
        how: 'drift reports its storage as $driftStorage',
      ),
      _ => await _tryIndexedDb(),
    };
    String? writeError;
    if (store != null) {
      try {
        await store.insertRecords([recordOf(1)]);
      } on Object catch (error) {
        writeError = '$error';
      }
    }
    return {
      'canSave': answer.canSave,
      'how': answer.how,
      'openError': openError,
      'writeError': writeError,
    };
  }
}

/// Saves a value in IndexedDB, for a candidate that does not say whether it
/// can save.
Future<SaveAnswer> _tryIndexedDb() async {
  const name = 'store-spike-can-save';
  try {
    final open = web.window.indexedDB.open(name);
    open.onupgradeneeded = (web.Event _) {
      (open.result! as web.IDBDatabase).createObjectStore('values');
    }.toJS;
    final database = await _done(open) as web.IDBDatabase;
    final store = database
        .transaction('values'.toJS, 'readwrite')
        .objectStore('values');
    await _done(store.put('value'.toJS, 'key'.toJS));
    database.close();
    await _done(web.window.indexedDB.deleteDatabase(name));
    return (canSave: true, how: 'a test value could be saved in IndexedDB');
  } on Object catch (error) {
    return (canSave: false, how: 'IndexedDB refused a test value: $error');
  }
}

Future<JSAny?> _done(web.IDBRequest request) {
  final done = Completer<JSAny?>();
  request
    ..onsuccess = (web.Event _) {
      done.complete(request.result);
    }.toJS
    ..onerror = (web.Event _) {
      done.completeError(StateError('${request.error?.message}'));
    }.toJS;
  return done.future;
}

/// The other tab on the same database.
final class _OtherTab {
  _OtherTab(String database)
    : _channel = web.BroadcastChannel('store-spike $database') {
    _channel.onmessage = (web.MessageEvent event) {
      final message = (event.data! as JSString).toDart;
      if (message.startsWith(_failed)) {
        _failure = StateError('The other tab $message');
        for (final waiting in _heard.values) {
          if (!waiting.isCompleted) waiting.completeError(_failure!);
        }
      } else {
        final waiting = _waitFor(message);
        if (!waiting.isCompleted) waiting.complete();
      }
    }.toJS;
  }

  static const _failed = 'failed';

  final web.BroadcastChannel _channel;
  final _heard = <String, Completer<void>>{};
  StateError? _failure;

  Completer<void> _waitFor(String message) =>
      _heard.putIfAbsent(message, () => Completer()..future.ignore());

  void say(String message) => _channel.postMessage(message.toJS);

  /// Completes when the other tab has said [message], or fails when it failed.
  Future<void> hears(String message) =>
      _failure == null ? _waitFor(message).future : Future.error(_failure!);

  /// Runs [body] and tells the other tab if it fails.
  Future<void> telling(Future<void> Function() body) async {
    try {
      await body();
    } on Object catch (error) {
      say('$_failed: $error');
      rethrow;
    }
  }

  void close() => _channel.close();
}
