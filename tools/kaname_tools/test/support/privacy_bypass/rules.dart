/// The fifteen rules of the privacy bypass check (ADR 0027, design D2).
///
/// Each rule is one function. Rules 1 and 4 read the catalogue; the rest read
/// one source file at a time. Rule numbers match the list in design D2.
library;

import 'package:analyzer/dart/ast/ast.dart';

import 'ast.dart';
import 'catalogue_model.dart';
import 'tree.dart';

/// What a per-file rule reads.
final class Context {
  /// Creates the context of one check.
  const Context(this.tree, this.facts);

  /// The parsed tree.
  final Tree tree;

  /// The catalogue and model facts.
  final Facts facts;
}

Iterable<T> _all<T extends AstNode>(AstNode root) =>
    nodesWhere(root, (node) => node is T).cast<T>();

Iterable<MethodInvocation> _invocations(AstNode root) =>
    _all<MethodInvocation>(root);

/// Rule 1, catalogue: every table column and protocol model of the model
/// files has exactly one class in `catalogue.dart`, and no entry names
/// nothing.
List<Finding> catalogueRule(
  CatalogueModel model,
  ModelSchema schema, {
  Set<String>? declaredTypes,
}) {
  final findings = [...model.problems];
  final file = model.file.path;
  final seen = <String>{};
  for (final MapEntry(key: sql, value: table) in schema.tables.entries) {
    final name = model.enumOf(sql);
    final personal = name == null ? null : model.personal[name];
    final shared = name == null ? null : model.shared[name];
    if (personal == null && shared == null) {
      findings.add(
        Finding(table.path, 1, 1, 'table $sql has no catalogue entry'),
      );
      continue;
    }
    if (personal != null && shared != null) {
      findings.add(
        Finding(file, personal.line, 1, 'table $sql has two classes'),
      );
    }
    seen.add(name!);
    final classes = personal?.columns ?? shared!;
    for (final column in table.columns.difference(classes.keys.toSet())) {
      findings.add(
        Finding(table.path, 1, 1, 'column $sql.$column has no class'),
      );
    }
    for (final column in classes.keys.toSet().difference(table.columns)) {
      findings.add(
        Finding(
          file,
          personal?.line ?? 1,
          1,
          'entry $sql.$column names no column',
        ),
      );
    }
    for (final MapEntry(key: column, value: label) in classes.entries) {
      final fits = personal != null
          ? label == 'internal' ||
                label == 'steering' ||
                (label?.startsWith('personal:') ?? false)
          : label == 'org' || label == 'internal';
      if (label != null && !fits) {
        findings.add(
          Finding(
            file,
            personal?.line ?? 1,
            1,
            '$sql.$column is classed $label',
          ),
        );
      }
    }
  }
  for (final name in {...model.personal.keys, ...model.shared.keys}) {
    if (!seen.contains(name)) {
      findings.add(
        Finding(
          file,
          model.personal[name]?.line ?? 1,
          1,
          'catalogue table $name names no table',
        ),
      );
    }
  }
  for (final MapEntry(key: name, value: entry) in schema.models.entries) {
    if (!model.models.containsKey(name)) {
      findings.add(
        Finding(entry.path, 1, 1, '${entry.kind} $name has no catalogue entry'),
      );
    }
  }
  for (final name in model.models.keys) {
    if (!schema.models.containsKey(name)) {
      findings.add(Finding(file, 1, 1, 'catalogue model $name names no model'));
    }
  }
  if (declaredTypes != null) {
    for (final name in model.serverOutcomes.difference(declaredTypes)) {
      findings.add(Finding(file, 1, 1, 'outcome $name names no type'));
    }
  }
  return findings;
}

/// Rule 4, fragment filters: every fragment holds each condition of its
/// table's visibility predicate and selects no internal column.
///
/// Key fragments (`ownFragment`, design D14) hold the same conditions for
/// `@own_account`, may also select `steering` columns, and may project the
/// holder's `proofDigest` only as `proofMatches` against `@own_proof`; no
/// other secret column at all.
List<Finding> fragmentRule(CatalogueModel model) {
  final scope = _fragments(model, model.fragments, own: false);
  final seen = {for (final f in scope) f.detail};
  return [
    ...scope,
    // A key fragment derived from a scope fragment repeats its findings.
    for (final f in _fragments(model, model.ownFragments, own: true))
      if (!seen.contains(f.detail)) f,
  ];
}

List<Finding> _fragments(
  CatalogueModel model,
  Map<String, String> fragments, {
  required bool own,
}) {
  final findings = <Finding>[];
  const path = 'lib/src/privacy/fragments.dart';
  final kind = own ? 'key fragment' : 'fragment';
  final owner = own ? '@own_account' : '@scope_account';
  for (final MapEntry(key: table, value: entry) in model.personal.entries) {
    final sql = fragments[table];
    if (sql == null) {
      findings.add(Finding(path, 1, 4, 'table $table has no $kind'));
      continue;
    }
    final text = sql.replaceAll(RegExp(r'\s+'), ' ');
    final foreign = own ? '@scope_' : '@own_';
    if (text.contains(foreign)) {
      findings.add(Finding(path, 1, 4, '$kind $table binds $foreign'));
    }
    for (final condition in entry.conditions) {
      for (final needle in _required(model, condition, owner)) {
        if (!text.contains(needle)) {
          findings.add(
            Finding(
              path,
              1,
              4,
              '$kind $table lacks ${condition.kind}: expected `$needle`',
            ),
          );
        }
      }
    }
    final select = RegExp(r'SELECT (.*?) FROM ').firstMatch(text)?.group(1);
    for (final item in _split(select ?? '')) {
      final column = RegExp(r'^t\."(\w+)"$').firstMatch(item)?.group(1);
      final fact = RegExp(r'^t\."(\w+)" IS NOT NULL AS "(\w+)"$')
          .firstMatch(item);
      final proof = RegExp(
        r'^COALESCE\(t\."(\w+)" = @own_proof::text, false\) AS "proofMatches"$',
      ).firstMatch(item);
      if (column != null) {
        final label = entry.columns[column];
        if (label == null) {
          findings.add(
            Finding(path, 1, 4, '$table selects uncatalogued $column'),
          );
        } else if (label == 'internal' || (label == 'steering' && !own)) {
          findings.add(Finding(path, 1, 4, '$table selects $label $column'));
        }
      } else if (fact != null && entry.facts[fact.group(2)] == fact.group(1)) {
        continue;
      } else if (own &&
          proof != null &&
          table == 'esiHolderAssignment' &&
          proof.group(1) == 'proofDigest') {
        continue;
      } else {
        findings.add(Finding(path, 1, 4, '$table selects `$item`'));
      }
    }
  }
  return findings;
}

