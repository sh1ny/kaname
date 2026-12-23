import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaname_client/kaname_client.dart';

import '../../esi_sso/data/session_credential.dart';
import '../../esi_sso/logic/account.dart';
import 'connected_access.dart';
import 'sharing_policy.dart';
import 'sharing_rules.dart';

/// Where the editor stands.
sealed class SharingDraftState {
  const SharingDraftState();
}

/// Nobody is editing.
final class SharingIdle extends SharingDraftState {
  /// Creates the state.
  const SharingIdle();
}

/// The edit ended with [current] in use.
final class SharingSettled extends SharingDraftState {
  /// Creates the state.
  const SharingSettled(this.current, this.names, {this.notice});

  /// The version in use.
  final SharingPolicyVersion current;

  /// The groups that the version names.
  final SharingNames names;

  /// What the page says about it, or null when someone else saved it.
  final SharingNotice? notice;
}

/// Changes that exist only in this app's memory.
final class SharingDraft extends SharingDraftState {
  /// Creates the draft.
  const SharingDraft({
    required this.base,
    required this.rules,
    required this.names,
    this.step = const SharingForm(),
    this.compared = false,
    this.pending = false,
  });

  /// The version that the changes are compared with; null for a first policy.
  final SharingPolicyVersion? base;

  /// The form. A kind at Never still remembers its ticks here.
  final List<SharingRule> rules;

  /// The groups that the form or [base] names.
  final SharingNames names;

  /// What is on screen.
  final SharingStep step;

  /// Whether [base] is a version that someone else saved meanwhile.
  final bool compared;

  /// Whether an earlier try got no answer and may still arrive.
  final bool pending;

  /// The kinds that differ from the version the edit began with.
  List<SharingChange> get edits =>
      sharingChanges(base?.rules ?? everythingNever(), rules);

  /// What the review lists. A first policy lists every kind.
  List<SharingChange> get changes => sharingChanges(base?.rules, rules);

  /// The number that the next version gets.
  int get next => (base?.version ?? 0) + 1;

  /// Whether the form waits for an answer.
  bool get closed => step is SharingSaving || step is SharingUnknown;

  /// This draft at another [step].
  SharingDraft at(SharingStep step, {bool? pending}) => SharingDraft(
    base: base,
    rules: rules,
    names: names,
    compared: compared,
    pending: pending ?? this.pending,
    step: step,
  );
}

/// One screen of the edit.
sealed class SharingStep {
  const SharingStep();
}

/// The form.
final class SharingForm extends SharingStep {
  /// Creates the step.
  const SharingForm({
    this.unchanged = false,
    this.archived = const [],
    this.archivedKinds = const [],
  });

  /// Whether Review changes found nothing to save.
  final bool unchanged;

  /// The groups that left the form because they were archived.
  final List<SharingGroup> archived;

  /// The kinds that named them.
  final List<SharingKind> archivedKinds;
}

/// The question whether to drop the changes.
final class SharingDiscard extends SharingStep {
  /// Creates the step.
  const SharingDiscard();
}

/// The list of groups for [kind].
final class SharingPicking extends SharingStep {
  /// Creates the step.
  const SharingPicking(this.kind);

  /// The kind whose audience is chosen.
  final SharingKind kind;
}

/// Why the review is open again.
enum SharingProblem {
  /// The server answered that it did not save.
  failed,

  /// Check found the version from before the edit still in use.
  notYet,
}

/// The review.
final class SharingReview extends SharingStep {
  /// Creates the step.
  const SharingReview([this.problem]);

  /// What came before, or null for a fresh review.
  final SharingProblem? problem;
}

/// The save is out.
final class SharingSaving extends SharingStep {
  /// Creates the step.
  const SharingSaving();
}

/// The answer was lost. Only Check leads on.
final class SharingUnknown extends SharingStep {
  /// Creates the step.
  const SharingUnknown({this.checking = false, this.inForm = false});

  /// Whether Check is reading.
  final bool checking;

  /// Whether the message stands in the closed form and not in the question.
  final bool inForm;
}

/// Another version is in use.
final class SharingConflict extends SharingStep {
  /// Creates the step.
  const SharingConflict(this.current, this.names);

