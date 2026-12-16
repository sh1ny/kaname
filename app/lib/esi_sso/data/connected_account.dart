import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:http/http.dart' as http;
import 'package:kaname_esi/kaname_esi.dart' show EsiRefusalReason;

import 'account_types.dart';
import 'character_access.dart';
import 'native_records.dart';
import 'session_credential.dart';

part 'sessions_client.dart';

final _random = Random.secure();

/// Result of an exact, keep-only undo. Unknown is never a refusal.
enum UndoResult { undone, expired, refused, denied, unknown }

/// The verified owner changed or already has a durable account.
final class RefusedAddition extends AccountAddition {
  const RefusedAddition({required this.changedOwner, required this.name});

  /// EVE's verified name, not a lookup of the other account.
  final String name;

  /// True only when the owner fingerprint no longer matched.
  final bool changedOwner;
}

/// A confirmed addition result, never inferred from a later roster.
sealed class AccountAddition {
  const AccountAddition();

  static AccountAddition? _parse(Object? input) {
    if (input
        case {
              'status': 'ownershipChanged' || 'onAnotherAccount',
              'characterName': final String name,
            } &&
            final Map<String, Object?> value
        when value.length == 2 && name.isNotEmpty && name.length <= 200) {
      return RefusedAddition(
        name: name,
        changedOwner: value['status'] == 'ownershipChanged',
      );
    }
    if (input
        case {
              'status': final String status,
              'characterId': final String id,
              'characterName': final String name,
            } &&
            final Map<String, Object?> body) {
      if (!RegExp(r'^[1-9][0-9]{0,18}$').hasMatch(id) ||
          name.isEmpty ||
          name.length > 200) {
        return null;
      }
      if (status == 'alreadyLinked' && body.length == 3) {
        return RepeatAddition(name);
      }
      if (body
          case {
            'undoProof': final String proof,
            'expiresAt': final String expiry,
          }
          when (status == 'absorbed' || status == 'added') &&
              body.length == 5) {
        final until = DateTime.tryParse(expiry);
        if (until != null &&
            until.isUtc &&
            ConnectedAccount._shape.hasMatch(proof)) {
          return AddedCharacter._(id, name, status == 'absorbed', proof);
        }
      }
    }
    return null;
  }
}

/// The older interface confirms membership but cannot distinguish a repeat.
final class LegacyAddition extends AccountAddition {
  const LegacyAddition();
}

/// The approved character was already present.
final class RepeatAddition extends AccountAddition {
  const RepeatAddition(this.name);

  /// Verified character name.
  final String name;
}

/// Exact addition. The private proof never leaves the credential-bound client.
final class AddedCharacter extends AccountAddition {
  const AddedCharacter._(
    this.characterId,
    this.name,
    this.retired,
    this._proof,
  );

  /// Linked EVE character, not the signing identity.
  final String characterId;

  /// Name returned by the approval.
  final String name;

  /// Whether the old account was retired.
  final bool retired;
  final String _proof;
}

/// Negotiated delivery. A code is never chosen on behalf of the pilot.
enum NativeDelivery { desktop, phone, code }

/// The result of a capability probe, before reserving a slot.
enum NativeSupport { ready, update, busy, unavailable }

/// Only an explicit rejection proves that no change took place.
enum NativeDecision {
  cancelled,
  refused,
  unavailable,
  busy,
  invalid,
  ended,
  uncertain,
  confirmed,
}

/// One redemption and its viewer check. Never expose the provisional session
/// as an account. A retry after issuance can only contact the viewer route.
final class NativeReceipt {
  /// Classification of the last exchange, not a local success indicator.
  NativeDecision decision = NativeDecision.uncertain;
  ConnectedSession? _issued;

  /// The exact credential to discard on cancellation or expiry.
  ConnectedSession? takeIssued() {
    final session = _issued;
    _issued = null;
    return session;
  }

  /// A confirmed issue no longer needs the answer to check the viewer.
  bool get issued => _issued != null;
}

/// A new browser attempt. The proof stays in the initiating app's memory.
final class ConnectedAttempt {
  /// Reopens only a validated, still-eligible record. The OS link supplies
  /// neither the action nor the proof.
  factory ConnectedAttempt.resume(SavedApproval saved) => ConnectedAttempt._(
    saved.launch,
    saved.id,
    saved.proof,
    scoped: saved.character != null,
    linking: saved.action == NativeAction.link,
  );
  const ConnectedAttempt._(
    this.url,
    this._id,
    this._proof, {
    required this.scoped,
    required this.linking,
  });

  /// Trusted CCP link the user can open with a deliberate click or tap.
  final Uri url;
  final String _id;
  final String _proof;

  /// Opaque selector for matching the incoming browser answer.
  String get id => _id;

  /// Captures the proof only for the OS-protected phone slot.
  SavedApproval save(
    Uri base,
    NativeAction action, {
    required DateTime started,
    required DateTime deadline,
    required bool typed,
    required String destination,
    String? generation,
    PermissionTarget? target,
  }) => SavedApproval(
    base,
    id: _id,
    proof: _proof,
    launch: url,
    action: action,
    started: started,
    deadline: deadline,
    typed: typed,
    destination: destination,
    sessionGeneration: generation,
    character: target?.characterId,
    revision: target?.revision,
  );

  /// Whether completion enables scopes rather than replacing the session.
  final bool scoped;

  /// Whether completion adds a character without replacing the session.
  final bool linking;
}

/// What a web attempt does once it settles.
enum WebAttemptKind {
  /// Signs the pilot in.
  signIn,

  /// Asks for the skills permission for the signed-in session.
  permission,

  /// Adds a character to the signed-in account.
  link,
}

/// A started web attempt. The proof stays in the starting tab's memory.
final class WebAttempt {
  const WebAttempt._(this.url, this._id, this._proof, this.notice, this.kind);

  /// EVE's authorization page for this attempt.
  final Uri url;
  final String _id;
  final String _proof;

  /// The non-secret value the callback page names this attempt by.
  final String notice;

