/// Matching the search field's text against pages and commands (design D7).
library;

/// Something the palette can list: its [name], the name of its [area] if it
/// has one, other words it answers to ([synonyms]) and the [value] it
/// stands for.
final class PaletteCandidate<T> {
  /// Creates a candidate.
  const PaletteCandidate({
    required this.name,
    required this.value,
    this.area,
    this.synonyms = const [],
  });

  /// The candidate's own name, as listed.
  final String name;

  /// The name of the area it belongs to, if any.
  final String? area;

  /// Other words that find it.
  final List<String> synonyms;

  /// What it stands for.
  final T value;
}

/// The words of [text], lower case: runs of letters and digits.
List<String> paletteWords(String text) => [
  for (final match in _word.allMatches(text.toLowerCase())) match[0]!,
];

final _word = RegExp(r'[\p{L}\p{N}]+', unicode: true);

/// The candidates that match [query], best first (spec "Pages and commands
/// match by words in any order").
///
/// A candidate matches when every word of the query starts a word of its
/// name, its area's name or one of its synonyms, without regard to case. A
/// blank query matches nothing. Matches are ordered by the position, in
/// their own name, of the earliest word a query word starts; a match only
/// through its area or a synonym comes after every match through its name.
/// Ties are broken alphabetically by name, then by the given order.
List<T> matchPalette<T>(
  String query,
  Iterable<PaletteCandidate<T>> candidates,
) {
  final wanted = paletteWords(query);
  if (wanted.isEmpty) return const [];
  final ranked = <({int rank, String name, int order, T value})>[];
  for (final (order, candidate) in candidates.indexed) {
    final name = paletteWords(candidate.name);
    final others = [
      if (candidate.area case final area?) ...paletteWords(area),
      for (final synonym in candidate.synonyms) ...paletteWords(synonym),
    ];
    bool starts(String word, String part) => word.startsWith(part);
    final matches = wanted.every(
      (part) =>
          name.any((word) => starts(word, part)) ||
          others.any((word) => starts(word, part)),
    );
    if (!matches) continue;
    final position = name.indexWhere(
      (word) => wanted.any((part) => starts(word, part)),
    );
    ranked.add((
      // Name matches by position; area- or synonym-only ones after all.
      rank: position < 0 ? _afterNames : position,
      name: candidate.name.toLowerCase(),
      order: order,
      value: candidate.value,
    ));
  }
  ranked.sort(
    (a, b) => switch (a.rank.compareTo(b.rank)) {
      0 => switch (a.name.compareTo(b.name)) {
        0 => a.order.compareTo(b.order),
        final byName => byName,
      },
      final byRank => byRank,
    },
  );
  return [for (final entry in ranked) entry.value];
}

/// Puts every match that is not through its name after those that are.
const int _afterNames = 1 << 20;