  /// The version in use.
  final SharingPolicyVersion current;

  /// The groups that the version names.
  final SharingNames names;
}

/// The unsaved changes of the signed-in account on this server.
///
/// They outlive the page, so a visit elsewhere or an access check keeps them.
/// They are never written to the device.
final sharingDraftProvider = NotifierProvider<SharingEditor, SharingDraftState>(
  SharingEditor.new,
);

/// Owns the draft and its one save at a time.
final class SharingEditor extends Notifier<SharingDraftState> {
  /// The version that the page read last.
  (SharingPolicyVersion, SharingNames)? _seen;

  @override
  SharingDraftState build() {
    _seen = null;
    ref.watch(
      connectedAccountSessionProvider.select(
        (viewer) => viewer == null
            ? null
            : (viewer.origin, viewer.credential, viewer.pilot.memberId),
      ),
    );
    ref.listen(connectedAccessProvider, (_, access) {
      final lost = switch (access) {
        AccessReady() => !access.allows(sharingPolicyPermission),
        AccessLoading(:final lost) => lost,
        // Another area's refusal says nothing about this right.
        AccessUnavailable() || AccessDisconnected() => false,
      };
      if (lost) state = const SharingIdle();
    });
    // Another visit opens on the form, never inside an old question.
    ref.listen(policyScopeProvider, (_, _) {
      if (state case final SharingDraft draft) {
        final rest = _resting(draft);
        if (!identical(rest, draft)) state = rest;
      }
    });
    return const SharingIdle();
  }

  static SharingDraft _resting(SharingDraft draft) => switch (draft.step) {
    SharingForm() || SharingSaving() => draft,
    SharingUnknown(:final checking, inForm: false) => draft.at(
      SharingUnknown(checking: checking, inForm: true),
    ),
    SharingUnknown() => draft,
    SharingDiscard() ||
    SharingPicking() ||
    SharingReview() ||
    SharingConflict() => draft.at(const SharingForm()),
  };

  /// Opens the form on [current], or on a first policy.
  ///
  /// A group that was archived meanwhile isn't in the form.
  void start(SharingPolicyVersion? current, SharingNames names) {
    if (state is SharingDraft) return;
    state = SharingDraft(
      base: current,
      names: names,
      rules: [
        for (final rule in current?.rules ?? everythingNever())
          rule.copyWith(
            groupIds: [
              for (final id in rule.groupIds)
                if (names[id]?.archived != true) id,
            ],
          ),
      ],
    );
  }

  /// The draft while its form or its picker accepts changes.
  SharingDraft? get _open => switch (state) {
    final SharingDraft draft
        when draft.step is SharingForm || draft.step is SharingPicking =>
      draft,
    _ => null,
  };

  void _edit(SharingKind kind, SharingRule Function(SharingRule) change) {
    final draft = _open;
    if (draft == null) return;
    state = SharingDraft(
      base: draft.base,
      rules: draft.rules.replacing(change(draft.rules.of(kind))),
      names: draft.names,
      compared: draft.compared,
      pending: draft.pending,
      step: draft.step is SharingPicking ? draft.step : const SharingForm(),
    );
  }

  /// Chooses whether members are asked for [kind].
  void level(SharingKind kind, SharingLevel level) =>
      _edit(kind, (rule) => rule.copyWith(level: level));

  /// Ticks or clears Administrators for [kind].
  void administrators(SharingKind kind, {required bool chosen}) =>
      _edit(kind, (rule) => rule.copyWith(administrators: chosen));

  /// Ticks or clears Every member for [kind].
  void everyMember(SharingKind kind, {required bool chosen}) =>
      _edit(kind, (rule) => rule.copyWith(everyMember: chosen));

  /// Adds [group] to the audience of [kind], or takes it away.
  void group(SharingKind kind, SharingGroup group, {required bool chosen}) {
    final draft = _open;
    if (draft == null) return;
    final ids = {...draft.rules.of(kind).groupIds};
    if (chosen && ids.length >= sharingGroupLimit) return;
    chosen ? ids.add(group.id) : ids.remove(group.id);
    state = SharingDraft(
      base: draft.base,
      rules: draft.rules,
      names: {...draft.names, group.id: group},
      compared: draft.compared,
      pending: draft.pending,
      step: draft.step,
    );
    _edit(kind, (rule) => rule.copyWith(groupIds: [...ids]));
  }

