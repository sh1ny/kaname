/// The machinery behind [StaticDataNotifier]: one run of the app's bundle
/// following, from the kept copy to the announcement stream, the pipeline and
/// the saves.
///
/// Plain Dart: the notifier gives it its dependencies and assigns each state
/// it reports, so the notifier stays the only writer of its state.
///
/// [StaticDataNotifier]: static_data_notifier.dart
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:kaname_static_data_bundle/kaname_static_data_bundle.dart';

import '../data/bundle_announcements.dart';
import '../data/bundle_downloader.dart';
import '../data/bundle_indexer.dart';
import '../data/bundle_store.dart';
import 'static_data_state.dart';

/// What the app talks to when it has a server address.
final class BundleServer {
  /// Creates the server's pair: the announcement [source] and the
  /// [downloader].
  const BundleServer({required this.source, required this.downloader});

  /// The server's announcement stream.
  final BundleAnnouncementSource source;

  /// The server's bundle downloads.
  final BundleDownloader downloader;
}

/// Starts a timer, as `Timer.new` does.
typedef TimerFactory = Timer Function(Duration delay, void Function() run);

/// One run of the bundle following; the notifier makes a new one when its
/// dependencies change and disposes the old one.
///
/// Nothing here is shared between runs. A disposed run cancels its stream,
/// timers and transfer and ignores every late result, so work of an old run
/// never reaches the state.
final class StaticDataSync {
  /// Creates a run.
  ///
  /// [server] is `null` when the app has no usable server address: the run
  /// then subscribes to nothing and downloads nothing, and keeps the bundle
  /// it loads from [store]. [onState] receives each new state; it is never
  /// called from [start]. [log] receives the causes of failures, which never
  /// reach the state (design D21).
  StaticDataSync({
    required this._server,
    required this._store,
    required this._opener,
    required this._indexer,
    required this._timers,
    DateTime Function()? now,
    required this._onState,
    required this._log,
  }) {
    _now = now ?? DateTime.now;
    _state = _compute();
  }

  /// The wait before the first resubscription; it doubles up to
  /// [maxReconnectDelay] and resets when an event arrives (design D15).
  static const firstReconnectDelay = Duration(seconds: 5);

  /// The longest wait before resubscribing.
  static const maxReconnectDelay = Duration(minutes: 5);

  /// The wait before the first download retry; it doubles up to
  /// [maxRetryDelay] (design D5).
  static const firstRetryDelay = Duration(minutes: 1);

  /// The longest wait before retrying a download.
  static const maxRetryDelay = Duration(minutes: 30);

  final BundleServer? _server;
  final BundleStore _store;
  final BundleOpener _opener;
  final BundleIndexer _indexer;
  final TimerFactory _timers;
  late final DateTime Function() _now;
  final void Function(StaticDataState) _onState;
  final void Function(String) _log;

  late StaticDataState _state;
  bool _disposed = false;

  // The bundle in use, and the copy of it no save has taken yet.
  _Held? _held;
  _PendingSave? _unsaved;
  bool _saving = false;

  // Announcements.
  bool _keptLoaded = false;
  BundleAnnouncement? _waiting;
  String? _epoch;
  int _revision = -1;
  _Target _target = const _NoTarget();
  _Attempt? _attempt;
  int _nextSequence = 0;
  LastDownload _lastDownload = const NoDownloadYet();
  ConnectionState _connection = const AwaitingAnnouncement();
  bool _pipelineRunning = false;

  // The subscription.
  int _generation = 0;
  StreamSubscription<BundleAnnouncement>? _subscription;
  Timer? _reconnectTimer;
  Duration _reconnectDelay = firstReconnectDelay;
  bool _streamDown = false;

  /// The state as it is now.
  StaticDataState get state => _state;

  /// Starts loading the kept copy and, with a server, subscribes.
  ///
  /// Announcements that arrive before the kept copy is loaded wait (design
  /// D6).
  void start() {
    if (_server != null) _subscribe();
    unawaited(_loadKept());
  }

