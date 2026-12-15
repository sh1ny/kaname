import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

const _gate = 'lib/src/access_control/capability_gate.dart';
const _groups = 'lib/src/access_control/access_group_store.dart';
const _install = 'lib/src/access_control/install_admin_reads.dart';
const _bootstrap = 'lib/src/access_control/access_bootstrap.dart';
const _signIn = 'lib/src/esi/sso_sessions.dart';
const _jobs = 'lib/src/static_data/admin_admission.dart';
const _jobStore = 'lib/src/static_data/admin_operation_store.dart';
const _jobSettler = 'lib/src/static_data/admin_operation_settler.dart';
const _setting = 'lib/src/static_data/auto_update_setting_writer.dart';
const _totals = 'lib/src/esi/esi_call_log_endpoint.dart';
const _callLog = 'lib/src/esi/esi_call_log_store.dart';
const _grantOwners = {_gate, _groups, _bootstrap};
const _repositoryReads = {'find', 'findFirstRow', 'findById', 'count'};
const _admissionEffects = {
  'insertAdmittedAdminOperation': _jobs,
  '_answerAfterLookup': _jobs,
  '_protectedSettingWrite': _setting,
  '_admittedTotals': _totals,
  '_groupPage': _groups,
  '_peoplePage': _groups,
  '_assignmentMatches': _groups,
  '_assignmentPage': _groups,
  '_admittedPolicy': _install,
  '_admittedSweep': _install,
};
const _ownedCalls = {
  'claimInitialAdministrator': _signIn,
  'countsForSeal': _totals,
  '_pageForSeal': _totals,
  '_compute': _totals,
};

