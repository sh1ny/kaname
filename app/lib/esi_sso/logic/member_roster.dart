import 'dart:async';
import 'dart:collection';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaname_client/kaname_client.dart';

import '../../server/logic/server_status.dart';
import '../data/account_types.dart';
import '../data/character_access.dart';
import '../data/member_account_client.dart';
import 'account.dart';
import 'character_access.dart';
import 'session_platform.dart';

/// The current connected roster page, never retained across viewer changes.
sealed class MemberRosterState {
  const MemberRosterState();
}

/// No view can be read under the present account state.
final class MemberRosterHidden extends MemberRosterState {
  /// Clears displayed characters and paging controls.
  const MemberRosterHidden();
}

/// One RPC is pending; the previous page stays visible only during paging.
final class MemberRosterLoading extends MemberRosterState {
  /// [previous] is the same viewer's last page, not a stale membership result.
  const MemberRosterLoading(this.previous);

  /// The last page while a next-page read settles.
  final MemberRosterPage? previous;
}

/// A public organisation key, scoped by kind even when IDs coincide.
typedef LabelKey = ({bool alliance, String subject});

/// One contiguous prefix. The legacy wire has no ordered facts or count.
final class MemberRosterReady extends MemberRosterState {
  const MemberRosterReady(
    this.page, {
    this.ordered,
    this.local = const {},
    this.labels = const {},
    this.successes = const {},
    this.loading = false,
    this.rebuilding = false,
    this.replaced = false,
    this.stale = false,
    this.moreFailed = false,
  });

  /// Common display fields, also used to open details on older servers.
  final MemberRosterPage page;

  /// Only available under a positively negotiated viewer.
  final OrderedRosterPage? ordered;

  /// Current evidence, never sent to the server.
  final Map<String, LocalReading> local;

  /// Validated public labels for this run.
  final Map<LabelKey, OrganisationLabel> labels;

  /// Last successful read by a matching grant, not the values read.
  final Map<String, DateTime> successes;

  /// A normal continuation is outstanding.
  final bool loading;

  /// The visible prefix is held while a replacement is built separately.
  final bool rebuilding;

  /// A full prefix was just swapped in.
  final bool replaced;

  /// The last rebuild failed. Counts and earlier actions are not authoritative.
  final bool stale;

  /// The last continuation failed without invalidating the current prefix.
  final bool moreFailed;

  /// One affected card, including a locally rejected assignment.
  bool needsRenewal(String id) =>
      !stale &&
      (local[id]?.needsApproval == true ||
          ordered?.characters.any(
                (item) =>
                    item.characterId == id &&
                    item.reading?.needsRenewal == true,
              ) ==
              true);

  /// The known lower bound, including only loaded local evidence.
  int get renewals => stale || rebuilding
      ? 0
      : (ordered?.renewals ?? 0) +
            local.values.where((v) => v.needsApproval).length;

  MemberRosterReady _facts({
    Map<String, LocalReading>? local,
    Map<LabelKey, OrganisationLabel>? labels,
    Map<String, DateTime>? successes,
  }) => MemberRosterReady(
    page,
    ordered: ordered,
    local: local ?? this.local,
    labels: labels ?? this.labels,
    successes: successes ?? this.successes,
    loading: loading,
    rebuilding: rebuilding,
    replaced: replaced,
    stale: stale,
    moreFailed: moreFailed,
  );
  MemberRosterReady _progress({
    bool loading = false,
    bool rebuilding = false,
    bool stale = false,
    bool moreFailed = false,
  }) => MemberRosterReady(
    page,
    ordered: ordered,
    local: local,
    labels: labels,
    successes: successes,
    loading: loading,
    rebuilding: rebuilding,
    stale: stale,
    moreFailed: moreFailed,
  );
}

/// A fixed failure allowing a new first-page read.
final class MemberRosterFailed extends MemberRosterState {
  /// [status] contains no server or character details.
  const MemberRosterFailed(this.status);

  /// The reason this page could not load.
  final MemberRosterStatus status;
}

/// Names from the current roster, without starting a roster read.
final loadedRosterNamesProvider =
    NotifierProvider<LoadedRosterNames, Map<String, String>>(
      LoadedRosterNames.new,
    );

