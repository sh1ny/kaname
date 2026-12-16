import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaname_client/kaname_client.dart';

import 'connected_access.dart';
import 'corp.dart';

enum LookupStage { typing, short, finding, failed, limited, ambiguous, ready }

/// One field is active at a time. Neither queries nor results enter shell search.
final class Lookup {
  const Lookup(
    this.role,
    this.text, {
    this.stage = LookupStage.typing,
    this.rows = const [],
    this.more = false,
  });
  final GroupRole role;
  final String text;
  final LookupStage stage;
  final List<GroupMatch> rows;
  final bool more;
  String get query => text.trim();
  Lookup at(LookupStage stage) => Lookup(role, text, stage: stage);
}

final corpLookupProvider = NotifierProvider.autoDispose<CorpLookup, Lookup?>(
  CorpLookup.new,
);

final class CorpLookup extends Notifier<Lookup?> {
  Timer? _timer;
  void Function()? _cancel;
  @override
  Lookup? build() {
    ref.watch(corpScopeProvider);
    ref.onDispose(_stop);
    return null;
  }

  void _stop() {
    _timer?.cancel();
    _cancel?.call();
    _cancel = null;
  }

  void clear() {
    _stop();
    state = null;
  }

  void typed(GroupRole role, String value) {
    _stop();
    final next = Lookup(role, value);
    state = next;
    if (next.query.isEmpty ||
        ref.read(corpScopeProvider)?.access.allows(accessAdminPermission) !=
            true) {
      return;
    }
    _timer = ref.read(accessSummaryRetryTimerProvider)(
      const Duration(milliseconds: 300),
      () {
        if (ref.mounted && state == next) unawaited(find());
      },
    );
  }

  void ambiguous(GroupRole role, String name) {
    _stop();
    state = Lookup(role, name, stage: LookupStage.ambiguous);
  }

  Future<void> find({Lookup? restart}) async {
    final current = restart ?? state;
    if (current == null || current.stage == LookupStage.finding) return;
    _stop();
    if (current.query.runes.length < 3) {
      state = current.at(LookupStage.short);
      return;
    }
    final pending = state = current.at(LookupStage.finding);
    final result = await ref
        .read(corpProvider.notifier)
        .search(current.role, current.query, (cancel) => _cancel = cancel);
    if (!ref.mounted || pending != state) return;
    _cancel = null;
    state = switch (result) {
      GroupSearch(limited: true) => current.at(LookupStage.limited),
      GroupSearch(ambiguous: true) => current.at(LookupStage.ambiguous),
      GroupSearch(status: AccessStatus.ok, :final matches, :final more) =>
        Lookup(
          current.role,
          current.text,
          stage: LookupStage.ready,
          rows: matches,
          more: more,
        ),
      _ => current.at(LookupStage.failed),
    };
  }
}