  /// Subscribes again at once, replacing the subscription and its pending
  /// reconnect (design D15). Does nothing without a server.
  void resubscribe() {
    if (_disposed || _server == null) return;
    _subscribe();
  }

  /// Starts the current retry immediately without resetting its backoff.
  void downloadNow() {
    final attempt = _attempt;
    if (_disposed || attempt == null || attempt.phase != _Phase.backoff) return;
    attempt.retryTimer?.cancel();
    attempt.retryTimer = null;
    attempt.phase = _Phase.pending;
    _pump();
    _refresh();
  }

  /// Ends the run: cancels the stream, the timers and the running transfer.
  void dispose() {
    _disposed = true;
    _generation++;
    unawaited(_subscription?.cancel());
    _subscription = null;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _endAttempt();
  }

  // ---- The kept copy ----------------------------------------------------

  Future<void> _loadKept() async {
    KeptBundleLoad loaded;
    try {
      loaded = await _store.load();
    } on Object catch (error) {
      _log('Loading the kept bundle failed: $error');
      loaded = const NoKeptBundle();
    }
    if (_disposed) return;
    switch (loaded) {
      case NoKeptBundle():
        break;
      case KeptBundleRejected(:final refusal):
        _log('The kept bundle was refused and is not used: $refusal');
      case KeptBundleLoaded(:final identity, :final bundle, index: final built):
        try {
          final index = built ?? await _indexer.index(bundle);
          if (_disposed) return;
          _held = _Held(identity, bundle, index);
        } on Object catch (error) {
          _log('Indexing the kept bundle failed: $error');
        }
    }
    if (_disposed) return;
    _keptLoaded = true;
    final waiting = _waiting;
    _waiting = null;
    if (waiting != null) {
      _take(waiting);
    } else {
      _refresh();
    }
  }

  // ---- The subscription -------------------------------------------------

  void _subscribe() {
    final generation = ++_generation;
    // An announcement waiting for the kept copy stays: it was received
    // before this replacement and is the latest known until a newer one
    // replaces it; only later events of the replaced subscription are
    // ignored (design D15, pre-ship round 31).
    if (_streamDown) {
      _connection = const Reconnecting();
      _refresh();
    }
    unawaited(_subscription?.cancel());
    _subscription = null;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    final Stream<BundleAnnouncement> stream;
    try {
      stream = _server!.source.subscribe();
    } on Object catch (error) {
      _log('Subscribing to bundle announcements failed: $error');
      _streamEnded(generation);
      return;
    }
    _subscription = stream.listen(
      (announcement) {
        if (generation == _generation) _onAnnouncement(announcement);
      },
      onError: (Object error, StackTrace stackTrace) {
        if (generation != _generation) return;
        _log('The bundle announcement stream failed: $error');
        _streamEnded(generation);
      },
      onDone: () {
        if (generation == _generation) _streamEnded(generation);
      },
      cancelOnError: true,
    );
  }

  void _streamEnded(int ended) {
    if (ended != _generation) return;
    // A later event or ending of the same subscription changes nothing.
    // An announcement it delivered before it ended still waits for the kept
    // copy: it is the latest received, and nothing replaced it.
    final next = ++_generation;
    unawaited(_subscription?.cancel());
    _subscription = null;
    _streamDown = true;
    final delay = _reconnectDelay;
    _connection = StreamDown(_now().add(delay));
    _reconnectDelay = _doubled(delay, maxReconnectDelay);
    _reconnectTimer = _timers(delay, () {
      if (!_disposed && next == _generation) _subscribe();
    });
    _refresh();
  }

