/// Checked SQL parts for statements over public and org tables (ADR 0027,
/// design D2 rule 3).
library;

import 'catalogue.dart';
import 'fragments.dart';

/// The org and public tables by SQL name.
final Map<String, SharedTable> _shared = {
  for (final table in SharedTable.values) table.sqlName: table,
};

/// The casts a placeholder may carry.
const _casts = {
  'bigint',
  'bigint[]',
  'integer',
  'text',
  'text[]',
  'boolean',
  'double precision',
  'timestamp',
  'timestamp without time zone',
  'jsonb',
  'bytea',
};

/// The comparisons a predicate may use.
const _operators = {'=', '<>', '<', '<=', '>', '>='};

/// The separators [PublicSql.join] accepts.
const _separators = {', ', ' AND ', ' OR '};

/// A piece of SQL built only from catalogued public and org tables, their
/// non-internal columns, typed placeholders and fixed operators.
///
/// Static-data statement builders interpolate these in place of raw names,
/// so the bypass check can accept the interpolation. Every factory throws an
/// [ArgumentError] on a personal table, an uncatalogued name, an internal
/// column, an unknown cast or operator, or an empty shape; the statement then
/// never runs.
final class PublicSql {
  const PublicSql._(this._sql);

  /// The quoted name of [table], a catalogued public or org table.
  factory PublicSql.table(String table) {
    _table(table);
    return PublicSql._('"$table"');
  }

  /// The quoted, comma-separated [columns] of [table], in order.
  factory PublicSql.columns(String table, Iterable<String> columns) {
    final known = _table(table);
    final names = [for (final column in columns) _column(table, known, column)];
    if (names.isEmpty) throw ArgumentError.value(columns, 'columns', 'empty');
    return PublicSql._(names.join(', '));
  }

  /// A comparison of [column] of [table] with positional placeholder
  /// [parameter], optionally cast to [cast]: `"build" = $1::bigint`.
  factory PublicSql.predicate(
    String table,
    String column,
    String operator,
    int parameter, {
    String? cast,
  }) {
    final name = _column(table, _table(table), column);
    if (!_operators.contains(operator)) {
      throw ArgumentError.value(operator, 'operator', 'not a comparison');
    }
    return PublicSql._('$name $operator ${_placeholder(parameter, cast)}');
  }

  /// Comma-separated placeholders numbered from [first], one per cast:
  /// `$1::bigint, $2::text`.
  factory PublicSql.placeholders(Iterable<String> casts, {int first = 1}) {
    final types = casts.toList();
    if (types.isEmpty) throw ArgumentError.value(casts, 'casts', 'empty');
    return PublicSql._(_numbered(types, first));
  }

  /// [rows] parenthesised tuples of placeholders, numbered from [first], for
  /// a multi-row insert: `($1::bigint, $2::text), ($3::bigint, $4::text)`.
  factory PublicSql.tuples(int rows, Iterable<String> casts, {int first = 1}) {
    final types = casts.toList();
    if (types.isEmpty) throw ArgumentError.value(casts, 'casts', 'empty');
    if (rows < 1) throw ArgumentError.value(rows, 'rows', 'no rows');
    return PublicSql._(
      [
        for (var row = 0; row < rows; row++)
          '(${_numbered(types, first + row * types.length)})',
      ].join(', '),
    );
  }

  /// Joins [parts] with [separator], which is `, `, ` AND ` or ` OR `.
  /// `"column" = $n::type` for each of [columns], numbered from [first].
  ///
  /// Each of [columns] must be a readable column of [table], and [casts] holds
  /// one known type per column.
  factory PublicSql.assignments(
    String table,
    Iterable<String> columns,
    Iterable<String> casts, {
    int first = 1,
  }) {
    final known = _table(table);
    final names = [for (final column in columns) _column(table, known, column)];
    final types = casts.toList();
    if (names.isEmpty || names.length != types.length) {
      throw ArgumentError.value(columns, 'columns', 'not one cast per column');
    }
    return PublicSql._(
      [
        for (final (index, name) in names.indexed)
          '$name = ${_placeholder(first + index, types[index])}',
      ].join(', '),
    );
  }

  factory PublicSql.join(Iterable<PublicSql> parts, String separator) {
    if (!_separators.contains(separator)) {
      throw ArgumentError.value(separator, 'separator', 'not a separator');
    }
    final pieces = [for (final part in parts) part._sql];
    if (pieces.isEmpty) throw ArgumentError.value(parts, 'parts', 'empty');
    return PublicSql._(pieces.join(separator));
  }

  final String _sql;

  @override
  String toString() => _sql;

  static Map<String, ColumnClass> _table(String table) =>
      switch (_shared[table]) {
        final shared? => sharedTables[shared]!,
        null => throw ArgumentError.value(
          table,
          'table',
          'not a catalogued public or org table',
        ),
      };

  static String _column(
    String table,
    Map<String, ColumnClass> known,
    String column,
  ) => switch (known[column]) {
    OrgColumn() => '"$column"',
    InternalColumn() || PersonalColumn() || null => throw ArgumentError.value(
      column,
      'column',
      'not a readable column of $table',
    ),
  };

  static String _placeholder(int position, String? cast) {
    if (position < 1) {
      throw ArgumentError.value(position, 'parameter', 'positions start at 1');
    }
    if (cast == null) return '\$$position';
    if (!_casts.contains(cast)) {
      throw ArgumentError.value(cast, 'cast', 'not a known type');
    }
    return '\$$position::$cast';
  }

  static String _numbered(List<String> casts, int first) => [
    for (final (index, cast) in casts.indexed)
      _placeholder(first + index, cast),
  ].join(', ');
}

/// Quotes [name] as an SQL identifier after checking it against the catalogue
/// (design D2 rule 3).
///
/// [name] must be the name of a public or org table, or a readable column of
/// one. Anything else, including a personal table or an internal column,
/// throws an [ArgumentError], so a name chosen at run time can never reach a
/// statement unchecked.
String sqlIdentifier(String name) {
  if (_shared.containsKey(name)) return '"$name"';
  for (final columns in sharedTables.values) {
    if (columns[name] case OrgColumn()) return '"$name"';
  }
  throw ArgumentError.value(
    name,
    'name',
    'not a catalogued public or org table or column',
  );
}
