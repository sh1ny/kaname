import 'package:kaname_esi/kaname_esi.dart' show EsiRefusalReason;

/// What the viewer reply says the account may do, for presentation only: every
/// call is authorized on its own (design D7).
enum AccountStanding {
  /// A member, or an account with a capability.
  member,

  /// Signed in with no member standing.
  guest,

  /// Member state none and no capability.
  noAccess,
}

/// The selected desktop pilot's saved solo skills permission.
enum DesktopSkills {
  /// No current opt-in to read skills on this computer.
  notAllowed,

  /// The app has an opted-in grant that EVE has not rejected.
  authorized,

  /// EVE rejected the grant. The pilot can authorize again or disable it.
  reauthorize,
}

/// A viewer from a verified Kaname or native authorization. No CCP secret.
final class AccountPilot {
  /// Public projection used by app state.
  const AccountPilot({
    required this.characterId,
    required this.name,
    this.memberId,
    this.holder,
    this.desktopSkills = DesktopSkills.notAllowed,
    this.standing = AccountStanding.member,
    this.orderedAccount = false,
  });

  /// String representation preserves the full ID on web.
  final String characterId;

  /// Name returned by the verified identity provider.
  final String name;

  /// Kaname member ID for connected sessions only.
  final String? memberId;

  /// Fixed server or native holder state; never an upstream diagnostic.
  final String? holder;

  /// The local solo permission, independent of the stored holder phase.
  final DesktopSkills desktopSkills;

  /// What the account may use, as the server reported it.
  final AccountStanding standing;

  /// Set only by a checked viewer reply, never inferred from a failed call.
  final bool orderedAccount;

  /// Decodes a trusted app RPC response; invalid values have no authority.
  ///
  /// A present `standing` that is not one of the three values makes the reply
  /// malformed. A missing one reads as `member` unless [strictStanding]: a
  /// web tab's server ships with the app, so there it is malformed (D7).
  static AccountPilot? parse(Object? response, {bool strictStanding = false}) {
    if (response case {
      'characterId': final String id,
      'characterName': final String name,
      'memberId': final String member,
    }) {
      final result = response as Map<String, Object?>;
      final raw = result['standing'];
      final standing = switch (raw) {
        null when !strictStanding => AccountStanding.member,
        'member' => AccountStanding.member,
        'guest' => AccountStanding.guest,
        'noAccess' => AccountStanding.noAccess,
        _ => null,
      };
      final version = result['accountVersion'];
      if (standing == null ||
          result.containsKey('accountVersion') &&
              (version is! int || version != 1)) {
        return null;
      }
      return AccountPilot(
        standing: standing,
        orderedAccount: version == 1,
        characterId: id,
        name: name,
        memberId: member,
        holder: result['holder'] is String ? result['holder'] as String : null,
      );
    }
    return null;
  }
}

/// The two values shown by the skills read in Settings.
typedef SkillStats = ({int count, int totalSp});

/// A scheduler refusal with a known retry time when one was supplied.
typedef SkillsRefusal = ({EsiRefusalReason reason, DateTime? retryAt});

/// The result of one connected or solo skills request.
typedef SkillsRead = (AccountNotice, SkillStats?, SkillsRefusal?);

/// A stable failure or next step, suitable for app state and localization.
enum AccountNotice {
  /// A definitive grant rejection requires fresh scoped authorization.
  reauthorize,

  /// Kaname's own work limit prevented the skills request.
  busy,

  /// Completed or nothing pending.
  none,

  /// Work was refused or did not complete. No raw error reaches the app.
  unavailable,

  /// The user cancelled before activation.
  cancelled,

  /// The existing holder has not yet confirmed exclusion.
  pending,

  /// This installation cannot take or reclaim the current holder.
  blocked,

  /// The viewer needs a valid bearer again.
  signedOut,

  /// The source confirmed that a recovered take never went through, and the
  /// desktop committed its rollback. A new Take can start under the existing
  /// holder rules.
  takeNotAccepted,

  /// A retried take is still pending at the source. Another retry may not
  /// settle it; the journal and original proof stay.
  takeUnconfirmed,

  /// Fresh CCP proof added the character to the existing account.
  memberLinked,

  /// The designated main must be replaced before that character can unlink.
  memberMainRequired,

  /// This membership change was not accepted.
  memberRefused,
}

/// The server's answer to a desktop take request.
sealed class DeviceTakeResult {
  const DeviceTakeResult();
}

/// A confirmed source park, with no CCP credential.
final class DeviceReservation extends DeviceTakeResult {
  /// Identifies the reserved assignment and its owner.
  const DeviceReservation({
    required this.generation,
    required this.ownerFingerprint,
  });