  void _onAnnouncement(BundleAnnouncement announcement) {
    _connection = const Connected();
    _reconnectDelay = firstReconnectDelay;
    _streamDown = false;
    if (!_keptLoaded) {
      // Only the latest announcement waits for the kept copy.
      final waiting = _waiting;
      if (waiting != null &&
          waiting.epoch == announcement.epoch &&
          announcement.revision <= waiting.revision) {
        _refresh();
        return;
      }
      _waiting = announcement;
      _refresh();
      return;
    }
    _take(announcement);
  }

  // ---- The target -------------------------------------------------------

  void _take(BundleAnnouncement announcement) {
    if (announcement.epoch == _epoch && announcement.revision <= _revision) {
      _refresh();
      return;
    }
    _epoch = announcement.epoch;
    _revision = announcement.revision;
    final previous = _target;
    final target = switch (announcement) {
      NoBundleAnnounced() => const _NoneTarget(),
      BundleAnnounced(:final bundle, :final formatMajor)
          when formatMajor != bundleFormatMajor =>
        _UnsupportedTarget(bundle, formatMajor),
      BundleAnnounced(:final bundle, :final size) => _BundleTarget(
        bundle,
        size,
      ),
    };
    _target = target;
    if (!_sameTarget(previous, target)) _endAttempt();
    if (target is _BundleTarget &&
        target.identity != _held?.identity &&
        _attempt == null) {
      _attempt = _Attempt(target.identity, target.size, ++_nextSequence);
    }
    _pump();
    _refresh();
  }

  static bool _sameTarget(_Target a, _Target b) => switch ((a, b)) {
    (_NoneTarget(), _NoneTarget()) => true,
    (_BundleTarget(:final identity), _BundleTarget(identity: final other)) =>
      identity == other,
    (
      _UnsupportedTarget(:final identity, :final formatMajor),
      _UnsupportedTarget(identity: final other, formatMajor: final format),
    ) =>
      identity == other && formatMajor == format,
    _ => false,
  };

  /// Ends the current attempt: aborts its transfer, cancels its retry and
  /// makes every later result of its work stale (design D6, C26).
  void _endAttempt() {
    final attempt = _attempt;
    if (attempt == null) return;
    _attempt = null;
    attempt.retryTimer?.cancel();
    attempt.transfer?.cancel();
  }

  bool _current(_Attempt attempt) => !_disposed && identical(_attempt, attempt);

  // ---- The pipeline -----------------------------------------------------

  /// Starts the current attempt's pipeline when none runs, the kept copy is
  /// loaded and the attempt is due.
  void _pump() {
    if (_disposed || !_keptLoaded || _pipelineRunning) return;
    final attempt = _attempt;
    if (attempt == null || attempt.phase != _Phase.pending) return;
    attempt.phase = _Phase.running;
    _pipelineRunning = true;
    unawaited(_runPipeline(attempt));
  }

  Future<void> _runPipeline(_Attempt attempt) async {
    try {
      // After refused bytes, ask past the HTTP cache that may hold them.
      final transfer = _server!.downloader.start(
        attempt.identity,
        size: attempt.size,
        reload: attempt.refusals,
      );
      attempt.transfer = transfer;
      final download = await transfer.result;
      attempt.transfer = null;
      if (!_current(attempt)) return;
      final Uint8List bytes;
      switch (download) {
        case BundleDownloaded(bytes: final body):
          bytes = body;
        case BundleDownloadFailed(failure: final BundleTooLarge failure):
          _failed(attempt, DownloadFailure.refused, failure.detail);
          return;
        case BundleDownloadFailed(:final failure):
          _failed(
            attempt,
            failure is BundleHttpStatus
                ? DownloadFailure.server
                : DownloadFailure.network,
            failure.detail,
          );
          return;
        case BundleDownloadCancelled():
          _failed(attempt, DownloadFailure.network, 'download cancelled');
          return;
      }
      final opened = await _opener.open(bytes, attempt.identity);
      if (!_current(attempt)) return;
      final ClientBundle bundle;
      final SearchIndex? built;
      switch (opened) {
        case BundleOpened(bundle: final value, index: final prebuilt):
          bundle = value;
          built = prebuilt;
        case BundleRefused(:final refusal):
          _failed(attempt, DownloadFailure.refused, '$refusal');
          return;
      }
      final index = built ?? await _indexer.index(bundle);
      if (!_current(attempt)) return;
      _swapIn(attempt, bundle, index, bytes);
    } on Object catch (error) {
      if (_current(attempt)) {
        _failed(attempt, DownloadFailure.refused, '$error');
      }
    } finally {
      _pipelineRunning = false;
      _pump();
    }
  }