  /// What the attempt does.
  final WebAttemptKind kind;
}

/// The server's answer to starting a web attempt.
sealed class WebBegin {
  const WebBegin();
}

/// The server started the attempt.
final class WebBeginStarted extends WebBegin {
  /// Carries the attempt.
  const WebBeginStarted(this.attempt);

  /// The attempt to open and watch.
  final WebAttempt attempt;
}

/// The server did not start an attempt.
final class WebBeginRefused extends WebBegin {
  /// Names why, as a fixed notice.
  const WebBeginRefused(this.reason);

  /// [AccountNotice.busy], [AccountNotice.signedOut],
  /// [AccountNotice.blocked] (a live session the server will not act for, such
  /// as one that cannot request the skills grant) or
  /// [AccountNotice.unavailable].
  final AccountNotice reason;
}

/// How a web attempt settled, as the server holds it (design D4).
enum WebOutcomeKind {
  /// A sign-in succeeded.
  signedIn,

  /// A sign-in succeeded for an account with no member standing.
  guest,

  /// A sign-in succeeded for an account with no access.
  noAccess,

  /// The pilot cancelled on EVE's page.
  cancelled,

  /// The server could not finish the attempt.
  failed,

  /// CCP could not be reached.
  eveDown,

  /// The attempt expired or its browser value was overwritten.
  ended,

  /// The skills permission was granted.
  granted,

  /// The skills permission was not granted.
  notGranted,

  /// EVE approved a different character. An authenticated lookup may name it.
  wrongCharacter,

  /// The selected character did not grant the requested Skills class.
  missingSkills,

  /// A character was added.
  linked,

  /// A character was not added.
  notLinked,

  /// The character belongs to another account.
  onAnotherAccount,

  /// The character's ownership changed and nothing was granted or added.
  ownershipChanged,
}

/// The server's answer to asking for a web attempt's outcome.
sealed class WebOutcome {
  const WebOutcome();
}

/// The attempt is live and has not settled.
final class WebOutcomePending extends WebOutcome {
  /// Creates the answer.
  const WebOutcomePending();
}

/// The attempt settled.
final class WebOutcomeSettled extends WebOutcome {
  /// Creates the answer.
  const WebOutcomeSettled(this.kind, {this.name, this.sessionRef});

  /// How it settled.
  final WebOutcomeKind kind;

  /// The character the outcome names, when it names one.
  final String? name;

  /// The reference of the session a sign-in issued.
  final String? sessionRef;
}

/// The server no longer knows the attempt. It never means nothing changed.
final class WebOutcomeUnknown extends WebOutcome {
  /// Creates the answer.
  const WebOutcomeUnknown();
}

/// The reply settled nothing: a lost reply, a refusal or a malformed body.
final class WebOutcomeUnavailable extends WebOutcome {
  /// Creates the answer.
  const WebOutcomeUnavailable();
}

/// Whether a viewer check can replace or end the connected session.
sealed class ViewerRefresh {
  const ViewerRefresh();
}

/// A verified viewer for the same session.
final class ViewerRefreshUpdated extends ViewerRefresh {
  /// Carries the session with the new viewer and holder state.
  const ViewerRefreshUpdated(this.session);

  /// The same bearer and origin with an updated viewer.
  final ConnectedSession session;
}

/// A web tab's viewer check found another session in the browser's cookie.
final class ViewerRefreshReplaced extends ViewerRefresh {
  /// Carries the session the cookie now holds.
  const ViewerRefreshReplaced(this.session);

  /// The session the viewer reply names, never the one that was checked.
  final ConnectedSession session;
}

/// The viewer route confirmed that the session is invalid.
final class ViewerRefreshInvalid extends ViewerRefresh {
  const ViewerRefreshInvalid._();
}

/// The reply establishes neither a new viewer nor an invalid session.
final class ViewerRefreshUnavailable extends ViewerRefresh {
  const ViewerRefreshUnavailable._();
}

/// What a web tab's viewer check found, with no session to compare it with.
sealed class WebViewer {
  const WebViewer();
}

/// The cookie holds a live session.
final class WebViewerSession extends WebViewer {
  const WebViewerSession._(this.session);

  /// The session the viewer reply names.
  final ConnectedSession session;
}

/// The server confirmed that the browser holds no live session.
final class WebViewerNone extends WebViewer {
  const WebViewerNone._();
}

/// The reply establishes neither a session nor its absence.
final class WebViewerUnknown extends WebViewer {
  const WebViewerUnknown._();
}

/// A connected session held only in memory and used only at its original
/// server: a bearer on native, the cookie's non-secret reference on the web.
/// Native restart persistence is still pending `native-sign-in-return`.
final class ConnectedSession implements HolderRemote {
  const ConnectedSession._(this._api, this.pilot, this.credential);
  final ConnectedAccount _api;

  /// The original transport and API prefix for this credential.
  ConnectedAccount get authority => _api;

  /// How this session authenticates its calls (design D8).
  final SessionCredential credential;

  @override
  final AccountPilot pilot;
  @override
  String get origin => _api.origin;

  /// This operation has no delete-permission option and cannot be replayed as unlink.
  Future<UndoResult> undo(AddedCharacter addition) async {
    final answer = await _api._request(
      'undo-link',
      {'characterId': addition.characterId, 'proof': addition._proof},
      credential: credential,
      keepAuthStatus: true,
    );
    if (answer.code == 401) return UndoResult.denied;
    final body = answer.body;
    if (answer.code != 200 ||
        body is! Map<String, Object?> ||
        body.length != 1) {
      return UndoResult.unknown;
    }
    return switch (body['status']) {
      'undone' => UndoResult.undone,
      'refused' => UndoResult.refused,
      'expired' => UndoResult.expired,
      _ => UndoResult.unknown,
    };
  }