void main() {
  test('A protected operation bypasses the common check', () {
    expect(
      _check(_totals, '''
      Future<void> read() async {
        final answer = await gate.authorize(session, auth, esiRouteTotalsCapability,
          run: (permit) => permit.accountId);
        await _admittedTotals(session, previouslySavedPermit);
      }
      '''),
      ['$_totals: _admittedTotals without its live admission'],
    );
    expect(
      _check(_totals, '''
      Future<void> read() async => gate.authorize(session, auth, esiRouteTotalsCapability,
        run: (permit) => _admittedTotals(session, permit));
      '''),
      isEmpty,
    );
    expect(
      _check(_install, '''
      Future<void> read() async => _admittedPolicy(pod, previouslySavedPermit, kind, after);
      '''),
      ['$_install: _admittedPolicy without its live admission'],
    );
    expect(
      _check(_install, '''
      Future<void> read() async => gate.authorize(session, auth, accessAdminCapability,
        run: (permit) => _admittedSweep(pod, permit));
      '''),
      isEmpty,
    );
    expect(
      _check('lib/foreign.dart', '''
      final x = Scope.admin;
      final y = AccessGroupGrantRow.db;
      final z = db.unsafeQuery('SELECT * FROM access_' 'group_manager');
      '''),
      unorderedEquals([
        'lib/foreign.dart: former admin scope',
        'lib/foreign.dart: access assignment storage',
      ]),
    );
    expect(
      _check(
        _jobStore,
        'void work() => insertAdmittedAdminOperation(s, tx, k, previous);',
      ),
      ['$_jobStore: insertAdmittedAdminOperation without its live admission'],
    );
    expect(
      _check(_callLog, 'void work() => countsForSeal(s, previous, end);'),
      ['$_callLog: countsForSeal outside its owning module'],
    );
    expect(
      _check(_setting, '''
      void bypass() => SdeSettingWrite.db.insertRow(s, row);
      '''),
      ['$_setting: setting write outside its admitted effect'],
    );
    expect(
      _check(_groups, '''
      void work() => _setEdge(s, tx, oldPermit, group, account, kind, assigned);
      '''),
      ['$_groups: _setEdge without its live admission'],
    );
    expect(
      _check(_groups, '''
      void work() => _write(session, capability,
        run: (tx, gate, permit, group, account) =>
          _setEdge(session, tx, permit, group, account, kind, assigned));
      '''),
      isEmpty,
    );
    expect(
      _check(_groups, '''
      void _write() => run(tx, gate, oldPermit, group, account);
      '''),
      ['$_groups: group mutation callback without its live admission'],
    );
  });

  test('Protected repositories cannot accept unadmitted writes', () {
    const outside = 'lib/src/foreign.dart';
    expect(
      _check(outside, '''
      void work() => api.SdeSettingWrite.db.updateById(session, id, fields);
      '''),
      ['$outside: setting write outside its admitted effect'],
    );
    expect(
      _check(outside, '''
      void work() => SdeAdminOperation.db.insertRow(session, job);
      '''),
      ['$outside: job write outside its admitted effect or settlement'],
    );
    expect(
      _check(outside, '''
      final jobs = SdeAdminOperation.db;
      '''),
      ['$outside: job write outside its admitted effect or settlement'],
    );
    expect(
      _check(outside, '''
      void work() => SdeAdminOperation.db.findById(session, id);
      '''),
      isEmpty,
    );
  });

  test('Direct static-data writes require a preceding permit check', () {
    for (final (path, method, write, message) in [
      (
        _setting,
        '_protectedSettingWrite',
        'await SdeSettingWrite.db.insertRow(s, row);',
        'setting write outside its admitted effect',
      ),
      (
        _jobStore,
        'insertAdmittedAdminOperation',
        "await s.db.unsafeQuery('INSERT INTO sde_admin_operation VALUES (1)');",
        'job insert outside its admitted effect or settlement',
      ),
    ]) {
      const check = 'permit.require(staticDataAdminCapability);';
      for (final body in [write, '$write $check']) {
        expect(
          _check(
            path,
            'Future<void> $method(CapabilityAdmission permit) async { $body }',
          ),
          ['$path: $message'],
        );
      }
      expect(
        _check(
          path,
          'Future<void> $method(CapabilityAdmission permit) async { $check $write }',
        ),
        isEmpty,
      );
    }
    const recovery =
        "await tx.execute('INSERT INTO sde_admin_operation VALUES (1)');";
    expect(
      _check(
        _jobSettler,
        'Future<void> _endUnknownInsert() async { $recovery }',
      ),
      isEmpty,
    );
    expect(_check(_jobSettler, 'Future<void> bypass() async { $recovery }'), [
      '$_jobSettler: job insert outside its admitted effect or settlement',
    ]);
  });

  test('a saved permit does not authorize an assignment page', () {
    expect(
      _check(_groups, '''
        void copy() => _peoplePage(s, tx, gate, saved, true, group, role, null, refs);
      '''),
      ['$_groups: _peoplePage without its live admission'],
    );
  });

  test('Group owners cannot write around the admitted mutation callback', () {
    for (final source in [
      '''
      void bypass() => AccessGroupRow.db.updateRow(session, group);
      ''',
      '''
      void bypass() {
        final members = AccessGroupMemberRow.db;
        members.deleteWhere(session);
      }
      ''',
      '''
      Future<void> bypass() async {
        await gate.authorize(session, auth, accessAdminCapability, run: (_) {});
        await session.db.unsafeExecute('DELETE FROM access_group_manager');
      }
      ''',
      r"""
      Future<void> bypass(kind) async {
        final table = _table(kind);
        await session.db.unsafeExecute('DELETE FROM $table');
      }
      """,
      '''
      void bypass() => _write(session, capability,
        run: (tx, gate, permit, group, account) async {
          await AccessGroupRow.db.updateRow(session, group, transaction: tx);
          await session.db.unsafeExecute('DELETE FROM access_group_grant',
            transaction: tx);
        });
      ''',
      '''
      void bypass() => _write(session, capability,
        run: (tx, gate, permit, group, account) async {
          if (verify) permit.require(capability);
          await session.db.unsafeExecute('DELETE FROM access_group_grant',
            transaction: tx);
          permit.require(capability);
        });
      ''',
    ]) {
      expect(_check(_groups, source), [
        '$_groups: group write outside its admitted effect',
      ], reason: source);
    }
    expect(
      _check(_bootstrap, '''
      void bypass() => AccessGroupMemberRow.db.insertRow(s, member);
      '''),
      ['$_bootstrap: group write outside its admitted effect'],
    );
    expect(
      _check(_groups, '''
      void edit() => _write(session, capability,
        run: (tx, gate, permit, group, account) async {
          permit.require(capability, groupId: group.id);
          await AccessGroupRow.db.updateRow(session, group, transaction: tx);
          await session.db.unsafeExecute('DELETE FROM access_group_grant',
            transaction: tx);
        });
      '''),
      isEmpty,
    );
  });

  test(
    'Production access storage and protected effects have one authority',
    () {
      final server = p.normalize(p.absolute('../../server/kaname_server'));
      final findings = <String>[];
      for (final file in Directory(
        p.join(server, 'lib'),
      ).listSync(recursive: true).whereType<File>()) {
        if (!file.path.endsWith('.dart')) continue;
        final relative = p.split(p.relative(file.path, from: server)).join('/');
        if (relative.startsWith('lib/src/generated/')) continue;
        findings.addAll(_check(relative, file.readAsStringSync()));
      }
      expect(findings, isEmpty, reason: findings.join('\n'));
    },
  );
}

