import 'dart:async';
import 'dart:convert';

import 'package:serverpod/serverpod.dart';

import '../affiliation/member_state_reader.dart';
import '../esi/sso_sessions.dart';
import '../generated/protocol.dart';
import '../privacy/privacy_scope.dart';
import 'access_capabilities.dart';
import 'capability_catalogue.dart';
import 'state_capability_policy.dart';

/// The exact-session authorization result for one attempted admission.
sealed class CapabilityResult<T> {
  const CapabilityResult._();
}

/// The check allowed the operation and returned its result.
final class CapabilityAllowed<T> extends CapabilityResult<T> {
  const CapabilityAllowed._(this.value) : super._();

  /// Result of the admitted operation.
  final T value;
}

/// The session or the required current grant was missing.
final class CapabilityDenied<T> extends CapabilityResult<T> {
  const CapabilityDenied._() : super._();
}

/// Authority could not be confirmed; no protected operation ran.
final class CapabilityUnavailable<T> extends CapabilityResult<T> {
  const CapabilityUnavailable._() : super._();
}

/// How a signed-in account is shown to its own pilot (design D7).
///
/// Presentation only: every call is still authorized on its own.
enum AccountStanding {
  /// Member state member, or a capability despite no member state.
  member,

  /// Member state guest.
  guest,

  /// Member state none and no capability.
  noAccess,
}

/// A one-operation permit issued only in [CapabilityGate.authorize].
final class CapabilityAdmission implements AssignmentPermit {
  const CapabilityAdmission._(this.accountId, this._capability, this._groupId);

  /// Current Kaname account of the signing session, not a claimed target ID.
  @override
  final int accountId;
  final Capability _capability;
  final int? _groupId;

  /// Rejects a permit issued for a different operation or target.
  void require(Capability capability, {int? groupId}) {
    if (!identical(capability, _capability) || groupId != _groupId) {
      throw StateError('Wrong capability admission.');
    }
  }
}

/// Evaluates the exact live signer and current grants in one Postgres statement.
///
/// Compiled declarations and startup policy are immutable; no result is cached.
/// The live viewer's own scope and the capability ids its grant projection
/// read in the same statement.
typedef CapabilityGrants = ({PrivacyScope scope, List<String> ids});

final class CapabilityGate {
  /// Prepares the install's registered declarations and state rules.
  CapabilityGate({
    required this.catalogue,
    required StateCapabilityPolicy policy,
    required MemberStateReader states,
  }) : _states = states,
       _checks = {
         for (final capability in catalogue.declarations)
           capability: _GrantQuery([capability], policy, states),
       },
       _summary = _GrantQuery(catalogue.declarations, policy, states);

  static final _installed = Expando<CapabilityGate>();

  /// The module declarations supported by this install.
  final CapabilityCatalogue catalogue;
  final Map<Capability, _GrantQuery> _checks;
  final _GrantQuery _summary;
  final MemberStateReader _states;

  /// Reads an account's standing for the exact session that asks.
  late final SessionStanding standing = SessionStanding._(this);

  /// Binds the gate before this Serverpod instance accepts requests.
  void bind(Serverpod pod) => _installed[pod] = this;

  /// This instance's gate; an unconfigured pod cannot authorize a capability.
  static CapabilityGate? forPod(Serverpod pod) => _installed[pod];

  /// Bounds access-control statements and locks without establishing a snapshot.
  static Future<void> bound(Session session, Transaction transaction) async {
    await session.db.unsafeExecute(
      "SET LOCAL statement_timeout = '5s'",
      transaction: transaction,
    );
    await session.db.unsafeExecute(
      "SET LOCAL lock_timeout = '1s'",
      transaction: transaction,
    );
  }

  /// Rechecks the exact session, then invokes [run] only with its current permit.
  ///
  /// A caller passing [transaction] owns its deadlines and commit, including
  /// expiry deletion on a denial. Only errors from the lookup are translated;
  /// errors in [run] propagate to the owner of the protected effect.
  Future<CapabilityResult<T>> authorize<T>(
    Session session,
    AuthenticationInfo? auth,
    Capability capability, {
    int? groupId,
    Transaction? transaction,
    required FutureOr<T> Function(CapabilityAdmission) run,
  }) => authorizeRequest(
    session,
    _own(session, auth),
    capability,
    groupId: groupId,
    transaction: transaction,
    run: run,
  );