  /// Collect only after the web callback reports a successful link. No
  /// credential is ever submitted through a broadcast or callback URL.
  Future<AccountAddition?> collectLink(WebAttempt attempt) async {
    if (attempt.kind != WebAttemptKind.link) return null;
    if (!pilot.orderedAccount) return const LegacyAddition();
    final reply = await _api._request('link-result', {
      'attemptId': attempt._id,
      'proof': attempt._proof,
    }, credential: credential);
    return reply.code == 200 ? AccountAddition._parse(reply.body) : null;
  }

  /// Binds every step to the selected roster entry and this exact credential.
  HolderRemote moveFor(
    AccountPilot target,
    String revision, {
    bool Function()? isCurrent,
  }) => _CharacterMove(this, target, revision, isCurrent);

  /// The configured API prefix, distinct from the root of the SSO routes.
  Uri get base => _api._base;

  /// A native session never authorizes another API prefix on the same origin.
  SessionCredential? credentialFor(Uri base) =>
      (_api._native ? base == this.base : base.origin == origin)
      ? credential
      : null;

  /// Rechecks viewer and holder state for this exact session.
  ///
  /// Only the viewer route's fixed invalid-session reply confirms sign-out.
  /// A valid viewer can omit its holder, but an invalid holder field does not
  /// establish that there is no holder. A web tab's check can also find that
  /// another tab's session replaced this one.
  Future<ViewerRefresh> refresh() => _refresh(null);

  Future<ViewerRefresh> _refresh(Future<void>? limit) async {
    switch (credential) {
      case BrowserCookieCredential():
        return switch (await _api.cookieViewer()) {
          WebViewerSession(:final session)
              when session.credential != credential =>
            ViewerRefreshReplaced(session),
          WebViewerSession(:final session)
              when session.pilot.characterId == pilot.characterId &&
                  session.pilot.memberId == pilot.memberId =>
            ViewerRefreshUpdated(session),
          WebViewerSession() ||
          WebViewerUnknown() => const ViewerRefreshUnavailable._(),
          WebViewerNone() => const ViewerRefreshInvalid._(),
        };
      case BearerCredential(:final token):
        final reply = await _api._request(
          'viewer',
          const {},
          limit: limit,
          credential: credential,
        );
        switch (reply) {
          case (code: 401, body: final Map<String, Object?> body)
              when body.length == 1 && body['status'] == 'signInRequired':
            return const ViewerRefreshInvalid._();
          case (code: 200, body: final Map<String, Object?> body):
            // Missing standing is compatible with older native installations,
            // but cannot establish a grant after an explicit denial.
            final current = AccountPilot.parse(
              body,
              strictStanding: pilot.standing == AccountStanding.noAccess,
            );
            if (current != null &&
                current.characterId == pilot.characterId &&
                current.memberId == pilot.memberId &&
                (!body.containsKey('holder') ||
                    current.holder?.isNotEmpty == true)) {
              return ViewerRefreshUpdated(
                ConnectedSession._(_api, current, BearerCredential(token)),
              );
            }
          default:
            break;
        }
        return const ViewerRefreshUnavailable._();
    }
  }

  /// Revokes this token at the server without retry or local persistence.
  Future<void> signOut() async {
    await revoke();
  }

  /// Only a fixed acknowledgment of deletion or absence confirms revocation.
  /// Recovery supplies its own [client], since changing servers closes the
  /// original client. The request still targets this session's original server.
  Future<bool> revoke({http.Client? client}) async {
    final api = client == null
        ? _api
        : ConnectedAccount(_api._base, client, native: _api._native);
    return api.revokeCredential(credential);
  }

  Future<_Reply> _targetCall(String operation, Map<String, Object?> body) =>
      _api._request(
        operation,
        body,
        credential: credential,
        sessionControl: true,
        keepAuthStatus: true,
      );

  static AccessResult _failure(_Reply reply) =>
      switch ((reply.code, reply.body)) {
        (401 || 409, _) => AccessResult.signedOut,
        (404, {'status': 'signInFailed'} && Map(length: 1)) =>
          AccessResult.unsupported,
        (403, {'status': 'staleTarget'}) => AccessResult.stale,
        (403, _) => AccessResult.denied,
        (429, _) => AccessResult.busy,
        _ => AccessResult.unavailable,
      };

  /// Reads only the requested target. A 404 never retries as the actor.
  Future<({CharacterInfo? info, AccessResult failure})> details(
    String id,
  ) async {
    final reply = await _targetCall('character-access', {'characterId': id});
    final info = reply.code == 200 ? CharacterInfo.parse(reply.body, id) : null;
    return (
      info: info,
      failure: info == null ? _failure(reply) : AccessResult.none,
    );
  }

  /// Sends one confirmed removal. Any lost acknowledgement is uncertain.
  Future<AccessResult> removePermission(PermissionTarget target) async {
    final reply = await _targetCall('character-remove', {
      'characterId': target.characterId,
      'revision': target.revision,
      'permission': 'skills',
    });
    if ((reply.code, reply.body) case (
      200,
      {'status': 'removed'} && Map(length: 1),
    )) {
      return AccessResult.removed;
    }
    final failure = _failure(reply);
    return failure == AccessResult.unavailable ? AccessResult.unknown : failure;
  }

  /// Uses the selected grant and revision for exactly one read.
  Future<SkillsRead> readCharacter(PermissionTarget target) async =>
      _skillsResult(
        await _targetCall('character-skills', {
          'characterId': target.characterId,
          'revision': target.revision,
        }),
      );