List<String> _required(
  CatalogueModel model,
  Condition condition,
  String owner,
) {
  final a = condition.arguments;
  String through(String? enumName) =>
      model.sqlNames['PersonalTable.$enumName'] ?? '?';
  return switch (condition.kind) {
    'OwnerColumn' => ['t."${a['0']}" = $owner'],
    'OwnerJoin' => [
      'FROM ${through(a['through'])} AS o',
      'o."${a['throughColumn']}" = t."${a['column']}"',
      'o."accountId" = $owner',
    ],
    'CharacterLinked' => [
      'FROM esi_identity AS o',
      'o."characterId" = t."${a['0']}"',
      'o."accountId" = $owner',
    ],
    'CharacterUnblocked' => ['NOT o."blocked"'],
    'SameOwnershipGeneration' => ['o."ownershipGeneration" = t."${a['0']}"'],
    'SameEveOwner' => ['o."owner" = t."${a['0']}"'],
    _ => ['<unknown condition ${condition.kind}>'],
  };
}

List<String> _split(String list) {
  final items = <String>[];
  var depth = 0;
  var start = 0;
  for (var i = 0; i < list.length; i++) {
    final c = list[i];
    if (c == '(') depth++;
    if (c == ')') depth--;
    if (c == ',' && depth == 0) {
      items.add(list.substring(start, i).trim());
      start = i + 1;
    }
  }
  items.add(list.substring(start).trim());
  return items;
}

/// Rules 2 and 3, personal tables and unresolvable SQL: SQL that names a
/// personal table, and SQL the check cannot read, outside `fragments.dart`,
/// an entry point's callback and a function with an `Opener` parameter. The
/// privacy module is the trusted side of both.
List<Finding> sqlRules(Context context, SourceFile file) {
  if (file.isPrivacy) return const [];
  final findings = <Finding>[];
  for (final node in _invocations(file.unit)) {
    final call = callOf(node)!;
    final argument = sqlArgument(call);
    if (argument == null || zoneOf(node) != null) continue;
    final sql = resolveSql(context.tree, argument);
    final text = sql.text.toString();
    for (final table in context.facts.personalSql) {
      if (RegExp('\\b$table\\b', caseSensitive: false).hasMatch(text)) {
        findings.add(
          file.find(node, 2, '${call.name} names personal table $table'),
        );
      }
    }
    for (final hole in sql.holes) {
      if (hole.kind == HoleKind.personalName) {
        findings.add(
          file.find(node, 2, '${call.name} names personal table ${hole.table}'),
        );
      }
    }
    for (final hole in sql.unresolved) {
      findings.add(
        file.find(
          node,
          3,
          '${call.name} SQL part `${_short(hole.node)}` is not a constant',
        ),
      );
    }
  }
  for (final node in _invocations(file.unit)) {
    if (!callsStatic(node, 'PublicSql')) continue;
    for (final literal in _all<SimpleStringLiteral>(node.argumentList)) {
      if (context.facts.personalSql.contains(literal.value)) {
        findings.add(
          file.find(node, 2, 'PublicSql names personal table ${literal.value}'),
        );
      }
    }
  }
  for (final node in _all<AstNode>(file.unit)) {
    final name = switch (node) {
      SimpleIdentifier(:final name) => name,
      NamedType(:final name) => name.lexeme,
      _ => null,
    };
    if (name == null || !context.facts.personalRows.containsKey(name)) continue;
    if (node.thisOrAncestorOfType<NamespaceDirective>() != null) continue;
    if (!_readsRows(node, name)) continue;
    if (zoneOf(node) != null) continue;
    findings.add(
      file.find(
        node,
        2,
        '$name reads personal table ${context.facts.personalRows[name]}',
      ),
    );
  }
  return findings;
}

/// Whether the mention of the generated row class [name] at [node] reads or
/// writes its table: a `Row.db` or `Row.include` access, a type argument of a
/// `db` call, or a generated table or include class. A row type in a
/// typedef, a parameter or a declaration only carries data already read.
bool _readsRows(AstNode node, String name) {
  if (name.endsWith('Table') || name.endsWith('Include')) return true;
  final parent = node.parent;
  switch (parent) {
    case PrefixedIdentifier(:final prefix, :final identifier)
        when prefix == node:
      return const {'db', 'include', 'includeList'}.contains(identifier.name);
    case PropertyAccess(:final target, :final propertyName) when target == node:
      return const {'db', 'include', 'includeList'}.contains(propertyName.name);
  }
  final arguments = node.thisOrAncestorOfType<TypeArgumentList>();
  final call = arguments?.parent;
  if (call is MethodInvocation) {
    final target = call.target?.toSource() ?? '';
    return target.endsWith('db') || target.endsWith('.db');
  }
  return false;
}

/// Whether [method] answers with a bare primitive, such as a `bool` probe,
/// that no client model can carry.
bool _returnsPlain(MethodDeclaration method) {
  var type = method.returnType;
  while (type is NamedType &&
      const {'Future', 'FutureOr'}.contains(type.name.lexeme) &&
      type.typeArguments?.arguments.length == 1) {
    type = type.typeArguments!.arguments.first;
  }
  // Only a reply with no value is exempt: a flag, count or text can carry
  // personal data as well as a model can.
  return type != null && typeName(type) == 'void';
}

