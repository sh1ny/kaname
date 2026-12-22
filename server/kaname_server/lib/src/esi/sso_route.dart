import 'dart:convert';
import 'dart:io' show InternetAddress;

import 'package:kaname_esi_sso/kaname_esi_sso.dart';
import 'package:serverpod/serverpod.dart';

import '../access_control/capability_gate.dart';
import '../generated/protocol.dart' show MemberState, SsoIdentityRow;
import '../network/client_identity.dart';
import '../network/trusted_proxies.dart';
import '../privacy/catalogue.dart';
import '../privacy/privacy_scope.dart';
import '../sharing/sharing_policy_store.dart';
import 'character_action.dart';
import 'character_permission.dart';
import 'closing_page.dart';
import 'esi_call_log_store.dart';
import 'member_account_endpoint.dart' show memberWireId;
import 'member_accounts.dart';
import 'member_roster_store.dart';
import 'server_sso_grants.dart';
import 'session_client.dart';
import 'sso_cookie_request.dart';
import 'sso_handoff.dart';
import 'sso_held_outcomes.dart';
import 'sso_return_address.dart';
import 'sso_sessions.dart';
import 'sso_skills.dart';

/// What a web attempt asks for.
enum _AttemptKind { signIn, permission, link }

/// A runtime-local attempt bound to the app and, on web, to its browser.
final class _Attempt {
  _Attempt({
    required this.client,
    required this.id,
    required this.state,
    required this.order,
    required this.proofDigest,
    required this.browserDigest,
    required this.expires,
    required this.scoped,
    required this.kind,
    required this.returnTo,
    required this.notice,
    required this.delivery,
    required this.port,
    this.sourceSessionDigest,
    this.link,
    this.privateLink = false,
  });
  final ClientKey client;
  final String id;
  final String state;
  final int order;
  final String proofDigest;
  final String? browserDigest;
  final DateTime expires;
  final SsoRequestedGrant? scoped;
  final LinkSource? link;
  final bool privateLink;
  final _AttemptKind kind;

  /// The normalised return address; the only one ever used (C4).
  final String returnTo;

  /// The random value that tells the starting tab its own attempt.
  final String notice;
  final String? delivery;
  final int? port;

  /// The digest of the session a permission or link attempt acts as.
  final String? sourceSessionDigest;

  /// Whether the callback finishes this attempt: every web attempt, which is
  /// bound by the attempt cookie (design D3). A native attempt has no cookie
  /// and finishes with its proof and one-time answer through `complete`.
  bool get finishesOnCallback => browserDigest != null;

  bool claimed = false;
  bool completing = false;
  String? completionDigest;
  NativeRefusal? failure;
  ProvenCharacter? proven;
  CcpGrant? scopedGrant;
  ({SsoOutcomeKind kind, int? approved, DateTime expires})? refusal;
}

/// Scoped attempt bound to the current session, owner and scope policy.
typedef SsoRequestedGrant = ({
  int sessionId,
  int accountId,
  int signer,
  int identityId,
  int revision,
  int ownershipGeneration,
  int? vaultGeneration,
  int? linkedGeneration,
  bool explicit,
  int? assignmentGeneration,
  String? assignmentPhase,
  int characterId,
  String owner,
  String fingerprint,
  Set<String> scopes,
});

/// How a grant write ended.
sealed class SsoGrantResult {
  const SsoGrantResult();
}

/// The grant is stored.
final class Granted extends SsoGrantResult {
  /// Creates the result.
  const Granted();
}

/// The character's EVE owner changed: a transfer was recorded and nothing was
/// granted.
final class GrantOwnershipChanged extends SsoGrantResult {
  /// Creates the result.
  const GrantOwnershipChanged();
}

/// The grant was refused or its session, proof or policy was no longer good.
final class GrantRefused extends SsoGrantResult {
  /// Creates the result; [sessionEnded] marks a rollback caused by the acting
  /// session ending, after which the caller reports the expiry.
  const GrantRefused({this.sessionEnded = false});

  /// Whether the acting session ended during the write.
  final bool sessionEnded;
}

/// Handles confidential SSO without sending the upstream grant to the app.
///
/// The return address is only the server-normalised value stored with the
/// attempt: `begin` normalises `returnTo` with [SsoReturnAddress.normalise],
/// and no callback parameter, page data or later request replaces it.
///
/// A web sign-in finishes on the callback: it signs in, sets the session
/// cookie, stores the settled outcome and serves the closing page. The app's
/// `complete` call only reads that outcome with the attempt's proof.
final class SsoRoute {
  /// Binds the handler to its configured install origin and trusted proxy set.
  /// [memberAccounts] lets integration tests hold a real link transaction at
  /// the acting-session lock without relying on a database timeout.
  /// [afterMoveLookup] lets tests act inside the handoff preparation's
  /// transaction, after its live-session lookup and before the target
  /// decision or anything else reads the selected character.
  SsoRoute({
    required this._registration,
    required this._allowLocalHttp,
    required this._trustedProxies,
    required this._oauth,
    required this._verifier,
    required SsoSessions sessions,
    required this._now,
    required this._withSession,
    this._grants,
    this._handoff,
    this._skills,
    MemberAccounts? memberAccounts,
    this._afterMoveLookup,
  }) : _sessions = sessions,
       _memberAccounts =
           memberAccounts ?? MemberAccounts(sessions, EsiCallLogStore()) {
    held = SsoHeldOutcomes(_now);
  }

  /// Settled web outcomes, stored before the callback reply is sent.
  late final SsoHeldOutcomes held;

  final CcpConfidential _registration;
  final bool _allowLocalHttp;
  final TrustedProxies _trustedProxies;
  final CcpOAuth _oauth;
  final CcpJwtVerifier _verifier;
  final SsoSessions _sessions;
  final MemberAccounts _memberAccounts;
  final Future<void> Function()? _afterMoveLookup;
  final DateTime Function() _now;
  final Future<T> Function<T>(Future<T> Function(Session)) _withSession;
  final ServerSsoGrants? _grants;
  int _targetWork = 0;
  int _detailReads = 0;
  final SsoHandoff? _handoff;
  final ServerSsoSkills? _skills;
  @AttemptSlot(_Attempt)
  final _attempts = <String, _Attempt>{};
  @AttemptSlot(_Attempt)
  final _states = <String, _Attempt>{};
  final _perClient = <ClientKey, int>{};
  int _exchanges = 0;
  int _managing = 0;
  int _listing = 0;
  final _readingAccounts = <int>{};

  static final _proof = RegExp(r'^[A-Za-z0-9_-]{43}$');
  static final _digest = RegExp(r'^[0-9a-f]{64}$');
  static final _endBody = RegExp(
    r'^\s*\{\s*"sessionRef"\s*:\s*"([0-9a-f]{32})"\s*\}\s*$',
  );
  static final _emptyBody = RegExp(r'^\s*\{\s*\}\s*$');
  static final _pageBody = RegExp(r'^\s*\{\s*"after"\s*:\s*"([^"]+)"\s*\}\s*$');
  static final _revokeBody = RegExp(
    r'^\s*\{\s*"entry"\s*:\s*"('
    '${SessionCursor.keyPattern}'
    r')"\s*\}\s*$',
  );
  static final _completion = RegExp(r'^[A-Za-z0-9_-]{22}$');
  static const _cookie = '__Host-kaname-sso';
  static const _callbackKeys = {
    'code',
    'state',
    'error',
    'error_description',
    'error_uri',
  };
  static const _lifetime = Duration(minutes: 5);

  static bool _matches(List<String> path) =>
      path.length >= 2 && path[0] == 'auth' && path[1] == 'esi';

  /// Refuses SSO paths before logging even when the install has no registration.
  static Middleware get disabledMiddleware =>
      (next) => (request) {
        final path = request.url.pathSegments;
        if (!_matches(path)) return next(request);
        return _failure(
          request.method == Method.post &&
                  request.url.path == '/auth/esi/native-return' &&
                  !request.url.hasQuery
              ? 503
              : 404,
        );
      };

  /// Installs exact routes before Serverpod's body, error and request logging.
  Middleware get middleware =>
      (next) => (request) {
        final path = request.url.pathSegments;
        return _matches(path) ? _dispatch(request, path) : next(request);
      };

  Future<Response> _dispatch(Request request, List<String> path) async {
    try {
      final ending = switch (path) {
        [_, _, 'session', 'end'] => true,
        _ => false,
      };
      if ((path.length != 3 && !ending) ||
          request.url.toString().length > 8192 ||
          !acceptsOrigin(request)) {
        return _failure(400);
      }
      final action = ending ? 'session/end' : path.last;
      if (action == 'callback') {
        return request.method == Method.get
            ? await _callback(request)
            : _failure(405);
      }
      final origin = _onlyHeader(request, 'origin');
      if (request.method != Method.post ||
          request.url.hasQuery ||
          (request.headers['origin'] != null &&
              origin != _registration.redirectUri.origin)) {
        return _failure(400);
      }
      if (action != 'session/end' && _namesAnotherSession(request)) {
        return _failure(409);
      }
      if (_onlyHeader(request, 'content-type')?.split(';').first !=
          'application/json') {
        return _failure(400);
      }
      final String raw;
      final Object? decoded;
      try {
        raw = await request
            .readAsString(maxLength: 2048)
            .timeout(const Duration(seconds: 10));
        decoded = jsonDecode(raw);
      } on Object {
        return _failure(400);
      }
      if (action == 'native-cancel') {
        return _cancelNative(request, raw, decoded);
      }
      if (action == 'native-return') {
        return _emptyBody.hasMatch(raw) &&
                _nativeHeaders(request) &&
                request.headers['authorization'] == null
            ? _json(200, {'nativeReturn': 1})
            : _failure(400);
      }
      if (action == 'begin' || action == 'character-allow') {
        final error = _checkStart(
          request,
          raw,
          decoded,
          selected: action == 'character-allow',
        );
        if (error != null) return error;
      }
      if (action == 'undo-link' || action == 'link-result') {
        return await _linkAction(request, action == 'undo-link', raw, decoded);
      }
      if (action.startsWith('character-')) {
        return await _characterRequest(request, action, raw, decoded);
      }
      if (decoded is Map<String, Object?> &&
          decoded.containsKey('characterId')) {
        return _failure(400);
      }
      if (action == 'sessions' ||
          action == 'revoke-session' ||
          action == 'revoke-others') {
        return await _manageSessions(request, action, raw);
      }
      final response = switch (action) {
        'session/end' => await _endSession(request, raw),
        'begin' => await _begin(request, decoded),
        'complete' => await _complete(request, raw, decoded),
        'viewer' => await _viewer(request),
        'sign-out' => await _signOut(request),
        'opt-in' => await _optIn(request, decoded),
        'skills' =>
          _emptyBody.hasMatch(raw) ? await _readSkills(request) : _failure(400),
        'take-intent' => await _takeIntent(request, decoded),
        'take' ||
        'release' ||
        'join' => await _handoffRequest(request, action, decoded),
        _ => _failure(404),
      };
      if (response.statusCode == 200) {
        final authenticated = switch (action) {
          'begin' =>
            decoded is Map<String, Object?> &&
                (decoded['link'] == true || decoded['scoped'] == true),
          'complete' || 'session/end' || 'sign-out' => false,
          _ => true,
        };
        if (authenticated) {
          final bearer = _credential(request, named: action != 'viewer');
          if (bearer != null) await _sample(bearer);
        }
      }
      return response;
    } on Object {
      return _failure(503);
    }
  }