  /// Opens the list of groups for [kind].
  void pick(SharingKind kind) {
    if (_open case final draft?) state = draft.at(SharingPicking(kind));
  }

  /// Opens the review, or says that there is nothing to save.
  void review() {
    final draft = _open;
    if (draft == null) return;
    state = draft.at(
      draft.changes.isEmpty
          ? const SharingForm(unchanged: true)
          : const SharingReview(),
    );
  }

  /// Leaves the form. With changes in it, it asks first.
  void cancel() {
    final draft = _open;
    if (draft == null) return;
    state = draft.edits.isEmpty
        ? const SharingIdle()
        : draft.at(const SharingDiscard());
  }

  /// Drops the changes after the question.
  void discard() {
    if (state case SharingDraft(step: SharingDiscard())) {
      state = const SharingIdle();
    }
  }

  /// Leads from a question back to the form with the changes.
  void back() {
    if (state case final SharingDraft draft) state = _resting(draft);
  }

  /// Takes note of the version in use that the page has just read.
  ///
  /// A conflict that names an older one moves on to this one. So does a review
  /// that waits for an earlier try, because this may be what that try saved.
  void seen(SharingPolicyVersion current, SharingNames names) {
    _seen = (current, names);
    if (state case final SharingDraft draft) {
      final compared = switch (draft.step) {
        SharingConflict(:final current) => current.version,
        SharingReview() when draft.pending => draft.base?.version ?? 0,
        _ => null,
      };
      if (compared != null && compared < current.version) {
        state = _compared(draft, (current, names));
      }
    }
  }

  /// Shows the version that someone else saved, without the changes.
  void openNew() {
    if (state case SharingDraft(
      step: SharingConflict(:final current, :final names),
    )) {
      state = SharingSettled(current, names);
    }
  }

  /// Reviews the changes again, compared with the version now in use.
  void keep() {
    if (state case SharingDraft(
      :final rules,
      names: final known,
      step: SharingConflict(:final current, :final names),
    )) {
      state = SharingDraft(
        base: current,
        rules: rules,
        names: {...known, ...names},
        compared: true,
        step: const SharingReview(),
      );
    }
  }

  /// Sends the reviewed content once, against the version it was compared with.
  Future<void> save() async {
    final scope = ref.read(policyScopeProvider);
    final draft = state;
    if (scope == null ||
        draft is! SharingDraft ||
        draft.step is! SharingReview) {
      return;
    }
    final sending = draft.at(const SharingSaving());
    state = sending;
    final send = accessRead<SharingPolicySave>(ref, scope.client);
    ref.onDispose(send.cancel);
    SharingPolicySave? reply;
    int? status;
    try {
      // The server never saw a request that the ingress refused as busy, but
      // the person decides whether to send it again.
      reply = await send.run(
        (api) => api.sharingPolicySave(
          draft.base?.version ?? 0,
          draft.rules.settled,
        ),
        retryBusy: false,
      );
    } on ServerpodClientHttpException catch (error) {
      status = error.statusCode;
    }
    if (!ref.mounted || !identical(state, sending)) return;
    final refusal = status == null ? null : sessionRefusalOf(status);
    final failed = sending.at(const SharingReview(SharingProblem.failed));
    _arrive(switch (reply) {
      SharingPolicySave(
        outcome: SharingSaveOutcome.saved,
        :final current?,
        :final groups,
      ) =>
        SharingSettled(
          current,
          sharingNames(groups),
          notice: SharingNotice.saved,
        ),
      SharingPolicySave(
        outcome: SharingSaveOutcome.changed,
        :final current?,
        :final groups,
      ) =>
        _compared(sending, _newest(current, sharingNames(groups))),
      SharingPolicySave(outcome: SharingSaveOutcome.refused, :final faults)
          when faults.isNotEmpty =>
        _without(sending, faults),
      // Said by the policy itself, so no access check has to confirm it.
      SharingPolicySave(outcome: SharingSaveOutcome.denied) =>
        const SharingIdle(),
      SharingPolicySave(
        outcome: SharingSaveOutcome.unavailable ||
            SharingSaveOutcome.invalid ||
            SharingSaveOutcome.refused,
      ) =>
        failed,
      null when status == 429 || refusal != null => failed,
      _ => sending.at(const SharingUnknown()),
    });
    final access = ref.read(connectedAccessProvider);
    if (access is! AccessReady) return;
    final frame = ref.read(connectedAccessProvider.notifier);
    if (refusal != null) {
      frame.refuseRead(access, refusal: refusal);
    } else if (reply?.outcome == SharingSaveOutcome.denied) {
      frame.recheckPolicy(access);
    }
  }