/// Whether [node] is the value a `Delivery` call hands on: that call's
/// argument, reached through parentheses and conditional or switch branches
/// only, so no part of the response escapes the call.
bool _deliveredValue(AstNode node) {
  for (var at = node; ;) {
    switch (at.parent) {
      case (ParenthesizedExpression() || SwitchExpression()) &&
          final AstNode parent:
        at = parent;
      case ConditionalExpression(:final condition) && final parent
          when condition != at:
        at = parent;
      case SwitchExpressionCase(:final expression) && final parent
          when expression == at:
        at = parent;
      case ArgumentList(parent: final MethodInvocation call):
        return callsStatic(call, 'Delivery');
      default:
        return false;
    }
  }
}

String _short(AstNode node) {
  final text = node.toSource().replaceAll(RegExp(r'\s+'), ' ');
  return text.length > 60 ? '${text.substring(0, 57)}...' : text;
}

/// Rule 5, exits: every endpoint return, `Response`, endpoint stream send and
/// serializable throw takes its value from a `Delivery` call.
List<Finding> exitRule(Context context, SourceFile file) {
  final findings = <Finding>[];
  final helpers = _deliveringHelpers(file);
  final cache = <String, Set<String>>{};
  bool foreign(MethodInvocation call) =>
      _delegatesDelivery(context, file, call, cache);
  final exceptions = {
    for (final MapEntry(:key, :value) in context.facts.model.models.entries)
      if (value.kind == 'exception') key,
  };
  if (!file.isPrivacy) {
    // `Response(...)` parses as an invocation; `new` and `const` forms as
    // instance creations.
    for (final node in _all<Expression>(
      file.unit,
    ).where((e) => e is MethodInvocation || e is InstanceCreationExpression)) {
      final text = calleeText(callOf(node)!);
      if (text != 'Response' && !text.startsWith('Response.')) continue;
      if (!_deliveredValue(node)) {
        findings.add(file.find(node, 5, '$text is built without Delivery'));
      }
    }
  }
  for (final declaration in _all<ClassDeclaration>(file.unit)) {
    if (declaration.extendsClause?.superclass.name.lexeme != 'Endpoint') {
      continue;
    }
    for (final method in _all<MethodDeclaration>(declaration)) {
      if (method.isGetter || method.isSetter) continue;
      final plain = _returnsPlain(method);
      final controllers = <String>{};
      for (final variable in _all<VariableDeclaration>(method)) {
        final init = variable.initializer;
        final type = (variable.parent as VariableDeclarationList).type;
        if ((init != null && callOf(init)?.name == 'StreamController') ||
            const {
              'StreamController',
              'StreamSink',
              'Sink',
            }.contains(typeName(type))) {
          controllers.add(variable.name.lexeme);
        }
      }
      void need(Expression? value, AstNode at, String what) {
        if (!plain && value != null && !_isDelivery(value, helpers, foreign)) {
          findings.add(
            file.find(
              at,
              5,
              '${method.name.lexeme}: $what is not a Delivery call',
            ),
          );
        }
      }

      final body = method.body;
      if (body is ExpressionFunctionBody) need(body.expression, body, 'reply');
      for (final node in _all<AstNode>(method.body)) {
        if (_ownerOf(node) != method) continue;
        switch (node) {
          case ReturnStatement(:final expression):
            need(expression, node, 'return');
          case YieldStatement(:final expression):
            need(expression, node, 'yield');
          case ThrowExpression(:final expression)
              when exceptions.contains(callOf(expression)?.name):
            findings.add(
              file.find(
                node,
                5,
                '${method.name.lexeme}: throw ${callOf(expression)!.name} is not a Delivery call',
              ),
            );
          case MethodInvocation(:final target)
              when node.methodName.name == 'add' &&
                  controllers.contains(rootName(target)):
            need(callOf(node)!.positional.firstOrNull, node, 'stream send');
          default:
        }
      }
    }
  }
  return findings;
}

AstNode? _ownerOf(AstNode node) {
  for (AstNode? at = node.parent; at != null; at = at.parent) {
    if (isFunctionLike(at)) return at;
  }
  return null;
}

bool _isDelivery(
  Expression e,
  Set<String> helpers, [
  bool Function(MethodInvocation call)? foreign,
]) => switch (e) {
  AwaitExpression(:final expression) => _isDelivery(
    expression,
    helpers,
    foreign,
  ),
  ParenthesizedExpression(:final expression) => _isDelivery(
    expression,
    helpers,
    foreign,
  ),
  ConditionalExpression(:final thenExpression, :final elseExpression) =>
    _isDelivery(thenExpression, helpers, foreign) &&
        _isDelivery(elseExpression, helpers, foreign),
  SwitchExpression(:final cases) => cases.every(
    (c) => _isDelivery(c.expression, helpers, foreign),
  ),
  ThrowExpression() => true,
  MethodInvocation() =>
    callsStatic(e, 'Delivery') ||
        callsStatic(e, 'PublicDelivery') ||
        callsStatic(e, 'ScopedDelivery') ||
        _callsHelper(e, helpers) ||
        (foreign?.call(e) ?? false),
  _ => false,
};

/// Whether [call] is `receiver.method(...)` on a value the file declares as
/// a class of the tree, where every declaration of `method` in that class
/// hands its caller nothing but a `Delivery` call (see
/// [_deliveringHelpers]).
///
/// The receiver is a field or variable of [file] whose declared type, or
/// whose initializer `Cls(...)`, names the class. The class's own returns are
/// checked in its file by the same rule, so a delegation counts only while
/// the code it delegates to delivers.
bool _delegatesDelivery(
  Context context,
  SourceFile file,
  MethodInvocation call,
  Map<String, Set<String>> cache,
) {
  final receiver = switch (call.target) {
    SimpleIdentifier(:final name) => name,
    _ => null,
  };
  if (receiver == null) return false;
  final classes = <String>{};
  for (final variable in _all<VariableDeclaration>(file.unit)) {
    if (variable.name.lexeme != receiver) continue;
    final init = variable.initializer;
    final built = switch (init) {
      InstanceCreationExpression(:final constructorName) =>
        constructorName.type.name.lexeme,
      MethodInvocation(target: null, :final methodName)
          when RegExp('^[A-Z]').hasMatch(methodName.name) =>
        methodName.name,
      _ => null,
    };
    final declared = (variable.parent as VariableDeclarationList).type;
    final name = built ?? (declared is NamedType ? declared.name.lexeme : null);
    if (name != null) classes.add(name);
  }
  if (classes.length != 1) return false;
  final method = call.methodName.name;
  var found = false;
  for (final other in context.tree.files) {
    for (final owner in _all<ClassDeclaration>(other.unit)) {
      if (owner.namePart.typeName.lexeme != classes.single) continue;
      final helpers = cache.putIfAbsent(
        other.path,
        () => _deliveringHelpers(other),
      );
      for (final candidate in _all<MethodDeclaration>(owner)) {
        if (candidate.name.lexeme != method ||
            candidate.isGetter ||
            candidate.isSetter) {
          continue;
        }
        found = true;
        if (!_onlyDelivers(candidate, helpers)) return false;
      }
    }
  }
  return found;
}

