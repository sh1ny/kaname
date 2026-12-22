import 'package:kaname_server/src/privacy/public_sql.dart';
import 'package:test/test.dart';

void main() {
  final refused = throwsA(isA<ArgumentError>());

  group('PublicSql.table', () {
    test('quotes a public or org table', () {
      expect('${PublicSql.table('sde_type')}', '"sde_type"');
      expect('${PublicSql.table('sde_import')}', '"sde_import"');
      expect('${PublicSql.table('access_group')}', '"access_group"');
    });

    test('refuses a personal table, an unknown name or injected text', () {
      for (final name in [
        'esi_session',
        'esi_call_log_entry',
        'character_affiliation',
        'esi_token_vault',
        'no_such_table',
        'sde_type" ; DROP TABLE "sde_type',
      ]) {
        expect(() => PublicSql.table(name), refused, reason: name);
      }
    });
  });

  group('PublicSql.columns', () {
    test('quotes catalogued columns in order', () {
      expect(
        '${PublicSql.columns('sde_type', ['sdeId', 'name', 'raw'])}',
        '"sdeId", "name", "raw"',
      );
    });

    test('refuses an unknown, internal or personal column', () {
      expect(() => PublicSql.columns('sde_type', ['nope']), refused);
      expect(
        () => PublicSql.columns('access_group', ['label', 'creationDigest']),
        refused,
      );
      expect(() => PublicSql.columns('esi_session', ['digest']), refused);
      expect(() => PublicSql.columns('sde_type', const []), refused);
    });
  });

  group('PublicSql.predicate', () {
    test('compares a checked column with a typed placeholder', () {
      expect(
        '${PublicSql.predicate('sde_import', 'build', '=', 1, cast: 'bigint')}',
        r'"build" = $1::bigint',
      );
      expect(
        '${PublicSql.predicate('sde_import', 'id', '<>', 3)}',
        r'"id" <> $3',
      );
    });

    test('refuses an unknown operator, cast, position or column', () {
      expect(
        () => PublicSql.predicate('sde_import', 'build', 'LIKE', 1),
        refused,
      );
      expect(
        () =>
            PublicSql.predicate('sde_import', 'build', '=', 1, cast: 'int; x'),
        refused,
      );
      expect(() => PublicSql.predicate('sde_import', 'build', '=', 0), refused);
      expect(() => PublicSql.predicate('esi_session', 'id', '=', 1), refused);
    });
  });

  group('placeholders and tuples', () {
    test('number typed placeholders from the first position', () {
      expect(
        '${PublicSql.placeholders(['bigint', 'text'])}',
        r'$1::bigint, $2::text',
      );
      expect('${PublicSql.placeholders(['jsonb'], first: 4)}', r'$4::jsonb');
    });

    test('number one tuple per row for a bulk insert', () {
      expect(
        '${PublicSql.tuples(2, ['bigint', 'timestamp without time zone'])}',
        r'($1::bigint, $2::timestamp without time zone), '
            r'($3::bigint, $4::timestamp without time zone)',
      );
    });

    test('refuse an unknown cast or an empty shape', () {
      expect(() => PublicSql.placeholders(['bigint); --']), refused);
      expect(() => PublicSql.placeholders(const []), refused);
      expect(() => PublicSql.tuples(0, ['bigint']), refused);
      expect(() => PublicSql.tuples(1, const []), refused);
    });
  });

  test('join combines built parts with a fixed separator', () {
    final where = PublicSql.join([
      PublicSql.predicate('sde_import', 'build', '=', 1, cast: 'bigint'),
      PublicSql.predicate('sde_import', 'outcome', '=', 2, cast: 'text'),
    ], ' AND ');
    expect('$where', r'"build" = $1::bigint AND "outcome" = $2::text');
    expect(
      () => PublicSql.join([PublicSql.table('sde_type')], '; DROP '),
      refused,
    );
  });

  test('a bulk insert and a typed-table read build from checked parts', () {
    final insert =
        'INSERT INTO ${PublicSql.table('sde_type')} '
        '(${PublicSql.columns('sde_type', ['build', 'sdeId', 'raw'])}) '
        'VALUES ${PublicSql.tuples(2, ['bigint', 'bigint', 'jsonb'])}';
    expect(
      insert,
      r'INSERT INTO "sde_type" ("build", "sdeId", "raw") VALUES '
      r'($1::bigint, $2::bigint, $3::jsonb), ($4::bigint, $5::bigint, $6::jsonb)',
    );
    final read =
        'SELECT ${PublicSql.columns('sde_group', ['sdeId', 'name'])} '
        'FROM ${PublicSql.table('sde_group')} '
        'WHERE ${PublicSql.predicate('sde_group', 'build', '=', 1, cast: 'bigint')}';
    expect(
      read,
      r'SELECT "sdeId", "name" FROM "sde_group" WHERE "build" = $1::bigint',
    );
  });

  group('assignments', () {
    test('numbers a typed assignment per column', () {
      expect(
        '${PublicSql.assignments('sde_import', ['build', 'outcome'], ['bigint', 'text'])}',
        '"build" = \$1::bigint, "outcome" = \$2::text',
      );
    });

    test('refuses a personal table, a missing cast or an unknown column', () {
      expect(
        () => PublicSql.assignments('esi_identity', ['id'], ['bigint']),
        refused,
      );
      expect(
        () => PublicSql.assignments(
          'sde_import',
          ['build', 'outcome'],
          ['bigint'],
        ),
        refused,
      );
      expect(
        () => PublicSql.assignments('sde_import', ['nope'], ['bigint']),
        refused,
      );
    });
  });

  group('sqlIdentifier', () {
    test('quotes a public table or a readable column', () {
      expect(sqlIdentifier('sde_check'), '"sde_check"');
      expect(sqlIdentifier('checkedAt'), '"checkedAt"');
    });

    test('refuses a personal table, an unknown name or injected text', () {
      for (final name in ['esi_identity', 'nope', 'at"; DROP TABLE x; --']) {
        expect(() => sqlIdentifier(name), refused, reason: name);
      }
    });
  });
}