  /// Consumes the single-use result, including a refusal-only code.
  Future<ApprovalResult> completeCharacter(
    ConnectedAttempt attempt,
    String code,
  ) async {
    final reply = await _targetCall('complete', {
      'attemptId': attempt._id,
      'proof': attempt._proof,
      'scoped': true,
      'code': code,
    });
    if (reply.code == 200) {
      if (reply.body case {'status': final String reason} && Map(length: 1)
          when reason != 'authorized' &&
              reason != 'ownershipChanged' &&
              reason != 'missingSkills') {
        return (
          result: switch (reason) {
            'cancelled' => AccessResult.cancelled,
            'refused' => AccessResult.refused,
            'busy' => AccessResult.busy,
            'unavailable' => AccessResult.eveDown,
            'wrongCharacter' => AccessResult.wrongCharacter,
            _ => AccessResult.unknown,
          },
          name: null,
        );
      }
      if (reply.body case {'status': 'authorized'} && Map(length: 1)) {
        return (result: AccessResult.granted, name: null);
      }
      if (reply.body case {'status': 'ownershipChanged'} && Map(length: 1)) {
        return (result: AccessResult.transferred, name: null);
      }
      if (reply.body case {'status': 'missingSkills'} && Map(length: 1)) {
        return (result: AccessResult.missingSkills, name: null);
      }
      if (reply.body case {'status': 'wrongCharacter'}) {
        return (
          result: AccessResult.wrongCharacter,
          name: _approvedName(reply),
        );
      }
    }
    return (
      result: switch ((reply.code, reply.body)) {
        (401 || 409, _) => AccessResult.signedOut,
        (403, _) => AccessResult.refused,
        (400, {'status': 'invalidCode'} && Map(length: 1)) =>
          AccessResult.invalidCode,
        (400, _) => AccessResult.expired,
        _ => AccessResult.unknown,
      },
      name: null,
    );
  }

  /// Looks up a verified mistake with this credential, never the proof alone.
  Future<String?> approvedName(
    String character, {
    WebAttempt? web,
    String? local,
  }) async => _approvedName(
    await _targetCall('character-mismatch', {
      'characterId': character,
      if (web != null) ...{'attemptId': web._id, 'proof': web._proof},
      'approvedCharacter': ?local,
    }),
  );

  static String? _approvedName(_Reply reply) =>
      switch ((reply.code, reply.body)) {
        (
          200,
          {'status': 'wrongCharacter', 'characterName': final String name} &&
              Map(length: 2),
        )
            when name.isNotEmpty && name.length <= 200 =>
          name,
        _ => null,
      };

  /// Records consent if the configured skills class is optional.
  Future<AccountNotice> optIn(bool enabled) async => _notice(
    await _api._request('opt-in', {'enabled': enabled}, credential: credential),
  );

  /// Requests the viewer's scheduled skills read, with no caller-chosen ID.
  Future<SkillsRead> skills() async {
    final result = await _api._request(
      'skills',
      const {},
      credential: credential,
      keepAuthStatus: true,
    );
    return _skillsResult(result);
  }

  static SkillsRead _skillsResult(_Reply result) {
    if ((result.code, result.body) case (403, {'status': 'esiReauthorize'})) {
      return (AccountNotice.reauthorize, null, null);
    }
    if ((result.code, result.body) case (429, {'status': 'busy'})) {
      return (AccountNotice.busy, null, null);
    }
    if ((result.code, result.body)
        case (200, {'skillCount': final int count, 'totalSp': final int sp})
        when count >= 0 && sp >= 0) {
      return (AccountNotice.none, (count: count, totalSp: sp), null);
    }
    if ((result.code, result.body) case (
      503,
      final Map<String, Object?> fields,
    )) {
      if (fields case {'status': 'refused', 'reason': final String code}) {
        final reason = EsiRefusalReason.values.asNameMap()[code];
        if (reason != null) {
          final deadline = fields['retryAt'];
          return (
            AccountNotice.none,
            null,
            (
              reason: reason,
              retryAt:
                  deadline is int &&
                      deadline >= 0 &&
                      deadline <= 8640000000000000
                  ? DateTime.fromMillisecondsSinceEpoch(deadline, isUtc: true)
                  : null,
            ),
          );
        }
      }
    }
    return (
      result.code == 200 ? AccountNotice.unavailable : _notice(result),
      null,
      null,
    );
  }

  @override
  Future<DeviceTakeResult> take(String proof) async {
    final reply = await _api._request('take', {
      'proof': proof,
    }, credential: credential);
    return switch ((reply.code, reply.body)) {
      (
        200,
        {
          'generation': final String generation,
          'ownerFingerprint': final String fingerprint,
        },
      ) =>
        DeviceReservation(
          generation: generation,
          ownerFingerprint: fingerprint,
        ),
      (403, final Map<String, Object?> body)
          when body.length == 1 && body['status'] == 'notAuthorized' =>
        const DeviceTakeRefused(),
      (202, {'status': 'pending'} && Map(length: 1)) =>
        const DeviceTakePending(),
      _ => DeviceTakeIncomplete(
        reply.code == 200 ? AccountNotice.unavailable : _notice(reply),
      ),
    };
  }

  @override
  Future<DeviceTakePreparation> prepareTake() async {
    final reply = await _api._request('take-intent', {
      'action': 'prepare',
    }, credential: credential);
    return _preparation(reply, legacy: true);
  }

  static DeviceTakePreparation _preparation(
    _Reply reply, {
    required bool legacy,
  }) {
    if ((reply.code, reply.body) case (
      200,
      {'sourceEpoch': final String epoch} && Map(length: 1),
    )) {
      final value = _positiveDecimal(epoch);
      return value == null || epoch == '9223372036854775807'
          ? const DeviceTakeUnprepared(AccountNotice.unavailable)
          : DeviceTakeEpoch(value);
    }
    if ((reply.code, reply.body) case (
      404,
      {'status': 'signInFailed'} && Map(length: 1),
    )) {
      if (legacy) return const DeviceTakeLegacy();
    }
    return DeviceTakeUnprepared(
      reply.code == 200 ? AccountNotice.unavailable : _notice(reply),
    );
  }

  @override
  Future<DeviceTakeResult> takeIntent(
    String proof,
    int sourceEpoch, {
    required bool reconcile,
  }) async {
    final expected = sourceEpoch.toString();
    final reply = await _api._request('take-intent', {
      'action': reconcile ? 'reconcile' : 'start',
      'sourceEpoch': expected,
      'proof': proof,
    }, credential: credential);
    return _intent(reply, expected);
  }