/// Whether [call] calls a delivering helper of its own file by its plain
/// name, or through `this`.
///
/// A call on a value the file itself builds also counts, when the class of
/// that value declares the helper: `Cls(...).helper(...)`, or
/// `Cls.factory(...).helper(...)` where `factory` is a static method of `Cls`
/// that declares `Cls` as its return type. The file records these as
/// `Cls.helper` and `Cls.factory()` entries.
bool _callsHelper(MethodInvocation call, Set<String> helpers) {
  final target = call.target;
  if (target == null || target is ThisExpression) {
    return helpers.contains(call.methodName.name);
  }
  final built = switch (target) {
    MethodInvocation(target: SimpleIdentifier(:final name), :final methodName)
        when helpers.contains('$name.${methodName.name}()') =>
      name,
    MethodInvocation(target: null, :final methodName)
        when helpers.contains('${methodName.name}()') =>
      methodName.name,
    InstanceCreationExpression(:final constructorName) =>
      constructorName.type.name.lexeme,
    _ => null,
  };
  return built != null && helpers.contains('$built.${call.methodName.name}');
}

/// The names of the functions and methods of [file] that hand their caller
/// nothing but a `Delivery` call: every `return`, and an expression body, is
/// a `Delivery` call, a call of another such helper, or a conditional or
/// switch whose branches are.
///
/// This is the thin wrapper the design allows (`_json` and `_failure`): the
/// value still comes from a `Delivery` call, and rule 6 checks that call
/// against what the helper holds. A name counts only when every declaration
/// of it in the file qualifies.
Set<String> _deliveringHelpers(SourceFile file) {
  final byName = <String, List<AstNode>>{};
  for (final node in _all<AstNode>(file.unit)) {
    switch (node) {
      case MethodDeclaration(:final name) when !node.isGetter && !node.isSetter:
        (byName[name.lexeme] ??= []).add(node);
      case FunctionDeclaration(:final name)
          when node.functionExpression.parameters != null:
        (byName[name.lexeme] ??= []).add(node.functionExpression);
      default:
    }
  }
  final helpers = <String>{};
  var grew = true;
  while (grew) {
    grew = false;
    for (final MapEntry(:key, :value) in byName.entries) {
      if (helpers.contains(key)) continue;
      if (value.every((function) => _onlyDelivers(function, helpers))) {
        helpers.add(key);
        grew = true;
      }
    }
  }
  for (final owner in _all<ClassDeclaration>(file.unit)) {
    helpers.add('${owner.namePart.typeName.lexeme}()');
  }
  for (final method in _all<MethodDeclaration>(file.unit)) {
    final owner = method.thisOrAncestorOfType<ClassDeclaration>();
    if (owner == null || method.isGetter || method.isSetter) continue;
    final cls = owner.namePart.typeName.lexeme;
    final name = method.name.lexeme;
    if (helpers.contains(name)) helpers.add('$cls.$name');
    if (method.isStatic && method.returnType?.toSource() == cls) {
      helpers.add('$cls.$name()');
    }
  }
  return helpers;
}

bool _onlyDelivers(AstNode function, Set<String> helpers) {
  final body = bodyOf(function);
  if (body == null) return false;
  if (body is ExpressionFunctionBody) {
    return _isDelivery(body.expression, helpers);
  }
  var returns = 0;
  for (final node in _all<ReturnStatement>(body)) {
    if (_ownerOf(node) != function) continue;
    final value = node.expression;
    if (value == null || !_isDelivery(value, helpers)) return false;
    returns++;
  }
  return returns > 0;
}

/// Rule 6, delivery matches its holder: `Delivery.scoped` and
/// `Delivery.assignment` need the scope the function holds, `public` and
/// `status` are not for a function holding one, and no delivery call sits in
/// a run callback or `Opener` holder.
List<Finding> holderRule(Context context, SourceFile file) {
  final findings = <Finding>[];
  for (final node in _invocations(file.unit)) {
    if (!callsStatic(node, 'Delivery')) continue;
    final name = node.methodName.name;
    if (zoneOf(node) != null) {
      findings.add(
        file.find(
          node,
          6,
          'Delivery.$name inside a run callback or Opener holder',
        ),
      );
      continue;
    }
    switch (name) {
      case 'scoped' when !holdsScope(node, context.tree):
        findings.add(
          file.find(node, 6, 'Delivery.scoped without a PrivacyScope held'),
        );
      case 'assignment' when !holdsAssignmentScope(node):
        findings.add(
          file.find(
            node,
            6,
            'Delivery.assignment without an AssignmentScope held',
          ),
        );
      case 'public' || 'status' when holdsScopeOrOpener(node, context.tree):
        findings.add(
          file.find(
            node,
            6,
            'Delivery.$name in a function holding a scope or Opener',
          ),
        );
    }
  }
  return findings;
}

/// What a zone body may not write: the in-place changes rule 7 lists.
const _runWrites = {'add', 'addAll', 'insert', 'putIfAbsent', 'complete'};

const _unsealable = {
  'List',
  'Set',
  'Map',
  'Iterable',
  'Queue',
  'StreamController',
  'StreamSink',
  'Sink',
  'EventSink',
  'Completer',
  'Function',
};

