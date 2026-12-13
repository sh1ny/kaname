import 'dart:async';
import 'dart:collection';

import 'package:kaname_esi/kaname_esi.dart';
import 'package:kaname_esi_sso/kaname_esi_sso.dart';

import '../generated/protocol.dart';

/// A public ID is unique only within its organisation kind.
typedef OrganisationKey = ({bool alliance, int id});

/// Public display data, never an affiliation or a membership decision.
typedef PublicLabel = ({String name, String ticker});

typedef _Batch = ({
  int session,
  String reference,
  DateTime expires,
  Set<OrganisationKey> keys,
  List<Future<void>> waits,
});
typedef _Cached = ({OrganisationLabel? label, DateTime refresh});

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
    lookup: (key) async {
      if (key.alliance) {
        if (await client.getAlliancesAllianceId(allianceId: key.id)
            case EsiSuccess(:final body)) {
          return (name: body.name, ticker: body.ticker);
        }
      } else if (await client.getCorporationsCorporationId(
            corporationId: key.id,
          )
          case EsiSuccess(:final body)) {
        return (name: body.name, ticker: body.ticker);
      }
      return null;
    },
  );

  final DateTime Function() _now;
  final Future<PublicLabel?> Function(OrganisationKey) _lookup;
  final _cache = <OrganisationKey, _Cached>{};
  final _pending = <OrganisationKey, Completer<void>>{};
  final _queue = Queue<OrganisationKey>();
  final _batches = <int, _Batch>{};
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
      final existing = _cache.remove(key);
      if (existing != null) {
        _cache[key] = existing;
        if (existing.label case final label?) labels.add(label);
        if (now.isBefore(existing.refresh)) continue;
      }
      var pending = _pending[key];
      if (pending == null) {
        if (_pending.length >= 128) continue;
        pending = _pending[key] = Completer<void>();
        _queue.add(key);
      }
      waits.add(pending.future);
    }
    _drain();
    _batches.removeWhere((k, b) => k == account || !now.isBefore(b.expires));
    if (waits.isEmpty) return (labels: labels, reference: null);
    if (_batches.length >= 128) _batches.remove(_batches.keys.first);
    final ref = newOAuthProof();
    _batches[account] = (
      session: session,
      reference: ref,
      expires: now.add(const Duration(seconds: 30)),
      keys: keys,
      waits: waits,
    );
    return (labels: labels, reference: ref);
  }

  /// Consume an exact-session reference once. No new work starts here.
  Future<List<OrganisationLabel>?> collect(
    int account,
    int session,
    String reference,
  ) async {
    final batch = _batches[account];
    if (batch == null ||
        batch.session != session ||
        batch.reference != reference) {
      return null;
    }
    _batches.remove(account);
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
    final end = _now().add(const Duration(seconds: 15));
    try {
      final reply = await _lookup(key);
      if (reply != null && _now().isBefore(end)) {
        final name = reply.name.trim();
        final ticker = reply.ticker.trim();
        if (name.isNotEmpty &&
            name.length <= 256 &&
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