  /// The outcome of a link after fresh proof: a lapsed proof is a refusal,
  /// anything else is opened as the catalogued outcome (design D8).
  ///
  /// An Undo proof the write issued goes out only through [Delivery.issued]
  /// to this request's [session], and is held sealed for the tab that proves
  /// it (design D11).
  static LinkReply _linkResult(
    Session session,
    AccountChange<MemberLinkResult> change,
  ) => switch (change) {
    ChangeRefused() => (result: const LinkRefused(), reply: null, held: null),
    ChangeSettled(:final outcome) => (
      result: Delivery.outcome<MemberLinkResult>(outcome),
      reply: Delivery.issued(session, outcome),
      held: Issuance.held(outcome),
    ),
  };

  Future<Response> _linkAction(
    Request request,
    bool undo,
    String raw,
    Object? input,
  ) async {
    if (input is! Map<String, Object?> ||
        input.length != 2 ||
        ':'.allMatches(raw).length != 2) {
      return _failure(400);
    }
    final proof = input['proof'];
    final target = input[undo ? 'characterId' : 'attemptId'];
    if (proof is! String || !_proof.hasMatch(proof) || target is! String) {
      return _failure(400);
    }
    final id = undo ? memberWireId(target) : null;
    if (undo ? id == null : !_proof.hasMatch(target)) return _failure(400);
    if (request.headers['authorization'] != null &&
        (!undo || _mixed(request))) {
      return _failure(400);
    }
    final token = _credential(request);
    if (token == null) return _failure(401);
    if (_targetWork >= 16) return _failure(429);
    _targetWork++;
    try {
      final result = await _withSession((s) async {
        if (id != null) {
          // The actor lookup and the target fact run inside the undo's own
          // transaction, ahead of any lock.
          final change = await _memberAccounts.undo(
            s,
            SessionByKey(SessionKey.of(token)),
            id,
            proof,
          );
          return switch (change) {
            ChangeRefused(denied: true) => _failure(401),
            ChangeRefused() => _json(
              200,
              Delivery.status({'status': UndoResult.refused.name}),
            ),
            ChangeSettled(:final outcome) =>
              switch (Delivery.outcome<UndoResult>(outcome)) {
                UndoResult.denied => _failure(401),
                final reply => _json(
                  200,
                  Delivery.status({'status': reply.name}),
                ),
              },
          };
        }
        final viewer = await _sessions.viewerForKey(s, SessionKey.of(token));
        if (viewer == null) return _failure(401);
        final actor = (
          account: viewer.accountId,
          session: viewer.sessionId,
          character: viewer.identity.characterId,
          live: viewer.live,
        );
        final source = (
          account: actor.account,
          session: actor.session,
          character: actor.character,
        );
        final record = held
            .read(
              target,
              (digest) => ssoDigestMatches(ssoDigest(proof), digest),
            )
            ?.addition;
        if (record == null || record.actor != source) return _failure(403);
        final collected = await _memberAccounts.collect(
          s,
          actor,
          record.link,
          record.credential,
        );
        return collected == null
            ? _failure(403)
            : _json(200, Delivery.issue(s, collected));
      });
      if (result.statusCode == 200) await _sample(token);
      return result;
    } finally {
      _targetWork--;
    }
  }

  static bool _mixed(Request request) =>
      SsoCookieRequest.carriesCookie(request) ||
      request.headers[SsoCookieRequest.markerHeader] != null ||
      SsoCookieRequest.namedSession(request) != null;

  Future<Response> _characterRequest(
    Request request,
    String action,
    String raw,
    Object? decoded,
  ) async {
    final operation = CharacterAction.parse(action, raw, decoded);
    if (operation == null) return _failure(400);
    if (request.headers['authorization'] != null && _mixed(request)) {
      return _failure(400);
    }
    final bearer = _credential(request);
    if (bearer == null) return _failure(401);
    final native = request.headers['authorization'] != null;
    if (operation is AllowSkills &&
            (decoded as Map<String, Object?>)['native'] != native ||
        operation is ApprovalMismatch && native ||
        (operation is LocalMismatch || operation is CharacterMove) && !native) {
      return _failure(400);
    }

    final detail =
        operation is CharacterDetails ||
        operation is ApprovalMismatch ||
        operation is LocalMismatch;
    final skills = operation is ReadSkills;
    if (skills
        ? _skillReads >= 16
        : _targetWork >= 16 || (detail && _detailReads >= 12)) {
      return _failure(429);
    }
    if (skills) {
      _skillReads++;
    } else {
      _targetWork++;
    }
    if (detail) _detailReads++;
    try {
      final key = SessionKey.of(bearer);
      switch (await _standing(key)) {
        case CapabilityDenied():
          return _failure(401);
        case CapabilityUnavailable():
          return _failure(503);
        case CapabilityAllowed(value: AccountStanding.noAccess):
          if (operation is! ReleaseMove) return _failure(403);
          final actor = await _withSession(
            (s) => _sessions.viewerForKey(s, key),
          );
          if (actor?.identity.characterId != operation.character) {
            return _failure(403);
          }
        case CapabilityAllowed():
          break;
      }
      final response = switch (operation) {
        CharacterMove() => await _move(key, operation),
        AllowSkills() => await _begin(request, decoded, allow: operation),
        ApprovalMismatch(:final attempt, :final proof) => await _heldMismatch(
          key,
          operation.character,
          attempt,
          proof,
        ),
        LocalMismatch(:final approved) => await _approvalResult(
          key,
          operation.character,
          approved,
        ),
        ReadSkills() => await _readSkills(request, selection: operation),
        CharacterDetails() || RemoveSkills() => await _withSession(
          (s) => _manageAccess(s, key, operation),
        ),
      };
      if (response.statusCode == 200) await _sample(bearer);
      return response;
    } finally {
      if (detail) _detailReads--;
      if (skills) {
        _skillReads--;
      } else {
        _targetWork--;
      }
    }
  }

  Future<Response> _manageAccess(
    Session s,
    SessionKey key,
    CharacterAction operation,
  ) async {
    final grants = _grants;
    if (grants == null) return _failure(503);
    final int id = operation.character;
    final budget = CharacterBudget(_now);
    try {
      return await s.db.transaction(
        (tx) async {
          await budget.limitIn(s, tx);
          // The scope comes from the actor lookup the operation already makes;
          // whether the target is on the account is a column of it.
          final found = await PrivacyScopes.resolveWithFacts<SsoViewer>(
            s,
            tx,
            id,
            (open) async {
              final lookup = await _sessions.actorTargeting(
                open,
                SessionByKey(key),
                id,
              );
              return lookup == null
                  ? null
                  : (
                      viewer: lookup.viewer.live,
                      targetOwned: lookup.targetOwned,
                      facts: lookup.viewer,
                    );
            },
          );
          if (found == null) return _failure(401);
          final (:scope, facts: actor) = found;
          switch (operation) {
            case CharacterMove() ||
                ReadSkills() ||
                AllowSkills() ||
                ApprovalMismatch() ||
                LocalMismatch():
              throw StateError('Not a permission detail or removal.');
            case CharacterDetails():
              final OwnConsequence consequence =
                  MemberRosterStore.ownConsequence(s.serverpod);
              final ScopePolicy? policy = await SharingPolicyStore.scopePolicy(
                s,
                tx,
              );
              final details = OwnRead.open(
                s,
                await OwnRead.run(s, scope.readKey(), (key) async {
                  final target = await SsoSessions.ownIdentity(key, id);
                  if (target == null || target.awaitingSignIn) return null;
                  final permission = await CharacterPermission.readOwn(
                    key,
                    target,
                  );
                  if (permission == null) return null;
                  return (
                    permission: permission,
                    effect: await consequence(key, target.id!),
                  );
                }),
              );
              if (details == null) return _failure(403);
              final (:permission, :effect) = details;
              budget.remaining();
              return _json(
                200,
                Delivery.scoped(scope, {
                  ...grants.details(permission, policy),
                  'rank': effect.rank.name,
                  'remainingRank': effect.remaining.name,
                  if (effect.rank == MemberState.member &&
                      effect.remaining == MemberState.guest)
                    'remainingName': effect.name,
                }),
              );
            case RemoveSkills(:final revision):
              // A foreign and a missing character are refused alike before
              // any character lock is taken.
              final owned = scope.own(id);
              if (owned is! OwnCharacter) return _failure(403);
              await budget.limitIn(s, tx);
              final removal = Delivery.outcome<PermissionRemoval>(
                await scope.mutate('esi-sso: remove skills', owned, (
                  open,
                ) async {
                  final access = await _sessions.lockAccess(
                    open,
                    actor,
                    id,
                    bounded: true,
                  );
                  // Nothing is written yet, so this commits: the lookup may
                  // have deleted the actor's expired session, and a later
                  // clock step back must not bring it back.
                  if (access == null) {
                    return commit(PermissionRemoval.unavailable);
                  }
                  // The lock waits spent part of the budget (design D6).
                  await budget.limit(open);
                  final target = access.target;
                  if (revision != target.authorityRevision) {
                    return abort(PermissionRemoval.stale);
                  }
                  final permission = await CharacterPermission.read(
                    open,
                    target,
                  );
                  if (!permission.canRemove) {
                    return abort(PermissionRemoval.refused);
                  }
                  await budget.limit(open);
                  open.beginWrite();
                  await permission.erase(open);
                  await SsoSessions.advanceAuthority(open, id);
                  return commit(PermissionRemoval.removed);
                }),
              );
              switch (removal) {
                case PermissionRemoval.stale:
                  return _staleTarget();
                case PermissionRemoval.unavailable:
                  return _failure(
                    await _sessions.viewerForKey(s, key, transaction: tx) ==
                            null
                        ? 401
                        : 403,
                  );
                case PermissionRemoval.refused:
                  // The lock saw the live session (design D6).
                  return _failure(403);
                case PermissionRemoval.removed:
                  if (await _sessions.viewerForKey(s, key, transaction: tx) ==
                      null) {
                    throw const CharacterSessionEnded();
                  }
                  budget.remaining();
                  return _json(200, {'status': 'removed'});
              }
          }
        },
        settings: operation is CharacterDetails
            ? const TransactionSettings(
                isolationLevel: IsolationLevel.repeatableRead,
              )
            : const TransactionSettings(),
      );
    } on CharacterSessionEnded {
      return _failure(await _sessions.viewerForKey(s, key) == null ? 401 : 503);
    }
  }