/// Rule 7, sealed stays sealed: `Opener` only as a parameter type; a run
/// callback or `Opener` holder writes nothing declared outside it, takes only
/// declared, plain parameter types, and throws nothing of its own.
List<Finding> sealedRule(Context context, SourceFile file) {
  if (file.isPrivacy) return const [];
  final findings = <Finding>[];
  for (final type in _all<NamedType>(file.unit)) {
    if (type.name.lexeme != 'Opener') continue;
    final parent = type.parent;
    if (parent is FormalParameter && parent.type == type) continue;
    findings.add(
      file.find(type, 7, 'Opener used other than as a parameter type'),
    );
  }
  final reported = <AstNode>{};
  for (final function in _all<AstNode>(file.unit).where(isZone)) {
    final body = bodyOf(function)!;
    final inside = declaredNames(function);
    for (final write in writesIn(body, calls: _runWrites)) {
      if (!reported.add(write.node)) continue;
      if (!inside.contains(write.root)) {
        findings.add(
          file.find(write.node, 7, 'run writes outside itself: ${write.what}'),
        );
      }
    }
    for (final node in _all<AstNode>(body)) {
      if ((node is ThrowExpression || node is RethrowExpression) &&
          reported.add(node)) {
        findings.add(file.find(node, 7, 'run throws: ${_short(node)}'));
      }
    }
    if (isEntryCallback(function)) continue;
    for (final parameter in parametersOf(function)!.parameters) {
      final type = parameter.type;
      final name = typeName(type);
      if (name == 'Opener') continue;
      if (type == null ||
          type is GenericFunctionType ||
          _unsealable.contains(name)) {
        findings.add(
          file.find(
            parameter,
            7,
            'Opener holder ${functionName(function)} takes `${_short(parameter)}`',
          ),
        );
      }
    }
  }
  return findings;
}

/// Rule 8, no shared copies of scoped values: a function holding a scope
/// writes no field or top-level variable, with two named exceptions:
///
/// * `add` or `remove` of `scope.account` on an `@admissionSlot` set;
/// * any write to an `@AttemptSlot(T)` map from the class that declares it (an
///   in-flight sign-in attempt, keyed by its own random state and released
///   only to the request that proves it). The map must be a field of that
///   class, hold values of type `T`, and `T` must be a class declared in the
///   same file; an annotation that fails this is itself a finding.
///
/// A write to an `@AttemptSlot` map from another class is a finding, whether
/// or not the function holds a scope.
///
/// The privacy module itself is exempt, as it is from rules 2, 3 and 13: it
/// owns its stream state (for example the pending buffer of scoped delivery),
/// which is the implementation of the scope rather than a copy of it.
List<Finding> sharedCopyRule(Context context, SourceFile file) {
  final findings = <Finding>[];
  if (file.isPrivacy) return findings;
  final reported = <AstNode>{};
  final bad = [
    for (final entry in context.tree.badAttemptSlots)
      if (entry.file == file) entry,
  ];
  final slots = {
    for (final MapEntry(:key, :value)
        in (context.tree.attemptSlots[file.path] ?? const <String, String>{})
            .entries)
      if (!bad.any((entry) => entry.slot == key)) key: value,
  };
  final invalid = [
    for (final entry in bad)
      file.find(entry.node, 8, 'invalid attempt slot ${entry.why}'),
  ];
  findings.addAll(invalid);
  for (final function in _all<AstNode>(file.unit).where(isFunctionLike)) {
    final body = bodyOf(function);
    if (body == null) continue;
    final owner = function.thisOrAncestorOfType<ClassDeclaration>();
    final ownerName = owner?.namePart.typeName.lexeme;
    final holds = holdsScope(function, context.tree);
    final outermost = [function, ...enclosingFunctions(function)].last;
    final locals = declaredNames(outermost);
    for (final write in writesIn(body)) {
      final node = write.node;
      final slot = _slotName(node);
      final attempt = slot == null ? null : slots[slot];
      if (attempt != null) {
        if (attempt != ownerName && reported.add(node)) {
          findings.add(
            file.find(
              node,
              8,
              '${functionName(function)} writes the attempt slot $slot '
              'outside $attempt',
            ),
          );
        }
        continue;
      }
      if (!holds || locals.contains(write.root) || !reported.add(node)) {
        continue;
      }
      if (node is MethodInvocation &&
          (node.methodName.name == 'add' || node.methodName.name == 'remove') &&
          write.root != null &&
          context.tree.isAdmissionSlot(file, ownerName ?? '', write.root!) &&
          RegExp(
            r'^\w*[sS]cope\.account$',
          ).hasMatch(callOf(node)!.positional.firstOrNull?.toSource() ?? '')) {
        continue;
      }
      findings.add(
        file.find(
          node,
          8,
          '${functionName(function)} holds a scope and writes ${write.what}',
        ),
      );
    }
  }
  return findings;
}

/// The name of the field a write at [node] changes: the last name of its
/// target chain, with indexes looked through.
String? _slotName(AstNode node) {
  Expression? target = switch (node) {
    AssignmentExpression(:final leftHandSide) => leftHandSide,
    MethodInvocation(:final target) => target,
    PrefixExpression(:final operand) => operand,
    PostfixExpression(:final operand) => operand,
    _ => null,
  };
  while (target != null) {
    switch (target) {
      case IndexExpression(target: final inner):
        target = inner;
      case ParenthesizedExpression(:final expression):
        target = expression;
      case SimpleIdentifier(:final name):
        return name;
      case PrefixedIdentifier(:final identifier):
        return identifier.name;
      case PropertyAccess(:final propertyName):
        return propertyName.name;
      default:
        return null;
    }
  }
  return null;
}

