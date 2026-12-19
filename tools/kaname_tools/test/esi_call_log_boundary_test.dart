import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  test('recognizes ORM and raw SQL access without flagging scoped reads', () {
    expect(
      _references('''
        Future<void> fetch(EsiCallLogRow row) async {
          await db.query('SELECT * FROM esi_' 'call_log_entry');
          final table = generated.EsiCallLogRowTable();
          final all = await generated.EsiCallLogRow.db.find(session);
        }
      '''),
      {'EsiCallLogRow', 'EsiCallLogRowTable', 'esi_call_log_entry'},
    );
    expect(
      _references('''
      // EsiCallLogRow is private. Don't query esi_call_log_entry here.
      final rows = await EsiCallLogStore().ownRows(session, viewer);
    '''),
      isEmpty,
    );
  });

  test(
    'production protects the call-log and own-roster storage boundaries',
    () {
      final server = p.normalize(p.absolute('../../server/kaname_server'));
      final violations = <String>[];
      for (final directory in ['lib', 'bin']) {
        final sources = Directory(p.join(server, directory));
        for (final file
            in sources
                .listSync(recursive: true, followLinks: false)
                .whereType<File>()) {
          if (!file.path.endsWith('.dart')) continue;
          final relative = p
              .split(p.relative(file.path, from: server))
              .join('/');
          if (relative.startsWith('lib/src/generated/')) continue;
          violations.addAll(_violations(relative, file.readAsStringSync()));
        }
      }
      expect(violations, isEmpty, reason: violations.join('\n'));
    },
  );

  test('production member-state delivery cannot bypass the own-roster scope', () {
    expect(
      _violations('lib/src/esi/unscoped_endpoint.dart', '''
        Future<void> bypass(Session session) async {
          await session.db.unsafeQuery('SELECT * FROM character_' 'affiliation');
          await generated.CharacterAffiliationRow.db.find(session);
          await MemberStateReader.forPod(session.serverpod).readAccount(session);
          await AffiliationStore(session).read(5);
        }
      '''),
      unorderedEquals([
        'lib/src/esi/unscoped_endpoint.dart: unscoped character_affiliation access',
        'lib/src/esi/unscoped_endpoint.dart: unscoped CharacterAffiliationRow access',
        'lib/src/esi/unscoped_endpoint.dart: unscoped MemberStateReader access',
        'lib/src/esi/unscoped_endpoint.dart: unscoped AffiliationStore access',
      ]),
    );
    expect(
      _violations('lib/src/esi/member_roster_endpoint.dart', '''
      // The own-roster store owns character_affiliation delivery.
      await MemberRosterStore().read(session);
    '''),
      isEmpty,
    );
  });

  test(
    'assignment state does not become an unscoped rank or affiliation read',
    () {
      expect(
        _violations('lib/src/esi/unscoped_endpoint.dart', '''
        void copy() => gate.assignmentRank(permit, group);
      '''),
        ['lib/src/esi/unscoped_endpoint.dart: unscoped assignmentRank access'],
      );
      expect(
        _violations('lib/src/access_control/access_group_store.dart', '''
        void copy() {
          reader.boundRankFor('anyone');
          db.unsafeQuery('SELECT * FROM character_affiliation');
        }
      '''),
        unorderedEquals([
          'lib/src/access_control/access_group_store.dart: unscoped boundRankFor access',
          'lib/src/access_control/access_group_store.dart: unscoped character_affiliation access',
        ]),
      );
    },
  );

  test('rejects a raw affiliation read with an interpolated predicate', () {
    expect(
      _violations('lib/src/esi/unscoped_endpoint.dart', r'''
        Future<void> bypass(Session session, String predicate) async {
          await session.db.unsafeQuery(
            'SELECT * FROM character_' 'affiliation WHERE $predicate',
          );
        }
      '''),
      [
        'lib/src/esi/unscoped_endpoint.dart: unscoped character_affiliation access',
      ],
    );
  });
}

const _callLog = 'lib/src/esi/esi_call_log_store.dart';
const _affiliation = 'lib/src/affiliation/affiliation_store.dart';
const _state = 'lib/src/affiliation/member_state_reader.dart';
const _roster = 'lib/src/esi/member_roster_store.dart';
const _capabilityGate = 'lib/src/access_control/capability_gate.dart';
// The privacy module's owner-filtered fragments (ADR 0027, design D1).
const _fragments = 'lib/src/privacy/fragments.dart';
const _tables = {'esi_call_log_entry', 'character_affiliation'};
const _owners = {
  'EsiCallLogRow': {_callLog},
  'EsiCallLogRowTable': {_callLog},
  'esi_call_log_entry': {_callLog, _fragments},
  'CharacterAffiliationRow': {_affiliation},
  'CharacterAffiliationRowTable': {_affiliation},
  'character_affiliation': {_affiliation, _state, _roster, _fragments},
  'AffiliationStore': {
    _affiliation,
    'lib/src/affiliation/affiliation_runtime.dart',
  },
  'MemberStateReader': {
    _state,
    _roster,
    _capabilityGate,
    'lib/src/kaname_serverpod.dart',
  },
  'boundRankFor': {_state, _capabilityGate},
  'assignmentRank': {
    _capabilityGate,
    'lib/src/access_control/access_group_store.dart',
  },
  // The stream's send-time check reads its subjects as a projection
  // (privacy-scope design D4).
  'readExactProjection': {
    _capabilityGate,
    'lib/src/privacy/scoped_delivery.dart',
  },
};

Iterable<String> _violations(String relative, String source) sync* {
  for (final symbol in _references(source)) {
    if (!_owners[symbol]!.contains(relative)) {
      yield '$relative: unscoped $symbol access';
    }
  }
}

Set<String> _references(String source) {
  final visitor = _StorageReferences();
  parseString(content: source, throwIfDiagnostics: false).unit.accept(visitor);
  return visitor.found;
}

final class _StorageReferences extends RecursiveAstVisitor<void> {
  final found = <String>{};

  void _checkIdentifier(String name) {
    if (_owners.containsKey(name) && !_tables.contains(name)) found.add(name);
  }

  void _checkString(String? value) {
    if (value == null) return;
    final text = value.toLowerCase();
    for (final table in _tables) {
      if (text.contains(table)) found.add(table);
    }
  }

  @override
  void visitNamedType(NamedType node) {
    _checkIdentifier(node.name.lexeme);
    super.visitNamedType(node);
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) =>
      _checkIdentifier(node.name);

  @override
  void visitAdjacentStrings(AdjacentStrings node) {
    final literal = StringBuffer();
    for (final string in node.strings) {
      if (string case StringInterpolation(:final elements)) {
        for (final element in elements) {
          if (element case InterpolationString(:final value)) {
            literal.write(value);
          } else {
            // The expression breaks the run of statically known characters.
            _checkString(literal.toString());
            literal.clear();
          }
        }
      } else {
        literal.write(string.stringValue ?? '');
      }
    }
    _checkString(literal.toString());
    super.visitAdjacentStrings(node);
  }

  @override
  void visitSimpleStringLiteral(SimpleStringLiteral node) =>
      _checkString(node.value);

  @override
  void visitInterpolationString(InterpolationString node) =>
      _checkString(node.value);
}
