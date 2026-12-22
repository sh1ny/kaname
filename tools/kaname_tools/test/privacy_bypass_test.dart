import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import 'support/privacy_bypass/check.dart';

/// The architecture test of ADR 0027, design D2: where data leaves the server,
/// every exit takes its value from a `Delivery` call and every read of a
/// personal table sits in the privacy module or one of its entry points.
///
/// Each rule has failing fixtures and production-shaped passing ones. Fixtures
/// are source strings checked against the real catalogue's facts; the one
/// test that reads the real tree is `the server tree has no finding`.

final _server = p.normalize(p.absolute('../../server/kaname_server'));
final _esiCatalogue = p.normalize(
  p.absolute('../../packages/kaname_esi/lib/src/generated/catalogue.dart'),
);

late final ({
  Tree tree,
  Facts facts,
  Map<String, String> yaml,
  String catalogue,
  String fragments,
})
_real;

/// Checks [sources] (path to Dart source) with the real catalogue's facts.
List<Finding> _check(Map<String, String> sources) => checkTree(
  Tree([
    for (final MapEntry(:key, :value) in sources.entries)
      SourceFile(key, value),
  ]),
  _real.facts,
  catalogue: false,
);

/// Checks one fixture file.
List<Finding> _one(String source, {String path = 'lib/src/esi/fixture.dart'}) =>
    _check({path: source});

Set<int> _rules(List<Finding> findings) => {
  for (final finding in findings) finding.rule,
};

/// Replaces the first [from] after [anchor] in [source] with [to], and fails
/// when nothing changed.
String _edit(String source, String anchor, String from, String to) {
  final start = source.indexOf(anchor);
  expect(start, isNonNegative, reason: 'no $anchor');
  final at = source.indexOf(from, start);
  expect(at, isNonNegative, reason: 'no $from after $anchor');
  return source.replaceRange(at, at + from.length, to);
}