Set<String> _check(String path, String source) {
  final visitor = _Boundary(path);
  parseString(content: source, throwIfDiagnostics: false).unit.accept(visitor);
  return visitor.findings;
}

final class _Boundary extends RecursiveAstVisitor<void> {
  _Boundary(this.path);
  final String path;
  final findings = <String>{};
  static final _grantModel = RegExp(
    r'^AccessGroup(?:Grant|Manager|Member)?Row(?:Table)?$',
  );
  static final _grantTable = RegExp(
    r'\baccess_group(?:_grant|_manager|_member)?\b',
    caseSensitive: false,
  );
  static final _sqlMutation = RegExp(
    r'\b(?:INSERT\s+INTO|UPDATE|DELETE\s+FROM)\s+"?(sde_setting_write|sde_admin_operation)\b',
    caseSensitive: false,
  );
  static final _groupMutation = RegExp(
    r'\b(?:INSERT\s+INTO|UPDATE|DELETE\s+FROM|MERGE\s+INTO|TRUNCATE(?:\s+TABLE)?)\s+(?:public\.)?"?access_group(?:_grant|_manager|_member)?\b',
    caseSensitive: false,
  );
  static final _dynamicWriteTarget = RegExp(
    r'\b(?:INSERT\s+INTO|UPDATE|DELETE\s+FROM|MERGE\s+INTO|TRUNCATE(?:\s+TABLE)?)\s+"?$',
    caseSensitive: false,
  );

  void _report(String detail) => findings.add('$path: $detail');

  void _model(String name) {
    if (!_grantOwners.contains(path) && _grantModel.hasMatch(name)) {
      _report('access assignment storage');
    }
  }

  void _sql(String? text, AstNode node) {
    if (text == null) return;
    if (!_grantOwners.contains(path) && _grantTable.hasMatch(text)) {
      _report('access assignment storage');
    }
    if (_grantOwners.contains(path) &&
        (_groupMutation.hasMatch(text) ||
            (node is StringInterpolation &&
                _dynamicWriteTarget.hasMatch(text))) &&
        !_groupWriter(node)) {
      _report('group write outside its admitted effect');
    }
    for (final match in _sqlMutation.allMatches(text)) {
      final table = match.group(1)!.toLowerCase();
      if (table == 'sde_setting_write' && !_settingWriter(node)) {
        _report('setting write outside its admitted effect');
      }
      if (table == 'sde_admin_operation' &&
          match.group(0)!.toUpperCase().startsWith('INSERT') &&
          !_jobWriter(node)) {
        _report('job insert outside its admitted effect or settlement');
      }
    }
  }