/// Rule 9, bus delivery: `subscribe`, `messages.addListener` and
/// `messages.createStream` outside the privacy module and the bus adapter,
/// `publish` outside static data, and a direct publish of a `ScopedMessage`.
List<Finding> busRule(Context context, SourceFile file) {
  if (file.isPrivacy) return const [];
  final findings = <Finding>[];
  const adapter = 'lib/src/realtime/serverpod_realtime_bus.dart';
  for (final node in _invocations(file.unit)) {
    final call = callOf(node)!;
    final target = call.target?.toSource() ?? '';
    switch (call.name) {
      case 'subscribe' when call.target != null:
        final topic = call.positional.firstOrNull?.toSource() ?? 'no topic';
        findings.add(
          file.find(
            node,
            9,
            '$target.subscribe($topic) outside the privacy module',
          ),
        );
      case 'addListener' || 'createStream'
          when target.endsWith('messages') && file.path != adapter:
        findings.add(
          file.find(node, 9, '$target.${call.name} outside the bus adapter'),
        );
      case 'publish' when call.target != null:
        if (!file.path.startsWith('lib/src/static_data/')) {
          findings.add(
            file.find(node, 9, '$target.publish outside static data'),
          );
        } else if (call.positional.any((a) => _isScopedMessage(a))) {
          findings.add(file.find(node, 9, 'direct publish of a ScopedMessage'));
        }
    }
  }
  return findings;
}

bool _isScopedMessage(Expression argument) {
  if (callOf(argument)?.name.startsWith('ScopedMessage') ?? false) return true;
  if (argument is SimpleIdentifier) {
    if (declaredTypeOf(argument, argument.name) == 'ScopedMessage') return true;
    final init = localInitializer(argument, argument.name);
    return init != null && _isScopedMessage(init);
  }
  return false;
}

/// Rule 10, workers: code under `lib/src/workers/` names no client-reply
/// model, bus symbol, endpoint, route or privacy-module symbol.
List<Finding> workerRule(Context context, SourceFile file) {
  if (!file.path.startsWith('lib/src/workers/')) return const [];
  const bus = {'RealtimeBus', 'Topic', 'ScopedMessage', 'publish', 'subscribe'};
  const web = {'Endpoint', 'Route', 'Request', 'Response'};
  final privacy = context.tree.privacyTypes;
  final findings = <Finding>[];
  final seen = <String>{};
  void flag(AstNode node, String name, String why) {
    if (seen.add('${file.lineOf(node)}:$name')) {
      findings.add(file.find(node, 10, 'worker code names $name ($why)'));
    }
  }

  for (final directive in _all<ImportDirective>(file.unit)) {
    final uri = directive.uri.stringValue ?? '';
    final base = uri.split('/').last.replaceAll('.dart', '');
    final model = base
        .split('_')
        .map((p) => p.isEmpty ? p : '${p[0].toUpperCase()}${p.substring(1)}')
        .join();
    if (uri.contains('privacy/') ||
        base.endsWith('_endpoint') ||
        base.endsWith('_route') ||
        base == 'endpoints' ||
        base == 'serverpod_realtime_bus' ||
        base == 'realtime_bus' ||
        context.facts.replyClasses.contains(model)) {
      flag(directive, base, 'import $uri');
    }
  }
  for (final node in _all<AstNode>(file.unit)) {
    final name = switch (node) {
      SimpleIdentifier(:final name) => name,
      NamedType(:final name) => name.lexeme,
      _ => null,
    };
    if (name == null ||
        node.thisOrAncestorOfType<NamespaceDirective>() != null) {
      continue;
    }
    if (context.facts.replyClasses.contains(name)) {
      flag(node, name, 'client-reply model');
    } else if (bus.contains(name)) {
      flag(node, name, 'bus symbol');
    } else if (web.contains(name)) {
      flag(node, name, 'endpoint or route symbol');
    } else if (privacy.contains(name)) {
      flag(node, name, 'privacy-module symbol');
    }
  }
  return findings;
}

/// Rule 11, names: no declaration of a privacy-module name outside it, and no
/// use of a test-only constructor or helper anywhere under `lib/` or `bin/`.
List<Finding> namesRule(Context context, SourceFile file) {
  final testOnly = <Finding>[
    for (final node in _all<AstNode>(file.unit))
      if (_testOnlyUse(node))
        file.find(node, 11, 'uses ${_short(node)}, which is for tests only'),
  ];
  if (file.isPrivacy) return testOnly;
  const reserved = {
    'PrivacyScope',
    'PrivacyScopes',
    'AssignmentScope',
    'CharacterRead',
    'Internal',
    'Opener',
    'Sealed',
    'Delivery',
    'admissionSlot',
    'AttemptSlot',
    'sqlIdentifier',
    // The own-account keys, targets and credentials of design D14.
    'OwnRead',
    'OwnKey',
    'MutationTarget',
    'OwnCharacter',
    'ProvenCharacter',
    'LiveViewer',
    'LiveSessions',
    'SessionCredential',
    'RequestCredential',
    'KeyCredential',
  };
  return [
    ...testOnly,
    for (final entry in context.tree.declarations)
      if (entry.file == file && reserved.contains(entry.name))
        file.find(entry.node, 11, 'declares ${entry.name}'),
  ];
}

/// Whether [node] uses `Opener.forTest` or `sealForTesting`, which tests use
/// to reach internals that take an `Opener` or a sealed value.
bool _testOnlyUse(AstNode node) => switch (node) {
  MethodInvocation(:final target, :final methodName) =>
    target is SimpleIdentifier &&
        target.name == 'Opener' &&
        methodName.name == 'forTest',
  PrefixedIdentifier(:final prefix, :final identifier) =>
    prefix.name == 'Opener' && identifier.name == 'forTest',
  ConstructorName(:final type, :final name) =>
    type.name.lexeme == 'Opener' && name?.name == 'forTest' ||
        type.importPrefix?.name.lexeme == 'Opener' &&
            type.name.lexeme == 'forTest',
  SimpleIdentifier(:final name) => name == 'sealForTesting',
  _ => false,
};