  void _failed(_Attempt attempt, DownloadFailure failure, String detail) {
    _log('Bundle ${attempt.identity.build} failed (${failure.name}): $detail');
    attempt.failures++;
    if (failure == DownloadFailure.refused) attempt.refusals++;
    attempt.failure = failure;
    attempt.phase = _Phase.backoff;
    var delay = firstRetryDelay;
    for (var i = 1; i < attempt.failures; i++) {
      delay = _doubled(delay, maxRetryDelay);
    }
    final now = _now();
    attempt.nextTry = now.add(delay);
    _lastDownload = DownloadFailed(
      attempt.identity.build,
      now,
      attempt.sequence,
      failure,
    );
    attempt.retryTimer = _timers(delay, () {
      if (!_current(attempt)) return;
      attempt.phase = _Phase.pending;
      _pump();
      _refresh();
    });
    _refresh();
  }

  /// Swaps the verified bundle in, then hands it to the saves (design D6,
  /// C17).
  void _swapIn(
    _Attempt attempt,
    ClientBundle bundle,
    SearchIndex index,
    Uint8List bytes,
  ) {
    _attempt = null;
    _held = _Held(attempt.identity, bundle, index);
    _unsaved = _PendingSave(
      BundleCopy(identity: attempt.identity, bytes: bytes),
      attempt.sequence,
    );
    _lastDownload = DownloadSaving(
      attempt.identity.build,
      _now(),
      attempt.sequence,
    );
    _refresh();
    if (_saving) return;
    _saving = true;
    unawaited(_saveLoop());
  }

  /// Saves the bundle in use, one save at a time; when it was replaced during
  /// a save, saves the one now in use, so the kept copy converges.
  Future<void> _saveLoop() async {
    try {
      while (true) {
        final pending = _unsaved;
        if (pending == null) return;
        _unsaved = null;
        final copy = pending.copy;
        var saved = false;
        try {
          final outcome = await _store.save(copy);
          saved = outcome is BundleSaved;
          if (outcome is BundleNotSaved) {
            _log(
              'Bundle ${copy.identity.build} was not kept: ${outcome.detail}',
            );
          }
        } on Object catch (error) {
          _log('Saving bundle ${copy.identity.build} failed: $error');
        }
        final last = _lastDownload;
        if (!_disposed &&
            last is DownloadSaving &&
            last.sequence == pending.sequence) {
          _lastDownload = saved
              ? DownloadSucceeded(copy.identity.build, _now(), pending.sequence)
              : DownloadNotSaved(copy.identity.build, _now(), pending.sequence);
          _refresh();
        }
      }
    } finally {
      _saving = false;
    }
  }

  // ---- The state --------------------------------------------------------

  void _refresh() {
    if (_disposed) return;
    final next = _compute();
    if (next == _state) return;
    _state = next;
    _onState(next);
  }

  StaticDataState _compute() {
    final held = _held;
    final announced = switch (_target) {
      _BundleTarget(:final identity) ||
      _UnsupportedTarget(:final identity) => identity,
      _ => null,
    };
    final download = _downloadState();
    if (held != null) {
      return BundleReady(
        identity: held.identity,
        bundle: held.bundle,
        index: held.index,
        updating: _attempt != null && _attempt!.phase != _Phase.backoff,
        announced: announced,
        connection: _connection,
        download: download,
        lastDownload: _lastDownload,
        notice: _target is _UnsupportedTarget ? const AppUpdateNeeded() : null,
      );
    }
    return NoBundle(
      _reason(),
      announced: announced,
      connection: _connection,
      download: download,
      lastDownload: _lastDownload,
    );
  }

