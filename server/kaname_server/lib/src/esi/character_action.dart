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

  /// Accepts only the fields of the requested operation, exactly once.
  static CharacterAction? parse(String action, String raw, Object? body) {
    if (body is! Map<String, Object?> ||
        _token.allMatches(raw).where((m) => m[0] == ':').length !=
            body.length) {
      return null;
    }
    final id = number(body['characterId']);
    if (id == null || id == 0) return null;
    final revision = number(body['revision']);
    return switch (action) {
      'character-access' when body.length == 1 => CharacterDetails(id),
      'character-skills' when body.length == 2 && revision != null =>
        ReadSkills(id, revision),
      'character-allow'
          when revision != null &&
              body['permission'] == 'skills' &&
              body['proofDigest'] is String &&
              (body['native'] == true && body.length == 5 ||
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