  /// The link actor of [source], with the live viewer this request's own
  /// lookup of the source session found (design D14).
  static MemberActor _actor(LinkSource source, SsoViewer live) => (
    account: source.account,
    session: source.session,
    character: source.character,
    live: live.live,
  );

  static const _snapshot = TransactionSettings(
    isolationLevel: IsolationLevel.repeatableRead,
  );

  static Response _staleTarget() => _json(403, {'status': 'staleTarget'});

  Future<void> _sample(String bearer) async {
    try {
      await _withSession((s) => _sessions.sampleActivity(s, ssoDigest(bearer)));
    } on Exception {
      // Acquiring a session for optional activity must not change the reply.
    }
  }

  Response _cancelNative(Request request, String raw, Object? body) {
    if (!_nativeHeaders(request) || request.headers['authorization'] != null) {
      return _failure(400);
    }
    if (body
        case <String, Object?>{
          'attemptId': final String id,
          'proof': final String proof,
        }
        when body.length == 2 &&
            CharacterAction.uniqueFields(raw, body) &&
            _proof.hasMatch(id) &&
            _proof.hasMatch(proof)) {
      // Lookup, proof check and removal share one synchronous turn with the
      // claim in _complete. The exchange retains its own slot until it exits.
      final a = _attempts[id];
      if (a != null &&
          !a.finishesOnCallback &&
          !a.completing &&
          ssoDigestMatches(ssoDigest(proof), a.proofDigest)) {
        _remove(a);
      }
      return _json(200, {'status': 'ok'});
    }
    return _failure(400);
  }

  static bool _nativeHeaders(Request request) =>
      request.headers['cookie'] == null &&
      request.headers[SsoCookieRequest.markerHeader] == null &&
      request.headers[SsoCookieRequest.sessionHeader] == null;

  // Validate before character admission, OAuth discovery or reserving a slot.
  static Response? _checkStart(
    Request request,
    String raw,
    Object? body, {
    required bool selected,
  }) {
    if (body is! Map<String, Object?> ||
        !CharacterAction.uniqueFields(raw, body)) {
      return _failure(400);
    }
    if (body['native'] != true) {
      if (body.containsKey('nativeReturn') ||
          body.containsKey('delivery') ||
          body.containsKey('port') ||
          request.headers['authorization'] != null) {
        return _failure(400);
      }
      return null;
    }
    if (!_nativeHeaders(request)) return _failure(400);
    if (!body.containsKey('nativeReturn') &&
        !body.containsKey('delivery') &&
        !body.containsKey('port')) {
      return _json(400, {'status': 'updateRequired'});
    }
    if (body['nativeReturn'] is! int || body['nativeReturn'] != 1) {
      return _failure(400);
    }
    final width = switch ((body['delivery'], body['port'])) {
      ('desktop', final int port) when port >= 1024 && port <= 65535 => 5,
      ('phone' || 'code', null) when !body.containsKey('port') => 4,
      _ => 0,
    };
    if (width == 0 ||
        body['proofDigest'] is! String ||
        !_digest.hasMatch(body['proofDigest']! as String)) {
      return _failure(400);
    }
    if (selected) return _bearer(request) == null ? _failure(401) : null;
    final link = body['link'] == true;
    final scoped = body['scoped'] == true;
    if (!link && !scoped) {
      return body.length == width && request.headers['authorization'] == null
          ? null
          : _failure(400);
    }
    if (_bearer(request) == null || link && scoped) return _failure(400);
    final ordered =
        link && body['accountVersion'] is int && body['accountVersion'] == 1;
    return body.length == width + (ordered ? 2 : 1) ? null : _failure(400);
  }

  Future<Response> _begin(
    Request request,
    Object? input, {
    AllowSkills? allow,
  }) async {
    if (input
        case {'proofDigest': final String digest, 'native': final bool native}
        when _digest.hasMatch(digest)) {
      if (!native &&
          _onlyHeader(request, 'origin') != _registration.redirectUri.origin) {
        return _failure(400);
      }
      // A bearer credential never starts a web attempt: the callback finishes
      // every web attempt as the cookie session, so that mix has no meaning.
      if (!native &&
          (input['scoped'] == true || input['link'] == true) &&
          request.headers['authorization'] != null) {
        return _failure(400);
      }
      final now = _now();
      _sweepExpired(now);
      final key = clientKeyFor(
        peer: _peer(request),
        forwardedFor: request.headers['x-forwarded-for']?.toList(),
        trusted: _trustedProxies,
      ).key;
      if (_attempts.length >= 128 || (_perClient[key] ?? 0) >= 4) {
        return _failure(429);
      }
      final fields = input as Map<String, Object?>;
      final scoped = allow != null || fields['scoped'] == true;
      final linking = fields['link'] == true;
      if (scoped && linking) return _failure(400);
      final privateLink = linking && fields['accountVersion'] == 1;
      if (fields.containsKey('accountVersion') &&
          (!privateLink || fields['accountVersion'] is! int)) {
        return _failure(400);
      }
      if (privateLink &&
          native &&
          (_bearer(request) == null || _mixed(request))) {
        return _failure(400);
      }
      final browser = native ? null : _browserValue(request) ?? newOAuthProof();
      final kind = linking
          ? _AttemptKind.link
          : scoped
          ? _AttemptKind.permission
          : _AttemptKind.signIn;
      final returnTo = SsoReturnAddress.normalise(fields['returnTo']);
      if (allow != null && !native && returnTo != fields['returnTo']) {
        return _failure(400);
      }
      final notice = newOAuthProof();
      final source = _credential(request);
      final sourceDigest = (scoped || linking) && source != null
          ? SessionKey.of(source).digest
          : null;
      // Reserve before any I/O, including resolving a scoped viewer.
      final attempt = _Attempt(
        client: key,
        id: newOAuthProof(),
        order: _sessions.registerBrowserAttempt(),
        state: native ? 'n1_${newOAuthProof()}' : newOAuthProof(),
        delivery: fields['delivery'] as String?,
        port: fields['port'] as int?,
        proofDigest: digest,
        browserDigest: browser == null ? null : ssoDigest(browser),
        expires: now.add(_lifetime),
        scoped: null,
        kind: kind,
        returnTo: returnTo,
        notice: notice,
        sourceSessionDigest: sourceDigest,
      );
      _register(attempt);
      var active = attempt;
      var ready = false;
      try {
        if (scoped || linking) {
          final ServerSsoGrants? authority = _grants;
          final bearer = _credential(request);
          if (bearer == null) return _failure(401);
          if (scoped && authority == null) return _failure(503);
          // A lookup error propagates to the dispatcher's 503; a session that
          // is gone answers 401, and 403 stays for a live one.
          SsoRequestedGrant? grant;
          LinkSource? link;
          final failure = await _withSession(
            (session) => session.db.transaction(
              (tx) async {
                final requested = allow?.character;
                // The scope comes from the viewer lookup; the selected
                // character's account fact is a column of the same statement.
                final found = await PrivacyScopes.resolveWithFacts<SsoViewer>(
                  session,
                  tx,
                  requested ?? 0,
                  (open) async {
                    final lookup = await _sessions.viewerTargetingIn(
                      open,
                      bearer,
                      requested,
                    );
                    return lookup == null
                        ? null
                        : (
                            viewer: lookup.viewer.live,
                            targetOwned: lookup.targetOwned,
                            facts: lookup.viewer,
                          );
                  },
                );
                if (found == null) return _failure(401);
                final (:scope, facts: SsoViewer viewer) = found;
                if (scoped) {
                  final SsoIdentityRow? target = allow == null
                      ? viewer.identity
                      : scope.ownCharacter(allow.character) == null
                      ? null
                      : OwnRead.open(
                          session,
                          await OwnRead.run(
                            session,
                            scope.readKey(),
                            (key) =>
                                SsoSessions.ownIdentity(key, allow.character),
                          ),
                        );
                  if (target == null ||
                      target.blocked ||
                      target.awaitingSignIn ||
                      !_sessions.browserProofIsCurrent(target, attempt.order)) {
                    return _failure(403);
                  }
                  if (allow != null &&
                      allow.revision != target.authorityRevision) {
                    return _staleTarget();
                  }
                  final ScopePolicy? policy =
                      await SharingPolicyStore.scopePolicy(session, tx);
                  grant = OwnRead.open(
                    session,
                    await OwnRead.run(
                      session,
                      scope.readKey(),
                      (key) => authority!.request(
                        key,
                        viewer,
                        target,
                        policy,
                        explicit: allow != null,
                      ),
                    ),
                  );
                } else {
                  link = (
                    account: viewer.accountId,
                    session: viewer.sessionId,
                    character: viewer.identity.characterId,
                  );
                }
                return null;
              },
              settings: const TransactionSettings(
                isolationLevel: IsolationLevel.repeatableRead,
              ),
            ),
          );
          if (failure != null) return failure;
          if (grant == null && link == null) return _failure(403);
          if (!_isLive(attempt)) return _failure(400);
          active = _Attempt(
            client: key,
            id: attempt.id,
            order: attempt.order,
            state: attempt.state,
            delivery: attempt.delivery,
            port: attempt.port,
            proofDigest: digest,
            browserDigest: attempt.browserDigest,
            expires: attempt.expires,
            scoped: grant,
            link: link,
            privateLink: privateLink,
            kind: kind,
            returnTo: returnTo,
            notice: notice,
            sourceSessionDigest: sourceDigest,
          );
          _attempts[active.id] = active;
          _states[active.state] = active;
        }
        final url = await _oauth.authorizationUrl(
          _registration,
          state: active.state,
          scopes: active.scoped?.scopes ?? const {},
        );
        if (url == null || !_isLive(active)) return _failure(503);
        ready = true;
        return _json(
          200,
          {
            'attemptId': active.id,
            'authorizationUrl': url.toString(),
            if (!native)
              'notice': active.notice
            else ...{
              'nativeReturn': 1,
              'delivery': active.delivery,
            },
          },
          cookie: browser == null
              ? null
              : '$_cookie=$browser; Path=/; Secure; HttpOnly; SameSite=Lax; Max-Age=300',
        );
      } finally {
        if (!ready) _remove(active);
      }
    }
    return _failure(400);
  }

  Future<Response> _heldMismatch(
    SessionKey key,
    int target,
    String id,
    String proof,
  ) async {
    if (!_proof.hasMatch(id) || !_proof.hasMatch(proof)) return _failure(400);
    final record = held
        .read(id, (digest) => ssoDigestMatches(ssoDigest(proof), digest))
        ?.mismatch;
    if (record == null || record.target != target) return _failure(403);
    return _approvalResult(
      key,
      target,
      record.approved,
      sessionId: record.session,
      revision: record.revision,
    );
  }