/// Rule 12, live character data: a vault operation runs only inside a vault
/// operation an admitted read opened (`read.vault`), and only the vault store
/// and the grant check make a refresh read (`PrivacyScopes.refreshOf`, design
/// D8). An authenticated EVE read needs a `CharacterRead` or an `Opener`; the
/// anonymous affiliation lookup runs only in background work. Every live read
/// names its class in the catalogue's `liveSources`, and the class matches its
/// data.
List<Finding> liveDataRule(Context context, SourceFile file) {
  if (file.isPrivacy) return const [];
  final findings = <Finding>[];
  for (final node in _invocations(file.unit)) {
    final call = callOf(node)!;
    final target = call.target?.toSource().toLowerCase() ?? '';
    final take =
        _vaultOperations.contains(call.name) && target.contains('vault');
    final read =
        call.target != null &&
        context.facts.authenticatedCalls.contains(call.name);
    if (take && !_inAdmittedVault(node)) {
      findings.add(
        file.find(
          node,
          12,
          '${call.name} runs a vault operation outside an admitted read.vault',
        ),
      );
    }
    if (read && !_holdsCharacterRead(node)) {
      findings.add(
        file.find(
          node,
          12,
          '${call.name} reads EVE data without a CharacterRead or Opener',
        ),
      );
    }
    if (call.name == 'refreshOf' && !_refreshMakers.contains(file.path)) {
      findings.add(
        file.find(node, 12, 'refreshOf outside the vault store or grant check'),
      );
    }
    if (call.name == 'postCharactersAffiliation' && !_inBackground(node)) {
      findings.add(
        file.find(node, 12, 'affiliation lookup outside background work'),
      );
    }
    if (read || call.name == 'postCharactersAffiliation') {
      final named = context.facts.visibility.liveSources[call.name];
      final expected = _liveClass(call.name);
      if (named == null) {
        findings.add(
          file.find(node, 12, '${call.name} has no class in liveSources'),
        );
      } else if (expected != null && named != expected) {
        findings.add(
          file.find(
            node,
            12,
            '${call.name} is classed $named in liveSources, not $expected',
          ),
        );
      }
    }
  }
  return findings;
}

/// The class a live operation's data has, from the resource its name reads,
/// or `null` for a resource with no fixed class here.
String? _liveClass(String operation) => switch (operation) {
  _ when operation.endsWith('Skills') => 'skills',
  _ when operation.endsWith('Affiliation') => 'corporationAndAlliance',
  _ => null,
};

/// The vault calls that take a token or touch a holder row.
const _vaultOperations = {'bearer', 'readBearer', 'inspect', 'park'};

/// The files that make refresh reads: the vault store and the grant check.
const _refreshMakers = {
  'lib/src/esi/server_esi_vault.dart',
  'lib/src/esi/server_sso_grants.dart',
};

/// Whether [node] runs inside the operation passed to a `vault` call.
bool _inAdmittedVault(AstNode node) => enclosingFunctions(node).any(
  (function) => switch (function.parent) {
    ArgumentList(parent: MethodInvocation(:final methodName))
        when methodName.name == 'vault' =>
      true,
    _ => false,
  },
);

bool _holdsCharacterRead(AstNode node) {
  for (final function in enclosingFunctions(node)) {
    if (isZone(function) ||
        hasParameterOf(function, const {'CharacterRead', 'Opener'})) {
      return true;
    }
    final body = bodyOf(function);
    if (body != null &&
        _invocations(body).any(
          (call) =>
              call.methodName.name == 'ownCharacter' ||
              call.methodName.name == 'refreshOf',
        )) {
      return true;
    }
  }
  return false;
}

bool _inBackground(AstNode node) => enclosingFunctions(node).any(
  (function) =>
      hasParameterOf(function, const {'BackgroundWork'}) ||
      (isEntryCallback(function) &&
          callsStatic(function.parent!.parent!.parent!, 'Internal')),
);

/// Rule 13, scope bindings: SQL with a scope or assignment fragment runs only
/// through `scope.query`, and no `scope_` parameter appears outside the
/// privacy module.
List<Finding> bindingRule(Context context, SourceFile file) {
  if (file.isPrivacy) return const [];
  final findings = <Finding>[];
  for (final node in _invocations(file.unit)) {
    final call = callOf(node)!;
    final argument = sqlArgument(call);
    if (argument == null) continue;
    final sql = resolveSql(context.tree, argument);
    // An own-account key runs its fragments itself (design D14); a key
    // fragment under any other runner fails at run time on `@own_account`.
    final scoped = call.name == 'query' && isScopedRunner(call.target);
    if (sql.hasFragment && !scoped) {
      findings.add(
        file.find(
          node,
          13,
          'a fragment runs through ${calleeText(call)}, not scope.query',
        ),
      );
    }
  }
  final reserved = RegExp(r'(^|@)(scope|own)_\w');
  for (final literal in _all<SimpleStringLiteral>(file.unit)) {
    if (reserved.hasMatch(literal.value)) {
      findings.add(
        file.find(
          literal,
          13,
          'reserved scope_ or own_ parameter in `${_short(literal)}`',
        ),
      );
    }
  }
  return findings;
}

/// Rule 14, mutation targets: a mutation targets `scope.own(...)`,
/// `assignmentScope.target(...)` or a `ProvenCharacter`; a session ends only
/// by reference or bearer; a `Delivery.outcome` carries a catalogued outcome.
List<Finding> mutationRule(Context context, SourceFile file) {
  if (file.isPrivacy) return const [];
  final findings = <Finding>[];
  for (final node in _invocations(file.unit)) {
    final call = callOf(node)!;
    final target = switch (call.name) {
      'mutate' when call.target != null => call.positional.elementAtOrNull(1),
      'mutateProven' when callsStatic(node, 'PrivacyScopes') =>
        call.positional.elementAtOrNull(2),
      _ => null,
    };
    if (call.name == 'mutate' || call.name == 'mutateProven') {
      if (target == null || !_isTarget(target, 0)) {
        findings.add(
          file.find(
            node,
            14,
            '${call.name} target `${target == null ? '?' : _short(target)}` '
            'is not scope.own, assignmentScope.target or a ProvenCharacter',
          ),
        );
      }
    }
    if (callsStatic(node, 'SessionEnd') &&
        call.name != 'byReference' &&
        call.name != 'byBearer') {
      findings.add(
        file.find(node, 14, 'SessionEnd.${call.name} is not a named end'),
      );
    }
    if (callsStatic(node, 'Delivery') && call.name == 'outcome') {
      final types = _outcomeTypes(node, call);
      if (types.isEmpty) {
        findings.add(
          file.find(
            node,
            14,
            'Delivery.outcome type is not visible; name it as Delivery.outcome<T>',
          ),
        );
      }
      for (final type in types) {
        if (!context.facts.outcomeTypes.contains(type)) {
          findings.add(
            file.find(
              node,
              14,
              'Delivery.outcome of $type, which the catalogue does not list',
            ),
          );
        }
      }
    }
  }
  return findings;
}