  bool _settingWriter(AstNode node) =>
      path == _setting &&
      _member(node) == '_protectedSettingWrite' &&
      _checkedBeforeEffect(node, 'permit');

  bool _groupWriter(AstNode node) {
    if (path == _bootstrap) return _member(node) == 'claimInitialAdministrator';
    if (path != _groups) return false;
    final permit = _member(node) == '_setEdge'
        ? 'permit'
        : _admissionParameter(
                node,
                gateMethod: '_write',
                arity: 5,
                permitIndex: 2,
              ) ??
              _admissionParameter(
                node,
                gateMethod: '_command',
                arity: 6,
                permitIndex: 2,
              );
    return permit != null && _checkedBeforeEffect(node, permit);
  }

  bool _checkedBeforeEffect(AstNode effect, String permit) {
    var child = effect;
    for (var parent = child.parent; parent != null; parent = child.parent) {
      // Require a direct check in the outer function body. A conditional
      // check, a check in a nested function, or one after the write cannot
      // guard the effect.
      if (parent case Block(:final statements)
          when parent.parent is BlockFunctionBody) {
        for (final statement in statements) {
          if (identical(statement, child)) break;
          if (statement
              case ExpressionStatement(
                expression: MethodInvocation(
                  target: SimpleIdentifier(name: final receiver),
                  methodName: SimpleIdentifier(name: 'require'),
                ),
              )
              when receiver == permit) {
            return true;
          }
        }
        return false;
      }
      if (parent is FunctionBody) return false;
      child = parent;
    }
    return false;
  }

  bool _jobWriter(AstNode node) => switch ((path, _member(node))) {
    (_jobStore, 'insertAdmittedAdminOperation') => _checkedBeforeEffect(
      node,
      'permit',
    ),
    // This recovery only settles an insert already dispatched or uncertain.
    (_jobSettler, '_endUnknownInsert') => true,
    _ => false,
  };

  void _repository(String? model, Expression access) {
    final group = model != null && _grantModel.hasMatch(model);
    if (!group && model != 'SdeSettingWrite' && model != 'SdeAdminOperation') {
      return;
    }
    final parent = access.parent;
    // Only named read APIs may use the repository outside the admitted writer.
    // A tear-off or alias must not hide a mutation from this check.
    if (parent is MethodInvocation &&
        identical(parent.target, access) &&
        _repositoryReads.contains(parent.methodName.name)) {
      return;
    }
    if (group &&
        _grantOwners.contains(path) &&
        (parent is! MethodInvocation ||
            !identical(parent.target, access) ||
            !_groupWriter(access))) {
      _report('group write outside its admitted effect');
    }
    if (model == 'SdeSettingWrite' && !_settingWriter(access)) {
      _report('setting write outside its admitted effect');
    }
    if (model == 'SdeAdminOperation' && !_jobWriter(access)) {
      _report('job write outside its admitted effect or settlement');
    }
  }

  String? _member(AstNode node) {
    for (var parent = node.parent; parent != null; parent = parent.parent) {
      if (parent is MethodDeclaration) return parent.name.lexeme;
      if (parent is FunctionDeclaration) return parent.name.lexeme;
    }
    return null;
  }

  @override
  void visitNamedType(NamedType node) {
    _model(node.name.lexeme);
    super.visitNamedType(node);
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) => _model(node.name);

  @override
  void visitSimpleStringLiteral(SimpleStringLiteral node) =>
      _sql(node.value, node);

  @override
  void visitAdjacentStrings(AdjacentStrings node) {
    _sql(node.stringValue, node);
    super.visitAdjacentStrings(node);
  }

  @override
  void visitStringInterpolation(StringInterpolation node) {
    for (final element in node.elements) {
      if (element is InterpolationString) _sql(element.value, node);
    }
    super.visitStringInterpolation(node);
  }

