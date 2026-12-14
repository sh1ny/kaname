import 'account_types.dart';

/// The selected character and the authority the pilot saw before pressing.
typedef PermissionTarget = ({String characterId, String revision});

/// What is enabled on this installation, independent of stored consent.
enum SkillsPolicy { unavailable, disabled, required, optional }

/// Server authority, not evidence of a grant on another computer.
enum ServerPermission { none, consent, saved, renew }

/// A confirmed device reservation says nothing about local activation.
enum ReadingPhase {
  unassigned,
  serverHeld,
  toDevice,
  deviceReserved,
  serverReserved,
}

/// Results for one target operation. Unknown is never a confirmed refusal.
enum AccessResult {
  none,
  unavailable,
  unsupported,
  busy,
  denied,
  signedOut,
  stale,
  removed,
  granted,
  invalidCode,
  wrongCharacter,
  missingSkills,
  refused,
  transferred,
  cancelled,
  unknown,
  reloaded,
  readFailed,
  reauthorize,
  movePending,
  moved,
  returned,
  stopFailed,
  releaseUnknown,
  localRemoved,
  localFailure,
  notAccepted,
  expired,
  eveDown,
}

/// A wrong character is named only by the authenticated server response.
typedef ApprovalResult = ({AccessResult result, String? name});

/// One checked server response. Unknown values invalidate the whole view.
final class CharacterInfo {
  const CharacterInfo._(
    this.pilot,
    this.revision,
    this.blocked,
    this.policy,
    this.permission,
    this.phase,
    this.generation,
    this.canRead,
    this.canAllow,
    this.canRemove,
    this.consequence,
    this.needsRenewal,
  );

  /// Name and number of the linked target, not the session's signer.
  final AccountPilot pilot;

  /// Opaque decimal authority revision, never rounded by a browser.
  final String revision;

  /// A blocked target can still have permission to erase.
  final bool blocked;

  /// Skills rule for fresh requests.
  final SkillsPolicy policy;

  /// What the server has saved.
  final ServerPermission permission;

  /// Source transition or current control.
  final ReadingPhase phase;

  /// Assignment generation for proof checks and unlink.
  final String generation;

  /// This server can admit a read or a new Take.
  final bool canRead;

  /// Whether EVE rejected an otherwise current grant. Older servers omit it.
  final bool? needsRenewal;

  /// This server can ask EVE for fresh Skills approval.
  final bool canAllow;

  /// Remove erases server authority only.
  final bool canRemove;

  /// Compared again on removal. An older response has no consequence fields.
  final ({String rank, String remaining, String? name})? consequence;

  /// The revision to present when acting on this choice.
  PermissionTarget get target =>
      (characterId: pilot.characterId, revision: revision);

  static final _decimal = RegExp(r'^(0|[1-9][0-9]{0,18})$');
  static bool _valid(String value) =>
      _decimal.hasMatch(value) &&
      (value.length < 19 || value.compareTo('9223372036854775807') <= 0);

  /// Rejects inconsistent grants rather than enabling a different action.
  static CharacterInfo? parse(Object? body, String expected) {
    if (body case {
      'characterId': final String id,
      'characterName': final String name,
      'revision': final String revision,
      'blocked': final bool blocked,
      'policy': final String rule,
      'permission': final String stored,
      'phase': final String reader,
      'generation': final String generation,
      'canRead': final bool read,
      'canMove': final bool move,
      'canAllow': final bool allow,
      'canRemove': final bool remove,
    }) {
      final rejected = body['needsRenewal'];
      if (body.containsKey('needsRenewal') && rejected is! bool) return null;
      final mode = SkillsPolicy.values.asNameMap()[rule];
      final permission = ServerPermission.values.asNameMap()[stored];
      final phase = ReadingPhase.values.asNameMap()[reader];
      if (id != expected ||
          !_valid(id) ||
          id == '0' ||
          name.isEmpty ||
          name.length > 200 ||
          !_valid(revision) ||
          !_valid(generation) ||
          mode == null ||
          phase == null ||
          permission == null ||
          move != read ||
          rejected == true &&
              (!allow ||
                  permission != ServerPermission.renew ||
                  phase != ReadingPhase.serverHeld) ||
          (phase == ReadingPhase.unassigned) != (generation == '0') ||
          phase == ReadingPhase.deviceReserved &&
              permission != ServerPermission.none ||
          remove != (permission != ServerPermission.none) ||
          read &&
              (!allow ||
                  permission != ServerPermission.saved ||
                  phase != ReadingPhase.serverHeld) ||
          allow &&
              (blocked ||
                  mode == SkillsPolicy.disabled ||
                  mode == SkillsPolicy.unavailable ||
                  phase == ReadingPhase.deviceReserved ||
                  phase == ReadingPhase.toDevice)) {
        return null;
      }
      final consequence = switch (body) {
        {
          'rank': final String rank,
          'remainingRank': final String remaining,
          'remainingName': final String name,
        }
            when rank == 'member' &&
                remaining == 'guest' &&
                name.isNotEmpty &&
                name.length <= 200 =>
          (rank: rank, remaining: remaining, name: name),
        {'rank': final String rank, 'remainingRank': final String remaining}
            when !body.containsKey('remainingName') &&
                switch ((rank, remaining)) {
                  ('none', 'none') ||
                  ('guest', 'none' || 'guest') ||
                  ('member', 'member' || 'none') => true,
                  _ => false,
                } =>
          (rank: rank, remaining: remaining, name: null),
        _ => null,
      };
      return CharacterInfo._(
        AccountPilot(characterId: id, name: name),
        revision,
        blocked,
        mode,
        permission,
        phase,
        generation,
        read,
        allow,
        remove,
        consequence,
        rejected as bool?,
      );
    }
    return null;
  }
}