/// Keeps only names the roster has already loaded for this account.
final class LoadedRosterNames extends Notifier<Map<String, String>> {
  @override
  Map<String, String> build() {
    ref.watch(connectedAccountBindingProvider);
    ref.watch(membershipEpochProvider);
    ref.watch(membershipReadSuspendedProvider);
    ref.watch(serverTargetProvider);
    return const {};
  }

  void _accept(MemberRosterPage page) {
    state = UnmodifiableMapView({
      if (page.main case final main?) main.characterId: main.name,
      if (page.signing case final signing?) signing.characterId: signing.name,
      for (final row in page.characters) row.characterId: row.name,
    });
  }
}

/// Shared by the signed-in shell and the visible account page.
final memberRosterProvider =
    NotifierProvider.autoDispose<MemberRosterNotifier, MemberRosterState>(
      MemberRosterNotifier.new,
    );

/// Returns evidence only from the computer that holds the journal.
final rosterLocalProvider =
    Provider<Future<LocalReading?> Function(String, String)>(
      (ref) => (origin, id) async {
        final device = await ref.read(desktopAccountProvider.future);
        if (device is! CharacterDesktop) return null;
        return device.localReading(origin, id);
      },
    );

/// Separate simultaneous tabs without introducing a real-time test dependency.
final rosterJitterProvider = Provider<int Function(int)>(
  (_) => Random().nextInt,
);

MemberCharacter _display(OrderedCharacter row) => MemberCharacter(
  characterId: row.characterId,
  name: row.name,
  blocked: row.blocked,
  affiliation: row.affiliation,
);

MemberRosterReady _present(
  OrderedRosterPage run, {
  Map<LabelKey, OrganisationLabel> labels = const {},
  Map<String, LocalReading> local = const {},
  Map<String, DateTime> successes = const {},
  bool replaced = false,
}) => MemberRosterReady(
  MemberRosterPage(
    status: MemberRosterStatus.ok,
    main: _display(run.main!),
    signing: _display(run.signing!),
    accountState: run.access?.rank,
    characters: run.characters.map(_display).toList(growable: false),
    next: run.next,
  ),
  ordered: run,
  labels: labels,
  local: local,
  successes: successes,
  replaced: replaced,
);

/// Fences every response by session, membership and active operation.
final class MemberRosterNotifier extends Notifier<MemberRosterState> {
  int _revision = 0, _epoch = 0, _run = 0, _visit = 0;
  MemberAccountClient? _client;
  bool _ordered = false;
  Timer? _timer;
  Completer<void>? _delay;
  OrderedRosterPage? _first;
  final _work = Queue<OrderedCharacter>();
  int _active = 0;

  @override
  MemberRosterState build() {
    final epoch = ++_epoch;
    _revision = ref.watch(membershipEpochProvider);
    final suspended = ref.watch(membershipReadSuspendedProvider);
    final client = ref.watch(memberAccountClientProvider);
    final pilot = ref.watch(
      connectedAccountSessionProvider.select(
        (s) => (
          s?.pilot.orderedAccount,
          s?.pilot.standing != AccountStanding.noAccess,
        ),
      ),
    );
    _ordered = pilot.$1 == true;
    _client = suspended || !pilot.$2 ? null : client;
    ref.onDispose(_clear);
    if (_client == null) return const MemberRosterHidden();
    if (_ordered) ref.listen(characterAccessProvider, _observe);
    unawaited(
      Future<void>.microtask(() async {
        if (_current(epoch)) await _read(epoch);
      }),
    );
    return const MemberRosterLoading(null);
  }

  void _clear() {
    _timer?.cancel();
    _timer = null;
    _delay?.complete();
    _delay = null;
    _work.clear();
    _requests.clear();
    _run++;
    _first = null;
  }

  bool _current(int epoch) =>
      ref.mounted &&
      epoch == _epoch &&
      _revision == ref.read(membershipEpochProvider) &&
      identical(ref.read(memberAccountClientProvider), _client) &&
      !ref.read(membershipReadSuspendedProvider);

  /// Explicitly supersede any old run, even on an unchanged session.
  Future<void> refresh() async {
    if (_client == null) return;
    _clear();
    state = const MemberRosterLoading(null);
    await _read(++_epoch);
  }