  /// No approved name comes from the EVE token. Both characters must be
  /// visible to the original session at the same instant.
  Future<Response> _approvalResult(
    SessionKey key,
    int target,
    int? approved, {
    int? sessionId,
    int? revision,
  }) => _withSession(
    (s) => s.db.transaction(
      (tx) async {
        final budget = CharacterBudget(_now);
        await budget.limitIn(s, tx);
        // The scope comes from the same live-session lookup the reply
        // already made (design D14).
        final found = await PrivacyScopes.resolveWithFacts<SsoViewer>(
          s,
          tx,
          target,
          (open) async {
            final live = await _sessions.viewerByKeyIn(open, key);
            return live == null
                ? null
                : (viewer: live.live, targetOwned: false, facts: live);
          },
        );
        if (found == null) return _failure(401);
        final (:scope, facts: viewer) = found;
        if (sessionId != null && viewer.sessionId != sessionId) {
          return _failure(403);
        }
        final selected = OwnRead.open(
          s,
          await OwnRead.run(
            s,
            scope.readKey(),
            (key) => SsoSessions.ownIdentity(key, target),
          ),
        );
        if (selected == null ||
            selected.blocked ||
            selected.awaitingSignIn ||
            revision != null && selected.authorityRevision != revision) {
          return _failure(403);
        }
        if (approved == null) return _json(200, {'status': 'missingSkills'});
        final other = OwnRead.open(
          s,
          await OwnRead.run(
            s,
            scope.readKey(),
            (key) => SsoSessions.ownIdentity(key, approved),
          ),
        );
        budget.remaining();
        return _json(
          200,
          Delivery.scoped(scope, {
            'status': 'wrongCharacter',
            'characterName': ?other?.characterName,
          }),
        );
      },
      settings: const TransactionSettings(
        isolationLevel: IsolationLevel.repeatableRead,
      ),
    ),
  );

  static SsoOutcomeKind? _refusal(
    SsoRequestedGrant expected,
    CcpVerifiedIdentity identity,
  ) {
    if (expected.characterId != identity.characterId) {
      return SsoOutcomeKind.wrongCharacter;
    }
    return matchesGrantedScopes(expected.scopes, identity.scopes)
        ? null
        : SsoOutcomeKind.missingSkills;
  }

  static final _nativeState = RegExp(r'^n1_[A-Za-z0-9_-]{43}$');

  Future<Response> _callback(Request request) async {
    final query = request.url.queryParametersAll;
    if (!query.keys.every(_callbackKeys.contains) ||
        query.values.any((v) => v.length != 1)) {
      return _failure(400);
    }
    final state = query['state']?.single;
    if (state == null) return _failure(400);
    final native = _nativeState.hasMatch(state);
    if (!native && !_proof.hasMatch(state)) return _failure(400);
    final denied =
        query['error']?.single == 'access_denied' && !query.containsKey('code');
    final code = query['code']?.single;
    if (!denied && (code == null || code.isEmpty || query.length != 2)) {
      return _failure(400);
    }
    final attempt = _states[state];
    if (attempt != null) _expireIfDue(attempt);
    if (attempt == null ||
        attempt.claimed ||
        !_isLive(attempt) ||
        !_browserMatches(request, attempt)) {
      return native ? _nativePage(NativeReturnPage.ended, 400) : _failure(400);
    }
    final web = attempt.finishesOnCallback;
    if (denied) {
      if (!web) {
        attempt.claimed = true;
        return _deliver(attempt, NativeRefusal.cancelled);
      }
      _remove(attempt);
      return _settle(attempt, const SsoHeldOutcome(SsoOutcomeKind.cancelled));
    }
    if (_exchanges >= 8) {
      if (web) return _closing(429, ClosingPage.render(notice: attempt.notice));
      attempt.claimed = true;
      return _deliver(attempt, NativeRefusal.busy);
    }
    attempt.claimed = true;
    _exchanges++;
    try {
      if (web) {
        attempt.completing = true;
        return attempt.kind == _AttemptKind.signIn
            ? await _finishSignIn(
                attempt,
                code!,
                SessionClient.browser(_onlyHeader(request, 'user-agent')),
              )
            : await _finishWrite(attempt, code!);
      }
      return await _nativeExchange(attempt, code!);
    } finally {
      _exchanges--;
    }
  }

  Future<Response> _nativeExchange(_Attempt attempt, String code) async {
    final exchange = await _oauth.exchange(_registration, code);
    if (!_isLive(attempt)) return _nativePage(NativeReturnPage.ended, 400);
    if (exchange is! CcpGrant) {
      return _deliver(
        attempt,
        exchange == CcpExchangeFailure.unavailable
            ? NativeRefusal.unavailable
            : NativeRefusal.refused,
      );
    }
    final identity = await _verifier.verify(
      exchange.accessToken,
      clientId: _registration.clientId,
    );
    if (!_isLive(attempt)) return _nativePage(NativeReturnPage.ended, 400);
    if (identity is! CcpVerifiedIdentity) {
      return _deliver(
        attempt,
        identity == CcpJwtFailure.unavailable
            ? NativeRefusal.unavailable
            : NativeRefusal.refused,
      );
    }
    final scoped = attempt.scoped;
    if (scoped != null && scoped.explicit) {
      final refusal = _refusal(scoped, identity);
      if (refusal != null) {
        final wrong = refusal == SsoOutcomeKind.wrongCharacter;
        attempt.refusal = (
          kind: refusal,
          approved: wrong ? identity.characterId : null,
          expires: identity.expiresAt,
        );
        return _deliver(
          attempt,
          wrong ? NativeRefusal.wrongCharacter : NativeRefusal.missingSkills,
        );
      }
    }
    if (!matchesGrantedScopes(scoped?.scopes ?? const {}, identity.scopes) ||
        scoped != null && scoped.characterId != identity.characterId) {
      return _deliver(attempt, NativeRefusal.refused);
    }
    // The proven key is made here, at verification (design D14).
    final proven = ProvenCharacter.fromProof(
      identity,
      now: _now(),
      source: _sourceOf(attempt),
    );
    if (proven == null) return _deliver(attempt, NativeRefusal.refused);
    attempt.proven = proven;
    if (scoped != null) attempt.scopedGrant = exchange;
    return _deliver(attempt, null);
  }

  /// The account and session [attempt] started from, which its proven key
  /// carries (design D14); a sign-in starts from none.
  static ({int account, int session})? _sourceOf(_Attempt attempt) =>
      switch ((attempt.link, attempt.scoped)) {
        ((:final account, :final session, character: _), _) => (
          account: account,
          session: session,
        ),
        (null, final grant?) => (
          account: grant.accountId,
          session: grant.sessionId,
        ),
        (null, null) => null,
      };

  Response _deliver(_Attempt attempt, NativeRefusal? failure) {
    // Cancellation can win while EVE is answering. Do not deliver a stale answer.
    if (!_isLive(attempt)) return _nativePage(NativeReturnPage.ended, 400);
    if (attempt.delivery == 'code' &&
        failure != null &&
        attempt.refusal == null) {
      _remove(attempt);
      return _nativePage(
        NativeReturnPage.typed(refusal: failure),
        switch (failure) {
          NativeRefusal.busy => 429,
          NativeRefusal.unavailable => 503,
          NativeRefusal.cancelled => 400,
          _ => 403,
        },
      );
    }
    final answer = newOAuthProof().substring(0, 22);
    attempt.completionDigest = ssoDigest(answer);
    attempt.failure = failure;
    final name = attempt.proven?.claims.name;
    return switch (attempt.delivery) {
      'desktop' => Delivery.status(
        Response(
          303,
          headers: _headers(
            location:
                'http://127.0.0.1:${attempt.port}/kaname/return?attempt=${attempt.id}&code=$answer',
          ),
        ),
      ),
      'phone' => _nativePage(
        NativeReturnPage.phone(
          attemptId: attempt.id,
          code: answer,
          name: name,
          refusal: failure,
        ),
      ),
      'code' => _nativePage(
        NativeReturnPage.typed(code: answer, name: name, refusal: failure),
      ),
      _ => throw StateError('Missing native delivery'),
    };
  }

  /// Finishes a web sign-in on the callback (design D3, D5).
  ///
  /// The exchange slot is held until the write settles. The settled outcome is
  /// stored before the reply is built, so a tab told by the page always finds
  /// it. The session leaves only as the `Set-Cookie` of this reply.
  Future<Response> _finishSignIn(
    _Attempt attempt,
    String code,
    SessionClient client,
  ) async {
    // Set once the write is under way: from then on a throw leaves the
    // outcome unknown, because the commit may have landed before the failure.
    var writing = false;
    try {
      final exchange = await _oauth.exchange(_registration, code);
      if (exchange is! CcpGrant) {
        _remove(attempt);
        return _settle(
          attempt,
          SsoHeldOutcome(
            exchange == CcpExchangeFailure.unavailable
                ? SsoOutcomeKind.eveDown
                : SsoOutcomeKind.failed,
          ),
        );
      }
      final identity = await _verifier.verify(
        exchange.accessToken,
        clientId: _registration.clientId,
      );
      if (identity == CcpJwtFailure.unavailable) {
        _remove(attempt);
        return _settle(attempt, const SsoHeldOutcome(SsoOutcomeKind.eveDown));
      }
      // A sign-in asks for identity only (C3): a token with any scope grants
      // more than was requested.
      if (!_isLive(attempt) ||
          identity is! CcpVerifiedIdentity ||
          !matchesGrantedScopes(const {}, identity.scopes)) {
        _remove(attempt);
        return _settle(attempt, const SsoHeldOutcome(SsoOutcomeKind.failed));
      }
      final deadline = identity.expiresAt.isBefore(attempt.expires)
          ? identity.expiresAt
          : attempt.expires;
      writing = true;
      final result = await _withSession(
        (session) => _sessions.signIn(
          session,
          identity,
          deadline,
          attempt.order,
          client: client,
        ),
      );
      // A refused sign-in (not admitted, or a stale browser proof) committed
      // nothing, so it is a plain failure.
      if (result == null) {
        return _settle(attempt, const SsoHeldOutcome(SsoOutcomeKind.failed));
      }
      final bearer = result['session'];
      final expires = result['expiresAt'];
      final expiry = expires is String ? DateTime.parse(expires) : null;
      // From here the sign-in has committed. A reply without a usable session,
      // or a session already over, cannot be cookied, but "Nothing was saved"
      // would be false: nothing is held and `complete` answers `unknown`.
      Response unconfirmed() => _settle(
        attempt,
        const SsoHeldOutcome(SsoOutcomeKind.unconfirmed),
        status: 503,
        hold: false,
      );
      // The attempt stays registered through the standing read, so a tab that
      // asks meanwhile is told `pending`; the `finally` below removes it, and
      // every path to it has stored its outcome first.
      if (bearer is! String ||
          expiry == null ||
          expiry.difference(_now()).inSeconds <= 0) {
        return unconfirmed();
      }
      // Standing only picks the words; unavailable is a plain sign-in. The
      // sign-in has committed by now, so a read that throws is a plain
      // sign-in too: `failed` says "Nothing was saved", which is no longer so.
      CapabilityResult<AccountStanding>? standing;
      try {
        standing = await _standing(SessionKey.of(bearer));
      } on Object {
        standing = null;
      }
      final kind = switch (standing) {
        CapabilityAllowed(value: AccountStanding.guest) => SsoOutcomeKind.guest,
        CapabilityAllowed(value: AccountStanding.noAccess) =>
          SsoOutcomeKind.noAccess,
        CapabilityAllowed(value: AccountStanding.member) ||
        CapabilityDenied() ||
        CapabilityUnavailable() ||
        null => SsoOutcomeKind.signedIn,
      };
      // The standing read takes time: count the cookie's lifetime from now, so
      // it never outlives the session.
      final maxAge = expiry.difference(_now()).inSeconds;
      if (maxAge <= 0) return unconfirmed();
      return _settle(
        attempt,
        SsoHeldOutcome(
          kind,
          characterName: identity.name,
          sessionRef: ssoSessionRef(ssoDigest(bearer)),
        ),
        cookie:
            '${SsoCookieRequest.cookieName}=$bearer; Path=/; Secure; HttpOnly; '
            'SameSite=Strict; Max-Age=$maxAge',
      );
    } on Object {
      _remove(attempt);
      // Before the write, nothing was saved. From the write on, the identity
      // and session may have committed, so the page claims no rollback and
      // nothing is held: `complete` answers `unknown`.
      return writing
          ? _settle(
              attempt,
              const SsoHeldOutcome(SsoOutcomeKind.unconfirmed),
              status: 503,
              hold: false,
            )
          : _settle(
              attempt,
              const SsoHeldOutcome(SsoOutcomeKind.failed),
              status: 503,
            );
    } finally {
      _remove(attempt);
    }
  }