  static DeviceTakeResult _intent(_Reply reply, String expected) {
    return switch ((reply.code, reply.body)) {
      (
        200,
        {'status': 'notAccepted', 'sourceEpoch': final String epoch} &&
            Map(length: 2),
      )
          when epoch == expected =>
        const DeviceTakeNotAccepted(),
      (
        200,
        {
              'sourceEpoch': final String epoch,
              'generation': final String generation,
              'ownerFingerprint': final String fingerprint,
            } &&
            Map(length: 3),
      )
          when epoch == expected && _positiveDecimal(generation) != null =>
        DeviceReservation(
          generation: generation,
          ownerFingerprint: fingerprint,
        ),
      (202, {'status': 'pending'} && Map(length: 1)) =>
        const DeviceTakePending(),
      _ => DeviceTakeIncomplete(
        reply.code == 200 ? AccountNotice.unavailable : _notice(reply),
      ),
    };
  }

  static int? _positiveDecimal(String value) {
    final number = int.tryParse(value, radix: 10);
    return number != null && number > 0 && number.toString() == value
        ? number
        : null;
  }

  @override
  Future<AccountNotice> confirmTake(
    String proof,
    String generation,
    String ownerFingerprint,
  ) async {
    final reply = await _api._request('take-intent', {
      'action': 'confirm',
      'proof': proof,
      'generation': generation,
      'ownerFingerprint': ownerFingerprint,
    }, credential: credential);
    return switch ((reply.code, reply.body)) {
      (200, {'status': 'confirmed'} && Map(length: 1)) => AccountNotice.none,
      (403, {'status': 'notAuthorized'} && Map(length: 1)) =>
        AccountNotice.blocked,
      _ => AccountNotice.unavailable,
    };
  }

  @override
  Future<AccountNotice> release(String proof, String generation) async =>
      _notice(
        await _api._request('release', {
          'proof': proof,
          'generation': generation,
        }, credential: credential),
      );

  @override
  Future<AccountNotice> join(String proof, String ownerFingerprint) async =>
      _notice(
        await _api._request('join', {
          'proof': proof,
          'ownerFingerprint': ownerFingerprint,
        }, credential: credential),
      );
}

/// No fallback to a signer-only route, even for an old journal or server.
final class _CharacterMove implements CheckedJoinRemote {
  const _CharacterMove(
    this._session,
    this.pilot,
    this._revision,
    this._current,
  );
  final bool Function()? _current;
  @override
  bool get isCurrent => _current?.call() ?? true;
  @override
  Future<AccountNotice> checkJoin(String ownerFingerprint) async =>
      _ack(await _send('checkJoin', owner: ownerFingerprint), 'eligible');
  final ConnectedSession _session;
  final String _revision;
  @override
  final AccountPilot pilot;
  @override
  String get origin => _session.origin;

  Future<_Reply> _send(
    String action, {
    String? proof,
    String? epoch,
    String? generation,
    String? owner,
  }) async {
    if (_session.credential is! BearerCredential) {
      return (code: 403, body: null);
    }
    return _session._api._request('character-move', {
      'action': action,
      'characterId': pilot.characterId,
      if (action == 'start' ||
          action == 'prepare' ||
          action == 'confirm' ||
          action == 'checkJoin')
        'revision': _revision,
      'proof': ?proof,
      'sourceEpoch': ?epoch,
      'generation': ?generation,
      'ownerFingerprint': ?owner,
    }, credential: _session.credential);
  }

  @override
  Future<DeviceTakeResult> take(String proof) async =>
      const DeviceTakeIncomplete(AccountNotice.unavailable);
  @override
  Future<DeviceTakePreparation> prepareTake() async =>
      ConnectedSession._preparation(await _send('prepare'), legacy: false);
  @override
  Future<DeviceTakeResult> takeIntent(
    String proof,
    int sourceEpoch, {
    required bool reconcile,
  }) async => ConnectedSession._intent(
    await _send(
      reconcile ? 'reconcile' : 'start',
      proof: proof,
      epoch: '$sourceEpoch',
    ),
    '$sourceEpoch',
  );
  @override
  Future<AccountNotice> confirmTake(
    String proof,
    String generation,
    String ownerFingerprint,
  ) async => _ack(
    await _send(
      'confirm',
      proof: proof,
      generation: generation,
      owner: ownerFingerprint,
    ),
    'confirmed',
  );
  @override
  Future<AccountNotice> release(String proof, String generation) async => _ack(
    await _send('release', proof: proof, generation: generation),
    'released',
  );
  @override
  Future<AccountNotice> join(String proof, String ownerFingerprint) async =>
      _ack(
        await _send('join', proof: proof, owner: ownerFingerprint),
        'released',
      );
  static AccountNotice _ack(_Reply reply, String expected) =>
      switch ((reply.code, reply.body)) {
        (200, {'status': final String actual} && Map(length: 1))
            when expected == actual =>
          AccountNotice.none,
        (200, _) => AccountNotice.unavailable,
        _ => _notice(reply),
      };
}

typedef _Reply = ({int code, Object? body});

/// The most UTF-8 bytes the JSON encoding of a return address may take; the
/// server uses the same count (design D4).
const _maxReturnJsonBytes = 1024;

/// [path], or `/` when its JSON encoding, quotes and escapes included, takes
/// more than [_maxReturnJsonBytes] UTF-8 bytes, so a long deep link never
/// pushes `begin` past the server's body limit.
String _boundedReturn(String path) =>
    utf8.encode(jsonEncode(path)).length <= _maxReturnJsonBytes ? path : '/';

AccountNotice _notice(_Reply reply) => switch (reply.code) {
  200 => AccountNotice.none,
  202 => AccountNotice.pending,
  401 || 409 => AccountNotice.signedOut,
  403 => AccountNotice.blocked,
  _ => AccountNotice.unavailable,
};