  /// Retry a failed append or rebuild; never append to a stale prefix.
  Future<void> next() async {
    if (_client == null) return;
    if (state case final MemberRosterReady old
        when old.page.next != null && !old.loading && !old.rebuilding) {
      final epoch = ++_epoch;
      if (old.stale) {
        await _rebuild(epoch, old);
        return;
      }
      state = _ordered
          ? old._progress(loading: true)
          : MemberRosterLoading(old.page);
      await _read(epoch, previous: old);
    }
  }

  /// Drop the visit's extra rows, references and staged deliveries on Back.
  void leave() {
    if (!ref.mounted) return;
    if (state case final MemberRosterReady old when old.ordered != null) {
      final first = _first;
      if (first == null) return;
      ++_epoch;
      if (old.stale || old.rebuilding) {
        unawaited(refresh());
        return;
      }
      // The chip retains this page, including any in-flight one-use label
      // request. Only work for subsequent pages belongs to this visit.
      _visit++;
      final ids = first.characters.map((e) => e.characterId).toSet();
      _work.removeWhere((row) => !ids.contains(row.characterId));
      final kept = {for (final id in ids) id: ?old.local[id]};
      _showRoster(
        _present(
          first,
          labels: _labels([first], old.labels),
          local: kept,
          successes: {for (final id in ids) id: ?old.successes[id]},
        ),
      );
    }
  }

  Future<RosterRead?> _answer(
    int epoch,
    String? after, {
    bool retry = false,
  }) async {
    for (var attempt = 0; ; attempt++) {
      final reply = await (_ordered
          ? _client!.ordered(after)
          : _client!.page(after));
      if (!_current(epoch)) return null;
      switch (reply) {
        case RosterRefused():
          state = const MemberRosterFailed(MemberRosterStatus.denied);
          return null;
        case RosterSessionCheck() ||
            RosterAnswered(
              page: MemberRosterPage(status: MemberRosterStatus.denied),
            ) ||
            OrderedAnswer(
              page: OrderedRosterPage(status: OrderedRosterStatus.denied),
            ):
          final viewer = ref.read(connectedAccountSessionProvider);
          if (viewer != null) {
            await ref.read(accountProvider.notifier).checkSession(viewer);
          }
          if (_current(epoch)) {
            state = const MemberRosterFailed(MemberRosterStatus.unavailable);
          }
          return null;
        case RosterAnswered(
                  page: MemberRosterPage(status: MemberRosterStatus.busy),
                ) ||
                OrderedAnswer(
                  page: OrderedRosterPage(status: OrderedRosterStatus.busy),
                )
            when retry && attempt < 2:
          final jitter = ref.read(rosterJitterProvider);
          final ms = attempt == 0 ? 300 + jitter(151) : 900 + jitter(301);
          final delay = _delay = Completer<void>();
          _timer = ref.read(accountTimersProvider)(
            Duration(milliseconds: ms),
            () {
              _timer = null;
              _delay = null;
              delay.complete();
            },
          );
          await delay.future;
          if (!_current(epoch)) return null;
        default:
          return reply;
      }
    }
  }

  Future<void> _read(int epoch, {MemberRosterReady? previous}) async {
    final reply = await _answer(
      epoch,
      previous?.page.next,
      retry: previous == null,
    );
    if (reply == null || !_current(epoch)) return;
    if (reply case RosterAnswered(:final page)) {
      if (page.status == MemberRosterStatus.ok) {
        _showRoster(MemberRosterReady(page));
      } else {
        state = MemberRosterFailed(page.status);
      }
      return;
    }
    final batch = (reply as OrderedAnswer).page;
    if (previous != null && batch.status == OrderedRosterStatus.restart) {
      await _rebuild(epoch, previous);
      return;
    }
    final prefix = previous?.ordered;
    if (!_valid(batch, prefix?.characters.length ?? 0, prefix, {
      for (final row in prefix?.characters ?? const <OrderedCharacter>[])
        row.characterId,
    })) {
      state = previous == null
          ? MemberRosterFailed(
              batch.status == OrderedRosterStatus.busy
                  ? MemberRosterStatus.busy
                  : MemberRosterStatus.unavailable,
            )
          : (state as MemberRosterReady)._progress(moreFailed: true);
      return;
    }
    final current = previous == null ? null : state as MemberRosterReady;
    if (prefix == null) _first = batch;
    final page = prefix == null
        ? batch
        : batch.copyWith(
            characters: [...prefix.characters, ...batch.characters],
          );
    _showRoster(
      _present(
        page,
        labels: {
          ...?current?.labels,
          ..._labels([batch], const {}),
        },
        local: current?.local ?? const {},
        successes: current?.successes ?? const {},
      ),
    );
    _enqueue(batch.characters);
    _collect(batch, first: prefix == null);
  }