  /// Finishes a web permission or add-character attempt on the callback
  /// (design D3).
  ///
  /// C9: a callback write acts only as the session whose digest `begin`
  /// stored, through the same locked write a native completion uses
  /// ([ServerSsoGrants.activate] and [MemberAccounts.link]). Nothing here
  /// holds the session's credential; a session signed out, unlinked or
  /// expired before admission fails the write's own recheck and writes
  /// nothing. The exchange slot is held until the write settles.
  ///
  /// A write that throws leaves no held outcome: it may have committed, so
  /// `complete` answers `unknown`, never "nothing changed".
  Future<Response> _finishWrite(_Attempt attempt, String code) async {
    final linking = attempt.kind == _AttemptKind.link;
    try {
      final exchange = await _oauth.exchange(_registration, code);
      if (exchange is! CcpGrant) {
        _remove(attempt);
        return _settle(
          attempt,
          SsoHeldOutcome(
            exchange == CcpExchangeFailure.unavailable
                ? SsoOutcomeKind.eveDown
                : SsoOutcomeKind.failed,
          ),
        );
      }
      final identity = await _verifier.verify(
        exchange.accessToken,
        clientId: _registration.clientId,
      );
      if (identity == CcpJwtFailure.unavailable) {
        _remove(attempt);
        return _settle(attempt, const SsoHeldOutcome(SsoOutcomeKind.eveDown));
      }
      final scoped = attempt.scoped;
      final link = attempt.link;
      final source = attempt.sourceSessionDigest;
      if (scoped != null &&
          scoped.explicit &&
          source != null &&
          _isLive(attempt) &&
          identity is CcpVerifiedIdentity) {
        final refusal = _refusal(scoped, identity);
        if (refusal != null) {
          _remove(attempt);
          return _settle(
            attempt,
            SsoHeldOutcome(
              refusal,
              mismatch: refusal == SsoOutcomeKind.wrongCharacter
                  ? (
                      session: scoped.sessionId,
                      target: scoped.characterId,
                      revision: scoped.revision,
                      approved: identity.characterId,
                    )
                  : null,
            ),
          );
        }
      }
      if (!_isLive(attempt) ||
          identity is! CcpVerifiedIdentity ||
          source == null ||
          !matchesGrantedScopes(scoped?.scopes ?? const {}, identity.scopes) ||
          (scoped != null && scoped.characterId != identity.characterId)) {
        _remove(attempt);
        return _settle(attempt, const SsoHeldOutcome(SsoOutcomeKind.failed));
      }
      // The proven key is made here, at verification (design D14).
      final proven = ProvenCharacter.fromProof(
        identity,
        now: _now(),
        source: _sourceOf(attempt),
      );
      if (proven == null) {
        _remove(attempt);
        return _settle(attempt, const SsoHeldOutcome(SsoOutcomeKind.failed));
      }
      final key = SessionKey(source);
      final deadline = identity.expiresAt.isBefore(attempt.expires)
          ? identity.expiresAt
          : attempt.expires;
      final SsoOutcomeKind kind;
      SsoAddition? addition;
      if (linking) {
        final linked = await _withSession((session) async {
          final actor = await _sessions.viewerOf(session, key);
          if (link == null ||
              actor == null ||
              actor.sessionId != link.session ||
              actor.accountId != link.account) {
            return (result: const LinkRefused(), reply: null, held: null);
          }
          return _linkResult(
            session,
            await _memberAccounts.link(
              session,
              _actor(link, actor),
              proven,
              attempt.expires,
              _now,
              attempt.order,
              issueUndo: attempt.privateLink,
            ),
          );
        });
        if (linked.result case final Linked made when attempt.privateLink) {
          addition = (actor: link!, link: made, credential: linked.held);
        }
        kind = switch (linked.result) {
          Linked() => SsoOutcomeKind.linked,
          OnAnotherAccount() => SsoOutcomeKind.onAnotherAccount,
          LinkOwnershipChanged() => SsoOutcomeKind.ownershipChanged,
          LinkRefused() => SsoOutcomeKind.notLinked,
        };
      } else {
        final result = await _withSession(
          (session) => _grants!.activate(
            session,
            key,
            scoped!,
            proven,
            exchange,
            deadline,
            attempt.order,
          ),
        );
        kind = switch (result) {
          Granted() => SsoOutcomeKind.granted,
          GrantOwnershipChanged() => SsoOutcomeKind.ownershipChanged,
          GrantRefused() => SsoOutcomeKind.notGranted,
        };
      }
      _remove(attempt);
      return _settle(
        attempt,
        SsoHeldOutcome(kind, characterName: identity.name, addition: addition),
      );
    } on Object {
      _remove(attempt);
      // The write may have committed, so the page claims no rollback.
      return _settle(
        attempt,
        const SsoHeldOutcome(SsoOutcomeKind.unconfirmed),
        status: 503,
        hold: false,
      );
    }
  }

  /// Stores a web attempt's [outcome] unless [hold] is false, then builds the
  /// closing page for it.
  ///
  /// The session [cookie] is set only with a signed-in outcome.
  Response _settle(
    _Attempt attempt,
    SsoHeldOutcome outcome, {
    String? cookie,
    int? status,
    bool hold = true,
  }) {
    if (hold) held.store(attempt.id, attempt.proofDigest, outcome);
    final signedIn = switch (outcome.kind) {
      SsoOutcomeKind.signedIn ||
      SsoOutcomeKind.guest ||
      SsoOutcomeKind.noAccess => true,
      _ => false,
    };
    return _closing(
      status ??
          switch (outcome.kind) {
            SsoOutcomeKind.signedIn ||
            SsoOutcomeKind.guest ||
            SsoOutcomeKind.noAccess ||
            SsoOutcomeKind.granted ||
            SsoOutcomeKind.linked => 200,
            SsoOutcomeKind.cancelled || SsoOutcomeKind.ended => 400,
            SsoOutcomeKind.eveDown => 503,
            _ => 403,
          },
      ClosingPage.render(
        notice: attempt.notice,
        outcome: outcome.kind,
        alreadyLinked:
            outcome.addition != null && !outcome.addition!.link.undoIssued,
        name: outcome.characterName,
        returnTo: signedIn ? attempt.returnTo : null,
        sessionRef: outcome.sessionRef,
      ),
      cookie: cookie,
    );
  }

  /// The value of the one well-formed attempt cookie the request carries.
  static String? _browserValue(Request request) {
    final cookie = _onlyHeader(request, 'cookie');
    if (cookie == null) return null;
    final values = cookie
        .split(';')
        .map((part) => part.trim())
        .where((part) => part.startsWith('$_cookie='))
        .map((part) => part.substring(_cookie.length + 1))
        .toList();
    return values.length == 1 && _proof.hasMatch(values.single)
        ? values.single
        : null;
  }

  /// Whether a held outcome of [kind] can answer a tab that names [link] or
  /// [scoped]: a shared outcome fits any, the others only their own kind.
  static bool _outcomeFits(
    SsoOutcomeKind kind, {
    required bool link,
    required bool scoped,
  }) => switch (kind) {
    SsoOutcomeKind.cancelled ||
    SsoOutcomeKind.failed ||
    SsoOutcomeKind.eveDown ||
    SsoOutcomeKind.ended => !(link && scoped),
    SsoOutcomeKind.wrongCharacter ||
    SsoOutcomeKind.missingSkills ||
    SsoOutcomeKind.granted ||
    SsoOutcomeKind.notGranted => !link,
    SsoOutcomeKind.linked ||
    SsoOutcomeKind.notLinked ||
    SsoOutcomeKind.onAnotherAccount => !scoped,
    SsoOutcomeKind.ownershipChanged => !(link && scoped),
    // Never held: only a callback page shows it.
    SsoOutcomeKind.unconfirmed => false,
    SsoOutcomeKind.signedIn ||
    SsoOutcomeKind.guest ||
    SsoOutcomeKind.noAccess => !link && !scoped,
  };

  /// Removes [attempt] and, for a web attempt, holds it as ended.
  /// Removes the attempts that expired by [now]. It is the only code that
  /// iterates the attempt maps (design D14).
  void _sweepExpired(DateTime now) {
    for (final attempt
        in _attempts.values
            .where((a) => !a.completing && !now.isBefore(a.expires))
            .toList()) {
      _expire(attempt);
    }
  }

  void _expire(_Attempt attempt) {
    _remove(attempt);
    if (attempt.finishesOnCallback) {
      held.store(
        attempt.id,
        attempt.proofDigest,
        const SsoHeldOutcome(SsoOutcomeKind.ended),
        settledAt: attempt.expires,
      );
    }
  }

