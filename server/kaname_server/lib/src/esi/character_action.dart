/// One authenticated operation on a selected character. IDs and revisions
/// travel as strings so web clients never round a database integer.
sealed class CharacterAction {
  const CharacterAction(this.character);

  /// Selector only. Membership comes from the live session.
  final int character;

  /// Parses a canonical, nonnegative PostgreSQL bigint.
  static int? number(Object? value) {
    if (value is! String || value.isEmpty || value.length > 19) return null;
    final parsed = int.tryParse(value, radix: 10);
    if (parsed == null || parsed < 0 || '$parsed' != value) return null;
    return parsed;
  }

  // All action bodies are flat. Count member separators outside strings so a
  // second spelling of the same key cannot disappear during JSON decoding.
  static final _token = RegExp(r'"(?:[^"\\]|\\.)*"|:');

  /// Rejects duplicate keys, including escaped spellings, in flat JSON.
  static bool uniqueFields(String raw, Map<String, Object?> body) =>
      _token.allMatches(raw).where((m) => m[0] == ':').length == body.length;

  /// Accepts only the fields of the requested operation, exactly once.
  static CharacterAction? parse(String action, String raw, Object? body) {
    if (body is! Map<String, Object?> || !uniqueFields(raw, body)) {
      return null;
    }
    final id = number(body['characterId']);
    if (id == null || id == 0) return null;
    final revision = number(body['revision']);
    return switch (action) {
      'character-access' when body.length == 1 => CharacterDetails(id),
      'character-move' => CharacterMove.decode(id, body, revision),
      'character-skills' when body.length == 2 && revision != null =>
        ReadSkills(id, revision),
      'character-allow'
          when revision != null &&
              body['permission'] == 'skills' &&
              body['proofDigest'] is String &&
              (body['native'] == true &&
                      body.length == (body['delivery'] == 'desktop' ? 8 : 7) ||
                  body['native'] == false &&
                      body.length == 6 &&
                      body['returnTo'] is String) =>
        AllowSkills(id, revision),
      'character-mismatch'
          when body.length == 3 &&
              body['attemptId'] is String &&
              body['proof'] is String =>
        ApprovalMismatch(
          id,
          body['attemptId']! as String,
          body['proof']! as String,
        ),
      'character-mismatch'
          when body.length == 2 &&
              (number(body['approvedCharacter']) ?? 0) > 0 =>
        LocalMismatch(id, number(body['approvedCharacter'])!),
      'character-remove'
          when body.length == 3 &&
              revision != null &&
              body['permission'] == 'skills' =>
        RemoveSkills(id, revision),
      _ => null,
    };
  }
}

/// Fetches only this character's current access, never a roster of grants.
final class CharacterDetails extends CharacterAction {
  /// Selects one character.
  const CharacterDetails(super.character);
}

/// Removes the observed Skills grant or consent without releasing control.
final class RemoveSkills extends CharacterAction {
  /// Binds confirmation to the authority the pilot saw.
  const RemoveSkills(super.character, this.revision);

  /// The revision returned by the detail read.
  final int revision;
}

/// Explicit one-attempt Skills consent.
final class AllowSkills extends CharacterAction {
  /// Binds the request to the pilot's selection.
  const AllowSkills(super.character, this.revision);

  /// Revision observed before opening EVE.
  final int revision;
}

/// Lookup for a settled web refusal under the original cookie and proof.
final class ApprovalMismatch extends CharacterAction {
  /// Identifies the initiating attempt, never the identity EVE returned.
  const ApprovalMismatch(super.character, this.attempt, this.proof);

  /// Attempt selector.
  final String attempt;

  /// App-held proof.
  final String proof;
}

/// Lookup for a local loopback approval; limited to the caller's own roster.
final class LocalMismatch extends CharacterAction {
  /// Supplies only a selector, not EVE claims.
  const LocalMismatch(super.character, this.approved);

  /// The character verified on the original computer.
  final int approved;
}

/// Reads under the selected character's current authority, not the signer's.
final class ReadSkills extends CharacterAction {
  /// Pins the displayed permission to the request.
  const ReadSkills(super.character, this.revision);

