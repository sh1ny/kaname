import 'dart:async';
import 'dart:collection';

import 'package:kaname_esi/kaname_esi.dart';
import 'package:kaname_esi_sso/kaname_esi_sso.dart';
import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';

/// A public ID is unique only within its organisation kind.
typedef OrganisationKey = ({bool alliance, int id});

/// An EVE name answer, with empty fields when no usable name was given.
typedef PublicLabel = ({String? name, String? ticker});

typedef _Batch = ({
  int session,
  int account,
  DateTime expires,
  Set<OrganisationKey> keys,
  List<Future<void>> waits,
});
typedef _Cached = ({
  OrganisationLabel? label,
  InstallNameState failure,
  DateTime refresh,
});

/// Coalesces bounded public lookups across accounts, without retaining rosters.
final class OrganisationLabels {
  /// Uses the same clock for refresh, failure cooldown and collection.
  OrganisationLabels({required this._now, required this._lookup});

  /// Reads through the install's anonymous ESI scheduler.
  factory OrganisationLabels.forClient(
    EsiClient client, {
    required DateTime Function() now,
  }) => OrganisationLabels(
    now: now,
    lookup: (key) async => key.alliance
        ? switch (await client.getAlliancesAllianceId(allianceId: key.id)) {
            EsiSuccess(:final body) => (name: body.name, ticker: body.ticker),
            EsiError(status: 404) => (name: null, ticker: null),
            _ => null,
          }
        : switch (await client.getCorporationsCorporationId(
            corporationId: key.id,
          )) {
            EsiSuccess(:final body) => (name: body.name, ticker: body.ticker),
            EsiError(status: 404) => (name: null, ticker: null),
            _ => null,
          },
  );

  static final _installed = Expando<OrganisationLabels>();

  /// Binds the one cache and queue shared by public roster and policy labels.
  static void bind(Serverpod pod, OrganisationLabels? resolver) =>
      _installed[pod] = resolver;

  /// The install's public label resolver, if its scheduler is available.
  static OrganisationLabels? forPod(Serverpod pod) => _installed[pod];

  final DateTime Function() _now;
  final Future<PublicLabel?> Function(OrganisationKey) _lookup;
  final _cache = <OrganisationKey, _Cached>{};
  final _pending = <OrganisationKey, Completer<void>>{};
  final _queue = Queue<OrganisationKey>();
  final _batches = <String, _Batch>{};
  int _running = 0;

  /// Return available labels immediately. The caller supplies only subjects
  /// from an authorised snapshot, not IDs taken from a request.
  ({List<OrganisationLabel> labels, String? reference}) start(
    int account,
    int session,
    Set<OrganisationKey> keys,
  ) {
    final now = _now();
    final labels = <OrganisationLabel>[];
    final waits = <Future<void>>[];
    for (final key in keys) {
      final existing = _touch(key);
      if (existing?.label case final label?) labels.add(label);
      if (existing != null && now.isBefore(existing.refresh)) continue;
      if (_queueLookup(key) case final pending?) waits.add(pending.future);
    }
    _drain();
    _batches.removeWhere((_, batch) => !now.isBefore(batch.expires));
    if (waits.isEmpty) return (labels: labels, reference: null);
    // Insertion order: pressure may replace this account's oldest, never
    // another account's live reference, even at the global limit.
    String? oldest;
    var count = 0;
    for (final entry in _batches.entries) {
      if (entry.value.account != account) continue;
      oldest ??= entry.key;
      count++;
    }
    if (count >= 4 || _batches.length >= 128) {
      if (oldest == null) return (labels: labels, reference: null);
      _batches.remove(oldest);
    }
    final ref = newOAuthProof();
    _batches[ref] = (
      session: session,
      account: account,
      expires: now.add(const Duration(seconds: 30)),
      keys: keys,
      waits: waits,
    );
    return (labels: labels, reference: ref);
  }

  /// Returns the public facts known now and schedules a missing or stale label.
  ///
  /// The caller must take [key] from an admitted policy slice. This path
  /// shares the roster queue but neither creates nor consumes a batch.
  ({OrganisationLabel? label, InstallNameState state}) observe(
    OrganisationKey key,
  ) {
    final existing = _touch(key);
    final coolingDown = existing != null && _now().isBefore(existing.refresh);
    if (!coolingDown) {
      _queueLookup(key);
      _drain();
    }
    final label = existing?.label;
    return (
      label: label,
      state: label != null
          ? InstallNameState.available
          : coolingDown
          ? existing.failure
          : InstallNameState.pending,
    );
  }

  _Cached? _touch(OrganisationKey key) {
    final existing = _cache.remove(key);
    if (existing != null) _cache[key] = existing;
    return existing;
  }

  Completer<void>? _queueLookup(OrganisationKey key) {
    if (_pending[key] case final existing?) return existing;
    if (_pending.length >= 128) return null;
    _queue.add(key);
    return _pending[key] = Completer<void>();
  }

  /// Consume an exact-session reference once. No new work starts here.
  Future<List<OrganisationLabel>?> collect(
    int account,
    int session,
    String reference,
  ) async {
    final batch = _batches[reference];
    if (batch == null || batch.account != account || batch.session != session) {
      return null;
    }
    _batches.remove(reference);
    if (!_now().isBefore(batch.expires)) return null;
    try {
      await Future.wait(batch.waits).timeout(const Duration(seconds: 15));
    } on TimeoutException {
      // Publish only the facts already available. Pending work still owns its slot.
    }
    return [for (final key in batch.keys) ?_cache[key]?.label];
  }

  void _drain() {
    while (_running < 4 && _queue.isNotEmpty) {
      _running++;
      unawaited(_resolve(_queue.removeFirst()));
    }
  }

  Future<void> _resolve(OrganisationKey key) async {
    OrganisationLabel? result;
    var failure = InstallNameState.unavailable;
    final end = _now().add(const Duration(seconds: 15));
    try {
      final reply = await _lookup(key);
      if (reply != null && _now().isBefore(end)) {
        failure = InstallNameState.missing;
        final name = reply.name?.trim();
        final ticker = reply.ticker?.trim();
        if (name != null &&
            name.isNotEmpty &&
            name.length <= 256 &&
            ticker != null &&
            ticker.isNotEmpty &&
            ticker.length <= 32) {
          result = OrganisationLabel(
            alliance: key.alliance,
            subject: key.id.toString(),
            name: name,
            ticker: ticker,
          );
        }
      }
    } on Exception {
      // A transport failure never erases a known public label.
    } finally {
      final old = _cache.remove(key);
      if (_cache.length >= 2048) _cache.remove(_cache.keys.first);
      _cache[key] = (
        label: result ?? old?.label,
        failure: failure,
        refresh: _now().add(
          result == null
              ? const Duration(minutes: 5)
              : const Duration(hours: 24),
        ),
      );
      _pending.remove(key)!.complete();
      _running--;
      _drain();
    }
  }
}
