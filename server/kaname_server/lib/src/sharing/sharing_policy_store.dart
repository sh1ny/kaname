import 'dart:io' show stderr;

import 'package:kaname_esi_sso/kaname_esi_sso.dart';
import 'package:serverpod/serverpod.dart';

import '../access_control/access_group_store.dart';
import '../access_control/capability_gate.dart';
import '../esi/sso_sessions.dart';
import '../generated/protocol.dart';
import 'sharing_policy_capability.dart';
import 'sharing_rules.dart';

/// The server setting that held the permission policy before versions existed.
const scopePolicySetting = 'KANAME_ESI_SCOPE_POLICY';

/// What a save of the sharing policy came to.
sealed class SharingSaveResult {
  const SharingSaveResult();
}

/// [current] holds the content that was sent, saved now or before.
final class SharingSaved extends SharingSaveResult {
  /// Names the version that holds the content.
  const SharingSaved(this.current, this.groups);

  /// The current version.
  final SharingPolicyVersionRow current;

  /// The groups it names.
  final List<SharingGroup> groups;
}

/// Another version than the named base is in use; nothing was saved.
final class SharingChanged extends SharingSaveResult {
  /// Names the version in use, or `null` when there is none.
  const SharingChanged(this.current, this.groups);

  /// The current version.
  final SharingPolicyVersionRow? current;

  /// The groups it names.
  final List<SharingGroup> groups;
}

/// A chosen group isn't an active ordinary group; nothing was saved.
final class SharingRefused extends SharingSaveResult {
  /// Names the groups at fault by the kind that chose them.
  const SharingRefused(this.faults);

  /// The IDs of the groups at fault, only for kinds that have one.
  final Map<SharingKind, List<String>> faults;
}

/// The content breaks a rule of the policy; nothing was saved.
final class SharingInvalid extends SharingSaveResult {
  /// The content was refused before any version was read.
  const SharingInvalid();
}

/// The save failed before its commit; nothing was saved.
final class SharingUnavailable extends SharingSaveResult {
  /// The database didn't take the save.
  const SharingUnavailable();
}

/// The answer to the commit was lost, so the version may or may not exist.
final class SharingUnconfirmed extends SharingSaveResult {
  /// Only a later read can tell what happened.
  const SharingUnconfirmed();
}

/// The person may not manage the policy; nothing was looked at.
final class SharingDenied extends SharingSaveResult {
  /// The same whether or not a policy exists.
  const SharingDenied();
}

/// What the copy of the setting found.
enum _Setting { absent, invalid, valid }

/// Owns the versions of the sharing policy (ADR 0028).
///
/// Only a change of the Skills level changes the fingerprint. `esiRevision`
/// is copied from version to version and never raised.
final class SharingPolicyStore {
  /// Falls back to [setting], the parsed server setting, while no version
  /// exists.
  SharingPolicyStore(
    ScopePolicy? setting, {
    this._now = DateTime.now,
    this._report = _toStderr,
  }) : _setting = setting,
       _found = setting == null ? _Setting.absent : _Setting.valid;

  /// Reads the setting from [environment]. A malformed one permits nothing.
  SharingPolicyStore.fromEnvironment(
    Map<String, String> environment, {
    this._now = DateTime.now,
    this._report = _toStderr,
  }) : _setting = ScopePolicy.parse(environment[scopePolicySetting]),
       _found = switch (environment[scopePolicySetting]) {
         null || '' => _Setting.absent,
         final value when ScopePolicy.parse(value) == null => _Setting.invalid,
         _ => _Setting.valid,
       };

  static final _installed = Expando<SharingPolicyStore>();

  final ScopePolicy? _setting;
  final _Setting _found;
  final DateTime Function() _now;
  final void Function(String line) _report;

  static void _toStderr(String line) => stderr.writeln(line);

  /// Binds the store before [pod] accepts requests.
  void bind(Serverpod pod) => _installed[pod] = this;

  /// The store bound to [pod], if any.
  static SharingPolicyStore? forPod(Serverpod pod) => _installed[pod];

  /// The current version, or `null` while the install has no policy.
  static Future<SharingPolicyVersionRow?> current(
    Session session,
    Transaction transaction,
  ) => SharingPolicyVersionRow.db.findFirstRow(
    session,
    orderBy: (t) => t.version.desc(),
    transaction: transaction,
  );

  /// The permissions to ask EVE for, from the current version.
  ///
  /// While no version exists the server setting answers, and without one
  /// nothing is asked for: `null`. Call it in the transaction that decides,
  /// so a level change that committed before is seen (design D2).
  static Future<ScopePolicy?> scopePolicy(
    Session session,
    Transaction transaction,
  ) async => switch (await current(session, transaction)) {
    final version? => ScopePolicy.forSkills(
      version.esiRevision,
      skillsScopeLevel(version.rules),
    ),
    null => forPod(session.serverpod)?._setting,
  };

  /// The groups that [versions] name, with their names of today.
  static Future<List<SharingGroup>> groupsOf(
    Session session,
    Transaction transaction,
    Iterable<SharingPolicyVersionRow> versions,
  ) => AccessGroupStore.sharingGroups(session, transaction, {
    for (final version in versions)
      for (final rule in version.rules) ...rule.groupIds,
  });