/// Connected SSO route client. It never accepts an ESI token or redirect.
final class ConnectedAccount {
  /// Uses the configured server origin and the initiating browser's cookies.
  ConnectedAccount(Uri base, this._http, {required this._native})
    : _base = base;
  final Uri _base;
  final http.Client _http;
  final bool _native;
  static final _shape = RegExp(r'^[A-Za-z0-9_-]{43}$');

  /// The canonical server origin, independent of its API prefix.
  String get origin => _base.origin;

  /// Whether this client may send an authentication proof or credential.
  bool get secure => _base.scheme == 'https' || origin == 'http://localhost';

  /// A missing route or marker is not a request for the old code flow.
  Future<NativeSupport> support() async {
    final r = await _request('native-return', const {}, sessionControl: true);
    return switch ((r.code, r.body)) {
      (200, {'nativeReturn': 1} && Map(length: 1))
          when (r.body as Map<String, Object?>)['nativeReturn'] is int =>
        NativeSupport.ready,
      (404 || 200, _) => NativeSupport.update,
      (429, _) => NativeSupport.busy,
      _ => NativeSupport.unavailable,
    };
  }

  /// Abandons the reservation, never a session or a submitted change.
  Future<void> release(ConnectedAttempt attempt) async {
    await _request('native-cancel', {
      'attemptId': attempt._id,
      'proof': attempt._proof,
    });
  }

  /// Reserves sign-in, scope authorization, or a link for this exact session.
  Future<(AccountNotice, ConnectedAttempt?)> start({
    required NativeDelivery delivery,
    int? port,
    void Function()? unsupported,
    ConnectedSession? session,
    bool link = false,
    PermissionTarget? target,
  }) async {
    final credential = session?.credentialFor(_base);
    if (link && credential == null) return (AccountNotice.unavailable, null);
    final proof = base64Url
        .encode(List.generate(32, (_) => _random.nextInt(256)))
        .replaceAll('=', '');
    final reply = await _request(target == null ? 'begin' : 'character-allow', {
      'native': _native,
      if (_native) ...{
        'nativeReturn': 1,
        'delivery': delivery.name,
        'port': ?port,
      },
      'proofDigest': sha256.convert(utf8.encode(proof)).toString(),
      if (link && session!.pilot.orderedAccount) 'accountVersion': 1,
      if (link)
        'link': true
      else if (target != null) ...{
        'characterId': target.characterId,
        'revision': target.revision,
        'permission': 'skills',
      } else if (session != null)
        'scoped': true,
    }, credential: credential);
    if ((reply.code, reply.body) case (
      200,
      {
        'attemptId': final String id,
        'authorizationUrl': final String authorization,
      },
    )) {
      if (_native &&
          !switch (reply.body) {
            {
              'nativeReturn': final int version,
              'delivery': final String mode,
            } =>
              version == 1 && mode == delivery.name,
            _ => false,
          }) {
        unsupported?.call();
        return (AccountNotice.unavailable, null);
      }
      final uri = Uri.tryParse(authorization);
      if (_shape.hasMatch(id) &&
          uri != null &&
          uri.scheme == 'https' &&
          uri.host == 'login.eveonline.com' &&
          uri.port == 443 &&
          !uri.hasFragment &&
          uri.userInfo.isEmpty) {
        return (
          AccountNotice.none,
          ConnectedAttempt._(
            uri,
            id,
            proof,
            scoped: session != null && !link,
            linking: link,
          ),
        );
      }
      return (AccountNotice.unavailable, null);
    }
    if (reply.body case {'status': 'updateRequired'}) unsupported?.call();
    return (
      reply.code == 429
          ? AccountNotice.busy
          : reply.code == 200
          ? AccountNotice.unavailable
          : _notice(reply),
      null,
    );
  }

  /// Starts a web attempt for the tab (design D3, D10).
  ///
  /// [session] is the signed-in session a permission or link acts for, and is
  /// null for a sign-in. [returnTo] is the address to open after a sign-in.
  Future<WebBegin> beginWeb({
    required WebAttemptKind kind,
    required String returnTo,
    ConnectedSession? session,
    PermissionTarget? target,
  }) async {
    final credential = session?.credentialFor(_base);
    if (kind != WebAttemptKind.signIn && credential == null) {
      return const WebBeginRefused(AccountNotice.signedOut);
    }
    final proof = base64Url
        .encode(List.generate(32, (_) => _random.nextInt(256)))
        .replaceAll('=', '');
    final reply = await _request(target == null ? 'begin' : 'character-allow', {
      'native': false,
      'proofDigest': sha256.convert(utf8.encode(proof)).toString(),
      'returnTo': _boundedReturn(returnTo),
      if (kind == WebAttemptKind.link) 'link': true,
      if (kind == WebAttemptKind.link && session!.pilot.orderedAccount)
        'accountVersion': 1,
      if (target != null) ...{
        'characterId': target.characterId,
        'revision': target.revision,
        'permission': 'skills',
      } else if (kind == WebAttemptKind.permission)
        'scoped': true,
    }, credential: kind == WebAttemptKind.signIn ? null : credential);
    if ((reply.code, reply.body) case (
      200,
      {
        'attemptId': final String id,
        'authorizationUrl': final String authorization,
        'notice': final String notice,
      },
    )) {
      final uri = Uri.tryParse(authorization);
      if (_shape.hasMatch(id) &&
          notice.isNotEmpty &&
          notice.length <= 128 &&
          uri?.origin == 'https://login.eveonline.com' &&
          uri!.userInfo.isEmpty) {
        return WebBeginStarted(WebAttempt._(uri, id, proof, notice, kind));
      }
      return const WebBeginRefused(AccountNotice.unavailable);
    }
    return WebBeginRefused(switch (reply.code) {
      429 => AccountNotice.busy,
      401 || 409 => AccountNotice.signedOut,
      403 => AccountNotice.blocked,
      _ => AccountNotice.unavailable,
    });
  }