  /// Expires an idle attempt. Only web outcomes survive expiry.
  ///
  /// Returns whether it did. An attempt whose write is in flight is left to
  /// settle on its own.
  bool _expireIfDue(_Attempt attempt) {
    if (attempt.completing ||
        _now().isBefore(attempt.expires) ||
        !identical(_attempts[attempt.id], attempt)) {
      return false;
    }
    _expire(attempt);
    return true;
  }

  Future<Response> _complete(Request request, String raw, Object? input) async {
    if (input is! Map<String, Object?> ||
        !CharacterAction.uniqueFields(raw, input)) {
      return _failure(400);
    }
    if (input case {'attemptId': final String id, 'proof': final String proof}
        when _proof.hasMatch(id) && _proof.hasMatch(proof)) {
      final linkFlag = input['link'] == true;
      final scopedFlag = input['scoped'] == true;
      final known = _attempts[id];
      final attempt = known != null && _expireIfDue(known) ? null : known;
      if (attempt == null) {
        if (input.containsKey('code')) return _json(400, {'status': 'ended'});
        // A settled web attempt is answered from the held outcome. The flags
        // a tab names must fit the kind of outcome it reads.
        final settled = held.read(
          id,
          (digest) => ssoDigestMatches(ssoDigest(proof), digest),
        );
        if (settled != null &&
            _outcomeFits(settled.kind, link: linkFlag, scoped: scopedFlag)) {
          return _json(200, SsoCompletionSettled(settled).toJson());
        }
        // A tab of this origin asking after an attempt the server no longer
        // knows is told so; that never means nothing changed.
        if (!held.holds(id) &&
            !linkFlag &&
            !scopedFlag &&
            input.length == 2 &&
            _onlyHeader(request, 'origin') ==
                _registration.redirectUri.origin) {
          return _json(200, const SsoCompletionUnknown().toJson());
        }
        return _failure(400);
      }
      // A sign-in's proof is never a link's or a permission's.
      final crossing =
          (linkFlag && attempt.kind != _AttemptKind.link) ||
          (scopedFlag && attempt.kind != _AttemptKind.permission) ||
          (attempt.kind == _AttemptKind.signIn && (linkFlag || scopedFlag));
      if (attempt.finishesOnCallback) {
        if (input.containsKey('code')) return _failure(400);
        // The callback finishes the attempt; the tab only reads its outcome
        // with the attempt's proof, and needs no attempt cookie.
        return !crossing &&
                ssoDigestMatches(ssoDigest(proof), attempt.proofDigest)
            ? _json(202, const SsoCompletionPending().toJson())
            : _failure(400);
      }
      if (attempt.completing ||
          !_isLive(attempt) ||
          !ssoDigestMatches(ssoDigest(proof), attempt.proofDigest)) {
        return _failure(400);
      }
      if (!_nativeHeaders(request) ||
          input['code'] is! String ||
          linkFlag != (attempt.kind == _AttemptKind.link) ||
          scopedFlag != (attempt.kind == _AttemptKind.permission)) {
        return _failure(400);
      }
      final signIn = attempt.kind == _AttemptKind.signIn;
      final system = input.containsKey('system');
      if (input.length != (signIn ? (system ? 4 : 3) : 4) ||
          system &&
              (!signIn ||
                  SessionClient.native(input['system']).system == null)) {
        return _failure(400);
      }
      final bearer = _bearer(request);
      if (signIn) {
        if (request.headers['authorization'] != null) return _failure(400);
      } else if (bearer == null ||
          !ssoDigestMatches(ssoDigest(bearer), attempt.sourceSessionDigest!)) {
        return _failure(403);
      }
      final code = input['code']! as String;
      final expected = attempt.completionDigest;
      if (expected == null ||
          !_completion.hasMatch(code) ||
          !ssoDigestMatches(ssoDigest(code), expected)) {
        return _json(400, {'status': 'invalidCode'});
      }
      // Claim before the first await, including reads that might disclose the
      // approved name. A release must not free a slot while its write settles.
      attempt.completing = true;
      try {
        return await _finishNative(attempt, bearer, input['system']);
      } finally {
        _remove(attempt);
      }
    }
    return _failure(400);
  }

  Future<Response> _finishNative(
    _Attempt attempt,
    String? bearer,
    Object? system,
  ) async {
    final scoped = attempt.scoped;
    final link = attempt.link;
    if (attempt.refusal case final refusal?) {
      if (!_now().isBefore(refusal.expires)) return _failure(403);
      final key = SessionKey.of(bearer!);
      if (await _standing(key) case CapabilityAllowed(value: final standing)
          when standing != AccountStanding.noAccess) {
        final result = await _approvalResult(
          key,
          scoped!.characterId,
          refusal.approved,
          sessionId: scoped.sessionId,
          revision: scoped.revision,
        );
        return _now().isBefore(refusal.expires) &&
                _now().isBefore(attempt.expires)
            ? result
            : _failure(403);
      }
      return _failure(403);
    }
    if (attempt.failure case final failure?) {
      return _json(200, {'status': failure.name});
    }
    final proven = attempt.proven!;
    final identity = proven.claims;
    if (!_now().isBefore(identity.expiresAt)) return _failure(403);
    if (link != null) {
      final key = SessionKey.of(bearer!);
      final made = await _withSession((session) async {
        final actor = await _sessions.viewerOf(session, key);
        if (actor == null ||
            actor.sessionId != link.session ||
            actor.accountId != link.account) {
          return (result: const LinkRefused(), reply: null, held: null);
        }
        return _linkResult(
          session,
          await _memberAccounts.link(
            session,
            _actor(link, actor),
            proven,
            attempt.expires,
            _now,
            attempt.order,
            issueUndo: attempt.privateLink,
          ),
        );
      });
      final linked = made.result;
      if (attempt.privateLink) {
        final result = switch (linked) {
          Linked() => made.reply ?? linked.plainResult(),
          OnAnotherAccount() => {
            'status': 'onAnotherAccount',
            'characterName': identity.name,
          },
          LinkOwnershipChanged() => {
            'status': 'ownershipChanged',
            'characterName': identity.name,
          },
          LinkRefused() => null,
        };
        if (result == null) return _failure(403);
        await _sample(bearer);
        return _json(200, result);
      }
      if (linked is! Linked) return _failure(403);
      await _sample(bearer);
      return _json(200, {'status': 'linked'});
    }
    final proofDeadline = identity.expiresAt.isBefore(attempt.expires)
        ? identity.expiresAt
        : attempt.expires;
    if (scoped != null) {
      final activated = await _withSession(
        (session) => _grants!.activate(
          session,
          SessionKey.of(bearer!),
          scoped,
          proven,
          attempt.scopedGrant!,
          proofDeadline,
          attempt.order,
        ),
      );
      if (scoped.explicit && activated is GrantOwnershipChanged) {
        return _json(200, {'status': 'ownershipChanged'});
      }
      if (activated is! Granted) return _failure(403);
      await _sample(bearer!);
      return _json(200, {'status': 'authorized'});
    }
    final result = await _withSession(
      (session) => _sessions.signIn(
        session,
        identity,
        proofDeadline,
        attempt.order,
        client: SessionClient.native(system),
      ),
    );
    return result == null
        ? _failure(403)
        : _json(200, {...result}..remove('expiresAt'));
  }

  Future<Response> _viewer(Request request) async {
    final bearer = _credential(request, named: false);
    if (bearer == null) return _failure(401);
    final read = await _withSession(
      (s) => s.db.transaction(
        (tx) async {
          final scope = await PrivacyScopes.resolve(
            s,
            tx,
            (open) => _liveViewer(open, _sessions, bearer),
          );
          if (scope == null) return null;
          final rows = await scope.query(
            s,
            '''
            SELECT i."characterId", i."characterName", h.phase
            FROM ${scope.table(PersonalTable.esiSession)} AS v
            JOIN ${scope.table(PersonalTable.esiIdentity)} AS i
              ON i.id = v."identityId"
            LEFT JOIN ${scope.table(PersonalTable.esiHolderAssignment)} AS h
              ON h."characterId" = i."characterId"
            WHERE v.id = @session::bigint
            ''',
            parameters: {'session': scope.sessionId},
            transaction: tx,
          );
          final [character, name, holder] = rows.single.toList();
          return (
            scope: scope,
            character: character! as int,
            name: name! as String,
            holder: holder as String?,
          );
        },
        settings: const TransactionSettings(
          isolationLevel: IsolationLevel.repeatableRead,
        ),
      ),
    );
    if (read == null) return _failure(401);
    final standing = await _standing(SessionKey.of(bearer));
    final shown = switch (standing) {
      CapabilityAllowed(:final value) => value,
      CapabilityDenied() => null,
      CapabilityUnavailable() => null,
    };
    if (shown == null) {
      return _failure(standing is CapabilityDenied ? 401 : 503);
    }
    final (:scope, :character, :name, :holder) = read;
    return _json(
      200,
      Delivery.scoped(scope, {
        'standing': shown.name,
        'accountVersion': 1,
        'memberId': scope.account.toString(),
        'characterId': character.toString(),
        'characterName': name,
        'admin': false, // Kept for older clients that require the boolean.
        // The reference of the request's own session (D11).
        'sessionRef': ssoSessionRef(ssoDigest(bearer)),
        'holder': ?holder,
      }),
    );
  }

  /// The scope and live session [bearer] signs with, or `null` when there is
  /// none or the lookup failed, as [SsoSessions.viewer] answers.
  Future<({PrivacyScope scope, SsoViewer viewer})?> _scopedViewer(
    Session session,
    String bearer,
  ) async {
    try {
      final found = await session.db.transaction(
        (tx) => PrivacyScopes.resolveWithFacts<SsoViewer>(session, tx, 0, (
          open,
        ) async {
          final live = await _sessions.viewerForRefresh(
            open.session,
            bearer,
            transaction: open.transaction,
          );
          return live == null
              ? null
              : (viewer: live.live, targetOwned: false, facts: live);
        }),
      );
      return found == null ? null : (scope: found.scope, viewer: found.facts);
    } on Exception {
      return null;
    }
  }

  /// The viewer route's live lookup: the session [bearer] signs with.
  static Future<LiveViewer?> _liveViewer(
    Opener open,
    SsoSessions sessions,
    String bearer,
  ) async {
    final live = await sessions.viewerForRefresh(
      open.session,
      bearer,
      transaction: open.transaction,
    );
    return live?.live;
  }

  /// The standing of the session named by [key] (design D7), read after the
  /// viewer's own transaction. Without a bound gate it is unavailable.
  Future<CapabilityResult<AccountStanding>> _standing(SessionKey key) =>
      _withSession((s) => SessionStanding.of(s, key));

  Future<Response> _signOut(Request request) async {
    final bearer = _credential(request);
    if (bearer == null) return _failure(401);
    await _withSession((s) => _sessions.signOut(s, bearer));
    return _json(200, Delivery.status({'status': 'signedOut'}));
  }