  /// Copies the setting into version 1 when no version exists, and logs what
  /// the operator has to know about the setting.
  ///
  /// Never throws: until the copy succeeds the setting keeps deciding.
  Future<void> importAtStart(Serverpod pod) async {
    try {
      final (:current, :imported) = await pod.withSession(
        (session) => session.db.transaction((tx) async {
          await CapabilityGate.bound(session, tx);
          return ensureImported(session, tx);
        }),
        enableLogging: false,
      );
      if (imported) return reportImported();
      switch (_found) {
        case _ when current != null:
          if (_found != _Setting.absent) {
            _report(
              'sharing policy: version ${current.version} is in use; '
              '$scopePolicySetting is ignored and can be removed',
            );
          }
        case _Setting.invalid:
          _report(
            'sharing policy: $scopePolicySetting is invalid; '
            'no policy was saved and no EVE permission is requested',
          );
        case _Setting.absent || _Setting.valid:
          _report(
            'sharing policy: none exists; no EVE permission is requested',
          );
      }
    } on Object catch (error) {
      _report(
        _found == _Setting.valid
            ? 'sharing policy: could not confirm that $scopePolicySetting was '
                  'copied (${error.runtimeType}); keep it set, then start the '
                  'server again'
            : 'sharing policy: could not read it (${error.runtimeType})',
      );
    }
  }

  /// Logs that the setting became version 1. Call it only once the
  /// transaction of an [ensureImported] that imported has committed.
  void reportImported() => _report(
    'sharing policy: $scopePolicySetting was copied to version 1 '
    'and can be removed',
  );

  /// Reads the current version, after copying the setting when none exists.
  ///
  /// Two servers that copy at once make one version: the later insert waits
  /// for the first and then finds its row. Needs read-committed isolation.
  Future<({SharingPolicyVersionRow? current, bool imported})> ensureImported(
    Session session,
    Transaction transaction,
  ) async {
    final found = await current(session, transaction);
    final setting = _setting;
    if (found != null || setting == null) {
      return (current: found, imported: false);
    }
    final made = await _insert(
      session,
      transaction,
      version: 1,
      source: SharingPolicySource.imported,
      esiRevision: setting.revision,
      rules: importedSharingRules(setting),
    );
    return (
      current: made ?? await current(session, transaction),
      imported: made != null,
    );
  }

  /// Saves [rules] as the version after [base], which is 0 when the editor
  /// saw no policy.
  ///
  /// Checks the right first, in the same transaction.
  Future<SharingSaveResult> save(
    Session session,
    int base,
    List<SharingRule> rules,
  ) async {
    final gate = CapabilityGate.forPod(session.serverpod);
    if (gate == null || SsoSessions.authenticationUnavailable(session)) {
      return const SharingUnavailable();
    }
    var wrote = false;
    try {
      final admitted = await session.db.transaction((tx) async {
        await CapabilityGate.bound(session, tx);
        final done = await gate.authorize(
          session,
          session.authenticated,
          sharingPolicyCapability,
          transaction: tx,
          run: (permit) =>
              _admittedSharingSave(session, tx, permit, base, rules),
        );
        if (done case CapabilityAllowed(:final value)) wrote = value.wrote;
        return done;
      });
      switch (admitted) {
        case CapabilityAllowed(
          value: (:final result, :final imported, wrote: _),
        ):
          if (imported) reportImported();
          return result;
        case CapabilityDenied():
          return const SharingDenied();
        case CapabilityUnavailable():
          return const SharingUnavailable();
      }
    } on Exception {
      return wrote ? const SharingUnconfirmed() : const SharingUnavailable();
    }
  }

  Future<({SharingSaveResult result, bool imported, bool wrote})>
  _admittedSharingSave(
    Session session,
    Transaction tx,
    CapabilityAdmission permit,
    int base,
    List<SharingRule> rules,
  ) async {
    permit.require(sharingPolicyCapability);
    if (!validSharingRules(rules)) {
      return (result: const SharingInvalid(), imported: false, wrote: false);
    }
    var (:current, :imported) = await ensureImported(session, tx);
    while (true) {
      final version = current?.version ?? 0;
      SharingSaveResult? answer;
      if (current != null && sameSharingRules(current.rules, rules)) {
        answer = SharingSaved(current, await groupsOf(session, tx, [current]));
      } else if (version != base) {
        answer = SharingChanged(
          current,
          await groupsOf(session, tx, [?current]),
        );
      } else if (await _faults(session, tx, rules) case final faults
          when faults.isNotEmpty) {
        answer = SharingRefused(faults);
      }
      if (answer != null) {
        return (result: answer, imported: imported, wrote: false);
      }
      final made = await _insert(
        session,
        tx,
        version: base + 1,
        source: SharingPolicySource.saved,
        esiRevision: current?.esiRevision ?? 1,
        rules: completeSharingRules(rules),
      );
      if (made != null) {
        return (
          result: SharingSaved(made, await groupsOf(session, tx, [made])),
          imported: imported,
          wrote: true,
        );
      }
      // Another save took this number, so its row decides now.
      current = await SharingPolicyStore.current(session, tx);
    }
  }

  static Future<Map<SharingKind, List<String>>> _faults(
    Session session,
    Transaction tx,
    List<SharingRule> rules,
  ) async {
    final groups = await AccessGroupStore.sharingGroups(session, tx, {
      for (final rule in rules) ...rule.groupIds,
    });
    final active = {
      for (final group in groups)
        if (!group.archived) group.id,
    };
    return {
      for (final rule in rules)
        if ([
              for (final id in rule.groupIds)
                if (!active.contains(id)) id,
            ]
            case final gone when gone.isNotEmpty)
          rule.kind: gone,
    };
  }

  Future<SharingPolicyVersionRow?> _insert(
    Session session,
    Transaction tx, {
    required int version,
    required SharingPolicySource source,
    required int esiRevision,
    required List<SharingRule> rules,
  }) async => (await SharingPolicyVersionRow.db.insert(
    session,
    [
      SharingPolicyVersionRow(
        version: version,
        createdAt: _now().toUtc(),
        source: source,
        esiRevision: esiRevision,
        rules: rules,
      ),
    ],
    transaction: tx,
    ignoreConflicts: true,
  )).firstOrNull;
}