  @override
  void visitPrefixedIdentifier(PrefixedIdentifier node) {
    if (node.prefix.name == 'Scope' && node.identifier.name == 'admin') {
      _report('former admin scope');
    }
    if (node.identifier.name == 'db') _repository(node.prefix.name, node);
    super.visitPrefixedIdentifier(node);
  }

  @override
  void visitPropertyAccess(PropertyAccess node) {
    if (node.propertyName.name == 'admin' &&
        node.target.toString().split('.').last == 'Scope') {
      _report('former admin scope');
    }
    if (node.propertyName.name == 'db') {
      final model = switch (node.target) {
        SimpleIdentifier(:final name) => name,
        PrefixedIdentifier(identifier: SimpleIdentifier(:final name)) => name,
        _ => null,
      };
      _repository(model, node);
    }
    super.visitPropertyAccess(node);
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    if (node.constructorName.type.name.lexeme == 'Scope' &&
        node.argumentList.arguments.any(
          (arg) => arg is StringLiteral && arg.stringValue == 'admin',
        )) {
      _report('former admin scope');
    }
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final method = node.methodName.name;
    final admittedOwner = _admissionEffects[method];
    if (admittedOwner != null &&
        (path != admittedOwner ||
            !(method == '_peoplePage' &&
                    _usesAdmission(
                      node,
                      gateMethod: '_command',
                      arity: 6,
                      permitIndex: 2,
                    ) ||
                (method == '_groupPage' ||
                        method == '_peoplePage' ||
                        method == '_assignmentMatches'
                    ? _usesAdmission(node, gateMethod: '_admit', arity: 2)
                    : _usesAdmission(node))))) {
      _report('$method without its live admission');
    }
    final owner = _ownedCalls[method];
    if (owner != null && path != owner) {
      _report('$method outside its owning module');
    }
    if (method == 'claimInitialAdministrator' &&
        path == _signIn &&
        _member(node) != '_signIn') {
      _report('bootstrap claim outside ordinary sign-in');
    }
    if (method == '_setEdge' &&
        (path != _groups ||
            !_usesAdmission(
              node,
              gateMethod: '_write',
              arity: 5,
              permitIndex: 2,
            ))) {
      _report('_setEdge without its live admission');
    }
    if (path == _groups &&
        method == 'run' &&
        _member(node) == '_admit' &&
        !_usesAdmission(node)) {
      _report('group read callback without its live admission');
    }
    if (path == _groups &&
        method == 'run' &&
        ((_member(node) == '_write' && !_usesAdmission(node)) ||
            (_member(node) == '_command' &&
                !_usesAdmission(node, gateMethod: '_admit', arity: 2)))) {
      _report('group mutation callback without its live admission');
    }
    super.visitMethodInvocation(node);
  }

  bool _usesAdmission(
    MethodInvocation effect, {
    String gateMethod = 'authorize',
    int arity = 1,
    int permitIndex = 0,
  }) {
    final name = _admissionParameter(
      effect,
      gateMethod: gateMethod,
      arity: arity,
      permitIndex: permitIndex,
    );
    return name != null &&
        effect.argumentList.arguments.any(
          (argument) => argument is SimpleIdentifier && argument.name == name,
        );
  }

  String? _admissionParameter(
    AstNode node, {
    required String gateMethod,
    required int arity,
    required int permitIndex,
  }) {
    for (var parent = node.parent; parent != null; parent = parent.parent) {
      if (parent is! FunctionExpression) continue;
      final parameters = parent.parameters?.parameters;
      final name = parameters?.length == arity
          ? parameters![permitIndex].name?.lexeme
          : null;
      final argument = parent.parent;
      if (name == null ||
          argument is! NamedArgument ||
          argument.name.lexeme != 'run') {
        return null;
      }
      final invocation = argument.parent?.parent;
      return invocation is MethodInvocation &&
              invocation.methodName.name == gateMethod
          ? name
          : null;
    }
    return null;
  }
}