bool _isTarget(Expression e, int depth) {
  switch (e) {
    case PostfixExpression(:final operand):
      return _isTarget(operand, depth);
    case ParenthesizedExpression(:final expression):
      return _isTarget(expression, depth);
    case AwaitExpression(:final expression):
      return _isTarget(expression, depth);
    case SimpleIdentifier():
      const known = {
        'MutationTarget',
        'OwnAccount',
        'OwnCharacter',
        'ProvenCharacter',
      };
      if (known.contains(declaredTypeOf(e, e.name))) return true;
      final init = localInitializer(e, e.name);
      return depth < 4 && init != null && _isTarget(init, depth + 1);
    default:
      final call = callOf(e);
      if (call == null) return false;
      final owner = call.target?.toSource() ?? '';
      return (call.name == 'own' && call.target != null) ||
          (call.name == 'target' &&
              owner.toLowerCase().contains('assignment')) ||
          owner == 'ProvenCharacter' ||
          call.name.startsWith('ProvenCharacter');
  }
}

List<String> _outcomeTypes(MethodInvocation node, Call call) {
  final explicit = call.typeArguments?.arguments.firstOrNull;
  if (explicit != null) return [typeName(explicit) ?? explicit.toSource()];
  var argument = call.positional.firstOrNull;
  if (argument is AwaitExpression) argument = argument.expression;
  if (argument is SimpleIdentifier) {
    argument = localInitializer(argument, argument.name);
  }
  if (argument is AwaitExpression) argument = argument.expression;
  final producer = argument == null ? null : callOf(argument);
  final generic = producer?.typeArguments?.arguments.firstOrNull;
  if (generic != null) return [typeName(generic) ?? generic.toSource()];
  return const [];
}

/// The two files design D2 names for admission: the capability gate and the
/// session reservation.
const _admissionFiles = {
  'lib/src/access_control/capability_gate.dart',
  'lib/src/esi/sso_sessions.dart',
};

/// Rule 15, generic runs only in background work: no `BackgroundWork` in
/// request code, `Internal.run` only where a `BackgroundWork` is held,
/// `Opener.step` only inside an `Internal.run` callback or a function that
/// takes a `BackgroundWork`, and `Admission` only in the capability gate and
/// the session store.
List<Finding> backgroundRule(Context context, SourceFile file) {
  if (file.isPrivacy) return const [];
  final findings = <Finding>[];
  bool request(AstNode node) =>
      [if (isFunctionLike(node)) node, ...enclosingFunctions(node)].any(
        (function) =>
            hasParameterOf(function, const {
              'Request',
              'MethodCallSession',
              'StreamingSession',
              'WebCallSession',
            }) ||
            function
                    .thisOrAncestorOfType<ClassDeclaration>()
                    ?.extendsClause
                    ?.superclass
                    .name
                    .lexeme ==
                'Endpoint',
      );
  for (final node in _all<AstNode>(file.unit)) {
    final name = switch (node) {
      SimpleIdentifier(:final name) => name,
      NamedType(:final name) => name.lexeme,
      _ => null,
    };
    if (name == 'BackgroundWork' &&
        node.thisOrAncestorOfType<NamespaceDirective>() == null &&
        request(node)) {
      findings.add(file.find(node, 15, 'BackgroundWork in request code'));
    }
    if (!_admissionFiles.contains(file.path) &&
        ((node is MethodInvocation && callsStatic(node, 'Admission')) ||
            (node is PrefixedIdentifier &&
                node.prefix.name == 'Admission' &&
                node.parent is! MethodInvocation))) {
      findings.add(
        file.find(
          node,
          15,
          'Admission outside the capability gate and the session store',
        ),
      );
    }
    if (node is MethodInvocation &&
        node.methodName.name == 'step' &&
        _isOpener(node.realTarget) &&
        !enclosingFunctions(node).any(
          (function) =>
              hasParameterOf(function, const {'BackgroundWork'}) ||
              _isInternalRunCallback(function),
        )) {
      findings.add(file.find(node, 15, 'Opener.step outside background work'));
    }
    if (node is MethodInvocation && callsStatic(node, 'Internal')) {
      if (request(node)) {
        findings.add(
          file.find(
            node,
            15,
            'Internal.${node.methodName.name} in request code',
          ),
        );
      } else if (!enclosingFunctions(
        node,
      ).any((function) => hasParameterOf(function, const {'BackgroundWork'}))) {
        findings.add(
          file.find(
            node,
            15,
            'Internal.${node.methodName.name} without a BackgroundWork',
          ),
        );
      }
    }
  }
  return findings;
}

/// Whether [target] names an `Opener`: a parameter or local declared as one,
/// or the parameter of an entry point's callback.
bool _isOpener(Expression? target) {
  if (target is! SimpleIdentifier) return false;
  final name = target.name;
  if (declaredTypeOf(target, name) == 'Opener') return true;
  return enclosingFunctions(target).any(
    (function) =>
        isEntryCallback(function) &&
        (parametersOf(function)?.parameters
                .any((parameter) => parameter.name?.lexeme == name) ??
            false),
  );
}

/// Whether [function] is the callback of an `Internal.run` call.
bool _isInternalRunCallback(AstNode function) {
  if (!isEntryCallback(function)) return false;
  var at = function.parent;
  if (at is NamedArgument) at = at.parent;
  final call = at?.parent;
  return call is MethodInvocation && callsStatic(call, 'Internal', {'run'});
}