  /// Rechecks [caller], which authentication selected for the request, while
  /// the work runs in [session], a session the request opened for it.
  ///
  /// Behaves as [authorize]; use it when the decision runs outside the
  /// request's own session, such as in a pooled admin session (design D14).
  Future<CapabilityResult<T>> authorizeRequest<T>(
    Session session,
    RequestCredential? caller,
    Capability capability, {
    int? groupId,
    Transaction? transaction,
    required FutureOr<T> Function(CapabilityAdmission) run,
  }) async {
    final check = _checks[capability];
    if (check == null) return CapabilityDenied<T>._();
    return switch (await _evaluate(
      session,
      caller,
      check,
      groupId,
      transaction,
    )) {
      CapabilityAllowed(value: (:final scope, :final ids))
          when ids.isNotEmpty =>
        CapabilityAllowed._(
          await run(CapabilityAdmission._(scope.account, capability, groupId)),
        ),
      CapabilityAllowed() || CapabilityDenied() => CapabilityDenied<T>._(),
      CapabilityUnavailable() => CapabilityUnavailable<T>._(),
    };
  }

  /// Reads in [transaction] while [permit], which this gate issued, is live.
  ///
  /// The permit proves a capability-gate decision; the read is the work that
  /// decision admits, with an [Opener] on the decision's own transaction. An
  /// error propagates.
  Future<T> reading<T>(
    Session session,
    Transaction transaction,
    CapabilityAdmission permit,
    Future<T> Function(Opener open) read,
  ) => Admission.decide(session, transaction, read);

  /// The account state of [account], for the admitted admin projection
  /// (ADR 0025).
  ///
  /// [permit] must hold the access-admin capability for [group]. Reads in
  /// [open]'s transaction and gives [MemberState.none] while no state policy
  /// is installed.
  Future<MemberState> assignmentState(
    Opener open,
    CapabilityAdmission permit,
    int group,
    int account,
  ) {
    permit.require(accessAdminCapability, groupId: group);
    return _states.readAccount(open, account);
  }

  /// Reads this exact viewer's live capabilities and delegation indicator.
  ///
  /// This is presentation data, not a permit to perform protected work. The
  /// group-membership capability in this summary means some active delegation
  /// or access administration, never authority over a particular group.
  Future<CapabilityResult<CapabilityGrants>> ownGrants(
    Session session,
    AuthenticationInfo? auth,
  ) => _evaluate(session, _own(session, auth), _summary, null, null);

  /// The request's own credential when [auth] names the session
  /// authentication selected for [session], else `null` (design D14).
  static RequestCredential? _own(Session session, AuthenticationInfo? auth) {
    final own = session.authenticated;
    return auth != null &&
            own != null &&
            auth.userIdentifier == own.userIdentifier &&
            auth.authId == own.authId
        ? SessionCredential.ofRequest(session)
        : null;
  }

  Future<CapabilityResult<CapabilityGrants>> _evaluate(
    Session session,
    SessionCredential? viewer,
    _GrantQuery check,
    int? groupId,
    Transaction? transaction,
  ) async {
    final authority = SsoSessions.forPod(session.serverpod);
    final account = switch (viewer) {
      RequestCredential(:final account) ||
      LiveViewer(:final account) => account,
      _ => null,
    };
    if (authority == null || viewer == null || account == null) {
      return const CapabilityDenied._();
    }
    // The grant projection is the path's one live-session lookup, so its
    // scope is the viewer's own (design D6).
    Future<CapabilityGrants?> lookup(Transaction tx) async {
      final found = await PrivacyScopes.resolveWithFacts(
        session,
        tx,
        null,
        (open) async => switch (await authority.readExactProjection(
          open,
          viewer,
          query: GrantIdsQuery(check.sql, {
            ...check.parameters,
            'group': groupId,
          }),
        )) {
          (:final viewer, :final value) => (
            viewer: viewer,
            targetOwned: false,
            facts: value,
          ),
          null => null,
        },
      );
      return found == null ? null : (scope: found.scope, ids: found.facts);
    }

    try {
      final grants = transaction != null
          ? await lookup(transaction)
          : await session.db.transaction((tx) async {
              await bound(session, tx);
              return lookup(tx);
            });
      return grants == null
          ? const CapabilityDenied._()
          : CapabilityAllowed._(grants);
    } on Exception {
      return const CapabilityUnavailable._();
    }
  }
}

/// The standing of the account behind one exact session.
///
/// It reads this viewer's capability summary, then the account's member
/// state, each as that session. The two reads can straddle a policy change;
/// the result then lags by one check, which is acceptable for a page choice.
final class SessionStanding {
  const SessionStanding._(this._gate);

  final CapabilityGate _gate;

  /// Reads the standing of [key] through the gate bound to this server.
  ///
  /// A server with no gate bound cannot say, so the answer is unavailable.
  static Future<CapabilityResult<AccountStanding>> of(
    Session session,
    SessionKey key,
  ) async {
    final gate = CapabilityGate.forPod(session.serverpod);
    if (gate == null) return const CapabilityUnavailable._();
    return gate.standing.read(session, key);
  }