  Future<Response> _manageSessions(
    Request request,
    String action,
    String raw,
  ) async {
    if (request.headers['authorization'] != null &&
        (SsoCookieRequest.carriesCookie(request) ||
            request.headers[SsoCookieRequest.markerHeader] != null ||
            request.headers[SsoCookieRequest.sessionHeader] != null)) {
      return _failure(400);
    }
    final bearer = _credential(request);
    if (bearer == null) return _failure(401);
    final listing = action == 'sessions';
    SessionCursor? cursor;
    String? entry;
    if (action == 'revoke-session') {
      entry = _revokeBody.firstMatch(raw)?.group(1);
      if (entry == null) return _failure(400);
    } else if (!_emptyBody.hasMatch(raw)) {
      final value = _pageBody.firstMatch(raw)?.group(1);
      if (!listing || value == null) return _failure(400);
      cursor = SessionCursor.parse(value);
      if (cursor == null) return _failure(400);
    }

    // Reserve before acquiring a database session, including for admission.
    // Four slots are unavailable to lists. Writes can use all sixteen.
    if (_managing >= 16 || (listing && _listing >= 12)) return _failure(429);
    _managing++;
    if (listing) _listing++;
    int? reservation;
    try {
      final actor = SessionKey.of(bearer);
      return await _withSession((s) async {
        final Object result;
        if (listing) {
          final account = await _sessions.listAccount(s, actor);
          if (account == null) return _failure(401);
          if (!_readingAccounts.add(account)) return _failure(429);
          reservation = account;
          return await _listPage(s, actor, cursor, account);
        } else {
          final sealed = action == 'revoke-others'
              ? await _sessions.revokeOthers(s, actor)
              : await _sessions.revokeSession(s, actor, entry!);
          if (sealed == null) return _failure(401);
          result = Delivery.outcome<SessionRevokeOutcome>(sealed);
        }
        await _sessions.sampleActivity(s, actor.digest);
        return _json(200, result);
      });
    } finally {
      if (reservation != null) _readingAccounts.remove(reservation);
      if (listing) _listing--;
      _managing--;
    }
  }

  /// Reads one page of the viewer's own devices and sends it with the scope
  /// it was read through. The slots are held by the caller, which holds no
  /// scope.
  Future<Response> _listPage(
    Session s,
    SessionKey actor,
    SessionCursor? cursor,
    int account,
  ) async {
    final read = await _sessions.sessionPage(s, actor, cursor, account);
    if (read == null) return _failure(401);
    await _sessions.sampleActivity(s, actor.digest);
    return _json(200, Delivery.scoped(read.scope, read.page));
  }

  /// Ends exactly the session a tab names by its reference (design D9).
  ///
  /// The body is checked as raw text before any database work, so a repeated
  /// key or an escaped spelling never reaches a query. The delete waits on the
  /// row lock an unlink holds, for at most five seconds.
  Future<Response> _endSession(Request request, String raw) async {
    if (!SsoCookieRequest.passesChecks(
      request,
      installOrigin: _registration.redirectUri.origin,
    )) {
      return _failure(400);
    }
    final ref = _endBody.firstMatch(raw)?.group(1);
    if (ref == null) return _failure(400);
    try {
      await _withSession((session) => SessionEnd.byReference(session, ref));
    } on Object {
      return _json(503, {'status': 'retry'});
    }
    final cookie = SsoCookieRequest.sessionValue(request);
    final names = cookie != null && ssoSessionRef(ssoDigest(cookie)) == ref;
    return _json(
      200,
      Delivery.status({'status': 'ended'}),
      cookie: names ? SsoCookieRequest.clearing : null,
    );
  }

  Future<Response> _optIn(Request request, Object? input) async {
    final bearer = _credential(request);
    final authority = _grants;
    if (bearer == null) return _failure(401);
    if (authority == null) return _failure(503);
    if (input case {'enabled': final bool enabled}
        when input is Map<String, Object?> && input.length == 1) {
      // A lookup error propagates to the dispatcher's 503; a session that is
      // missing or gone answers 401, and 403 stays for a live one.
      final written = await _withSession((s) async {
        final viewer = await _sessions.viewerForRefresh(s, bearer);
        if (viewer == null) return null;
        return await authority.optIn(s, viewer, enabled);
      });
      return switch (written) {
        null => _failure(401),
        true => _json(200, {'status': 'recorded'}),
        false => _failure(403),
      };
    }
    return _failure(400);
  }

  int _skillReads = 0;

  Future<Response> _readSkills(Request request, {ReadSkills? selection}) async {
    final bearer = _credential(request);
    if (bearer == null) return _failure(401);
    final skills = _skills;
    if (skills == null) return _failure(503);
    if (selection == null && _skillReads >= 16) return _failure(429);
    if (selection == null) _skillReads++;
    try {
      final reply = await _withSession(
        (session) => skills.read(session, bearer, selection: selection),
      );
      return _json(reply.status, reply.body);
    } finally {
      if (selection == null) _skillReads--;
    }
  }

  Future<Response> _move(SessionKey key, CharacterMove move) async {
    final handoff = _handoff;
    if (handoff == null) return _failure(503);
    return _withSession((s) async {
      // The live session and the selected character's facts come from one
      // statement, so the refusal and the stale-target answer share a snapshot
      // (design D6, handoff preparation). The row is then read through the
      // scope's own-account key in the same repeatable-read transaction
      // (design D14), so the preliminary answer uses one snapshot.
      final read = await s.db.transaction((tx) async {
        final found =
            await PrivacyScopes.resolveWithFacts<
              ({SsoViewer viewer, bool usable, int? revision})
            >(s, tx, move.character, (open) async {
              final lookup = await _sessions.actorTargeting(
                open,
                SessionByKey(key),
                move.character,
              );
              return lookup == null
                  ? null
                  : (
                      viewer: lookup.viewer.live,
                      targetOwned: lookup.targetOwned,
                      facts: (
                        viewer: lookup.viewer,
                        usable: lookup.targetUsable,
                        revision: lookup.targetRevision,
                      ),
                    );
            });
        await _afterMoveLookup?.call();
        if (found == null ||
            found.scope.ownCharacter(move.character) == null ||
            !found.facts.usable) {
          return (found: found, target: null);
        }
        final target = OwnRead.open(
          s,
          await OwnRead.run(
            s,
            found.scope.readKey(),
            (key) => SsoSessions.ownIdentity(key, move.character),
          ),
        );
        return (found: found, target: target);
      }, settings: _snapshot);
      final found = read.found;
      if (found == null) return _failure(401);
      final (:scope, :facts) = found;
      final viewer = facts.viewer;
      final target = read.target;
      if (target == null) return _failure(403);
      final revision = switch (move) {
        CheckJoinMove(:final revision) ||
        PrepareMove(:final revision) ||
        ConfirmMove(:final revision) => revision,
        TakeMove(:final revision) => revision,
        ReleaseMove() || JoinMove() => null,
      };
      if (revision != null && facts.revision != revision) {
        return _staleTarget();
      }
      if (target.blocked || target.awaitingSignIn) return _failure(403);
      if (revision != null && target.authorityRevision != revision) {
        return _staleTarget();
      }
      final SsoHandoffResult result;
      switch (move) {
        case CheckJoinMove(:final owner):
          final eligible = await handoff.canJoin(s, viewer, target, owner);
          return eligible == null
              ? _failure(403)
              : _json(200, Delivery.issue(s, eligible));
        case PrepareMove():
          return switch (await handoff.prepareTake(
            s,
            viewer,
            selected: target,
          )) {
            (:final scope, :final epoch) => _json(
              200,
              Delivery.scoped(scope, {'sourceEpoch': '$epoch'}),
            ),
            null => _failure(403),
          };
        case ConfirmMove(:final proof, :final generation, :final owner):
          final ok = await handoff.confirmSelected(
            s,
            viewer,
            target,
            proof,
            generation,
            owner,
          );
          return ok == null ? _failure(403) : _json(200, Delivery.issue(s, ok));
        case TakeMove(:final proof, :final epoch):
          result = await handoff.takeIntent(
            s,
            viewer,
            proof,
            epoch,
            reconcile: revision == null,
            selected: target,
          );
        case ReleaseMove(:final proof, :final generation):
          result = await handoff.release(
            s,
            viewer,
            proof,
            generation,
            selected: target,
          );
        case JoinMove(:final proof, :final owner):
          result = await handoff.joinStandalone(
            s,
            viewer,
            proof,
            owner,
            selected: target,
          );
      }
      return switch (result) {
        SsoDeviceReservation(:final credential) => _json(200, {
          ...Delivery.issue(s, credential),
          'sourceEpoch': '${(move as TakeMove).epoch}',
        }),
        SsoHandoffStatus.notAccepted => _json(200, {
          'status': 'notAccepted',
          'sourceEpoch': '${(move as TakeMove).epoch}',
        }),
        SsoHandoffStatus.pending => _json(202, {'status': 'pending'}),
        SsoHandoffStatus.blocked => _failure(403),
        SsoHandoffStatus.released => _json(200, {'status': 'released'}),
      };
    });
  }

  Future<Response> _takeIntent(Request request, Object? input) async {
    final bearer = _credential(request);
    final handoff = _handoff;
    if (bearer == null) return _failure(401);
    if (handoff == null) return _failure(503);
    if (input
        case {
              'action': 'confirm',
              'generation': final String encoded,
              'proof': final String proof,
              'ownerFingerprint': final String fingerprint,
            } &&
            Map(length: 4)
        when _proof.hasMatch(proof) && _digest.hasMatch(fingerprint)) {
      final generation = int.tryParse(encoded, radix: 10);
      if (generation == null || generation <= 0 || '$generation' != encoded) {
        return _failure(400);
      }
      return _withSession((session) async {
        final confirmed = await handoff.confirmTake(
          session,
          bearer,
          proof,
          generation,
          fingerprint,
        );
        return confirmed == null
            ? _failure(403)
            : _json(200, Delivery.issue(session, confirmed));
      });
    }
    return _withSession((session) async {
      final live = await _scopedViewer(session, bearer);
      if (live == null) return _failure(403);
      final viewer = live.viewer;
      if (input case {'action': 'prepare'} && Map(length: 1)) {
        return switch (await handoff.prepareTake(session, viewer)) {
          (:final scope, :final epoch) => _json(
            200,
            Delivery.scoped(scope, {'sourceEpoch': '$epoch'}),
          ),
          null => _failure(403),
        };
      }
      if (input
          case {
                'action': final String action,
                'sourceEpoch': final String sourceEpoch,
                'proof': final String proof,
              } &&
              Map(length: 3)
          when (action == 'start' || action == 'reconcile') &&
              _proof.hasMatch(proof)) {
        final epoch = int.tryParse(sourceEpoch, radix: 10);
        if (epoch == null || epoch <= 0 || epoch.toString() != sourceEpoch) {
          return _failure(400);
        }
        final result = await handoff.takeIntent(
          session,
          viewer,
          proof,
          epoch,
          reconcile: action == 'reconcile',
        );
        return switch (result) {
          SsoDeviceReservation(:final credential) => _json(200, {
            'sourceEpoch': sourceEpoch,
            ...Delivery.issue(session, credential),
          }),
          SsoHandoffStatus.notAccepted => _json(200, {
            'status': 'notAccepted',
            'sourceEpoch': sourceEpoch,
          }),
          SsoHandoffStatus.pending => _json(202, {'status': 'pending'}),
          SsoHandoffStatus.blocked => _failure(403),
          SsoHandoffStatus.released => _failure(503),
        };
      }
      return _failure(400);
    });
  }