void main() {
  setUpAll(() {
    _real = loadServer(_server, File(_esiCatalogue).readAsStringSync());
  });

  group('rule 1: the catalogue', () {
    CatalogueModel model(String catalogue) =>
        CatalogueModel.parse(catalogue, _real.fragments);
    List<Finding> catalogued(String catalogue, [Map<String, String>? yaml]) =>
        catalogueRule(
          model(catalogue),
          ModelSchema.parse(yaml ?? _real.yaml),
          declaredTypes: _real.tree.typeNames,
        );

    test('every table column has exactly one class', () {
      expect(catalogued(_real.catalogue), isEmpty);
      final twice = _edit(
        _real.catalogue,
        'PersonalTable.esiSession:',
        "'client': _devices,",
        "'client': _devices, 'client': internal,",
      );
      expect(
        catalogued(twice).map((f) => f.detail),
        contains(contains('classed twice')),
      );
      final wrongClass = _edit(
        _real.catalogue,
        'PersonalTable.esiSession:',
        "'client': _devices,",
        "'client': org,",
      );
      expect(
        catalogued(wrongClass).map((f) => f.detail),
        contains('esi_session.client is classed org'),
      );
    });

    test('an unclassed column fails with table and column', () {
      final yaml = {..._real.yaml};
      final path = yaml.keys.firstWhere(
        (k) => k.endsWith('sso_session_row.spy.yaml'),
      );
      yaml[path] = yaml[path]!.replaceFirst(
        'digest: String, unique',
        'digest: String, unique\n  nickname: String?',
      );
      final findings = catalogued(_real.catalogue, yaml);
      expect(findings, hasLength(1));
      expect(
        findings.single.detail,
        'column esi_session.nickname has no class',
      );
      expect(findings.single.file, endsWith('sso_session_row.spy.yaml'));
      final newModel = {
        ..._real.yaml,
        'lib/src/esi/new_reply.spy.yaml':
            'class: NewReply\nfields:\n  a: int\n',
      };
      expect(catalogued(_real.catalogue, newModel).map((f) => f.detail), [
        'class NewReply has no catalogue entry',
      ]);
      final table = {
        ..._real.yaml,
        'lib/src/esi/new_row.spy.yaml':
            'class: NewRow\ntable: new_table\nfields:\n  a: int\n',
      };
      expect(catalogued(_real.catalogue, table).map((f) => f.detail), [
        'table new_table has no catalogue entry',
      ]);
    });

    test('a stale catalogue entry fails', () {
      final yaml = {..._real.yaml};
      final path = yaml.keys.firstWhere(
        (k) => k.endsWith('sso_session_row.spy.yaml'),
      );
      yaml[path] = yaml[path]!.replaceFirst(
        RegExp(r'  system: String\?\n'),
        '',
      );
      expect(catalogued(_real.catalogue, yaml).map((f) => f.detail), [
        'entry esi_session.system names no column',
      ]);
      final ghost = _edit(
        _real.catalogue,
        'const Map<String, ModelKind> protocolModels',
        "'AccessGroup': ModelKind.personal,",
        "'AccessGroup': ModelKind.personal, 'Ghost': ModelKind.public,",
      );
      expect(catalogued(ghost).map((f) => f.detail), [
        'catalogue model Ghost names no model',
      ]);
      final outcome = _edit(
        _real.catalogue,
        'const Set<String> serverOutcomes',
        "'SessionRevokeOutcome',",
        "'SessionRevokeOutcome', 'GhostOutcome',",
      );
      expect(catalogued(outcome).map((f) => f.detail), [
        'outcome GhostOutcome names no type',
      ]);
    });
  });

  group('rule 4: fragment filters', () {
    List<Finding> fragments(String source) =>
        fragmentRule(CatalogueModel.parse(_real.catalogue, source));

    test('the real fragments hold every condition', () {
      expect(fragments(_real.fragments), isEmpty);
    });

    // anchor, text to remove, text to leave instead.
    final removals = <(String, String, String)>[
      ('_memberAccount =', 't."id" = @scope_account::bigint', 'true'),
      ('_esiIdentity =', 't."accountId" = @scope_account::bigint', 'true'),
      ('_esiSession =', 't."accountId" = @scope_account::bigint', 'true'),
      ('_esiTokenVault =', 'o."accountId" = @scope_account::bigint', 'true'),
      ('_esiTokenVault =', 'o."characterId" = t."characterId"', 'true'),
      (
        '_esiHolderAssignment =',
        'o."accountId" = @scope_account::bigint',
        'true',
      ),
      ('_esiScopeOptIn =', 'o."id" = t."identityId"', 'true'),
      ('_esiScopeOptIn =', 'AND o."owner" = t."owner"', ''),
      ('_esiCallLogEntry =', 't."memberId" = @scope_account::bigint', 'true'),
      ('_esiCallLogEntry =', 'o."characterId" = t."characterId"', 'true'),
      ('_esiCallLogEntry =', 'AND NOT o."blocked"', ''),
      (
        '_esiCallLogEntry =',
        'AND o."ownershipGeneration" = t."ownershipGeneration"',
        '',
      ),
      ('_esiCallLogExclusion =', 't."id" = @scope_account::bigint', 'true'),
      (
        '_characterAffiliation =',
        'o."accountId" = @scope_account::bigint',
        'true',
      ),
      (
        '_accessGroupMember =',
        't."accountId" = @scope_account::bigint',
        'true',
      ),
      (
        '_accessGroupManager =',
        't."accountId" = @scope_account::bigint',
        'true',
      ),
      (
        '_accessGroupSession =',
        'o."accountId" = @scope_account::bigint',
        'true',
      ),
      (
        '_accessGroupSearchWindow =',
        't."accountId" = @scope_account::bigint',
        'true',
      ),
    ];

    test('each removed fragment condition fails', () {
      for (final (anchor, from, to) in removals) {
        final findings = fragments(_edit(_real.fragments, anchor, from, to));
        expect(findings, isNotEmpty, reason: '$anchor without `$from`');
        expect(findings.map((f) => f.rule).toSet(), {4});
      }
    });

    test('a fragment selecting an internal or unknown column fails', () {
      final reads = <(String, String, String)>[
        ('_esiSession =', 't."id", ', 't."id", t."digest", '),
        ('_esiIdentity =', 't."id", ', 't."id", t."linkDigest", '),
        ('_accessGroupSession =', 't."id", ', 't."id", t."secret", '),
        ('_esiTokenVault =', 't."id", ', 't."id", t."sealedCredential", '),
        ('_esiIdentity =', 't."id", ', 't."id", t."nickname", '),
      ];
      for (final (anchor, from, to) in reads) {
        final findings = fragments(_edit(_real.fragments, anchor, from, to));
        expect(findings, hasLength(1), reason: to);
        expect(
          findings.single.detail,
          matches('selects (internal|uncatalogued)'),
        );
      }
    });
    // Design D14: a key fragment may compare the holder's proof digest as
    // `proofMatches`, and project no secret column any other way.
    test('a key fragment projecting a secret column fails', () {
      const proof =
          'COALESCE(t."proofDigest" = @own_proof::text, false) AS "proofMatches"';
      final holder = <String>[
        't."proofDigest"',
        't."proofDigest" AS "proofMatches"',
        'COALESCE(t."proofDigest" = @own_account::text, false) '
            'AS "proofMatches"',
      ];
      for (final item in holder) {
        final findings = fragments(
          _edit(_real.fragments, '_ownEsiHolderAssignment =', proof, item),
        );
        expect(findings, isNotEmpty, reason: item);
        expect(findings.map((f) => f.rule).toSet(), {4}, reason: item);
      }
      // A key fragment of its own for the vault.
      final vault = <String>[
        't."sealedCredential"',
        'COALESCE(t."sealedCredential" = @own_proof::text, false) '
            'AS "proofMatches"',
      ];
      for (final item in vault) {
        final source = _edit(
          _edit(
            _real.fragments,
            'String ownFragment(',
            'PersonalTable.esiHolderAssignment => _ownEsiHolderAssignment,',
            'PersonalTable.esiHolderAssignment => _ownEsiHolderAssignment,\n'
                '  PersonalTable.esiTokenVault => _ownVault,',
          ),
          'const _ownEsiHolderAssignment',
          'const _ownEsiHolderAssignment',
          "const _ownVault = '''\n"
              '(SELECT t."id", $item\n'
              '  FROM esi_token_vault AS t\n'
              '  WHERE EXISTS (SELECT 1 FROM esi_identity AS o\n'
              '    WHERE o."characterId" = t."characterId"\n'
              "      AND o.\"accountId\" = @own_account::bigint))''';\n\n"
              'const _ownEsiHolderAssignment',
        );
        expect(fragments(source).map((f) => f.detail), [
          'esiTokenVault selects ${item.startsWith('t.') ? 'internal sealedCredential' : '`$item`'}',
        ], reason: item);
      }
    });
  });

  group('rules 2 and 3: personal tables and SQL the check cannot read', () {
    test('unscoped personal SQL fails with file, line and table', () {
      final findings = _one(r'''
Future<void> bypass(Session session) async {
  await session.db.unsafeQuery('SELECT * FROM esi_' 'identity');
  await session.db.unsafeSimpleExecute(
    'INSERT INTO shadow SELECT * FROM esi_identity',
  );
  await session.db.unsafeExecute(_sql);
  await session.db.unsafeSimpleQuery(
    flag ? 'SELECT 1 FROM esi_session' : 'SELECT 1',
  );
  final local = 'SELECT 1 FROM character_affiliation';
  await session.db.unsafeQuery(local);
  await session.db.unsafeQuery('SELECT 1 FROM ${PersonalTable.esiSession.sqlName}');
  await session.db.unsafeQuery('SELECT 1 FROM ESI_Session');
}
const _sql = 'SELECT * FROM access_group_member';
''', path: 'lib/src/esi/unscoped.dart');
      expect(findings.map((f) => f.toString()), [
        'lib/src/esi/unscoped.dart:2 rule 2: unsafeQuery names personal table esi_identity',
        'lib/src/esi/unscoped.dart:3 rule 2: unsafeSimpleExecute names personal table esi_identity',
        'lib/src/esi/unscoped.dart:6 rule 2: unsafeExecute names personal table access_group_member',
        'lib/src/esi/unscoped.dart:7 rule 2: unsafeSimpleQuery names personal table esi_session',
        'lib/src/esi/unscoped.dart:11 rule 2: unsafeQuery names personal table character_affiliation',
        'lib/src/esi/unscoped.dart:12 rule 2: unsafeQuery names personal table esiSession',
        'lib/src/esi/unscoped.dart:13 rule 2: unsafeQuery names personal table esi_session',
      ]);
    });

    test('a database handle with any name is a database call', () {
      final findings = _one(r'''
Future<void> bypass(Pool pool, Connection link, String text) async {
  await pool.execute(_statement);
  await link.execute(text);
}
const _statement = 'SELECT * FROM esi_identity';
''', path: 'lib/src/esi/pooled.dart');
      expect(findings.map((f) => '${f.rule}:${f.line}'), ['2:2', '3:3']);
    });

    test('a same-named refresh or mutate elsewhere is no entry point', () {
      final findings = _one(r'''
Future<void> reads(Session session, Cache cache, Store store) async {
  await cache.refresh(session, 'r', (open) async {
    await session.db.unsafeQuery('SELECT * FROM esi_identity');
  });
  await store.mutate('m', 1, (open) async {
    await session.db.unsafeQuery('SELECT * FROM esi_session');
  });
  final read = PrivacyScopes.refreshOf(1);
  await read.refresh(session, 'v', (open) async {
    await open.session.db.unsafeQuery('SELECT * FROM esi_token_vault');
  });
}
''', path: 'lib/src/esi/service.dart');
      expect(findings.where((f) => f.rule == 2).map((f) => f.detail), [
        'unsafeQuery names personal table esi_identity',
        'unsafeQuery names personal table esi_session',
      ]);
    });

    test('a same-named constant elsewhere hides no personal read', () {
      // Each private `_sql` belongs to its own library, and each `sql` field
      // to its own class: neither may stand in for the other.
      final findings = _check({
        'lib/src/esi/reads.dart': r'''
Future<void> bypass(Session session) async {
  await session.db.unsafeQuery(_sql);
  await session.db.unsafeQuery(Reads.sql);
}
const _sql = 'SELECT * FROM esi_identity';
class Reads {
  static const sql = 'SELECT * FROM esi_session';
  static Future<void> run(Session session) => session.db.unsafeQuery(sql);
}
class Other {
  static const sql = 'SELECT 1';
}
''',
        'lib/src/esi/zz_other.dart': r'''
const _sql = 'SELECT 1';
''',
      });
      expect(findings.map((f) => f.toString()), [
        'lib/src/esi/reads.dart:2 rule 2: unsafeQuery names personal table esi_identity',
        'lib/src/esi/reads.dart:3 rule 2: unsafeQuery names personal table esi_session',
        'lib/src/esi/reads.dart:8 rule 2: unsafeQuery names personal table esi_session',
      ]);
    });

    test('generated rows and tables of personal tables fail', () {
      final findings = _one('''
Future<void> bypass(Session session) async {
  await SsoIdentityRow.db.find(session);
  await session.db.find<SsoSessionRow>();
  final table = GroupSessionRowTable();
  await session.db.count<SsoIdentityRow>();
}
''');
      expect(findings.map((f) => f.detail), [
        'SsoIdentityRow reads personal table esi_identity',
        'SsoSessionRow reads personal table esi_session',
        'GroupSessionRowTable reads personal table access_group_session',
        'SsoIdentityRow reads personal table esi_identity',
      ]);
    });

    test('direct personal table in a scoped read fails', () {
      final findings = _one(r'''
Future<void> read(PrivacyScope scope, Session session, Transaction tx) async {
  await scope.query(
    session,
    'SELECT * FROM esi_call_log_entry WHERE "memberId" = 1',
    transaction: tx,
  );
}
''');
      expect(findings.map((f) => f.detail), [
        'query names personal table esi_call_log_entry',
      ]);
    });

    test('a scope is recognised by its type, whatever its name', () {
      final direct = _one(r'''
Future<void> read(PrivacyScope viewer, Session session, Transaction tx) async {
  final PrivacyScope other = viewer;
  await viewer.query(
    session,
    'SELECT * FROM esi_call_log_entry WHERE "memberId" = 1',
    transaction: tx,
  );
  await other.query(session, 'SELECT 1 FROM esi_session', transaction: tx);
}
''');
      expect(direct.map((f) => f.detail), [
        'query names personal table esi_call_log_entry',
        'query names personal table esi_session',
      ]);
      // A fragment through a differently named scope is a scoped read.
      expect(
        _one(r'''
Future<void> own(PrivacyScope viewer, Session session, Transaction tx) async {
  final sql = 'SELECT v."id" FROM ${viewer.table(PersonalTable.esiSession)} AS v';
  await viewer.query(session, sql, transaction: tx);
}
'''),
        isEmpty,
      );
    });

    test('a read through a fragment and the entry points pass', () {
      expect(
        _one(r'''
Future<void> own(PrivacyScope scope, Session session, Transaction tx) async {
  final sql = """
    SELECT v."id" FROM ${scope.table(PersonalTable.esiCallLogEntry)} AS v
    ORDER BY v."id" DESC LIMIT 100""";
  await scope.query(session, sql, parameters: {'after': 3}, transaction: tx);
}
Future<LiveViewer?> live(Opener open, String digest) async {
  final rows = await open.session.db.unsafeQuery(
    'SELECT "accountId", id FROM esi_session WHERE digest = @d',
    parameters: QueryParameters.named({'d': digest}),
    transaction: open.transaction,
  );
  return rows.isEmpty ? null : (account: 1, session: 2);
}
Future<void> swept(Session session, BackgroundWork work) =>
    Internal.run(work, 'prune', (open) async {
      await open.session.db.unsafeExecute(
        'DELETE FROM esi_session WHERE "expiresAt" < now()',
        transaction: open.transaction,
      );
      return commit(0);
    });
'''),
        isEmpty,
      );
    });

    test('numeric constants and extension constants resolve', () {
      expect(
        _one(r'''
const _lock = 42;
extension Paging on Store {
  static const _columns = 'id, name';
  static const _size = 50;
  Future<void> page(Session session, Transaction tx) async {
    await session.db.unsafeQuery(
      'SELECT $_columns FROM sde_type LIMIT ${_size + 1} /* $_lock */',
      transaction: tx,
    );
  }
}
'''),
        isEmpty,
      );
    });

    test('unreadable SQL fails', () {
      final findings = _one(r'''
Future<void> bypass(Session session, int id, String table, String sql) async {
  await session.db.unsafeQuery('SELECT * FROM sde_type WHERE id = ${id}');
  await session.db.unsafeQuery('SELECT * FROM $table');
  await session.db.unsafeQuery(sql);
  await session.db.unsafeQuery(_build(id));
  var changing = 'SELECT 1';
  await session.db.unsafeQuery(changing);
  await connection.execute(Sql.named('SELECT $table'));
}
''');
      expect(findings.map((f) => f.rule).toSet(), {3});
      expect(findings, hasLength(6));
      expect(findings.first.toString(), contains(':2 rule 3'));
    });

    test('public SQL builders and constants are readable', () {
      expect(
        _one(r'''
const _columns = '"sdeId", "name"';
Future<void> typed(Session session, Transaction tx) async {
  final table = PublicSql.table('sde_type');
  final names = PublicSql.columns('sde_type', ['sdeId', 'name']);
  final where = PublicSql.predicate('sde_type', 'build', '=', 1, cast: 'bigint');
  await session.db.unsafeQuery(
    'SELECT $names FROM $table WHERE $where',
    transaction: tx,
  );
  await session.db.unsafeQuery('SELECT $_columns FROM sde_type');
}
Future<void> bulk(Session session, int rows) async {
  await session.db.unsafeExecute(
    'INSERT INTO ${PublicSql.table('sde_type')} '
    '(${PublicSql.columns('sde_type', ['sdeId', 'name'])}) '
    'VALUES ${PublicSql.tuples(rows, ['bigint', 'text'])}',
  );
  await session.db.unsafeQuery('SELECT * FROM ${sqlIdentifier('sde_type')}');
}
'''),
        isEmpty,
      );
    });

    test('the public builder fails with a personal table swapped in', () {
      final findings = _one(r'''
Future<void> bypass(Session session) async {
  final table = PublicSql.table('esi_identity');
  await session.db.unsafeQuery('SELECT * FROM $table');
}
''');
      expect(findings.map((f) => f.detail), [
        'PublicSql names personal table esi_identity',
      ]);
    });
  });

  group('rule 5: exits', () {
    test('exit without a Delivery call fails', () {
      final findings = _one('''
final class LeakyEndpoint extends Endpoint {
  Future<AccessGroup> group(Session session) async {
    return AccessGroup(id: '1');
  }
  Future<AccessGroup> viaStore(Session session) => store.read(session);
  Future<AccessGroup> mixed(Session session, bool a) async =>
      a ? Delivery.public(x) : AccessGroup(id: '2');
  Stream<AccessGroup> watch(Session session) async* {
    yield AccessGroup(id: '3');
  }
  Stream<AccessGroup> controlled(Session session) {
    final controller = StreamController<AccessGroup>(sync: true);
    controller.add(AccessGroup(id: '4'));
    return controller.stream;
  }
  Future<void> boom(Session session) async {
    throw StaticDataStatusUnavailable();
  }
  Future<bool> flag(Session session) async => true;
  Future<String> name(Session session) async {
    return 'pilot';
  }
}
Response route() => Response.ok(body: Body.fromString('x'));
Response empty() => Response(503);
Response half(bool ok, String secret) =>
    Response(200, body: Body.fromString(ok ? Delivery.status('a') : secret));
Response inner(String page) =>
    Response(200, body: Body.fromString(Delivery.status(page)));
Response explicit() => new Response(503);
Response named(String page) => new Response.ok(body: Body.fromString(page));
Response constant() => const Response(204);
''');
      expect(findings.map((f) => f.rule).toSet(), {5});
      expect(findings.map((f) => f.detail), [
        'group: return is not a Delivery call',
        'viaStore: reply is not a Delivery call',
        'mixed: reply is not a Delivery call',
        'watch: yield is not a Delivery call',
        'controlled: stream send is not a Delivery call',
        'controlled: return is not a Delivery call',
        'boom: throw StaticDataStatusUnavailable is not a Delivery call',
        'flag: reply is not a Delivery call',
        'name: return is not a Delivery call',
        'Response.ok is built without Delivery',
        'Response is built without Delivery',
        'Response is built without Delivery',
        'Response is built without Delivery',
        'Response is built without Delivery',
        'Response.ok is built without Delivery',
        'Response is built without Delivery',
      ]);
    });

    test('every exit through a Delivery call passes', () {
      expect(
        _one(r'''
final class CallLogEndpoint extends Endpoint {
  Future<EsiCallLogPage> ownRows(Session session) async {
    EsiCallLogPage failure(String status) =>
        Delivery.status(EsiCallLogPage(status: status, rows: []));
    final auth = session.authenticated;
    if (auth == null) return Delivery.status(EsiCallLogPage(status: 'denied', rows: []));
    return Delivery.status(EsiCallLogPage(status: 'unavailable', rows: []));
  }
  Future<EsiRouteCountPage> totals(Session session, bool ok) async =>
      ok
          ? await Delivery.public(EsiRouteCountPage(status: 'ok', rows: []))
          : Delivery.status(EsiRouteCountPage(status: 'busy', rows: []));
  Future<AccessSummary> mine(Session session, PrivacyScope scope) async {
    return switch (await load(scope)) {
      final summary? => Delivery.scoped(scope, summary),
      null => throw StateError('gone'),
    };
  }
}
Response _json(int status, Object data) => Delivery.status(
  Response(status, body: Body.fromString(jsonEncode(data))),
);
Response _empty() => Delivery.status(Response(503));
Response _either(bool ok) =>
    Delivery.status(ok ? Response(200) : (Response(503)));
'''),
        isEmpty,
      );
    });

    test('internal-run flag at a route exit fails', () {
      final findings = _one(r'''
final class ExistsRoute {
  Future<Response> handle(Request request, BackgroundWork work) async {
    final exists = await Internal.run(work, 'exists', (open) async {
      final rows = await open.session.db.unsafeQuery(
        'SELECT 1 FROM esi_identity WHERE "characterId" = @c',
        transaction: open.transaction,
      );
      return commit(rows.isNotEmpty);
    });
    return Response.ok(body: Body.fromString(jsonEncode({'exists': exists})));
  }
}
''');
      expect(_rules(findings), {5, 15});
    });
  });

  group('rule 6: delivery matches its holder', () {
    test('a delivery call that does not match its holder fails', () {
      final findings = _one('''
Future<EsiCallLogPage> a(Session session) async =>
    Delivery.scoped(other, EsiCallLogPage(status: 'ok', rows: []));
Future<AccessMutation> b(Session session) async =>
    Delivery.assignment(other, AccessMutation(status: 'ok'));
Future<EsiCallLogPage> c(PrivacyScope scope) async =>
    Delivery.public(EsiCallLogPage(status: 'ok', rows: []));
Future<EsiCallLogPage> d(Session session, BackgroundWork work) =>
    Internal.run(work, 'x', (open) async => commit(Delivery.status(1)));
Future<void> e(Opener open) async => Delivery.status(1);
''');
      expect(findings.map((f) => f.detail), [
        'Delivery.scoped without a PrivacyScope held',
        'Delivery.assignment without an AssignmentScope held',
        'Delivery.public in a function holding a scope or Opener',
        'Delivery.status inside a run callback or Opener holder',
        'Delivery.status inside a run callback or Opener holder',
      ]);
    });

    test('deliveries that match the scope the function holds pass', () {
      expect(
        _one(r'''
Future<EsiCallLogPage> own(PrivacyScope scope, Session session) async =>
    Delivery.scoped(scope, EsiCallLogPage(status: 'ok', rows: []));
Future<AccessMutation> add(AssignmentScope assignment) async =>
    Delivery.assignment(assignment, AccessMutation(status: 'ok'));
Future<EsiCallLogPage> resolved(Session session, Transaction tx) async {
  final scope = await PrivacyScopes.resolve(session, tx, lookup);
  if (scope == null) throw StateError('denied');
  return Delivery.scoped(scope, EsiCallLogPage(status: 'ok', rows: []));
}
'''),
        isEmpty,
      );
    });
  });

  group(
    'rule 6: a method that returns a scope makes the caller its holder',
    () {
      test('a call to a tree method returning a scope holds it', () {
        expect(
          _check({
            'lib/src/esi/store.dart': r'''
final class Store {
  Future<PrivacyScope?> scopeFor(Session session, int viewer) async => null;
  Future<({PrivacyScope scope, List<int> rows})?> read(Session s) async => null;
}
''',
            'lib/src/esi/endpoint.dart': r'''
Future<Page> own(Store store, Session session) async {
  final scope = await store.scopeFor(session, 1);
  return Delivery.scoped(scope!, page());
}
Future<Page> rows(Store store, Session session) async {
  final read = await store.read(session);
  return Delivery.scoped(read!.scope, page());
}
Future<Page> failure(Store store, Session session) async {
  final scope = await store.scopeFor(session, 1);
  return Delivery.status(page());
}
''',
          }).map((f) => '${f.file}:${f.rule}:${f.detail}'),
          [
            'lib/src/esi/endpoint.dart:6:'
                'Delivery.status in a function holding a scope or Opener',
          ],
        );
      });

      test('a same-named method that does not return a scope makes none', () {
        final findings = _check({
          'lib/src/esi/store.dart': r'''
final class Store {
  Future<PrivacyScope?> scopeFor(Session session, int viewer) async => null;
}
final class Other {
  Future<int> scopeFor(Session session, int viewer) async => 1;
}
''',
          'lib/src/esi/endpoint.dart': r'''
Future<Page> own(Other other, Session session) async {
  final scope = await other.scopeFor(session, 1);
  return Delivery.scoped(scope, page());
}
Future<Page> failure(Other other, Session session) async {
  await other.scopeFor(session, 1);
  return Delivery.status(page());
}
''',
        });
        expect(findings.map((f) => '${f.rule}:${f.detail}'), [
          '6:Delivery.scoped without a PrivacyScope held',
        ]);
      });

      test('a method whose return type has no scope in it makes none', () {
        expect(
          _check({
            'lib/src/esi/store.dart': r'''
final class Store {
  Future<Viewer?> scopeFor(Session session, int viewer) async => null;
}
''',
            'lib/src/esi/endpoint.dart': r'''
Future<Page> own(Store store, Session session) async {
  final scope = await store.scopeFor(session, 1);
  return Delivery.scoped(scope!, page());
}
''',
          }).map((f) => f.detail),
          ['Delivery.scoped without a PrivacyScope held'],
        );
      });

      test('a typedef that holds a scope makes its returner a holder', () {
        final findings = _check({
          'lib/src/esi/store.dart': r'''
typedef Read<T> = ({PrivacyScope? scope, T page});
typedef Plain<T> = ({int? count, T page});
final class Store {
  Future<Read<Page>> read(Session session) async => null;
  Future<Plain<Page>> plain(Session session) async => null;
}
''',
          'lib/src/esi/endpoint.dart': r'''
Future<Page> own(Store store, Session session) async {
  final read = await store.read(session);
  return Delivery.scoped(read.scope!, read.page);
}
Future<Page> failure(Store store, Session session) async {
  final read = await store.read(session);
  return Delivery.status(read.page);
}
Future<Page> other(Store store, Session session) async {
  final read = await store.plain(session);
  return Delivery.scoped(other, read.page);
}
''',
        });
        expect(findings.map((f) => '${f.rule}:${f.line}:${f.detail}'), [
          '6:7:Delivery.status in a function holding a scope or Opener',
          '6:11:Delivery.scoped without a PrivacyScope held',
        ]);
      });
    },
  );

  group('rule 5: a delivering helper of the same file', () {
    test('a thin wrapper around Delivery passes, others fail', () {
      final findings = _one(r'''
final class RosterEndpoint extends Endpoint {
  Future<Page> page(Session session, bool denied) async {
    if (denied) return _failure(PageStatus.denied);
    if (session.authenticated == null) return _twice(PageStatus.busy);
    final read = await store.read(session);
    return read == null ? _failure(PageStatus.denied) : Delivery.public(read);
  }
  Future<Page> leaks(Session session) async {
    return _plain(PageStatus.denied);
  }
  Future<Page> viaOther(Session session) => other.read(session);
  Future<Page> mixed(Session session, bool a) => a ? _failure(PageStatus.busy) : _plain(PageStatus.busy);
  static Page _failure(PageStatus status) => Delivery.status(Page(status: status));
  static Page _twice(PageStatus status) => _failure(status);
  static Page _plain(PageStatus status) => Page(status: status);
}
''');
      expect(findings.map((f) => f.detail), [
        'leaks: return is not a Delivery call',
        'viaOther: reply is not a Delivery call',
        'mixed: reply is not a Delivery call',
        '_plain: reply is not a Delivery call',
      ]);
    });

    test(
      'a helper of a class the file builds counts, another class does not',
      () {
        final findings = _one(r'''
final class Endpoint1 extends Endpoint {
  Future<Page> built(Session session) => Reads._forPod(session).own(session);
  Future<Page> fresh(Session session) => Reads(session).own(session);
  Future<Page> wrongFactory(Session session) => Reads._plainPod(session).own(session);
  Future<Page> unknown(Session session) => Reads._forPod(session).raw(session);
  Future<Page> foreign(Session session) => Foreign._forPod(session).own(session);
}
final class Reads {
  Reads(Session session);
  static Reads _forPod(Session session) => Reads(session);
  static Other _plainPod(Session session) => Other();
  Future<Page> own(Session session) async => Delivery.status(Page(status: 1));
  Future<Page> raw(Session session) async => Page(status: 1);
}
''');
        expect(findings.map((f) => f.detail), [
          'wrongFactory: reply is not a Delivery call',
          'unknown: reply is not a Delivery call',
          'foreign: reply is not a Delivery call',
        ]);
      },
    );

    test('a delegation counts only while the delegate delivers', () {
      final findings = _check({
        'lib/src/esi/fixture.dart': r'''
final class Endpoint1 extends Endpoint {
  static const _store = Store();
  static final _typed = Typed();
  final Typed _declared = Typed();
  Future<Page> good(Session session) => _store.page(session);
  Future<Page> typed(Session session) => _typed.page(session);
  Future<Page> declared(Session session) => _declared.page(session);
  Future<Page> leaking(Session session) => _store.raw(session);
  Future<Page> mixed(Session session) => _store.sometimes(session);
  Future<Page> missing(Session session) => _store.nothing(session);
  Future<Page> unknownClass(Session session) => _gone.page(session);
  static final _gone = Gone();
}
''',
        'lib/src/esi/store.dart': r'''
final class Store {
  const Store();
  Future<Page> page(Session session) async => _sent(1);
  Future<Page> raw(Session session) async => Page(status: 1);
  Future<Page> sometimes(Session session) async {
    if (session == null) return Delivery.status(Page(status: 0));
    return Page(status: 1);
  }
  static Page _sent(int status) => Delivery.status(Page(status: status));
}
final class Typed {
  Future<Page> page(Session session) async => Delivery.status(Page(status: 2));
}
''',
      });
      expect(
        findings.where((f) => f.rule == 5).map((f) => '${f.file}:${f.detail}'),
        [
          'lib/src/esi/fixture.dart:leaking: reply is not a Delivery call',
          'lib/src/esi/fixture.dart:mixed: reply is not a Delivery call',
          'lib/src/esi/fixture.dart:missing: reply is not a Delivery call',
          'lib/src/esi/fixture.dart:unknownClass: reply is not a Delivery call',
        ],
      );
    });

    test('a helper with one non-Delivery declaration is not a helper', () {
      final findings = _one(r'''
final class A extends Endpoint {
  Future<Page> one(Session session) async => _failure(1);
  static Page _failure(int s) => Delivery.status(Page(status: s));
}
final class B {
  static Page _failure(int s) => Page(status: s);
}
''');
      expect(findings.map((f) => f.detail), [
        'one: reply is not a Delivery call',
      ]);
    });
  });

  group('rule 3: a switch of literals resolves', () {
    test('literal arms pass and an arm that is not a constant fails', () {
      final findings = _one(r'''
Future<void> a(PrivacyScope scope, Session s, Transaction tx, Cursor? after) async {
  final continuation = switch (after) {
    null => '',
    Cursor(bucket: null) => 'AND s."lastUsedAt" IS NULL',
    _ => 'AND s."entryKey" < @key',
  };
  await scope.query(s, 'SELECT 1 FROM ${scope.table(PersonalTable.esiSession)} AS s WHERE true $continuation', transaction: tx);
}
Future<void> b(PrivacyScope scope, Session s, Transaction tx, Cursor? after, String other) async {
  final continuation = switch (after) {
    null => '',
    _ => other,
  };
  await scope.query(s, 'SELECT 1 FROM ${scope.table(PersonalTable.esiSession)} AS s WHERE true $continuation', transaction: tx);
}
''');
      expect(findings.map((f) => '${f.rule}:${f.line}:${f.detail}'), [
        '3:14:query SQL part `other` is not a constant',
      ]);
    });
  });

  group('rule 3: SQL a helper builds', () {
    test('a record sql built from scope tables resolves, others fail', () {
      final findings = _one(r'''
final class Reader {
  ({String sql, Map<String, Object?> parameters}) ranks(PrivacyScope scope) => (
    sql: _rows(identities: scope.table(PersonalTable.esiIdentity)),
    parameters: const {},
  );
  ({String sql, Map<String, Object?> parameters}) opaque(String text) =>
      (sql: text, parameters: const {});
  static String _rows({String? accountSql, String identities = 'esi_identity'}) =>
      'SELECT i.id FROM $identities AS i WHERE '
      '${accountSql == null ? '' : 'i."accountId" = $accountSql AND '}true';
  Future<void> ok(PrivacyScope scope, Session s, Transaction tx) async {
    final rank = ranks(scope);
    await scope.query(s, 'WITH r AS (${rank.sql}) SELECT 1', transaction: tx);
  }
  Future<void> fromText(PrivacyScope scope, Session s, Transaction tx) async {
    final rank = opaque('x');
    await scope.query(s, 'WITH r AS (${rank.sql}) SELECT 1 FROM ${scope.table(PersonalTable.esiIdentity)}', transaction: tx);
  }
  Future<void> elsewhere(PrivacyScope scope, Session s, Transaction tx) async {
    final rank = Elsewhere.build(scope);
    await scope.query(s, 'WITH r AS (${rank.sql}) SELECT 1', transaction: tx);
  }
  Future<void> viaArgument(PrivacyScope scope, Session s, Transaction tx, String text) async {
    final rank = ranksOf(text);
    await scope.query(s, 'WITH r AS (${rank.sql}) SELECT 1 FROM ${scope.table(PersonalTable.esiIdentity)}', transaction: tx);
  }
  ({String sql, Map<String, Object?> parameters}) ranksOf(String text) =>
      (sql: _rows(accountSql: text), parameters: const {});
}
''');
      expect(findings.map((f) => '${f.rule}:${f.line}:${f.detail}'), [
        '3:21:query SQL part `rank.sql` is not a constant',
        '2:25:query names personal table esi_identity',
        '3:25:query SQL part `text` is not a constant',
      ]);
    });
  });

  group('rule 7: sealed stays sealed', () {
    test('run writing outside itself fails', () {
      final findings = _one(r'''
final class Sweep {
  int seen = 0;
  Future<void> copy(Session session, BackgroundWork work) async {
    final outside = <int>[];
    final done = Completer<void>();
    var total = 0;
    await Internal.run(work, 'copy', (open) async {
      final inside = <int>[];
      inside.add(1);
      outside.add(1);
      outside.addAll([2]);
      outside..add(5)..addAll([6]);
      total++;
      total += 2;
      seen = 3;
      this.seen++;
      index[1] = 2;
      done.complete();
      sink.add(4);
      return commit(0);
    });
  }
}
''');
      expect(findings.map((f) => f.rule).toSet(), {7});
      expect(findings.map((f) => f.detail), [
        'run writes outside itself: outside.add',
        'run writes outside itself: outside.addAll',
        'run writes outside itself: outside.add',
        'run writes outside itself: outside.addAll',
        'run writes outside itself: total',
        'run writes outside itself: total',
        'run writes outside itself: seen',
        'run writes outside itself: this.seen',
        'run writes outside itself: index[1]',
        'run writes outside itself: done.complete',
        'run writes outside itself: sink.add',
      ]);
    });

    test('Opener only as a parameter type, never stored or returned', () {
      final findings = _one('''
final class Holder {
  Opener? kept;
  final Opener other;
  Opener make() => throw 1;
  void use(Opener open, void Function(Opener) f) {
    Opener copy = open;
    final held = <Opener>[];
  }
}
''');
      final stored = findings
          .map((f) => f.detail)
          .where((detail) => detail.startsWith('Opener used'));
      expect(stored.toSet(), {'Opener used other than as a parameter type'});
      expect(stored, hasLength(5));
    });

    test(
      'a run or Opener holder that throws or takes loose parameters fails',
      () {
        final findings = _one('''
Future<LiveRow> live(Opener open, List<int> sink, handler, void Function() f) async => throw 1;
Future<void> job(Session session, BackgroundWork work) =>
    Internal.run(work, 'x', (open) async {
      try {
        return commit(0);
      } on Object {
        rethrow;
      }
    });
Future<void> other(Opener open, Map<String, int> m, StreamController<int> c, Completer<void> d, Set<int> s) async {}
''');
        expect(findings.map((f) => f.detail), [
          'run throws: throw 1',
          'Opener holder live takes `List<int> sink`',
          'Opener holder live takes `handler`',
          'Opener holder live takes `void Function() f`',
          'run throws: rethrow',
          'Opener holder other takes `Map<String, int> m`',
          'Opener holder other takes `StreamController<int> c`',
          'Opener holder other takes `Completer<void> d`',
          'Opener holder other takes `Set<int> s`',
        ]);
      },
    );

    test('production-shaped runs pass', () {
      expect(
        _one(r'''
Future<LiveRow?> _live(Opener open, String digest, String endpoint) async {
  final rows = await open.session.db.unsafeQuery(
    'SELECT id, "lastUsedAt" FROM esi_session WHERE digest = @d',
    transaction: open.transaction,
  );
  var due = false;
  for (final row in rows) {
    due = row[1] == null;
  }
  return rows.isEmpty ? null : LiveRow(due);
}
Future<Sealed<UndoResult>> undo(PrivacyScope scope, Session session) =>
    scope.mutate<UndoResult>('esi-sso: undo link', scope.own()!, (open) async {
      open.beginWrite();
      final reread = <int>[];
      reread.add(1);
      try {
        await open.session.db.unsafeExecute(
          'DELETE FROM esi_scope_opt_in WHERE true',
          transaction: open.transaction,
        );
      } on DatabaseException {
        return abort(UndoResult.refused);
      }
      return commit(UndoResult.undone);
    });
'''),
        isEmpty,
      );
    });
  });

  group('rule 8: no shared copies of scoped values', () {
    test('a function holding a scope that writes a field fails', () {
      final findings = _one('''
final class Cache {
  final _cache = <int, Object>{};
  int last = 0;
  Future<void> remember(PrivacyScope scope, Object value) async {
    _cache[scope.account] = value;
    last = scope.account;
    _seen.add(scope.account);
    final local = <int>[];
    local.add(1);
  }
}
final _seen = <int>{};
''');
      expect(findings.map((f) => f.detail), [
        'remember holds a scope and writes _cache[scope.account]',
        'remember holds a scope and writes last',
        'remember holds a scope and writes _seen.add',
      ]);
    });

    test('add or remove of the account on an admission slot passes', () {
      expect(
        _one(r'''
final class Roster {
  @admissionSlot
  final _busy = <int>{};
  Future<Page> read(PrivacyScope scope) async {
    if (!_busy.add(scope.account)) return busy();
    try {
      return await load(scope);
    } finally {
      _busy.remove(scope.account);
    }
  }
  Future<Page> other(PrivacyScope scope, int character) async {
    _busy.add(character);
    return busy();
  }
}
''').map((f) => f.detail),
        ['other holds a scope and writes _busy.add'],
      );
    });

    test('an admission slot excuses only its own field', () {
      expect(
        _check({
          'lib/src/esi/roster.dart': r'''
final class Roster {
  @admissionSlot
  final _busy = <int>{};
  final _seen = <int>{};
  void mark(PrivacyScope scope) {
    _busy.add(scope.account);
    _seen.add(scope.account);
  }
}
final class Copy {
  final _busy = <int>{};
  void mark(PrivacyScope scope) => _busy.add(scope.account);
}
''',
          'lib/src/esi/other.dart': r'''
final class Roster {
  final _busy = <int>{};
  void mark(PrivacyScope scope) => _busy.add(scope.account);
}
''',
        }).map((f) => f.toString()),
        [
          'lib/src/esi/other.dart:3 rule 8: mark holds a scope and writes '
              '_busy.add',
          'lib/src/esi/roster.dart:7 rule 8: mark holds a scope and writes '
              '_seen.add',
          'lib/src/esi/roster.dart:12 rule 8: mark holds a scope and writes '
              '_busy.add',
        ],
      );
    });

    test('writes to an attempt slot from its own class pass', () {
      expect(
        _one(r'''
enum _Kind { signIn }
enum SsoOutcomeKind { done }
final class _Attempt {
  _Attempt(this.id, this.state);
  final String id;
  final String state;
  final int? port = null;
  final _Kind kind = _Kind.signIn;
  final ClientKey client = ClientKey();
  final SsoRequestedGrant? scoped = null;
  bool claimed = false;
  ({SsoOutcomeKind kind, int? approved, DateTime expires})? refusal;
}
final class SsoRoute {
  @AttemptSlot(_Attempt)
  final _attempts = <String, _Attempt>{};
  @AttemptSlot(_Attempt)
  final _states = <String, _Attempt>{};
  Future<Reply> begin(PrivacyScope scope, _Attempt attempt) async {
    _attempts[attempt.id] = attempt;
    _states[attempt.state] = attempt;
    return Delivery.scoped(scope, reply());
  }
  void release(_Attempt attempt) {
    _attempts.remove(attempt.id);
    _states.remove(attempt.state);
  }
}
'''),
        isEmpty,
      );
    });

    test('an unannotated field or another class writing a slot fails', () {
      final findings = _one(r'''
final class _Attempt {
  final int id = 0;
}
final class Route {
  @AttemptSlot(_Attempt)
  final _attempts = <String, _Attempt>{};
  final _plain = <String, Object>{};
  Future<Reply> begin(PrivacyScope scope, Object attempt) async {
    _attempts[attempt.id] = attempt;
    _plain[attempt.id] = attempt;
    return Delivery.scoped(scope, reply());
  }
}
final class Other {
  void steal(Route route, Object attempt) {
    route._attempts[attempt.id] = attempt;
    route._attempts.remove(attempt.id);
  }
  Future<Reply> hold(PrivacyScope scope, Route route, Object attempt) async {
    route._attempts[attempt.id] = attempt;
    return Delivery.scoped(scope, reply());
  }
}
''').map((f) => f.detail);
      expect(findings, [
        'begin holds a scope and writes _plain[attempt.id]',
        'steal writes the attempt slot _attempts outside Route',
        'steal writes the attempt slot _attempts outside Route',
        'hold writes the attempt slot _attempts outside Route',
      ]);
    });

    test('an annotation that does not bind the map to its attempt fails', () {
      final findings = _one(r'''
final class _Attempt {}
final class Cache {
  @AttemptSlot(_Attempt)
  final _entries = <String, int>{};
}
final class Mismatch {
  @AttemptSlot(_Attempt)
  final _attempts = <String, Other>{};
}
final class Foreign {
  @AttemptSlot(RemoteAttempt)
  final _attempts = <String, RemoteAttempt>{};
}
final class Bare {
  @AttemptSlot()
  final _attempts = <String, _Attempt>{};
}
final class IntKey {
  @AttemptSlot(_Attempt)
  final _byNumber = <int, _Attempt>{};
}
final class NotMap {
  @AttemptSlot(_Attempt)
  final Pair<String, _Attempt> _pair = Pair();
  @AttemptSlot(_Attempt)
  final Map<int, _Attempt> _typed = {};
}
@AttemptSlot(_Attempt)
final _top = <String, _Attempt>{};
''').map((f) => f.detail);
      expect(findings, [
        'invalid attempt slot _entries: it is not a Map<String, _Attempt>',
        'invalid attempt slot _attempts: it is not a Map<String, _Attempt>',
        'invalid attempt slot _attempts: RemoteAttempt is not a class '
            'declared in this file',
        'invalid attempt slot _attempts: the annotation names no type',
        'invalid attempt slot _byNumber: it is not a Map<String, _Attempt>',
        'invalid attempt slot _pair: it is not a Map<String, _Attempt>',
        'invalid attempt slot _typed: it is not a Map<String, _Attempt>',
        'invalid attempt slot _top: it is not a field of a class',
      ]);
    });

    test('an attempt with a field of a disallowed type fails', () {
      final findings = _one(r'''
final class _Attempt {
  final String id = '';
  final Object payload = 0;
  final List<int> numbers = [];
  final SsoReply reply = SsoReply();
  final ({int a, Object b}) pair = (a: 1, b: 2);
}
final class Route {
  @AttemptSlot(_Attempt)
  final _attempts = <String, _Attempt>{};
  Future<Reply> begin(PrivacyScope scope, _Attempt attempt) async {
    _attempts[attempt.id] = attempt;
    return Delivery.scoped(scope, reply());
  }
}
''').map((f) => f.detail);
      expect(findings, [
        'invalid attempt slot _Attempt.payload is not a type an '
            'attempt may hold',
        'invalid attempt slot _Attempt.numbers is not a type an '
            'attempt may hold',
        'invalid attempt slot _Attempt.reply is not a type an '
            'attempt may hold',
        'invalid attempt slot _Attempt.pair is not a type an '
            'attempt may hold',
        'begin holds a scope and writes _attempts[attempt.id]',
      ]);
    });

    test('an attempt must be a sealed final class with allowed fields', () {
      final findings = _one(r'''
class Base { final Object x = 0; }
final class _Child extends Base { final int a = 0; }
final class _Impl { final int a = 0; }
final class Twin implements _Impl { final Object y = 0; }
final class _Sub { final Set<String> ok = {}; final Mystery m = Mystery(); }
final class Sub2 extends _Sub { final Object z = 0; }
final class _Lists { final List<Object> items = []; }
final class Route {
  @AttemptSlot(_Child)
  final _a = <String, _Child>{};
  @AttemptSlot(_Impl)
  final _b = <String, _Impl>{};
  @AttemptSlot(_Sub)
  final _c = <String, _Sub>{};
  @AttemptSlot(_Lists)
  final _d = <String, _Lists>{};
}
''').map((f) => f.detail);
      expect(findings, [
        'invalid attempt slot _Child has an extends, with or implements clause',
        'invalid attempt slot Twin extends or implements _Impl',
        'invalid attempt slot _Sub.m is not a type an attempt may hold',
        'invalid attempt slot Sub2 extends or implements _Sub',
        'invalid attempt slot _Lists.items is not a type an attempt may hold',
      ]);
    });

    test('the shared grant and actor records are checked too', () {
      final findings = _one(r'''
typedef SsoRequestedGrant = ({int sessionId, Object extra, Set<String> scopes});
typedef LinkSource = ({int account, List<int> more});
final class _Attempt { final int a = 0; }
final class Route {
  @AttemptSlot(_Attempt)
  final _a = <String, _Attempt>{};
}
''').map((f) => f.detail);
      expect(findings, [
        'invalid attempt slot SsoRequestedGrant.extra is not a type an attempt '
            'may hold',
        'invalid attempt slot LinkSource.more is not a type an attempt may '
            'hold',
      ]);
    });

    test('an attempt holds no viewer, actor or verified identity', () {
      final findings = _one(r'''
final class _Attempt {
  final LiveViewer? live = null;
  final MemberActor? actor = null;
  final CcpVerifiedIdentity? identity = null;
  final ProvenCharacter? proven = null;
}
final class Route {
  @AttemptSlot(_Attempt)
  final _a = <String, _Attempt>{};
}
''').map((f) => f.detail);
      expect(findings, [
        'field live holds a scope, credential or key',
        'invalid attempt slot _Attempt.live is not a type an attempt may hold',
        'invalid attempt slot _Attempt.actor is not a type an attempt may hold',
        'invalid attempt slot _Attempt.identity is not a type an attempt may '
            'hold',
      ]);
    });

    test('a same-named field of another class is not the slot', () {
      final findings = _one(r'''
final class _Attempt {}
final class Route {
  @AttemptSlot(_Attempt)
  final _attempts = <String, _Attempt>{};
}
final class Mirror {
  final _attempts = <String, _Attempt>{};
  Future<Reply> note(PrivacyScope scope, _Attempt a) async {
    _attempts['a'] = a;
    return Delivery.scoped(scope, reply());
  }
}
''').map((f) => f.detail);
      expect(findings, [
        'note writes the attempt slot _attempts outside Route',
      ]);
    });
  });

  group('rule 9: bus delivery', () {
    test('direct subscribe, addListener or createStream fails', () {
      final findings = _one('''
Stream<int> watch(Session session, RealtimeBus bus) {
  final direct = bus.subscribe(staticDataTopic);
  final scoped = bus.subscribe(scopedTestTopic);
  final cascaded = bus..subscribe(staticDataTopic);
  session.messages.addListener('x', (m) {});
  final made = session.messages.createStream<int>('y');
  return direct;
}
''', path: 'lib/src/static_data/stream.dart');
      expect(findings.map((f) => f.detail), [
        'bus.subscribe(staticDataTopic) outside the privacy module',
        'bus.subscribe(scopedTestTopic) outside the privacy module',
        'bus.subscribe(staticDataTopic) outside the privacy module',
        'session.messages.addListener outside the bus adapter',
        'session.messages.createStream outside the bus adapter',
      ]);
    });

    test('the public stream without its scope check fails', () {
      final findings = _one('''
Stream<BundleAnnouncement> announcements(Session session) {
  final controller = StreamController<BundleAnnouncement>(sync: true);
  controller.onListen = () {
    subscription = bus.subscribe(staticDataTopic).listen((_) => sendDue());
  };
  return controller.stream;
}
''', path: 'lib/src/static_data/static_data_endpoint.dart');
      expect(findings.map((f) => f.detail), [
        'bus.subscribe(staticDataTopic) outside the privacy module',
      ]);
    });

    test('publishing is limited to static data, and never a ScopedMessage', () {
      final findings = _check({
        'lib/src/esi/notify.dart': '''
Future<void> notify(RealtimeBus bus) => bus.publish(topic, message);
''',
        'lib/src/static_data/announcer.dart': '''
Future<void> publish(RealtimeBus bus, BundleAnnouncement announcement) async {
  await bus.publish(staticDataTopic, announcement);
}
Future<void> leak(RealtimeBus bus) async {
  final message = ScopedMessage(dataClass: c, account: 1);
  await bus.publish(scopedTopic, message);
  await bus.publish(scopedTopic, ScopedMessage(dataClass: c, account: 2));
}
''',
      });
      expect(findings.map((f) => f.toString()), [
        'lib/src/esi/notify.dart:1 rule 9: bus.publish outside static data',
        'lib/src/static_data/announcer.dart:6 rule 9: direct publish of a ScopedMessage',
        'lib/src/static_data/announcer.dart:7 rule 9: direct publish of a ScopedMessage',
      ]);
    });

    test('a stream built on PublicDelivery passes', () {
      expect(
        _one('''
final class StaticDataEndpoint extends Endpoint {
  Stream<BundleAnnouncement> announcements(Session session) =>
      PublicDelivery.stream(session, staticDataTopic, read: announcer.current);
}
''', path: 'lib/src/static_data/static_data_endpoint.dart'),
        isEmpty,
      );
    });
  });

  group('rule 10: workers', () {
    test('worker import of bus or reply fails', () {
      final findings = _check({
        'lib/src/privacy/privacy_scope.dart': 'final class PrivacyScopes {}',
        'lib/src/workers/bad.dart': '''
import 'package:kaname_core/kaname_core.dart';
import '../generated/access_control/access_group.dart';
import '../access_control/access_control_endpoint.dart';
import '../privacy/privacy_scope.dart';

Future<void> deliver(RealtimeBus bus, Topic<int> topic) async {
  final group = AccessGroup(id: '1');
  await bus.publish(topic, 1);
  bus.subscribe(topic);
  final scope = PrivacyScopes.ofRequest(session);
}
''',
      });
      expect(_rules(findings), {9, 10});
      final details = findings.map((f) => f.detail).join('\n');
      for (final name in [
        'access_group',
        'access_control_endpoint',
        'privacy_scope',
        'AccessGroup',
        'RealtimeBus',
        'Topic',
        'publish',
        'subscribe',
        'PrivacyScopes',
      ]) {
        expect(details, contains(name));
      }
    });

    test('a worker importing a bus library fails without naming a symbol', () {
      final findings = _check({
        'lib/src/workers/quiet.dart': '''
import 'package:kaname_core/src/realtime_bus.dart';
import '../realtime/serverpod_realtime_bus.dart';

int answer() => 42;
''',
      });
      expect(findings.map((f) => f.detail), [
        'worker code names realtime_bus '
            '(import package:kaname_core/src/realtime_bus.dart)',
        'worker code names serverpod_realtime_bus '
            '(import ../realtime/serverpod_realtime_bus.dart)',
      ]);
    });

    test('today\'s compute-worker imports pass', () {
      expect(
        _check({
          'lib/src/workers/compute_worker.dart': '''
import 'dart:async';
import 'dart:isolate';
import 'package:kaname_core/kaname_core.dart';
import 'package:kaname_static_data/kaname_static_data.dart';
import '../generated/static_data/sde_admin_operation_outcome.dart';
import '../static_data/postgres_static_data_store.dart';
import 'worker_messages.dart';

SdeAdminOperationOutcome done() => SdeAdminOperationOutcome.switched;
''',
        }),
        isEmpty,
      );
    });
  });

  group('rule 11: names', () {
    test('a declaration of a privacy name outside the module fails', () {
      final findings = _one('''
class Delivery {}
final class Opener {}
typedef Sealed = Object;
const admissionSlot = Object();
class AttemptSlot {}
String sqlIdentifier(String name) => name;
enum Internal { run }
final class OwnKey {}
class OwnRead {}
sealed class MutationTarget {}
class OwnCharacter {}
class ProvenCharacter {}
class LiveViewer {}
class LiveSessions {}
sealed class SessionCredential {}
class RequestCredential {}
class KeyCredential {}
class Harmless {}
''');
      expect(findings.map((f) => f.detail), [
        'declares Delivery',
        'declares Opener',
        'declares Sealed',
        'declares admissionSlot',
        'declares AttemptSlot',
        'declares sqlIdentifier',
        'declares Internal',
        'declares OwnKey',
        'declares OwnRead',
        'declares MutationTarget',
        'declares OwnCharacter',
        'declares ProvenCharacter',
        'declares LiveViewer',
        'declares LiveSessions',
        'declares SessionCredential',
        'declares RequestCredential',
        'declares KeyCredential',
      ]);
      expect(
        _one('class Delivery {}', path: 'lib/src/privacy/delivery.dart'),
        isEmpty,
      );
    });

    test('a test-only constructor or helper in production code fails', () {
      final findings = _one('''
Future<void> a(Session s, Transaction tx) => load(Opener.forTest(s, tx));
final tear = Opener.forTest;
final seal = sealForTesting<int>(1);
final lateSeal = sealForTesting;
Object b(Session s, Transaction tx) => new Opener.forTest(s, tx);
''');
      expect(findings.map((f) => f.rule).toSet(), {11});
      expect(findings, hasLength(5));
      expect(
        _one(
          'Future<void> a(Session s, Transaction tx) => load(Opener.forTest(s, tx));',
          path: 'lib/src/privacy/issuance.dart',
        ).map((f) => f.rule),
        [11],
      );
      expect(
        _one(
          'final seal = sealForTesting<int>(1);',
          path: 'bin/main.dart',
        ).map((f) => f.rule),
        [11],
      );
    });

    test('names that only look alike pass', () {
      expect(
        _one('''
class Other { Other.forTest(); }
final a = Other.forTest();
final b = sealForTestingNot(1);
final c = opener.forTest(1);
'''),
        isEmpty,
      );
    });
  });

  group('rule 12: live character data', () {
    test('a token take or an authenticated read without a right fails', () {
      final findings = _one('''
Future<void> read(EsiClient client, EsiTokenVault vault, auth) async {
  await vault.bearer(auth);
  await vault.readBearer(auth);
  await client.getCharactersCharacterIdSkills(characterId: 1);
  await client.postCharactersAffiliation(body: [1]);
}
''');
      expect(findings.map((f) => f.detail), [
        'bearer runs a vault operation outside an admitted read.vault',
        'readBearer runs a vault operation outside an admitted read.vault',
        'getCharactersCharacterIdSkills reads EVE data without a CharacterRead or Opener',
        'affiliation lookup outside background work',
      ]);
    });

    test('a vault operation beside a read but outside read.vault fails', () {
      // Design D8: holding a read is not enough; the vault call must run in
      // the operation the read admitted, so a refresh it causes is admitted.
      final findings = _one('''
Future<void> take(CharacterRead read, EsiTokenVault vault, auth) async {
  await vault.bearer(auth);
  await vault.inspect(read.character);
  await vault.park(auth);
  await read.vault(() async => 1);
}
Future<void> leak(Opener open, EsiTokenVault vault, String auth) =>
    vault.readBearer(auth);
''');
      expect(findings.map((f) => f.detail), [
        'bearer runs a vault operation outside an admitted read.vault',
        'inspect runs a vault operation outside an admitted read.vault',
        'park runs a vault operation outside an admitted read.vault',
        'readBearer runs a vault operation outside an admitted read.vault',
      ]);
    });

    test('a refresh read outside the vault store or grant check fails', () {
      // Design D8: a request that made its own refresh read could return the
      // personal rows the refresh step reads.
      final source = r'''
Future<Object?> leak(Session session) =>
    PrivacyScopes.refreshOf(1).refresh(session, 'r', (open) async => 1);
''';
      expect(
        _one(source, path: 'lib/src/esi/service.dart').map((f) => f.detail),
        ['refreshOf outside the vault store or grant check'],
      );
      for (final path in [
        'lib/src/esi/server_esi_vault.dart',
        'lib/src/esi/server_sso_grants.dart',
      ]) {
        expect(
          _one(source, path: path).where((f) => f.rule == 12),
          isEmpty,
          reason: path,
        );
      }
    });

    test('reads with a CharacterRead, an Opener or background work pass', () {
      expect(
        _one('''
Future<void> skills(CharacterRead read, EsiClient client, vault, auth) async {
  await read.vault(() => vault.bearer(auth));
  await read.vault(() async {
    return vault.readBearer(auth);
  });
  await client.getCharactersCharacterIdSkills(characterId: read.character);
}
Future<void> viewed(PrivacyScope scope, EsiClient client) async {
  final read = scope.ownCharacter(1);
  if (read == null) return;
  await client.getCharactersCharacterIdSkills(characterId: 1);
}
Future<void> sweep(EsiClient client, BackgroundWork work) =>
    client.postCharactersAffiliation(body: [1]);
Future<void> run(BackgroundWork work, EsiClient client) =>
    Internal.run(work, 'x', (open) async {
      await client.postCharactersAffiliation(body: [1]);
      return commit(0);
    });
'''),
        isEmpty,
      );
    });
  });

  group('rule 12: live sources name their class', () {
    const read = '''
Future<void> read(CharacterRead read, EsiClient client) async {
  await client.getCharactersCharacterIdSkills(characterId: read.character);
  await client.getCharactersCharacterIdAssets(characterId: read.character);
}
Future<void> sweep(EsiClient client, BackgroundWork work) =>
    client.postCharactersAffiliation(body: [1]);
''';

    test('a live read missing from liveSources fails', () {
      expect(_one(read).map((f) => f.detail), [
        'getCharactersCharacterIdAssets has no class in liveSources',
      ]);
    });

    test('a live read classed other than its data fails', () {
      final edited = _edit(
        _edit(
          _real.catalogue,
          'liveSources',
          'DataClass.skills',
          'DataClass.permissions',
        ),
        'liveSources',
        'DataClass.corporationAndAlliance',
        'DataClass.charactersAndAlts',
      );
      final facts = Facts.of(
        CatalogueModel.parse(edited, _real.fragments),
        ModelSchema.parse(_real.yaml),
        authenticatedCalls(File(_esiCatalogue).readAsStringSync()),
      );
      final findings = checkTree(
        Tree([SourceFile('lib/src/esi/fixture.dart', read)]),
        facts,
        catalogue: false,
      );
      expect(findings.map((f) => f.detail), [
        'getCharactersCharacterIdSkills is classed permissions in '
            'liveSources, not skills',
        'getCharactersCharacterIdAssets has no class in liveSources',
        'postCharactersAffiliation is classed charactersAndAlts in '
            'liveSources, not corporationAndAlliance',
      ]);
    });
  });

  group('rule 13: scope bindings', () {
    test('a fragment run by anything but scope.query fails', () {
      final findings = _one(r'''
Future<void> bypass(PrivacyScope scope, Session session, int other) async {
  await session.db.unsafeQuery(
    'SELECT * FROM ${scope.table(PersonalTable.esiIdentity)} AS v',
    parameters: QueryParameters.named({'scope_account': other}),
  );
  await scope.query(
    session,
    'SELECT * FROM ${scope.table(PersonalTable.esiIdentity)} AS v WHERE a = @scope_account',
    parameters: {'scope_account': other},
    transaction: tx,
  );
  await db.query('SELECT * FROM ${assignment.fragment(PersonalTable.accessGroupMember)}');
}
''');
      expect(findings.map((f) => f.rule).toSet(), {13});
      expect(findings.map((f) => f.detail), [
        'a fragment runs through session.db.unsafeQuery, not scope.query',
        "reserved scope_ or own_ parameter in `'scope_account'`",
        "reserved scope_ or own_ parameter in `'scope_account'`",
        'a fragment runs through db.query, not scope.query',
      ]);
    });

    test('SQL a key runs is read whatever its form', () {
      final findings = _one(r'''
Future<void> read(OwnKey own, Session session, String raw) async {
  final sql = 'SELECT * FROM esi_identity';
  await own.query(sql);
  await own.query(raw);
  await OwnRead.run(session, own, (k) => k.query(sql));
  await own.query('SELECT 1 FROM ${own.table(PersonalTable.esiIdentity)} AS v');
}
''');
      expect(findings.where((f) => f.rule < 4).map((f) => f.toString()), [
        'lib/src/esi/fixture.dart:3 rule 2: query names personal table esi_identity',
        'lib/src/esi/fixture.dart:4 rule 3: query SQL part `raw` is not a constant',
        'lib/src/esi/fixture.dart:5 rule 2: query names personal table esi_identity',
      ]);
    });

    test('a key runs its own fragments, and binds no own_ name', () {
      final findings = _one(r'''
Future<void> read(OwnKey key, Session session) async {
  await key.query(
    'SELECT * FROM ${key.table(PersonalTable.esiIdentity)} AS v',
    parameters: {'own_account': 2},
  );
  await session.db.unsafeQuery(
    'SELECT * FROM ${key.table(PersonalTable.esiIdentity)} AS v',
  );
}
''');
      expect(findings.where((f) => f.rule == 13).map((f) => f.detail), [
        "reserved scope_ or own_ parameter in `'own_account'`",
        'a fragment runs through session.db.unsafeQuery, not scope.query',
      ]);
    });
  });

  group('rule 14: mutation targets', () {
    test('a caller-chosen target or an unlisted outcome fails', () {
      final findings = _one(r'''
Future<void> bypass(PrivacyScope scope, int foreign, Sealed<AccessGroup> sealed) async {
  await scope.mutate('x', (account: 1, character: foreign), (open) async => commit(0));
  await scope.mutate('x', foreign, (open) async => commit(0));
  await SessionEnd.byAccount(session, 1);
  final outcome = await scope.mutate<AccessGroup>('y', scope.own()!, (open) async => commit(x));
  Delivery.outcome(outcome);
  Delivery.outcome<AccessGroup>(sealed);
  Delivery.outcome(unknown);
}
''');
      expect(findings.map((f) => f.detail), [
        'mutate target `(account: 1, character: foreign)` is not scope.own, assignmentScope.target or a ProvenCharacter',
        'mutate target `foreign` is not scope.own, assignmentScope.target or a ProvenCharacter',
        'SessionEnd.byAccount is not a named end',
        'Delivery.outcome of AccessGroup, which the catalogue does not list',
        'Delivery.outcome of AccessGroup, which the catalogue does not list',
        'Delivery.outcome type is not visible; name it as Delivery.outcome<T>',
      ]);
    });

    test('own, assignment and proven targets pass', () {
      expect(
        _one(r'''
Future<MemberAccountMutation> unlink(PrivacyScope scope, int character) async {
  final own = scope.own(character);
  if (own == null) {
    return Delivery.scoped(scope, MemberAccountMutation(status: refused));
  }
  final sealed = await scope.mutate<MemberAccountStatus>('esi-sso: unlink', own, (open) async {
    open.beginWrite();
    return commit(MemberAccountStatus.unlinked);
  });
  return Delivery.scoped(scope, MemberAccountMutation(status: Delivery.outcome<MemberAccountStatus>(sealed)));
}
Future<void> signOut(PrivacyScope scope, Session session) async {
  final sealed = await scope.mutate<SessionRevokeOutcome>('sign-out', scope.own()!, (open) async => commit(SessionRevokeOutcome.revoked));
  Delivery.outcome(sealed);
}
final class Linker {
  final CcpJwtVerifier _verifier;
  Future<void> link(Session session, String token, LiveViewer source) async {
    final claims = await _verifier.verify(token);
    final proven = ProvenCharacter.fromProof(claims, now: now(), source: null);
    if (proven == null) return;
    final sealed = await PrivacyScopes.mutateProven<Linked>(session, 'link', proven, source, (open, proven) async => commit(Linked()));
    Delivery.outcome<Linked>(sealed);
  }
}
Future<void> add(AssignmentScope assignment, PrivacyScope scope) =>
    scope.mutate('add', assignment.target(selection), (open) async => commit(1));
Future<void> end(Session session, String ref) async {
  await SessionEnd.byReference(session, ref);
  await SessionEnd.byBearer(session, digest);
}
'''),
        isEmpty,
      );
    });
  });

  group('rule 15: generic runs only in background work', () {
    test('a generic run in a route or endpoint fails', () {
      final findings = _one('''
final class CharacterEndpoint extends Endpoint {
  Future<bool> exists(Session session, int character, BackgroundWork work) async {
    return Internal.run(work, 'exists', (open) async => commit(true));
  }
}
Future<Response> route(Request request, Session session, BackgroundWork work) async {
  final found = await Internal.run(work, 'x', (open) async => commit(1));
  return Delivery.status(Response.ok());
}
Future<void> orphan(Session session) =>
    Internal.run(handle, 'x', (open) async => commit(1));
''');
      expect(findings.where((f) => f.rule == 15).map((f) => f.detail), [
        'BackgroundWork in request code',
        'Internal.run in request code',
        'BackgroundWork in request code',
        'Internal.run in request code',
        'Internal.run without a BackgroundWork',
      ]);
    });

    test('an opener steps only in background work', () {
      final findings = _one('''
Future<int> pruned(Session session, BackgroundWork work) =>
    Internal.run(work, session, 'prune', (open) async => open.step(_prune));
Future<void> held(BackgroundWork work, Opener open) => open.step(_prune);
Future<void> read(Session session) =>
    PrivacyScopes.read(session, (open) async => open.step(_prune));
Future<void> helper(Opener open) => open.step(_prune);
Future<void> other(Session session, Stepper stepper) => stepper.step(_prune);
''');
      expect(findings.where((f) => f.rule == 15).map((f) => f.detail), [
        'Opener.step outside background work',
        'Opener.step outside background work',
      ]);
    });

    test('admission outside the gate and the session store fails', () {
      const read = '''
Future<SsoIdentityRow?> chosen(Session s, Transaction tx, int character) =>
    Admission.decide(s, tx, (open) => accountIdentity(open, 1, character));
''';
      const write = '''
Future<void> erase(Session s, Transaction tx, int character) =>
    Admission.decide(s, tx, (open) async {
      await open.session.db.unsafeExecute(
        'DELETE FROM esi_identity WHERE "characterId" = @c',
        parameters: QueryParameters.named({'c': character}),
        transaction: open.transaction,
      );
    });
''';
      const tearOff = '''
Future<void> limit(Session s, Transaction tx, Budget budget) =>
    Admission.decide(s, tx, budget.limit);
final decide = Admission.decide;
''';
      for (final source in [read, write, tearOff]) {
        final findings = _one(source, path: 'lib/src/esi/member_actions.dart');
        expect(
          findings.where((f) => f.rule == 15).map((f) => f.detail).toSet(),
          {'Admission outside the capability gate and the session store'},
          reason: source,
        );
      }
      // The gate and the session store are the two files the design names.
      for (final path in [
        'lib/src/access_control/capability_gate.dart',
        'lib/src/esi/sso_sessions.dart',
      ]) {
        expect(
          _one(read, path: path).where((f) => f.rule == 15),
          isEmpty,
          reason: path,
        );
      }
    });

    test(
      'a request that reads a caller-chosen character with .single fails',
      () {
        final findings = _one('''
final class ProbeEndpoint extends Endpoint {
  Future<bool> exists(Session session, int character) async {
    try {
      final rows = await session.db.unsafeQuery(
        'SELECT 1 FROM esi_identity WHERE "characterId" = @c',
        parameters: QueryParameters.named({'c': character}),
      );
      rows.single;
      return Delivery.public(true);
    } on StateError {
      return Delivery.public(false);
    }
  }
}
''');
        expect(findings.map((f) => f.detail), [
          'unsafeQuery names personal table esi_identity',
        ]);
      },
    );
  });

  group('D14: own-account keys and the proven key', () {
    test('credentials and lookups made outside their one place fail', () {
      final findings = _check({
        'lib/src/privacy/live_sessions.dart':
            'final class LiveViewer { LiveViewer.forTest(int a, int b); }',
        'lib/src/esi/fixture.dart': r'''
final class Route {
  final CcpJwtVerifier _verifier;
  Future<void> handle(Session session, PrivacyScope scope, _Attempt attempt, String caller) async {
    final viewer = LiveViewer.forTest(1, 2);
    final key = scope.readKey();
    final made = SessionKey(caller);
    final cast = caller as SessionKey;
    final verifier = CcpJwtVerifier(issuer: 'x');
    final info = AuthenticationInfo('1', {});
    final found = LiveSessions.found(session, made);
    final proven = ProvenCharacter.fromProof(attempt.claims, now: now(), source: null);
  }
}
''',
      }).map((f) => f.detail);
      expect(findings, [
        'LiveViewer.forTest in shipped code',
        'readKey() outside the key argument of OwnRead.run',
        'SessionKey made outside the bearer lookup',
        'a SessionKey cast or pattern',
        'CcpJwtVerifier built outside server_sso.dart',
        'AuthenticationInfo outside SsoSessions.authenticate',
        'LiveSessions.found outside the session-row readers',
        'ProvenCharacter.fromProof on a value verify did not make',
      ]);
    });

    test('a same-named reader outside its file and class fails', () {
      const reader = r'''
final class Elsewhere {
  Future<void> _select(Session session, SessionKey key) async {
    final found = LiveSessions.found(session, key);
  }
  Future<void> authenticate(Session session) async {
    final info = AuthenticationInfo('1', {});
  }
}
''';
      for (final path in [
        'lib/src/esi/elsewhere.dart',
        'lib/src/esi/sso_sessions.dart',
      ]) {
        expect(
          _check({path: reader}).map((f) => f.detail),
          containsAll([
            'LiveSessions.found outside the session-row readers',
            'AuthenticationInfo outside SsoSessions.authenticate',
          ]),
          reason: path,
        );
      }
    });

    test('a key holder that reaches a handle or an inferred local fails', () {
      final findings = _one(r'''
Future<void> read(PrivacyScope scope, Session session, Database db) async {
  final inferred = session;
  await session.db.transaction((tx) async {
    await OwnRead.run(session, scope.readKey(), (key) async {
      await key.query('SELECT 1');
      await session.db.unsafeQuery('SELECT 1');
      await db.unsafeQuery('SELECT 1', transaction: tx);
      return inferred;
    });
  });
}
Future<void> helper(OwnKey key, Opener open) async {
  await key.query('SELECT 1');
}
''').map((f) => f.detail);
      expect(findings, [
        'an OwnRead callback runs unsafeQuery on another runner',
        'an OwnRead callback reaches .db',
        'an OwnRead callback reaches the Session session',
        'an OwnRead callback runs unsafeQuery on another runner',
        'an OwnRead callback reaches the Database db',
        'an OwnRead callback reaches the untyped parameter tx',
        'an OwnRead callback reaches the inferred local inferred',
        'helper takes a Opener',
      ]);
    });

    test('a key holder that names Serverpod or a handle field fails', () {
      final findings = _one(r'''
final class Reader {
  final Session _session;
  Future<void> read(OwnKey key) async {
    final Serverpod pod = Serverpod.instance;
    await key.query('SELECT 1');
    _session.log('x');
  }
}
''').map((f) => f.detail);
      expect(findings, [
        'read names Serverpod',
        'read names Serverpod',
        'read reaches the Session field _session',
      ]);
    });

    test('a proven key used with other verified claims fails', () {
      final findings = _one(r'''
Future<void> link(Session session, LiveViewer source, ProvenCharacter proven, CcpVerifiedIdentity claims) async {
  final other = claims;
  await PrivacyScopes.mutateProven<Linked>(session, 'link', proven, source, (open, proven) async {
    await write(open, claims);
    await write(open, other);
    return commit(Linked());
  });
}
Future<void> write(Opener open, CcpVerifiedIdentity claims) async {}
''').map((f) => f.detail);
      expect(findings, [
        'link takes verified claims besides the key',
        'a mutateProven callback reaches outer verified claims claims',
        'a mutateProven callback reaches the inferred local other',
        'write takes verified claims with an opener',
      ]);
    });

    test('a stored viewer or key, or an attempt map walk, fails', () {
      final findings = _one(r'''
final class _Attempt {
  final ProvenCharacter? proven = null;
}
final class Route {
  LiveViewer? viewer;
  final OwnKey? key = null;
  final ({int a, OwnKey k})? pair = null;
  @AttemptSlot(_Attempt)
  final _a = <String, _Attempt>{};
  void walk() {
    for (final attempt in _a.values) {}
    _a.forEach((k, v) {});
  }
}
''').map((f) => f.detail);
      expect(findings, [
        'field viewer holds a scope, credential or key',
        'field key holds a scope, credential or key',
        'field pair holds a scope, credential or key',
        'reads the attempt map _a by values',
        'reads the attempt map _a by forEach',
      ]);
    });

    test('a key used only inside its run, value classes and sweeps pass', () {
      expect(
        _one(r'''
final class Carrier {
  const Carrier(this.viewer);
  final LiveViewer viewer;
}
final class _Attempt {
  final ProvenCharacter? proven = null;
}
final class Route {
  @AttemptSlot(_Attempt)
  final _a = <String, _Attempt>{};
  Future<int?> read(PrivacyScope scope, Session session, int character) async {
    final int id = character;
    final run = await OwnRead.run(session, scope.readKey(), (key) async {
      final rows = await key.query('SELECT 1 WHERE c = @c', parameters: {'c': id});
      return rows.length;
    });
    _a.remove('x');
    return _a.containsKey('y') ? null : 1;
  }
  void _sweepExpired() {
    for (final attempt in _a.values) {}
  }
}
'''),
        isEmpty,
      );
    });
  });

  test('production-shaped fixtures pass', () {
    expect(
      _check({
        // The live-session resolver, route totals and roster labels.
        'lib/src/esi/sso_sessions.dart': r'''
final class SsoSessions {
  Future<PrivacyScope?> resolve(Session session, Transaction tx, String digest) =>
      PrivacyScopes.resolve(session, tx, (open) => _live(open, digest, 'viewer'));

  Future<LiveViewer?> _live(Opener open, String digest, String endpoint) async {
    final rows = await open.session.db.unsafeQuery(
      'SELECT s."accountId", s.id FROM esi_session AS s WHERE s.digest = @d',
      parameters: QueryParameters.named({'d': digest}),
      transaction: open.transaction,
    );
    return rows.isEmpty ? null : (account: 1, session: 2);
  }

  Future<void> touch(Session session, String digest) =>
      SessionActivity.sample(session, (open) async {
        await open.session.db.unsafeExecute(
          'UPDATE esi_session SET "lastUsedAt" = now() WHERE digest = @d',
          parameters: QueryParameters.named({'d': digest}),
          transaction: open.transaction,
        );
      });

  Future<Map<String, Object?>?> signIn(Session session, claims) async {
    final issued = await Issuance.run(session, 'esi-sso: sign-in', (open) async {
      open.afterCommit(() async => queue(claims));
      return IssuedCredential({'bearer': 'x'});
    });
    return issued == null ? null : Delivery.issue(session, issued);
  }
}
''',
        'lib/src/esi/esi_call_log_endpoint.dart': r'''
final class EsiCallLogEndpoint extends Endpoint {
  Future<EsiRouteCountPage> routeCounts(Session session) async {
    final sealed = await Aggregates.compute(session, tx, (open) async => [
      AccountsAggregate(EsiRouteCount(operation: 'a', total: 1, errors: 0), eligibleAccounts: 6),
      const PublicAggregate(1),
    ]);
    return Delivery.status(EsiRouteCountPage(
      status: 'ok',
      rows: Delivery.release(sealed, PrivacyThreshold.forPod(session.serverpod)),
    ));
  }
  Future<EsiCallLogPage> ownRows(Session session, PrivacyScope scope) async =>
      Delivery.scoped(scope, EsiCallLogPage(status: 'ok', rows: []));
}
''',
        // The affiliation sweep through to the administrator's report.
        'lib/src/affiliation/affiliation_runtime.dart': r'''
final class AffiliationRuntime {
  SweepPhase _phase = SweepPhase.idle;
  Future<void> sweep(Session session, BackgroundWork work, EsiClient client) async {
    _phase = SweepPhase.running;
    try {
      final end = await Internal.run(work, 'affiliation: sweep', (open) async {
        var issues = 0;
        final rows = await open.session.db.unsafeQuery(
          'SELECT id, "characterId" FROM esi_identity ORDER BY id',
          transaction: open.transaction,
        );
        final reply = await client.postCharactersAffiliation(body: [1]);
        if (reply == null) issues++;
        return commit(issues == 0 ? SweepEnd.completed : SweepEnd.withIssues);
      });
      _phase = SweepPhase.done;
    } on InternalRunFailed {
      _phase = SweepPhase.failed;
    }
  }
}
final class InstallAdminEndpoint extends Endpoint {
  Future<AffiliationSweepReport> sweepReport(Session session) async =>
      Delivery.public(AffiliationSweepReport(phase: runtime.phase));
}
''',
        // Remote sign-out, main selection and unlink.
        'lib/src/esi/member_accounts.dart': r'''
final class MemberAccounts {
  final CcpJwtVerifier _verifier;
  Future<MemberAccountStatus> change(PrivacyScope scope, int character) async {
    final own = scope.own(character);
    if (own == null) return MemberAccountStatus.refused;
    return Delivery.outcome<MemberAccountStatus>(
      await scope.mutate<MemberAccountStatus>('esi-sso: account change', own, (open) async {
        open.beginWrite();
        final rows = await open.session.db.unsafeQuery(
          'SELECT id FROM esi_identity WHERE "characterId" = @c FOR UPDATE',
          transaction: open.transaction,
        );
        if (rows.isEmpty) return abort(MemberAccountStatus.refused);
        return commit(MemberAccountStatus.changed);
      }),
    );
  }
  Future<Linked> link(Session session, String token, LiveViewer source) async {
    final claims = await _verifier.verify(token);
    final proven = ProvenCharacter.fromProof(claims, now: now(), source: null)!;
    final sealed = await PrivacyScopes.mutateProven<Linked>(
      session, 'esi-sso: link', proven, source, (open, proven) async {
        try {
          await open.session.db.unsafeExecute(
            'UPDATE esi_identity SET "accountId" = @a',
            transaction: open.transaction,
          );
        } on DatabaseQueryException {
          return abort(Linked());
        }
        return commit(Linked());
      },
      onForeignKeyViolation: Linked(),
    );
    return Delivery.outcome(sealed);
  }
}
''',
        // The assignment search, Add, Remove and the last-administrator
        // refusal.
        'lib/src/access_control/access_group_store.dart': r'''
final class AccessGroupStore {
  Future<AccessMutation> add(AssignmentPermit permit, ReferenceContext context, String selection) async {
    final run = await AssignmentCommand.run(
      permit: permit, context: context, selection: selection,
      callback: (open, target, assignment) async {
        final rows = await open.session.db.unsafeQuery(
          'SELECT 1 FROM access_group_member WHERE "groupId" = @g',
          transaction: open.transaction,
        );
        return commit(rows.length);
      },
    );
    return Delivery.assignment(run.assignment, AccessMutation(status: 'refused'));
  }
  Future<GroupSearch> search(AssignmentScope assignment) async =>
      Delivery.assignment(assignment, GroupSearch(matches: [assignment.match(name: 'a', portrait: 'p', assigned: false)]));
}
''',
      }),
      isEmpty,
      reason: 'a passing fixture is a finding',
    );
  });

  test('the server tree has no finding', () {
    final findings = checkTree(_real.tree, _real.facts);
    expect(
      findings,
      isEmpty,
      reason:
          '${findings.length} findings:\n'
          '${findings.map((f) => '  $f').join('\n')}',
    );
  });
}