  /// Asks the server how [attempt] settled, with the attempt's proof and no
  /// session. The tab acts only on this answer (design D4, C5).
  ///
  /// The request names neither a link nor a permission: a live attempt of any
  /// kind answers pending, and a settled or lost one answers by its id.
  Future<WebOutcome> readOutcome(WebAttempt attempt) async {
    final reply = await _request('complete', {
      'attemptId': attempt._id,
      'proof': attempt._proof,
    }, nameSession: false);
    switch ((reply.code, reply.body)) {
      case (202, {'status': 'pending'}):
        return const WebOutcomePending();
      case (200, {'status': 'unknown'}):
        return const WebOutcomeUnknown();
      case (
        200,
        {'status': 'settled', 'outcome': final String name} &&
            final Map<String, Object?> body,
      ):
        final kind = WebOutcomeKind.values.asNameMap()[name];
        if (kind == null) return const WebOutcomeUnavailable();
        final character = body['characterName'];
        final reference = body['sessionRef'];
        return WebOutcomeSettled(
          kind,
          name: character is String && character.length <= 200
              ? character
              : null,
          sessionRef: isSessionRef(reference) ? reference as String : null,
        );
    }
    return const WebOutcomeUnavailable();
  }

  /// Redeems a matching browser binding or user-entered native code once.
  Future<(AccountNotice, ConnectedSession?)> complete(
    ConnectedAttempt attempt, {
    required String code,
    ConnectedSession? session,
    NativeReceipt? receipt,
    void Function(AccountAddition)? onAddition,
  }) async {
    final progress = receipt ?? NativeReceipt();
    final limit = Completer<void>();
    final budget = Timer(const Duration(seconds: 10), limit.complete);
    try {
      progress.decision = NativeDecision.uncertain;
      if (progress._issued case final issued?) {
        return await _confirm(issued, progress, limit.future);
      }
      return await _redeem(
        attempt,
        code,
        session,
        progress,
        limit.future,
        onAddition,
      );
    } finally {
      budget.cancel();
    }
  }

  Future<(AccountNotice, ConnectedSession?)> _confirm(
    ConnectedSession issued,
    NativeReceipt receipt,
    Future<void> limit,
  ) async {
    switch (await issued._refresh(limit)) {
      case ViewerRefreshUpdated(:final session):
        receipt.decision = NativeDecision.confirmed;
        return (AccountNotice.none, session);
      case ViewerRefreshInvalid() || ViewerRefreshReplaced():
        receipt.decision = NativeDecision.ended;
        return (AccountNotice.cancelled, null);
      case ViewerRefreshUnavailable():
        return (AccountNotice.unavailable, null);
    }
  }

  Future<(AccountNotice, ConnectedSession?)> _redeem(
    ConnectedAttempt attempt,
    String code,
    ConnectedSession? session,
    NativeReceipt receipt,
    Future<void> limit,
    void Function(AccountAddition)? onAddition,
  ) async {
    final reply = await _request(
      'complete',
      {
        'attemptId': attempt._id,
        'proof': attempt._proof,
        'code': code,
        if (_native &&
            !attempt.linking &&
            !attempt.scoped &&
            defaultTargetPlatform != TargetPlatform.fuchsia)
          'system': switch (defaultTargetPlatform) {
            TargetPlatform.android => 'android',
            TargetPlatform.iOS => 'ios',
            TargetPlatform.macOS => 'macos',
            TargetPlatform.windows => 'windows',
            TargetPlatform.linux => 'linux',
            TargetPlatform.fuchsia => 'unknown',
          },
        if (attempt.linking) 'link': true,
      },
      credential: session?.credentialFor(_base),
      keepAuthStatus: attempt.scoped,
      limit: limit,
    );
    if (reply.body case {'status': final String status} && Map(length: 1)
        when reply.code == 200 &&
            const {
              'cancelled',
              'refused',
              'unavailable',
              'busy',
            }.contains(status)) {
      receipt.decision = NativeDecision.values.byName(status);
      return (AccountNotice.blocked, null);
    }
    if (reply.body case {'status': 'invalidCode'} && Map(length: 1)
        when reply.code == 400) {
      receipt.decision = NativeDecision.invalid;
      return (AccountNotice.pending, null);
    }
    if (reply.body case {'status': 'ended'} && Map(length: 1)
        when reply.code == 400) {
      receipt.decision = NativeDecision.ended;
      return (AccountNotice.cancelled, null);
    }
    if (attempt.scoped) {
      if (reply.code != 200 && reply.code != 401 && reply.code != 403) {
        return (_notice(reply), null);
      }
      final refusal = reply.code == 403
          ? AccountNotice.blocked
          : AccountNotice.unavailable;
      return switch (await session?.refresh()) {
        ViewerRefreshInvalid() ||
        ViewerRefreshReplaced() ||
        null => (AccountNotice.signedOut, null),
        ViewerRefreshUpdated(session: final updated) when reply.code == 200 => (
          AccountNotice.none,
          updated,
        ),
        ViewerRefreshUpdated() || ViewerRefreshUnavailable() => (refusal, null),
      };
    }
    if (reply.code != 200) return (_notice(reply), null);
    if (attempt.linking) {
      if (session?.pilot.orderedAccount == true) {
        final addition = AccountAddition._parse(reply.body);
        if (addition == null) return (AccountNotice.unavailable, null);
        onAddition?.call(addition);
        return (
          addition is RefusedAddition
              ? AccountNotice.memberRefused
              : AccountNotice.memberLinked,
          null,
        );
      }
      if (reply.body case {'status': 'linked'} && Map(length: 1)) {
        onAddition?.call(const LegacyAddition());
      }
      return switch (reply.body) {
        {'status': 'linked'} && Map(length: 1) => (
          AccountNotice.memberLinked,
          null,
        ),
        _ => (AccountNotice.unavailable, null),
      };
    }
    final pilot = AccountPilot.parse(reply.body);
    if ((pilot, reply.body)
        case (final AccountPilot current, {'session': final String bearer})
        when _shape.hasMatch(bearer)) {
      final issued = ConnectedSession._(
        this,
        current,
        BearerCredential(bearer),
      );
      receipt._issued = issued;
      return _confirm(issued, receipt, limit);
    }
    return (AccountNotice.unavailable, null);
  }