  Future<Response> _handoffRequest(
    Request request,
    String action,
    Object? input,
  ) async {
    final handoff = _handoff;
    final bearer = _credential(request);
    if (bearer == null) return _failure(401);
    if (handoff == null) return _failure(503);
    if (input case {'proof': final String proof} when _proof.hasMatch(proof)) {
      return _withSession((session) async {
        final live = await _scopedViewer(session, bearer);
        if (live == null) return _failure(403);
        final viewer = live.viewer;
        final result = await switch ((action, input)) {
          ('take', _) => handoff.take(session, viewer, proof),
          ('release', {'generation': final String value}) => handoff.release(
            session,
            viewer,
            proof,
            int.tryParse(value) ?? -1,
          ),
          ('join', {'ownerFingerprint': final String hash})
              when _digest.hasMatch(hash) =>
            handoff.joinStandalone(session, viewer, proof, hash),
          _ => Future<SsoHandoffResult>.value(SsoHandoffStatus.blocked),
        };
        return switch (result) {
          SsoDeviceReservation(:final credential) => _json(
            200,
            Delivery.issue(session, credential),
          ),
          SsoHandoffStatus.released => _json(200, {'status': 'released'}),
          SsoHandoffStatus.pending => _json(202, {'status': 'pending'}),
          SsoHandoffStatus.blocked => _failure(403),
          SsoHandoffStatus.notAccepted => _failure(503),
        };
      });
    }
    return _failure(400);
  }

  /// Validates Serverpod's RPC transport and origin before bearer lookup.
  ///
  /// Roster and access control have only HTTP RPCs. Serverpod initializes a
  /// stream session before rejecting an unsupported method, outside HTTP
  /// admission limits.
  ///
  /// [bearer] is the key Serverpod extracted. A key that can only have come
  /// from the session cookie authenticates only under D2's checks: one marker,
  /// one exact `Origin`, no `Authorization` header, an HTTP call, and, when the
  /// call names a session, the cookie's own. A streaming session that carries
  /// the session cookie is never authenticated by it.
  bool acceptsRpcSession(Session session, {String? bearer}) {
    if (session case MethodStreamSession(
      endpoint: 'memberRoster' || 'accessControl',
    )) {
      return false;
    }
    final request = session.request;
    if (request == null || !acceptsOrigin(request)) return false;
    if (bearer == null) return true;
    if (session is MethodStreamSession) {
      return !SsoCookieRequest.carriesCookie(request);
    }
    final cookie = SsoCookieRequest.sessionValue(request);
    final fromCookie =
        request.headers['authorization'] == null || bearer == cookie;
    if (!fromCookie) return true;
    return cookie != null &&
        bearer == cookie &&
        SsoCookieRequest.passesChecks(
          request,
          installOrigin: _registration.redirectUri.origin,
        ) &&
        _namesThisSession(request, cookie);
  }

  /// Answers a stale or lost cookie session before dispatch (design D8).
  ///
  /// For an HTTP RPC that passes D2's checks: a session named by
  /// `x-kaname-session` that is not the cookie's gets 409 `sessionChanged`,
  /// with no database work; a cookie whose session is gone or expired, or a
  /// named session with no cookie, gets 401. A call naming nothing and
  /// carrying no cookie passes through, so public reads keep working; a
  /// cookie that names nothing gets 401, so the app runs its session check. The
  /// lookup uses the statement budget of the endpoint (roster, access), and
  /// runs only once the guards registered before this middleware admit the
  /// call. A lookup failure passes the call on to its own handling.
  Middleware get staleSession =>
      (next) => (request) async {
        final path = request.url.pathSegments;
        if (request.method != Method.post ||
            path.isEmpty ||
            _matches(path) ||
            !acceptsOrigin(request) ||
            !SsoCookieRequest.passesChecks(
              request,
              installOrigin: _registration.redirectUri.origin,
            )) {
          return next(request);
        }
        final named = SsoCookieRequest.namedSession(request);
        final cookie = SsoCookieRequest.sessionValue(request);
        if (cookie == null) {
          return named == null ? next(request) : _failure(401);
        }
        if (named == null) return _failure(401);
        if (named != ssoSessionRef(ssoDigest(cookie))) return _failure(409);
        final bool live;
        try {
          live = await _withSession(
            (session) => _sessions.cookieSessionLive(
              session,
              cookie,
              endpoint: path.first.split('/').first,
            ),
          );
        } on Object {
          return next(request);
        }
        return live ? next(request) : _failure(401);
      };

  /// Whether a cookie call names a session other than the cookie's.
  bool _namesAnotherSession(Request request) {
    final named = SsoCookieRequest.namedSession(request);
    final cookie = SsoCookieRequest.sessionValue(request);
    if (named == null ||
        cookie == null ||
        !SsoCookieRequest.passesChecks(
          request,
          installOrigin: _registration.redirectUri.origin,
        )) {
      return false;
    }
    return !_namesThisSession(request, cookie);
  }

  /// The session value a route call acts as: the bearer, or the session
  /// cookie when the request has no `Authorization` header and passes D2's
  /// checks.
  ///
  /// A cookie authenticates a protected call only when the call names the
  /// cookie's own session, exactly once. The viewer check passes
  /// `named: false`: it is how a tab learns the reference.
  String? _credential(Request request, {bool named = true}) {
    if (request.headers['authorization'] != null) return _bearer(request);
    if (!SsoCookieRequest.passesChecks(
      request,
      installOrigin: _registration.redirectUri.origin,
    )) {
      return null;
    }
    final cookie = SsoCookieRequest.sessionValue(request);
    if (cookie == null) return null;
    return !named || _namesThisSession(request, cookie) ? cookie : null;
  }

  /// Whether [request] names the session of [cookie] by exactly one
  /// reference.
  static bool _namesThisSession(Request request, String cookie) =>
      SsoCookieRequest.namedSession(request) ==
      ssoSessionRef(ssoDigest(cookie));

  /// Checks the request's effective origin without trusting client headers.
  bool acceptsOrigin(Request request) {
    final configured = _registration.redirectUri;
    if (configured.scheme != 'https' &&
        !(_allowLocalHttp &&
            configured.toString() == 'http://localhost/auth/esi/callback')) {
      return false;
    }
    final peer = _peer(request);
    final forwarded = peer != null && _trustedProxies.trusts(peer);
    final scheme = forwarded
        ? _onlyHeader(request, 'x-forwarded-proto')
        : request.url.scheme;
    final host = forwarded
        ? _onlyHeader(request, 'x-forwarded-host')
        : _onlyHeader(request, 'host');
    return scheme == configured.scheme && host == configured.authority;
  }

  static InternetAddress? _peer(Request request) => InternetAddress.tryParse(
    request.connectionInfo.remote.address.toString(),
  );

  static String? _onlyHeader(Request request, String name) {
    final values = request.headers[name];
    return values?.length == 1 ? values!.single : null;
  }

  static String? _bearer(Request request) {
    final value = _onlyHeader(request, 'authorization');
    if (value == null || !value.startsWith('Bearer ')) return null;
    final bearer = value.substring(7);
    return _proof.hasMatch(bearer) ? bearer : null;
  }

  static bool _browserMatches(Request request, _Attempt attempt) {
    final expected = attempt.browserDigest;
    if (expected == null) return true;
    final cookie = _onlyHeader(request, 'cookie');
    if (cookie == null) return false;
    final values = cookie
        .split(';')
        .map((part) => part.trim())
        .where((part) => part.startsWith('$_cookie='));
    if (values.length != 1) return false;
    final value = values.single.substring(_cookie.length + 1);
    return _proof.hasMatch(value) &&
        ssoDigestMatches(ssoDigest(value), expected);
  }

  bool _isLive(_Attempt attempt) =>
      identical(_attempts[attempt.id], attempt) &&
      _now().isBefore(attempt.expires);

  void _register(_Attempt attempt) {
    _attempts[attempt.id] = attempt;
    _states[attempt.state] = attempt;
    _perClient.update(attempt.client, (count) => count + 1, ifAbsent: () => 1);
  }

  void _remove(_Attempt attempt) {
    if (!identical(_attempts[attempt.id], attempt)) return;
    _attempts.remove(attempt.id);
    _states.remove(attempt.state);
    final count = _perClient[attempt.client]!;
    if (count == 1) {
      _perClient.remove(attempt.client);
    } else {
      _perClient[attempt.client] = count - 1;
    }
  }

  static Headers _headers({
    String? cookie,
    String? type,
    String? csp,
    String? location,
  }) => Headers.build((h) {
    h['cache-control'] = ['no-store'];
    h['referrer-policy'] = ['no-referrer'];
    h['content-security-policy'] = [
      csp ?? "default-src 'none'; frame-ancestors 'none'; base-uri 'none'",
    ];
    h['x-content-type-options'] = ['nosniff'];
    if (location != null) h['location'] = [location];
    if (type != null) h['content-type'] = [type];
    if (cookie != null) h['set-cookie'] = [cookie];
  });

  static Response _json(int status, Object data, {String? cookie}) =>
      Delivery.status(
        Response(
          status,
          body: Body.fromString(jsonEncode(data)),
          headers: _headers(cookie: cookie, type: 'application/json'),
        ),
      );
  static Response _closing(int status, String page, {String? cookie}) =>
      Delivery.status(
        Response(
          status,
          body: Body.fromString(page),
          headers: _headers(
            cookie: cookie,
            type: 'text/html; charset=utf-8',
            csp: ClosingPage.contentSecurityPolicy,
          ),
        ),
      );
  static Response _nativePage(NativeReturnPage page, [int status = 200]) =>
      Delivery.status(
        Response(
          status,
          body: Body.fromString(page.html),
          headers: _headers(type: 'text/html; charset=utf-8', csp: page.policy),
        ),
      );
  static Response _failure(int status) => _json(status, {
    'status': switch (status) {
      401 => 'signInRequired',
      403 => 'notAuthorized',
      409 => 'sessionChanged',
      429 => 'busy',
      503 => 'unavailable',
      _ => 'signInFailed',
    },
  });
}