  /// Authority observed by the requesting app.
  final int revision;
}

/// Operations on the original computer. Only a fresh start can take control;
/// reconciliation names a previously recorded source epoch.
sealed class CharacterMove extends CharacterAction {
  const CharacterMove(super.character);
  static final _proof = RegExp(r'^[A-Za-z0-9_-]{43}$');
  static final _fingerprint = RegExp(r'^[a-f0-9]{64}$');

  /// Distinguishes recovery proof from approval and rejects mixed shapes.
  static CharacterMove? decode(
    int id,
    Map<String, Object?> body,
    int? revision,
  ) {
    final action = body['action'];
    if (action == 'prepare' && revision != null && body.length == 3) {
      return PrepareMove(id, revision);
    }
    final owner = body['ownerFingerprint'];
    if (action == 'checkJoin' &&
        revision != null &&
        body.length == 4 &&
        owner is String &&
        _fingerprint.hasMatch(owner)) {
      return CheckJoinMove(id, revision, owner);
    }
    final proof = body['proof'];
    if (proof is! String || !_proof.hasMatch(proof)) return null;
    final generation = CharacterAction.number(body['generation']);
    final epoch = CharacterAction.number(body['sourceEpoch']);
    return switch (action) {
      'start'
          when epoch != null &&
              epoch > 0 &&
              revision != null &&
              body.length == 5 =>
        TakeMove(id, proof, epoch, revision),
      'reconcile' when epoch != null && epoch > 0 && body.length == 4 =>
        TakeMove(id, proof, epoch, null),
      'confirm'
          when generation != null &&
              generation > 0 &&
              revision != null &&
              owner is String &&
              _fingerprint.hasMatch(owner) &&
              body.length == 6 =>
        ConfirmMove(id, proof, generation, owner, revision),
      'release' when generation != null && generation > 0 && body.length == 4 =>
        ReleaseMove(id, proof, generation),
      'join'
          when owner is String &&
              _fingerprint.hasMatch(owner) &&
              body.length == 4 =>
        JoinMove(id, proof, owner),
      _ => null,
    };
  }
}

/// Snapshot the source before saving a durable proof.
final class PrepareMove extends CharacterMove {
  /// Requires the observed server authority.
  const PrepareMove(super.character, this.revision);

  /// Character authority at confirmation.
  final int revision;
}

/// Start or reconcile exactly one journaled Take.
final class TakeMove extends CharacterMove {
  /// A null revision permits reconciliation only.
  const TakeMove(super.character, this.proof, this.epoch, this.revision);

  /// Original computer proof.
  final String proof;

  /// Observed source epoch.
  final int epoch;

  /// The revision before starting; absent on reconciliation.
  final int? revision;
}

/// Final check before local activation or use.
final class ConfirmMove extends CharacterMove {
  /// Captures the reservation and the pre-approval revision.
  const ConfirmMove(
    super.character,
    this.proof,
    this.generation,
    this.owner,
    this.revision,
  );

  /// Original computer proof.
  final String proof;

  /// Reserved assignment generation.
  final int generation;

  /// Fingerprint of the signed character and owner.
  final String owner;

  /// Revision from immediately before approval.
  final int revision;
}

/// Return a completed reservation, even after ownership has changed.
final class ReleaseMove extends CharacterMove {
  /// Requires the proof held by the original computer.
  const ReleaseMove(super.character, this.proof, this.generation);

  /// Original proof after local parking.
  final String proof;

  /// Assignment generation, independent of permission changes.
  final int generation;
}

/// Check a solo source before writing a journal or retiring local access.
final class CheckJoinMove extends CharacterMove {
  /// Names the owner and authority seen at confirmation.
  const CheckJoinMove(super.character, this.revision, this.owner);

  /// Authority shown to this pilot.
  final int revision;

  /// Fingerprint of the local character and owner.
  final String owner;
}

/// Record the parking of a previously standalone character.
final class JoinMove extends CharacterMove {
  /// Identifies the parked source and verified owner.
  const JoinMove(super.character, this.proof, this.owner);

  /// Original computer proof.
  final String proof;

  /// Character and owner fingerprint.
  final String owner;
}