  void _showRoster(MemberRosterReady ready) {
    ref.read(loadedRosterNamesProvider.notifier)._accept(ready.page);
    state = ready;
  }

  bool _valid(
    OrderedRosterPage batch,
    int offset,
    OrderedRosterPage? first,
    Set<String> seen,
  ) {
    final total = batch.total ?? 0, renewals = batch.renewals ?? -1;
    final main = batch.main, signing = batch.signing;
    if (batch.status != OrderedRosterStatus.ok ||
        total <= offset ||
        renewals < 0 ||
        renewals > total ||
        main == null ||
        signing == null ||
        signing.characterId !=
            ref.read(connectedAccountSessionProvider)?.pilot.characterId ||
        batch.characters.length != min(50, total - offset) ||
        (batch.next != null) != (offset + 50 < total) ||
        batch.next?.isEmpty == true ||
        (offset == 0 &&
            batch.characters.first.characterId != main.characterId) ||
        first != null &&
            (batch.next != null && batch.next == first.next ||
                first.total != total ||
                first.renewals != renewals ||
                first.main!.characterId != main.characterId)) {
      return false;
    }
    for (final row in batch.characters) {
      if (!seen.add(row.characterId) ||
          row.name.isEmpty ||
          row.revision.isEmpty ||
          int.tryParse(row.characterId) == null) {
        return false;
      }
      final info = row.reading;
      if (info != null &&
          (ReadingPhase.values.asNameMap()[info.phase] == null ||
              SkillsPolicy.values.asNameMap()[info.policy] == null ||
              ServerPermission.values.asNameMap()[info.permission] == null ||
              info.needsRenewal &&
                  (row.blocked ||
                      info.phase == 'deviceReserved' ||
                      info.canRead))) {
        return false;
      }
    }
    return batch.next != null || seen.contains(signing.characterId);
  }

  Future<void> _rebuild(int epoch, MemberRosterReady old) async {
    _work.clear();
    state = old._progress(rebuilding: true);
    final goal = old.page.characters.length + 50;
    for (var attempt = 0; attempt < 2; attempt++) {
      final pages = <OrderedRosterPage>[];
      final staged = <LabelKey, OrganisationLabel>{};
      var published = false;
      _requests.clear();
      _run++;
      final ids = <String>{};
      final cursors = <String>{};
      String? cursor;
      do {
        final answer = await _answer(epoch, cursor);
        if (!_current(epoch) || answer == null) return;
        final page = (answer as OrderedAnswer).page;
        if (page.status == OrderedRosterStatus.restart) break;
        if (!_valid(page, ids.length, pages.firstOrNull, ids) ||
            page.next != null && !cursors.add(page.next!)) {
          state = old._progress(stale: true);
          return;
        }
        pages.add(page);
        _collect(
          page,
          first: pages.length == 1,
          stage: (labels) {
            if (published) return false;
            staged.addAll(labels);
            return true;
          },
        );
        cursor = page.next;
        if (ids.length >= goal || cursor == null) {
          _first = pages.first;
          published = true;
          _showRoster(
            _present(
              page.copyWith(
                characters: [for (final p in pages) ...p.characters],
              ),
              labels: {..._labels(pages, const {}), ...staged},
              replaced: true,
            ),
          );
          _enqueue(pages.expand((p) => p.characters));
          return;
        }
      } while (true);
    }
    state = old._progress(stale: true);
  }