  /// Reads the policy in use to learn what became of a lost save.
  Future<void> check() async {
    final scope = ref.read(policyScopeProvider);
    if (scope == null) return;
    if (state case final SharingDraft draft) {
      if (draft.step case SharingUnknown(checking: false, :final inForm)) {
        state = draft.at(SharingUnknown(checking: true, inForm: inForm));
      } else {
        return;
      }
    } else {
      return;
    }
    final page = await readPolicy(
      ref,
      scope,
      (api) => api.sharingPolicy(),
      (page) => page.status,
    );
    if (!ref.mounted) return;
    // Another visit moves the message into the form while the read is out.
    if (state case final SharingDraft draft) {
      if (draft.step case SharingUnknown(checking: true, :final inForm)) {
        _arrive(
          page == null
              ? draft.at(SharingUnknown(inForm: inForm))
              : _checked(draft, page),
        );
      }
    }
  }

  /// [current], or what the page read when that is newer.
  ///
  /// An answer can take longer than the page's own read.
  (SharingPolicyVersion, SharingNames) _newest(
    SharingPolicyVersion current,
    SharingNames names,
  ) => switch (_seen) {
    final seen? when seen.$1.version > current.version => seen,
    _ => (current, names),
  };

  SharingDraftState _checked(SharingDraft draft, SharingPolicyPage page) {
    final found = switch (page.current) {
      final current? => _newest(current, sharingNames(page.groups)),
      null => _seen,
    };
    final current = found?.$1;
    if (found == null ||
        current == null ||
        current.version == draft.base?.version &&
            sharingChanges(current.rules, draft.rules).isNotEmpty) {
      return draft.at(
        const SharingReview(SharingProblem.notYet),
        pending: true,
      );
    }
    return _compared(draft, found);
  }

  /// Another version is in use, and it may already say what [draft] says.
  static SharingDraftState _compared(
    SharingDraft draft,
    (SharingPolicyVersion, SharingNames) found,
  ) {
    final (current, names) = found;
    return sharingChanges(current.rules, draft.rules).isEmpty
        ? SharingSettled(current, names, notice: SharingNotice.checked)
        : draft.at(SharingConflict(current, names), pending: false);
  }

  static SharingDraft _without(
    SharingDraft draft,
    Map<SharingKind, List<String>> faults,
  ) {
    final gone = {for (final ids in faults.values) ...ids};
    return SharingDraft(
      base: draft.base,
      names: {
        ...draft.names,
        for (final id in gone) id: ?draft.names[id]?.copyWith(archived: true),
      },
      compared: draft.compared,
      pending: draft.pending,
      rules: [
        for (final rule in draft.rules)
          rule.copyWith(
            groupIds: [
              for (final id in rule.groupIds)
                if (!gone.contains(id)) id,
            ],
          ),
      ],
      step: SharingForm(
        archived: [for (final id in gone) ?draft.names[id]],
        archivedKinds: [
          for (final kind in SharingKind.values)
            if (faults.containsKey(kind)) kind,
        ],
      ),
    );
  }

  /// Shows an answer, or only its form when the page is closed by now.
  void _arrive(SharingDraftState next) {
    state = next is SharingDraft && ref.read(policyScopeProvider) == null
        ? _resting(next)
        : next;
  }
}