  /// Ends the session [credential] names. Only a fixed acknowledgment of its
  /// deletion or absence confirms it; any other reply, or none, confirms
  /// nothing.
  Future<bool> revokeCredential(SessionCredential credential) async {
    switch (credential) {
      case BearerCredential():
        final reply = await _request(
          'sign-out',
          const {},
          credential: credential,
        );
        return switch (reply) {
          (code: 200, body: {'status': 'signedOut'} && Map(length: 1)) => true,
          _ => false,
        };
      case BrowserCookieCredential(:final sessionRef):
        final reply = await _request('session/end', {
          'sessionRef': sessionRef,
        }, nameSession: false);
        return switch (reply) {
          (code: 200, body: {'status': 'ended'} && Map(length: 1)) => true,
          _ => false,
        };
    }
  }

  /// Confirms a saved bearer at the configured base. A malformed response is
  /// inconclusive, including a viewer naming a different session reference.
  Future<ViewerRefresh> confirmBearer(String token) async {
    if (!_native || !_shape.hasMatch(token)) {
      return const ViewerRefreshUnavailable._();
    }
    final credential = BearerCredential(token);
    final reply = await _request('viewer', const {}, credential: credential);
    switch (reply) {
      case (code: 401, body: final Map<String, Object?> body)
          when body.length == 1 && body['status'] == 'signInRequired':
        return const ViewerRefreshInvalid._();
      case (code: 200, body: final Map<String, Object?> body):
        final pilot = AccountPilot.parse(body, strictStanding: true);
        final digest = sha256.convert(utf8.encode(token));
        final reference = sha256
            .convert(utf8.encode('kaname-session-ref-v1\n$digest'))
            .toString()
            .substring(0, 32);
        if (pilot != null &&
            pilot.characterId.isNotEmpty &&
            pilot.memberId!.isNotEmpty &&
            pilot.name.trim().isNotEmpty &&
            body['sessionRef'] == reference &&
            (!body.containsKey('holder') || pilot.holder?.isNotEmpty == true)) {
          return ViewerRefreshUpdated(
            ConnectedSession._(this, pilot, credential),
          );
        }
      default:
        break;
    }
    return const ViewerRefreshUnavailable._();
  }

  /// Asks the server which session the browser's cookie holds, naming none.
  Future<WebViewer> cookieViewer() async {
    final reply = await _request('viewer', const {}, nameSession: false);
    switch (reply) {
      case (code: 401, body: final Map<String, Object?> body)
          when body.length == 1 && body['status'] == 'signInRequired':
        return const WebViewerNone._();
      case (code: 200, body: final Map<String, Object?> body):
        final pilot = AccountPilot.parse(body, strictStanding: true);
        if (pilot != null && isSessionRef(body['sessionRef'])) {
          return WebViewerSession._(
            ConnectedSession._(
              this,
              pilot,
              BrowserCookieCredential(body['sessionRef']! as String),
            ),
          );
        }
      default:
        break;
    }
    return const WebViewerUnknown._();
  }

  Future<_Reply> _request(
    String action,
    Map<String, Object?> body, {
    SessionCredential? credential,
    bool keepAuthStatus = false,
    bool sessionControl = false,
    bool nameSession = true,
    Future<void>? limit,
  }) async {
    if (!secure) return (code: 0, body: null);
    final own = limit == null ? Completer<void>() : null;
    final timer = own == null
        ? null
        : Timer(const Duration(seconds: 10), own.complete);
    final deadline = limit ?? own!.future;
    try {
      final response = _exchange(
        action,
        body,
        credential,
        keepAuthStatus,
        sessionControl,
        nameSession,
        deadline,
      );
      // Web writes keep their existing transport cancellation semantics. In
      // particular a late Undo receipt can still settle the account notice.
      if (!_native) return await response;
      return await Future.any<_Reply>([
        response,
        deadline.then((_) => (code: 0, body: null)),
      ]);
    } finally {
      timer?.cancel();
    }
  }

  Future<_Reply> _exchange(
    String action,
    Map<String, Object?> body,
    SessionCredential? credential,
    bool keepAuthStatus,
    bool sessionControl,
    bool nameSession,
    Future<void> deadline,
  ) async {
    var refusalCode = 0;
    try {
      final request =
          http.AbortableRequest(
              'POST',
              _base.resolve('/auth/esi/$action'),
              abortTrigger: deadline,
            )
            ..followRedirects = false
            ..headers['content-type'] = 'application/json'
            ..body = jsonEncode(body);
      switch (credential) {
        case BearerCredential(:final token):
          request.headers['authorization'] = 'Bearer $token';
        case BrowserCookieCredential(:final sessionRef):
          if (nameSession) request.headers[sessionRefHeader] = sessionRef;
        case null:
          break;
      }
      // A web tab's calls carry the cookie marker even when no cookie may
      // exist, so a recovery with no cookie is still a cookie call.
      if (!_native) request.headers[authModeHeader] = authModeCookie;
      final response = await _http.send(request);
      if ((sessionControl &&
              (response.statusCode == 401 ||
                  response.statusCode == 409 ||
                  response.statusCode == 404)) ||
          (keepAuthStatus &&
              (response.statusCode == 401 || response.statusCode == 403))) {
        refusalCode = response.statusCode;
      }
      if (response.statusCode >= 300 && response.statusCode < 400) {
        // Discard the redirect even if the peer stalls stream teardown.
        response.stream.listen(null).cancel().ignore();
        return (code: 0, body: null);
      }
      final bytes = <int>[];
      await for (final chunk in response.stream) {
        if (chunk.length > 8192 - bytes.length) {
          return (code: refusalCode, body: null);
        }
        bytes.addAll(chunk);
      }
      return (
        code: response.statusCode,
        body: bytes.isEmpty ? null : jsonDecode(utf8.decode(bytes)),
      );
    } on Object {
      return (code: refusalCode, body: null);
    }
  }
}