  Map<LabelKey, OrganisationLabel> _labels(
    List<OrderedRosterPage> pages,
    Map<LabelKey, OrganisationLabel> previous,
  ) {
    final labels = <LabelKey, OrganisationLabel>{};
    for (final p in pages) {
      for (final key in _keys(p)) {
        if (previous[key] case final label?) labels[key] = label;
      }
      for (final l in p.labels ?? const <OrganisationLabel>[]) {
        labels[(alliance: l.alliance, subject: l.subject)] = l;
      }
    }
    return labels;
  }

  Iterable<LabelKey> _keys(OrderedRosterPage p) sync* {
    if (p.access?.treeId case final id?) {
      yield (alliance: p.access!.tree == 'alliance', subject: id);
    }
    Iterable<MemberAffiliation?> affiliations() sync* {
      yield p.main?.affiliation;
      yield p.signing?.affiliation;
      for (final item in p.characters) {
        yield item.affiliation;
      }
      if (p.access case final access?) {
        for (final item in access.contributors) {
          yield item.affiliation;
        }
      }
    }

    for (final aff in affiliations()) {
      if (aff?.corporationId case final id?) {
        yield (alliance: false, subject: id);
      }
      if (aff?.allianceId case final id?) yield (alliance: true, subject: id);
    }
  }

  // Keep the label lane independent of the roster and journal lanes. During
  // replacement, collect references immediately but publish no partial list.
  final _requests = Queue<Future<void> Function()>();
  int _collecting = 0;

  void _collect(
    OrderedRosterPage page, {
    required bool first,
    bool Function(Map<LabelKey, OrganisationLabel>)? stage,
  }) {
    final request = page.labelRequest;
    if (request == null) return;
    final run = _run, visit = _visit;
    bool current() => ref.mounted && run == _run && (first || visit == _visit);
    _requests.add(() async {
      if (!current()) return;
      final result = await _client!.labels(request);
      if (!current() || result.isEmpty) return;
      final allowed = _keys(page).toSet();
      final labels = {
        for (final l in result)
          if (allowed.contains((alliance: l.alliance, subject: l.subject)))
            (alliance: l.alliance, subject: l.subject): l,
      };
      if (labels.isEmpty || stage?.call(labels) == true) return;
      if (state case final MemberRosterReady old) {
        state = old._facts(labels: {...old.labels, ...labels});
      }
    });
    _drainLabels();
  }

  void _drainLabels() {
    while (_collecting < 4 && _requests.isNotEmpty) {
      _collecting++;
      unawaited(
        _requests.removeFirst()().whenComplete(() {
          _collecting--;
          _drainLabels();
        }),
      );
    }
  }

  static const _unknown = (
    phase: LocalPhase.inaccessible,
    assignment: null,
    revision: 0,
    generation: null,
    canRemove: false,
    needsApproval: false,
  );

  final _checking = <String>{};
  void _enqueue(Iterable<OrderedCharacter> rows) {
    _work.addAll(
      rows.where(
        (r) => const {
          'deviceReserved',
          'toDevice',
          'serverReserved',
        }.contains(r.reading?.phase),
      ),
    );
    _pump();
  }

  void _pump() {
    if (!ref.mounted || _work.isEmpty) return;
    final origin = ref.read(connectedAccountBindingProvider)?.base.origin;
    if (origin == null) return;
    while (_active < 4 && _work.isNotEmpty) {
      final row = _work.removeFirst();
      _active++;
      unawaited(_local(row, origin, _run));
    }
  }

  // Opening details is also a fresh local probe. Apply the same assignment
  // fence without discarding evidence of a lock or an interrupted handover.
  static bool _matches(OrderedCharacter row, LocalReading report) =>
      switch (report.phase) {
        LocalPhase.absent ||
        LocalPhase.standalone ||
        LocalPhase.standaloneBlocked ||
        LocalPhase.otherOrigin => false,
        LocalPhase.active || LocalPhase.reserved || LocalPhase.blocked =>
          row.reading?.phase == 'deviceReserved' &&
              report.assignment?.toString() == row.reading!.generation &&
              !(row.blocked && report.needsApproval),
        LocalPhase.inaccessible ||
        LocalPhase.taking ||
        LocalPhase.stopping ||
        LocalPhase.stopped => true,
      };