  /// The assignment generation the original device must return.
  final String generation;

  /// The digest of the character ID and verified owner claim.
  final String ownerFingerprint;
}

/// The server refused this request without reserving a holder for it.
final class DeviceTakeRefused extends DeviceTakeResult {
  /// Creates a confirmed refusal.
  const DeviceTakeRefused();
}

/// The exact fenced intent never committed and can no longer commit.
final class DeviceTakeNotAccepted extends DeviceTakeResult {
  /// Creates a terminal outcome for the matching epoch and proof.
  const DeviceTakeNotAccepted();
}

/// The source's exact pending reply to a fenced take intent.
///
/// Like [DeviceTakeIncomplete] it proves nothing about the intent's outcome.
final class DeviceTakePending extends DeviceTakeResult {
  /// Creates the result of a well-formed pending reply.
  const DeviceTakePending();
}

/// The reply proves neither a reservation nor a definitive refusal.
final class DeviceTakeIncomplete extends DeviceTakeResult {
  /// Wraps the fixed notice for the incomplete request.
  const DeviceTakeIncomplete(this.notice);

  /// The notice to show without discarding the pending intent.
  final AccountNotice notice;
}

/// The source's answer before the desktop creates a new take journal.
sealed class DeviceTakePreparation {
  const DeviceTakePreparation();
}

/// The epoch to attach to the new proof before sending it.
final class DeviceTakeEpoch extends DeviceTakePreparation {
  /// Creates preparation for a canonical positive source epoch.
  const DeviceTakeEpoch(this.epoch);

  /// The epoch used for both start and reconciliation.
  final int epoch;
}

/// The source does not implement the fenced take route.
final class DeviceTakeLegacy extends DeviceTakePreparation {
  /// The legacy route is available for unbound proofs only.
  const DeviceTakeLegacy();
}

/// The caller cannot prepare a new take now.
final class DeviceTakeUnprepared extends DeviceTakePreparation {
  /// Keeps the fixed notice without creating a journal.
  const DeviceTakeUnprepared(this.notice);

  /// The notice to report to the user.
  final AccountNotice notice;
}

/// Active connected session for confirming a saved Take.
///
/// `isCurrent` stops accepting the session when it is lost or replaced.
typedef SavedTakeSource = ({HolderRemote remote, bool Function() isCurrent});

/// The parts of a connected session needed by the original desktop device.
abstract interface class HolderRemote {
  /// Canonical origin of the authenticated server.
  String get origin;

  /// Target from a linked roster entry, or the actor for legacy recovery.
  AccountPilot get pilot;

  /// Requests or resumes parking on the server.
  ///
  /// A refusal applies only to this request. A retry can be refused after an
  /// earlier request committed, so it must not discard the existing journal.
  Future<DeviceTakeResult> take(String proof);

  /// Reads the source epoch before the new intent is committed locally.
  Future<DeviceTakePreparation> prepareTake();

  /// Starts or reconciles a journal that already has an epoch and proof.
  ///
  /// A pre-upgrade journal has no saved prior state. An epoch-bound proof
  /// must never reach the legacy [take] route, even after a server downgrade.
  Future<DeviceTakeResult> takeIntent(
    String proof,
    int sourceEpoch, {
    required bool reconcile,
  });

  /// Confirms the exact saved Take without changing the assignment.
  Future<AccountNotice> confirmTake(
    String proof,
    String generation,
    String ownerFingerprint,
  );

  /// Returns a parked reservation to the server.
  Future<AccountNotice> release(String proof, String generation);

  /// Joins a server that had no holder assignment for this character.
  Future<AccountNotice> join(String proof, String ownerFingerprint);
}

/// A selected target can check eligibility before parking its solo source.
/// Legacy actor-only recovery predates this protocol.
abstract interface class CheckedJoinRemote implements HolderRemote {
  /// Confirm the owner and never-assigned state without claiming the target.
  Future<AccountNotice> checkJoin(String ownerFingerprint);

  /// Whether this credential and character still own the confirmation.
  bool get isCurrent;
}

/// Local evidence after attempting to save the desktop's public client ID.
enum DesktopRegistrationResult {
  /// The requested ID was committed and read back.
  saved,

  /// The input is not a valid native SSO client ID.
  invalid,

  /// A local character still depends on the existing registration.
  inUse,

  /// Storage did not confirm the requested ID.
  unconfirmed,
}

/// Credential-only surface available on the supported desktop platforms.
abstract interface class DesktopAccount {
  /// Stored public ID, not a client secret.
  String? get clientId;

  /// Whether this app can request a new server grant without a local overlap.
  bool permitsServerGrant(String characterId);

