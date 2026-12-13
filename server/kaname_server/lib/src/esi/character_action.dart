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