  Future<void> _local(OrderedCharacter row, String origin, int run) async {
    final id = row.characterId;
    _checking.add(id);
    var done = false;
    void finish(LocalReading? report) {
      if (done) return;
      done = true;
      if (!ref.mounted ||
          run != _run ||
          state is! MemberRosterReady ||
          report == null) {
        return;
      }
      final current = state as MemberRosterReady;
      if (!current.ordered!.characters.contains(row)) return;
      if (!_matches(row, report)) return;
      state = current._facts(local: {...current.local, id: report});
    }

    final guard = ref.read(accountTimersProvider)(
      const Duration(seconds: 10),
      () => finish(_unknown),
    );
    try {
      finish(await ref.read(rosterLocalProvider)(origin, id));
    } on Object {
      finish(_unknown);
    } finally {
      guard.cancel();
      _checking.remove(id);
      _active--;
      _pump();
    }
  }

  /// A failed local lookup retries just this assignment.
  void retryLocal(String id) {
    final current = state;
    if (current is! MemberRosterReady ||
        current.local[id]?.phase != LocalPhase.inaccessible ||
        _checking.contains(id)) {
      return;
    }
    final retry = current.ordered!.characters.where((r) => r.characterId == id);
    if (retry.isEmpty) return;
    state = current._facts(local: {...current.local}..remove(id));
    _enqueue(retry);
  }

  // A verified edit changes a card in place, not its position in the old run.
  // Its next cursor is conditional on the old sort keys and triggers a restart.
  void _observe(CharacterAccessState? before, CharacterAccessState after) {
    if (after.work != AccessWork.idle || after.character == null) return;
    final current = state;
    if (current is! MemberRosterReady || current.ordered == null) return;
    final page = current.ordered!;
    final id = after.character!;
    final index = page.characters.indexWhere((r) => r.characterId == id);
    if (index < 0) return;
    final info = after.details;
    if (info == null) {
      if (after.result == AccessResult.denied ||
          after.result == AccessResult.unknown ||
          after.result == AccessResult.signedOut ||
          after.result == AccessResult.transferred) {
        unawaited(refresh());
      }
      return;
    }
    final old = page.characters[index];
    final was = old.reading;
    final sameGrant =
        old.revision == info.revision &&
        was?.generation == info.generation &&
        was?.phase == info.phase.name;
    final rejected =
        info.needsRenewal ??
        (info.permission == ServerPermission.renew &&
            info.canAllow &&
            info.phase == ReadingPhase.serverHeld &&
            (after.result == AccessResult.reauthorize ||
                sameGrant && was?.needsRenewal == true));
    final report = after.local;
    final localRejection =
        report != null &&
        report.needsApproval &&
        _matches(old, report) &&
        !info.blocked;
    final success = after.last?.at ?? after.lastGoodAt;
    final times = {...current.successes};
    if (success != null) {
      times[id] = success;
    } else if (!sameGrant || !after.canRead && !rejected && !localRejection) {
      times.remove(id);
    }
    final delta = (rejected ? 1 : 0) - (was?.needsRenewal == true ? 1 : 0);
    final reading = RosterReading(
      phase: info.phase.name,
      generation: info.generation,
      policy: info.policy.name,
      permission: info.permission.name,
      canRead: info.canRead,
      needsRenewal: rejected,
    );
    final changed = old.copyWith(
      blocked: info.blocked,
      revision: info.revision,
      name: info.pilot.name,
      reading: reading,
    );
    OrderedRosterPage update(OrderedRosterPage p) => p.copyWith(
      main: p.main?.characterId == id ? changed : p.main,
      signing: p.signing?.characterId == id ? changed : p.signing,
      renewals: (p.renewals! + delta).clamp(0, p.total!),
      characters: index < p.characters.length
          ? ([...p.characters]..[index] = changed)
          : p.characters,
    );
    final facts = {...current.local}..remove(id);
    if (report != null && _matches(changed, report)) facts[id] = report;
    _first = update(_first!);
    ++_epoch;
    _showRoster(
      _present(
        update(page),
        labels: current.labels,
        local: facts,
        successes: times,
      )._progress(stale: current.rebuilding || current.stale),
    );
  }
}