  /// Reads the standing of the session named by [key].
  ///
  /// A session that is gone, or ends between the reads, is denied. Either
  /// read failing is unavailable, never a guess.
  Future<CapabilityResult<AccountStanding>> read(
    Session session,
    SessionKey key,
  ) async {
    final authority = SsoSessions.forPod(session.serverpod);
    if (authority == null) return const CapabilityUnavailable._();
    final SsoViewer? viewer;
    try {
      viewer = await authority.viewerForKey(session, key);
    } on Exception {
      return const CapabilityUnavailable._();
    }
    if (viewer == null) return const CapabilityDenied._();
    final summary = await _gate._evaluate(
      session,
      viewer.live,
      _gate._summary,
      null,
      null,
    );
    return switch (summary) {
      CapabilityAllowed(:final value) => await _rank(
        session,
        authority,
        viewer,
        value.ids.isNotEmpty,
      ),
      CapabilityDenied() => const CapabilityDenied._(),
      CapabilityUnavailable() => const CapabilityUnavailable._(),
    };
  }

  Future<CapabilityResult<AccountStanding>> _rank(
    Session session,
    SsoSessions authority,
    SsoViewer viewer,
    bool hasCapability,
  ) async {
    final rank = _gate._states.boundRankFor('live.account');
    try {
      // Without member-state rules every account is none.
      final value = rank == null
          ? 0
          : await session.db.transaction((tx) async {
              await CapabilityGate.bound(session, tx);
              return Admission.decide(
                session,
                tx,
                (open) async => (await authority.readExactProjection(
                  open,
                  viewer.live,
                  query: MemberRankQuery(rank.sql, rank.parameters),
                ))?.value,
              );
            });
      return switch (value) {
        null => const CapabilityDenied._(),
        2 => const CapabilityAllowed._(AccountStanding.member),
        1 => const CapabilityAllowed._(AccountStanding.guest),
        0 => CapabilityAllowed._(
          hasCapability ? AccountStanding.member : AccountStanding.noAccess,
        ),
        _ => const CapabilityUnavailable._(),
      };
    } on Exception {
      return const CapabilityUnavailable._();
    }
  }
}

// Both summary and single-operation reads use the same grant predicate; only
// registered declarations are supplied as requests. No state join if none of
// the requested capabilities can come from state.
final class _GrantQuery {
  factory _GrantQuery(
    Iterable<Capability> capabilities,
    StateCapabilityPolicy policy,
    MemberStateReader states,
  ) {
    var usesState = false;
    final requests = [
      for (final capability in capabilities)
        () {
          final member = policy.grants(MemberState.member, capability);
          final guest = policy.grants(MemberState.guest, capability);
          usesState = usesState || member || guest;
          return {
            'id': capability.id,
            'kind': capability.kind.name,
            'protected_grant': capability.protectedGroupGrant,
            'member': member,
            'guest': guest,
          };
        }(),
    ];
    final state = usesState ? states.boundRankFor('live.account') : null;
    return _GrantQuery._(
      '''
      WITH facts AS MATERIALIZED (
        SELECT EXISTS (
          SELECT 1 FROM access_group_member m
          JOIN access_group g ON g.id = m."groupId"
          WHERE m."accountId" = live.account AND g."systemKey" = @administrators
        ) AS admin, ${state == null ? '0' : '(${state.sql})'} AS rank
      )
      SELECT ARRAY(
        SELECT c.id
        FROM jsonb_to_recordset(@checks::jsonb) AS
          c(id text, kind text, protected_grant bool, member bool, guest bool)
        CROSS JOIN facts f
        WHERE (f.admin AND c.protected_grant)
           OR CASE c.kind
              WHEN 'ordinary' THEN (f.rank = 2 AND c.member) OR (f.rank = 1 AND c.guest)
                OR EXISTS (
                  SELECT 1 FROM access_group_member m
                  JOIN access_group g ON g.id = m."groupId"
                  JOIN access_group_grant p ON p."groupId" = g.id
                  WHERE m."accountId" = live.account AND g."archivedAt" IS NULL
                    AND g."systemKey" IS NULL AND p."capabilityId" = c.id
                )
              WHEN 'membership' THEN EXISTS (
                SELECT 1 FROM access_group_manager m
                JOIN access_group g ON g.id = m."groupId"
                WHERE m."accountId" = live.account AND g."archivedAt" IS NULL
                  AND g."systemKey" IS NULL AND (@group::bigint IS NULL OR g.id = @group::bigint)
              )
              ELSE false
              END
        ORDER BY c.id
      )
      ''',
      {
        ...?state?.parameters,
        'administrators': administratorsGroupKey,
        'checks': jsonEncode(requests),
      },
    );
  }

  const _GrantQuery._(this.sql, this.parameters);

  final String sql;
  final Map<String, Object?> parameters;
}