  /// Whether this device has a confirmed reservation for this server.
  /// A blocked credential may still have a reservation it can return.
  bool ownsReservationFor(String origin, String characterId);

  /// Whether this computer can offer Return for this server's signer.
  /// Includes interrupted moves, which still need proof before release.
  bool canReturnTo(String origin, String characterId);

  /// The pilot selected for local controls, not the connected signer.
  AccountPilot? get pilot;

  /// Sets the owner-provided native application ID when safe to do so.
  DesktopRegistrationResult configure(String clientId);

  /// Runs an unscoped native identity check.
  Future<AccountNotice> identify();

  /// Records local permission and performs a new, scoped PKCE authorization.
  /// A server-backed Take requires [source] before the native grant can start.
  Future<AccountNotice> authorizeSkills({SavedTakeSource? source});

  /// Revokes local scope without releasing a linked holder.
  Future<AccountNotice> disableSkills();

  /// Confirms park on the server before allowing a native grant.
  Future<AccountNotice> take(HolderRemote remote);

  /// Parks local credentials before returning or joining.
  Future<AccountNotice> returnTo(HolderRemote remote);

  /// Reads skills only with a current local holder and scope.
  Future<SkillsRead> skills();

  /// Cancels an open browser attempt.
  void cancel();

  /// Drains work and closes scheduler, OAuth client and credential store.
  Future<void> close();
}

/// Facts known only to the computer that saved a handover proof.
enum LocalPhase {
  /// No current journal for this character.
  absent,

  /// An independent local character, with no server assignment.
  standalone,

  /// A solo owner mismatch. The computer must not offer a join.
  standaloneBlocked,

  /// The proof was issued by a different server.
  otherOrigin,

  /// A saved proof exists but Take has no confirmed result yet.
  taking,

  /// This computer controls the character but needs fresh approval.
  reserved,

  /// This computer has an active matching grant.
  active,

  /// A local owner mismatch forbids activation but not removal or Return.
  blocked,

  /// Return was requested but parking is not proven.
  stopping,

  /// Local parking is proven but release has no confirmed result.
  stopped,

  /// The credential store or its proof could not be verified.
  inaccessible,
}

/// The decision observed by a local confirmation, without a proof or owner.
typedef LocalReading = ({
  LocalPhase phase,
  int? assignment,
  int revision,
  int? generation,
  bool canRemove,
  bool needsApproval,
});

/// How an independent permission and a pending join differ from a Return.
extension LocalReadingOrigin on LocalReading {
  /// Settings, not connected controls, owns this permission.
  bool get standalone =>
      phase == LocalPhase.standalone || phase == LocalPhase.standaloneBlocked;

  /// Server-side changes cannot affect this computer's separate permission.
  bool get independent => standalone || phase == LocalPhase.otherOrigin;

  /// A joining computer has never held an assignment from this server.
  bool get joining =>
      phase == LocalPhase.standalone ||
      assignment == null &&
          (phase == LocalPhase.stopping || phase == LocalPhase.stopped);
}

/// The Settings action operates on the selected pilot only.
extension SoloSelection on DesktopAccount {
  /// Whether Settings offers Disable solo skills for [character].
  bool canDisableSoloFor(String character) =>
      clientId != null &&
      switch (pilot) {
        AccountPilot(
          characterId: final id,
          desktopSkills: DesktopSkills.authorized || DesktopSkills.reauthorize,
        ) =>
          id == character,
        _ => false,
      };
}

/// Refusal detail stays in the initiating app until checked against membership.
typedef LocalApproval = ({
  AccountNotice notice,
  String? wrongCharacter,
  bool missingSkills,
});

/// Desktop-only operations on linked characters, independent of solo selection.
abstract interface class CharacterDesktop implements DesktopAccount {
  /// Checks the original computer's evidence before offering actions.
  Future<LocalReading> localReading(String origin, String character);

  /// Reopens only the currently pending local approval, never a new attempt.
  Future<bool> reopenLocal();

  /// Makes a single scoped request and rechecks the reservation before saving.
  Future<LocalApproval> allowLocal(SavedTakeSource source);

  /// Removes the observed local grant without returning control.
  Future<AccountNotice> removeLocal(
    String origin,
    String character,
    LocalReading expected,
  );

  /// Rechecks the original journal and excludes local changes until [send]
  /// settles. If [erase] is set, the credential must be gone before [send].
  Future<bool> withUnlink(
    String origin,
    String character,
    LocalReading expected, {
    required bool erase,
    required Future<void> Function() send,
  });

  /// Reads only this character's current local authorization.
  Future<SkillsRead> localSkills(String origin, String character);
}