  DownloadState _downloadState() {
    if (_server == null) return const Stopped(DownloadStopReason.noServer);
    return switch (_target) {
      _NoTarget() => const WaitingForFirstBundle(),
      _NoneTarget() => const Stopped(DownloadStopReason.noBundle),
      _UnsupportedTarget() => const Stopped(DownloadStopReason.appUpdateNeeded),
      _BundleTarget() => switch (_attempt) {
        _Attempt(phase: _Phase.backoff, :final nextTry, :final failure) =>
          WaitingToRetry(nextTry!, failure!),
        _Attempt() => const DownloadInProgress(),
        null => const UpToDate(),
      },
    };
  }

  NoBundleReason _reason() {
    if (_server == null) return const NoServerConfigured();
    return switch (_target) {
      _NoneTarget() => const ServerHasNoBundle(),
      _UnsupportedTarget() => const AppUpdateNeededReason(),
      _BundleTarget() => switch (_attempt) {
        _Attempt(phase: _Phase.backoff, failure: DownloadFailure.refused) =>
          const BundleRefusedReason(),
        _Attempt(phase: _Phase.backoff) => const ServerUnreachable(),
        // An attempt is for one bundle identity: a new build or hash starts
        // a new attempt, with no failure yet.
        _Attempt(failure: DownloadFailure.refused) => const Downloading(
          retryingRefused: true,
        ),
        _Attempt() => const Downloading(),
        null => const Starting(),
      },
      _NoTarget() => _streamDown ? const ServerUnreachable() : const Starting(),
    };
  }

  static Duration _doubled(Duration delay, Duration max) {
    final twice = delay * 2;
    return twice > max ? max : twice;
  }
}

/// The bundle in use.
final class _Held {
  const _Held(this.identity, this.bundle, this.index);

  final BundleIdentity identity;
  final ClientBundle bundle;
  final SearchIndex index;
}

/// What the latest accepted announcement asks of the app.
sealed class _Target {
  const _Target();
}

/// Nothing has been announced yet.
final class _NoTarget extends _Target {
  const _NoTarget();
}

/// The server has no bundle.
final class _NoneTarget extends _Target {
  const _NoneTarget();
}

/// The server's bundle is of a format this app cannot read.
final class _UnsupportedTarget extends _Target {
  const _UnsupportedTarget(this.identity, this.formatMajor);

  final BundleIdentity identity;
  final int formatMajor;
}

/// The server's bundle, which the app can read.
final class _BundleTarget extends _Target {
  const _BundleTarget(this.identity, this.size);

  final BundleIdentity identity;

  /// The announced compressed size.
  final int size;
}

/// Where an attempt is.
enum _Phase {
  /// Due to run when the pipeline is free.
  pending,

  /// Its pipeline runs.
  running,

  /// Failed, waiting for its retry.
  backoff,
}

/// The work for one target bundle: from when the target becomes that bundle
/// to when the target changes (design D6).
///
/// Every download, check, index and retry of the attempt acts only while it
/// is the current attempt.
final class _Attempt {
  _Attempt(this.identity, this.size, this.sequence);

  final BundleIdentity identity;
  final int sequence;

  /// The announced compressed size, which bounds the download.
  final int size;
  _Phase phase = _Phase.pending;
  int failures = 0;

  /// How many of the [failures] refused the downloaded bytes; the next
  /// download's reload number (`BundleDownloader.start`).
  int refusals = 0;
  DownloadFailure? failure;
  DateTime? nextTry;
  BundleTransfer? transfer;
  Timer? retryTimer;
}

final class _PendingSave {
  const _PendingSave(this.copy, this.sequence);
  final BundleCopy copy;
  final int sequence;
}
