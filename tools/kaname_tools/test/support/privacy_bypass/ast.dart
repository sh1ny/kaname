/// Syntax helpers the bypass rules share: calls, zones, holders, writes and
/// SQL resolution (ADR 0027, design D2). Nothing resolves types.
library;

import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import 'tree.dart';

/// A call, whichever way the parser spelled it.
typedef Call = ({
  String name,
  Expression? target,
  List<Expression> positional,
  Map<String, Expression> named,
  TypeArgumentList? typeArguments,
});

/// The call [node] makes, or `null` when it is not one.
///
/// Without type resolution `Response.ok(...)` parses as a method invocation
/// on `Response`; a `const` or `new` form is an instance creation.
Call? callOf(AstNode node) {
  ArgumentList? arguments;
  String name;
  Expression? target;
  TypeArgumentList? typeArguments;
  switch (node) {
    case MethodInvocation():
      arguments = node.argumentList;
      name = node.methodName.name;
      // In a cascade `bus..subscribe(t)` the receiver is the cascade's.
      target = node.realTarget;
      typeArguments = node.typeArguments;
    case InstanceCreationExpression():
      arguments = node.argumentList;
      final constructor = node.constructorName;
      // Unresolved, `new Response.ok()` reads as type `ok` with the import
      // prefix `Response`.
      final prefix = constructor.type.importPrefix?.name.lexeme;
      name = switch ((prefix, constructor.name)) {
        (final prefix?, null) => '$prefix.${constructor.type.name.lexeme}',
        (_, null) => constructor.type.name.lexeme,
        (_, final named?) => '${constructor.type.name.lexeme}.${named.name}',
      };
      typeArguments = constructor.type.typeArguments;
    default:
      return null;
  }
  final positional = <Expression>[];
  final named = <String, Expression>{};
  for (final argument in arguments.arguments) {
    if (argument is NamedArgument) {
      named[argument.name.lexeme] = argument.argumentExpression;
    } else {
      positional.add(argument.argumentExpression);
    }
  }
  return (
    name: name,
    target: target,
    positional: positional,
    named: named,
    typeArguments: typeArguments,
  );
}

/// The call's receiver and name as written: `Delivery.scoped`.
String calleeText(Call call) =>
    call.target == null ? call.name : '${call.target!.toSource()}.${call.name}';

/// Whether [node] calls [method] on the plain identifier [owner].
bool callsStatic(AstNode node, String owner, [Set<String>? methods]) {
  final call = callOf(node);
  if (call == null) return false;
  final target = call.target;
  return target is SimpleIdentifier &&
      target.name == owner &&
      (methods == null || methods.contains(call.name));
}

/// The leftmost identifier of an access chain, `this` for a field access,
/// or `null` when the chain starts elsewhere.
String? rootName(Expression? expression) => switch (expression) {
  SimpleIdentifier(:final name) => name,
  PrefixedIdentifier(:final prefix) => prefix.name,
  PropertyAccess(:final realTarget) => rootName(realTarget),
  IndexExpression(:final realTarget) => rootName(realTarget),
  ParenthesizedExpression(:final expression) => rootName(expression),
  PostfixExpression(:final operand) => rootName(operand),
  MethodInvocation(:final target) => rootName(target),
  ThisExpression() => 'this',
  _ => null,
};

/// The name of the type of [type], without a prefix or type arguments.
String? typeName(TypeAnnotation? type) =>
    type is NamedType ? type.name.lexeme : null;

/// The declared type of a formal parameter.
TypeAnnotation? parameterType(FormalParameter parameter) => parameter.type;

/// A function-like node: a function expression (every function declaration
/// has one) or a method.
bool isFunctionLike(AstNode node) =>
    node is FunctionExpression || node is MethodDeclaration;

/// The parameters of a function-like node.
FormalParameterList? parametersOf(AstNode function) => switch (function) {
  FunctionExpression(:final parameters) => parameters,
  MethodDeclaration(:final parameters) => parameters,
  _ => null,
};

/// The body of a function-like node.
FunctionBody? bodyOf(AstNode function) => switch (function) {
  FunctionExpression(:final body) => body,
  MethodDeclaration(:final body) => body,
  _ => null,
};

/// The name a function-like node is declared with, or `(closure)`.
String functionName(AstNode function) => switch (function) {
  MethodDeclaration(:final name) => name.lexeme,
  FunctionExpression(parent: FunctionDeclaration(:final name)) => name.lexeme,
  _ => '(closure)',
};

/// The function-like nodes enclosing [node], innermost first.
Iterable<AstNode> enclosingFunctions(AstNode node) sync* {
  for (AstNode? at = node.parent; at != null; at = at.parent) {
    if (isFunctionLike(at)) yield at;
  }
}

/// Whether [function] has a parameter whose declared type is one of [types].
bool hasParameterOf(AstNode function, Set<String> types) {
  final parameters = parametersOf(function);
  if (parameters == null) return false;
  return parameters.parameters.any(
    (parameter) => types.contains(typeName(parameterType(parameter))),
  );
}

/// The call names of the privacy module's entry points that take a callback
/// with an `Opener` (design D8).
const _entryOwners = {
  'PrivacyScopes',
  'Admission',
  'Aggregates',
  'Issuance',
  'SessionActivity',
  'Internal',
  'AssignmentCommand',
  'AssignmentAdmission',
};

/// The instance methods that take such a callback.
///
/// `mutate` counts only on a privacy scope, and `refresh` and `write` only on
/// a `CharacterRead`, so a same-named method elsewhere is no entry point.
bool _isEntryMethod(MethodInvocation call) => switch (call.methodName.name) {
  'mutate' => isScopeReceiver(call.realTarget),
  'refresh' || 'write' => _isCharacterRead(call.realTarget),
  _ => false,
};

/// Whether [target] is a `CharacterRead`: declared so, or made by
/// `PrivacyScopes.refreshOf` or `scope.ownCharacter`, directly or through a
/// `final` local.
bool _isCharacterRead(Expression? target) => switch (target) {
  ParenthesizedExpression(:final expression) => _isCharacterRead(expression),
  AwaitExpression(:final expression) => _isCharacterRead(expression),
  MethodInvocation() =>
    callsStatic(target, 'PrivacyScopes', const {'refreshOf'}) ||
        (target.methodName.name == 'ownCharacter' &&
            isScopeReceiver(target.realTarget)),
  SimpleIdentifier(:final name) =>
    declaredTypeOf(target, name) == 'CharacterRead' ||
        switch (localInitializer(target, name)) {
          final Expression init when init is! SimpleIdentifier =>
            _isCharacterRead(init),
          _ => false,
        },
  _ => false,
};

/// Whether [call] is an entry point that gives its callback an `Opener`.
bool isEntryCall(MethodInvocation call) {
  final target = call.target;
  if (target is SimpleIdentifier && _entryOwners.contains(target.name)) {
    return true;
  }
  return _isEntryMethod(call);
}

/// Whether [function] is a callback handed to an entry point.
bool isEntryCallback(AstNode function) {
  if (function is! FunctionExpression) return false;
  var at = function.parent;
  if (at is NamedArgument) at = at.parent;
  return at is ArgumentList &&
      at.parent is MethodInvocation &&
      isEntryCall(at.parent! as MethodInvocation);
}

/// Whether [function] receives the `Opener`: an entry point's callback, or a
/// function with an `Opener` parameter.
bool isZone(AstNode function) =>
    isFunctionLike(function) &&
    (isEntryCallback(function) || hasParameterOf(function, const {'Opener'}));

/// The innermost enclosing zone of [node], or `null`.
AstNode? zoneOf(AstNode node) {
  for (final function in enclosingFunctions(node)) {
    if (isZone(function)) return function;
  }
  return null;
}

/// Whether a function-like node, or one enclosing it, holds a value of a
/// [types] parameter, or its body calls a static of one of [makers].
bool holdsAny(
  AstNode node,
  Set<String> types,
  Set<String> makers, {
  Set<String> makerMethods = const {},
}) {
  for (final function in [
    if (isFunctionLike(node)) node,
    ...enclosingFunctions(node),
  ]) {
    if (hasParameterOf(function, types)) return true;
    final body = bodyOf(function);
    if (body != null &&
        (_callsAnyOwner(body, makers) || _callsAnyMethod(body, makerMethods))) {
      return true;
    }
  }
  return false;
}

bool _callsAnyMethod(AstNode body, Set<String> names) {
  if (names.isEmpty) return false;
  final finder = _Finder(
    (node) => node is MethodInvocation && names.contains(node.methodName.name),
  );
  body.accept(finder);
  return finder.found.isNotEmpty;
}

bool _callsAnyOwner(AstNode body, Set<String> owners) {
  final finder = _Finder((node) {
    final call = callOf(node);
    final target = call?.target;
    return target is SimpleIdentifier && owners.contains(target.name);
  });
  body.accept(finder);
  return finder.found.isNotEmpty;
}

/// Whether [node] holds a privacy scope (design D2 rule 6).
///
/// A function holds one when it takes a `PrivacyScope`, calls
/// `PrivacyScopes`, or calls a method of the tree whose declared return type
/// visibly contains `PrivacyScope` ([Tree.scopeMakers]).
bool holdsScope(AstNode node, Tree tree) => holdsAny(
  node,
  const {'PrivacyScope'},
  const {'PrivacyScopes'},
  makerMethods: tree.scopeMakers,
);

/// Whether [node] holds an assignment scope.
bool holdsAssignmentScope(AstNode node) => holdsAny(
  node,
  const {'AssignmentScope'},
  const {'AssignmentScopes', 'AssignmentCommand'},
);

/// Whether [node] sits in a zone, or in a function holding a scope or an
/// `Opener`.
bool holdsScopeOrOpener(AstNode node, Tree tree) =>
    holdsScope(node, tree) ||
    holdsAssignmentScope(node) ||
    zoneOf(node) != null ||
    enclosingFunctions(node)
        .any((function) => hasParameterOf(function, const {'Opener'}));

/// Every node under [root] that [test] accepts, nested functions included.
List<AstNode> nodesWhere(AstNode root, bool Function(AstNode) test) {
  final finder = _Finder(test);
  root.accept(finder);
  return finder.found;
}

final class _Finder extends GeneralizingAstVisitor<void> {
  _Finder(this.test);

  final bool Function(AstNode) test;
  final found = <AstNode>[];

  @override
  void visitNode(AstNode node) {
    if (test(node)) found.add(node);
    super.visitNode(node);
  }
}

/// Every name declared anywhere under [root]: variables, parameters, loop
/// variables, pattern variables, catch parameters and local functions.
Set<String> declaredNames(AstNode root) {
  final collector = _Declared();
  root.accept(collector);
  return collector.names;
}

final class _Declared extends RecursiveAstVisitor<void> {
  final names = <String>{};

  @override
  void visitVariableDeclaration(VariableDeclaration node) {
    names.add(node.name.lexeme);
    super.visitVariableDeclaration(node);
  }

  @override
  void visitFormalParameterList(FormalParameterList node) {
    for (final parameter in node.parameters) {
      final name = parameter.name;
      if (name != null) names.add(name.lexeme);
    }
    super.visitFormalParameterList(node);
  }

  @override
  void visitDeclaredIdentifier(DeclaredIdentifier node) {
    names.add(node.name.lexeme);
    super.visitDeclaredIdentifier(node);
  }

  @override
  void visitDeclaredVariablePattern(DeclaredVariablePattern node) {
    names.add(node.name.lexeme);
    super.visitDeclaredVariablePattern(node);
  }

  @override
  void visitCatchClause(CatchClause node) {
    final exception = node.exceptionParameter?.name.lexeme;
    final trace = node.stackTraceParameter?.name.lexeme;
    if (exception != null) names.add(exception);
    if (trace != null) names.add(trace);
    super.visitCatchClause(node);
  }

  @override
  void visitFunctionDeclaration(FunctionDeclaration node) {
    names.add(node.name.lexeme);
    super.visitFunctionDeclaration(node);
  }
}

/// The calls that change a collection or a completer in place.
const mutatingCalls = {
  'add',
  'addAll',
  'insert',
  'insertAll',
  'putIfAbsent',
  'complete',
  'completeError',
  'remove',
  'removeWhere',
  'clear',
};

/// One write found by [writesIn].
typedef Write = ({AstNode node, String? root, String what});

/// Every assignment, increment and mutating call under [body], with the
/// identifier its target starts from.
///
/// [calls] limits which mutating calls count.
List<Write> writesIn(AstNode body, {Set<String> calls = mutatingCalls}) {
  final writes = <Write>[];
  body.accept(_Writes(writes, calls));
  return writes;
}

final class _Writes extends RecursiveAstVisitor<void> {
  _Writes(this.writes, this.calls);

  final List<Write> writes;
  final Set<String> calls;

  @override
  void visitAssignmentExpression(AssignmentExpression node) {
    writes.add((
      node: node,
      root: rootName(node.leftHandSide),
      what: node.leftHandSide.toSource(),
    ));
    super.visitAssignmentExpression(node);
  }

  @override
  void visitPrefixExpression(PrefixExpression node) {
    if (node.operator.type == TokenType.PLUS_PLUS ||
        node.operator.type == TokenType.MINUS_MINUS) {
      writes.add((
        node: node,
        root: rootName(node.operand),
        what: node.operand.toSource(),
      ));
    }
    super.visitPrefixExpression(node);
  }

  @override
  void visitPostfixExpression(PostfixExpression node) {
    if (node.operator.type == TokenType.PLUS_PLUS ||
        node.operator.type == TokenType.MINUS_MINUS) {
      writes.add((
        node: node,
        root: rootName(node.operand),
        what: node.operand.toSource(),
      ));
    }
    super.visitPostfixExpression(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final target = node.realTarget;
    if (target != null && calls.contains(node.methodName.name)) {
      writes.add((
        node: node,
        root: rootName(target),
        what: '${target.toSource()}.${node.methodName.name}',
      ));
    }
    super.visitMethodInvocation(node);
  }
}

/// The initializer of the nearest `final` or `const` local named [name]
/// visible from [from], or `null`.
Expression? localInitializer(AstNode from, String name) {
  for (final function in enclosingFunctions(from)) {
    final found = nodesWhere(
      function,
      (node) =>
          node is VariableDeclaration &&
          node.name.lexeme == name &&
          node.initializer != null,
    );
    if (found.isNotEmpty) {
      final declaration = found.first as VariableDeclaration;
      final list = declaration.parent;
      if (list is VariableDeclarationList && !list.isFinal && !list.isConst) {
        return null;
      }
      return declaration.initializer;
    }
  }
  return null;
}

/// The declared type name of the parameter or local [name] visible from
/// [from], or `null`.
String? declaredTypeOf(AstNode from, String name) {
  for (final function in enclosingFunctions(from)) {
    final List<FormalParameter> parameters =
        parametersOf(function)?.parameters.toList() ?? const [];
    for (final parameter in parameters) {
      if (parameter.name?.lexeme == name) {
        return typeName(parameterType(parameter));
      }
    }
    final found = nodesWhere(
      function,
      (node) => node is VariableDeclaration && node.name.lexeme == name,
    );
    if (found.isNotEmpty) {
      final list = found.first.parent;
      if (list is VariableDeclarationList) return typeName(list.type);
    }
  }
  return null;
}

/// What an interpolated or referenced part of SQL turned out to be.
enum HoleKind {
  /// `scope.table(PersonalTable.x)` or an assignment fragment.
  fragment,

  /// `sqlIdentifier(...)`.
  identifier,

  /// A `PublicSql` value.
  publicSql,

  /// `PersonalTable.x.sqlName`.
  personalName,

  /// `SharedTable.x.sqlName`.
  sharedName,

  /// Anything the check cannot read.
  unresolved,
}

/// A part of SQL that is not literal text.
typedef Hole = ({HoleKind kind, AstNode node, String? table});

/// SQL as far as the check can read it.
final class ResolvedSql {
  /// The literal text, with `?` standing for each hole.
  final text = StringBuffer();

  /// The non-literal parts.
  final holes = <Hole>[];

  /// The parameters of the helpers being read, innermost last, each bound to
  /// the argument of the call that is being followed (`null` when the call
  /// passes none and the parameter has no default).
  final bindings = <Map<String, Expression?>>[];

  /// The holes the check cannot read.
  Iterable<Hole> get unresolved =>
      holes.where((hole) => hole.kind == HoleKind.unresolved);

  /// Whether the SQL holds a scope or assignment fragment.
  bool get hasFragment => holes.any((hole) => hole.kind == HoleKind.fragment);
}

/// Resolves [expression], read in the function around [from], into text and
/// holes (design D2 rule 2): literals, adjacent strings, conditionals and
/// `final` or `const` strings.
ResolvedSql resolveSql(Tree tree, Expression expression) {
  final sql = ResolvedSql();
  _resolve(tree, expression, sql, <String>{});
  return sql;
}

void _resolve(Tree tree, Expression e, ResolvedSql sql, Set<String> seen) {
  switch (e) {
    case ParenthesizedExpression(:final expression):
      _resolve(tree, expression, sql, seen);
    case SimpleStringLiteral(:final value):
      sql.text.write(value);
    case AdjacentStrings(:final strings):
      for (final string in strings) {
        _resolve(tree, string, sql, seen);
      }
    case StringInterpolation(:final elements):
      for (final element in elements) {
        switch (element) {
          case InterpolationString(:final value):
            sql.text.write(value);
          case InterpolationExpression(:final expression):
            _hole(tree, expression, sql, seen);
        }
      }
    case ConditionalExpression(:final thenExpression, :final elseExpression):
      _resolve(tree, thenExpression, sql, seen);
      sql.text.write(' ; ');
      _resolve(tree, elseExpression, sql, seen);
    case SwitchExpression(:final cases):
      for (final arm in cases) {
        _resolve(tree, arm.expression, sql, seen);
        sql.text.write(' ; ');
      }
    case BinaryExpression(
          :final leftOperand,
          :final operator,
          :final rightOperand,
        )
        when operator.type == TokenType.PLUS:
      _resolve(tree, leftOperand, sql, seen);
      _resolve(tree, rightOperand, sql, seen);
    case SimpleIdentifier() || PrefixedIdentifier() || PropertyAccess():
      _reference(tree, e, sql, seen, fromString: true);
    case MethodInvocation()
        when callsStatic(e, 'Sql') && callOf(e)!.positional.isNotEmpty:
      _resolve(tree, callOf(e)!.positional.first, sql, seen);
    case MethodInvocation(:final methodName, :final target)
        when methodName.name == 'trim' && target != null:
      _resolve(tree, target, sql, seen);
    case MethodInvocation(methodName: SimpleIdentifier(name: 'Sql'))
        when callOf(e)!.positional.isNotEmpty:
      _resolve(tree, callOf(e)!.positional.first, sql, seen);
    case MethodInvocation():
      _follow(tree, e, sql, seen, field: null);
    default:
      sql.holes.add((kind: HoleKind.unresolved, node: e, table: null));
  }
}

/// Whether [e] is text to read as SQL rather than a value to classify.
void _part(Tree tree, Expression e, ResolvedSql sql, Set<String> seen) {
  // A helper call passed as SQL text is read like the helper's own text.
  final helper =
      e is MethodInvocation &&
      e.target == null &&
      tree.callables.containsKey(e.methodName.name);
  if (_isStringConstant(e) || helper) {
    _resolve(tree, e, sql, seen);
  } else {
    _hole(tree, e, sql, seen);
  }
}

/// Reads the SQL a helper builds, so a caller can run it.
///
/// [call] is a call of a method or function declared in the tree, or a getter
/// read when [getter] is the name. Every declaration of that name must return
/// a string (or, with [field], a record whose [field] is the SQL); each one's
/// returned text is read with its parameters bound to the call's arguments. A
/// helper the tree does not declare, or one that returns something else,
/// leaves the call unresolved.
void _follow(
  Tree tree,
  Expression call,
  ResolvedSql sql,
  Set<String> seen, {
  required String? field,
  String? getter,
}) {
  final name = getter ?? (call as MethodInvocation).methodName.name;
  final candidates = tree.callables[name];
  final key = 'call:$name:$field';
  if (candidates == null || candidates.isEmpty || !seen.add(key)) {
    sql.holes.add((kind: HoleKind.unresolved, node: call, table: null));
    return;
  }
  final arguments = call is MethodInvocation ? callOf(call) : null;
  for (final candidate in candidates) {
    final returned = _returned(candidate);
    if (returned.isEmpty) {
      sql.holes.add((kind: HoleKind.unresolved, node: call, table: null));
      continue;
    }
    final bound = <String, Expression?>{};
    final List<FormalParameter> parameters =
        parametersOf(candidate)?.parameters.toList() ?? const [];
    var index = 0;
    for (final parameter in parameters) {
      final parameterName = parameter.name?.lexeme;
      if (parameterName == null) continue;
      Expression? value;
      if (parameter.isNamed) {
        value = arguments?.named[parameterName];
      } else {
        final positional = arguments?.positional ?? const <Expression>[];
        value = index < positional.length ? positional[index] : null;
        index++;
      }
      bound[parameterName] = value ?? _defaultOf(parameter);
    }
    sql.bindings.add(bound);
    for (final value in returned) {
      if (field == null) {
        _resolve(tree, value, sql, seen);
      } else if (value is RecordLiteral) {
        final named = value.fields.whereType<RecordLiteralNamedField>().where(
          (entry) => entry.name.lexeme == field,
        );
        if (named.isEmpty) {
          sql.holes.add((kind: HoleKind.unresolved, node: call, table: null));
        }
        for (final entry in named) {
          _resolve(tree, entry.fieldExpression, sql, seen);
        }
      } else {
        sql.holes.add((kind: HoleKind.unresolved, node: call, table: null));
      }
    }
    sql.bindings.removeLast();
  }
  seen.remove(key);
}

/// The expressions a function-like node returns: its expression body, or
/// every `return` of its own block.
List<Expression> _returned(AstNode function) {
  final body = bodyOf(function);
  return switch (body) {
    ExpressionFunctionBody(:final expression) => [expression],
    BlockFunctionBody() => [
      for (final node in nodesWhere(
        body,
        (n) =>
            n is ReturnStatement &&
            n.expression != null &&
            enclosingFunctions(n).first == function,
      ))
        (node as ReturnStatement).expression!,
    ],
    _ => const [],
  };
}

void _reference(
  Tree tree,
  Expression e,
  ResolvedSql sql,
  Set<String> seen, {
  required bool fromString,
}) {
  if (e is SimpleIdentifier &&
      sql.bindings.isNotEmpty &&
      sql.bindings.last.containsKey(e.name)) {
    final value = sql.bindings.last[e.name];
    if (value == null) return;
    final saved = sql.bindings.removeLast();
    _part(tree, value, sql, seen);
    sql.bindings.add(saved);
    return;
  }
  final name = switch (e) {
    SimpleIdentifier(:final name) => name,
    PrefixedIdentifier(:final identifier) => identifier.name,
    PropertyAccess(:final propertyName) => propertyName.name,
    _ => null,
  };
  final init = name == null
      ? null
      : (e is SimpleIdentifier ? localInitializer(e, name) : null) ??
            tree.constant(name, e, owner: _ownerOf(e));
  if (name != null && init != null && seen.add(name)) {
    _resolve(tree, init, sql, seen);
    seen.remove(name);
    return;
  }
  sql.holes.add((kind: HoleKind.unresolved, node: e, table: null));
}

void _hole(Tree tree, Expression e, ResolvedSql sql, Set<String> seen) {
  if (e is ParenthesizedExpression) {
    _hole(tree, e.expression, sql, seen);
    return;
  }
  if (e is ConditionalExpression) {
    for (final branch in [e.thenExpression, e.elseExpression]) {
      if (_isStringConstant(branch)) {
        _resolve(tree, branch, sql, seen);
      } else {
        _hole(tree, branch, sql, seen);
      }
      sql.text.write(' ; ');
    }
    return;
  }
  if (e is SimpleIdentifier &&
      sql.bindings.isNotEmpty &&
      sql.bindings.last.containsKey(e.name)) {
    final value = sql.bindings.last[e.name];
    if (value == null) return;
    final saved = sql.bindings.removeLast();
    _part(tree, value, sql, seen);
    sql.bindings.add(saved);
    return;
  }
  if (e is PrefixedIdentifier && e.identifier.name == 'sql') {
    var init = localInitializer(e, e.prefix.name);
    while (init is AwaitExpression || init is ParenthesizedExpression) {
      init = init is AwaitExpression
          ? init.expression
          : (init as ParenthesizedExpression).expression;
    }
    if (init is MethodInvocation || init is SimpleIdentifier) {
      final before = sql.holes.length;
      _follow(
        tree,
        init!,
        sql,
        seen,
        field: 'sql',
        getter: init is SimpleIdentifier ? init.name : null,
      );
      for (var i = before; i < sql.holes.length; i++) {
        if (sql.holes[i].node == init) {
          sql.holes[i] = (kind: HoleKind.unresolved, node: e, table: null);
        }
      }
      return;
    }
  }
  sql.text.write('?');
  final call = callOf(e);
  if (call != null) {
    final first = call.positional.isEmpty ? null : call.positional.first;
    if ((call.name == 'table' || call.name == 'fragment') &&
        call.target != null &&
        first != null &&
        first.toSource().startsWith('PersonalTable.')) {
      sql.holes.add((
        kind: HoleKind.fragment,
        node: e,
        table: first.toSource().substring('PersonalTable.'.length),
      ));
      return;
    }
    if (call.name == 'sqlIdentifier' && call.target == null) {
      sql.holes.add((kind: HoleKind.identifier, node: e, table: null));
      return;
    }
    final target = call.target;
    if (target is SimpleIdentifier && target.name == 'PublicSql') {
      sql.holes.add((kind: HoleKind.publicSql, node: e, table: null));
      return;
    }
  }
  final text = e.toSource();
  final named = RegExp(r'^(PersonalTable|SharedTable)\.(\w+)\.sqlName$');
  if (named.firstMatch(text) case final match?) {
    sql.holes.add((
      kind: match.group(1) == 'PersonalTable'
          ? HoleKind.personalName
          : HoleKind.sharedName,
      node: e,
      table: match.group(2),
    ));
    return;
  }
  if (e is SimpleIdentifier) {
    if (declaredTypeOf(e, e.name) == 'PublicSql') {
      sql.holes.add((kind: HoleKind.publicSql, node: e, table: null));
      return;
    }
    final init = localInitializer(e, e.name);
    if (init != null && callsStatic(init, 'PublicSql')) {
      sql.holes.add((kind: HoleKind.publicSql, node: e, table: null));
      return;
    }
    if (init != null && (_isStringConstant(init) || init is SwitchExpression)) {
      sql.text.write('');
      _resolve(tree, init, sql, seen);
      return;
    }
    if (tree.constant(e.name, e) case final constant?
        when _isStringConstant(constant) || constant is SimpleIdentifier) {
      if (seen.add(e.name)) {
        _resolve(tree, constant, sql, seen);
        seen.remove(e.name);
        return;
      }
    }
  }
  if (_isNumber(tree, e, <String>{})) {
    sql.text.write('0');
    return;
  }
  if (e is PrefixedIdentifier || e is PropertyAccess) {
    final name = e is PrefixedIdentifier
        ? e.identifier.name
        : (e as PropertyAccess).propertyName.name;
    if (tree.constant(name, e, owner: _ownerOf(e)) case final constant?
        when _isStringConstant(constant)) {
      _resolve(tree, constant, sql, seen);
      return;
    }
  }
  sql.holes.add((kind: HoleKind.unresolved, node: e, table: null));
}

/// Whether [e] is a numeric constant: a literal, a `const` number or integer
/// arithmetic over those. Such a value cannot carry SQL.
bool _isNumber(Tree tree, Expression e, Set<String> seen) => switch (e) {
  IntegerLiteral() || DoubleLiteral() => true,
  ParenthesizedExpression(:final expression) => _isNumber(
    tree,
    expression,
    seen,
  ),
  BinaryExpression(:final leftOperand, :final rightOperand, :final operator)
      when const {
        TokenType.PLUS,
        TokenType.MINUS,
        TokenType.STAR,
      }.contains(operator.type) =>
    _isNumber(tree, leftOperand, seen) && _isNumber(tree, rightOperand, seen),
  SimpleIdentifier(:final name) =>
    seen.add(name) &&
        switch (tree.constant(name, e)) {
          final constant? => _isNumber(tree, constant, seen),
          null => false,
        },
  _ => false,
};

/// The type a prefixed reference such as `Fragments.sql` names, or `null`
/// for an unprefixed one.
String? _ownerOf(Expression e) => switch (e) {
  PrefixedIdentifier(:final prefix) => prefix.name,
  PropertyAccess(:final target?) => target.toSource(),
  _ => null,
};

bool _isStringConstant(Expression e) =>
    e is SimpleStringLiteral ||
    e is AdjacentStrings ||
    e is StringInterpolation;

/// The SQL argument of [call] when it is a database call, or `null`.
///
/// The `unsafe*` calls always are. `execute` and `query` are when they have
/// a receiver, or a string or `Sql` argument. `scope.query(session, sql, …)`
/// carries its SQL second.
Expression? sqlArgument(Call call) {
  const unsafe = {
    'unsafeQuery',
    'unsafeExecute',
    'unsafeSimpleQuery',
    'unsafeSimpleExecute',
  };
  if (call.positional.isEmpty) return null;
  if (unsafe.contains(call.name)) return call.positional.first;
  if (call.name != 'execute' && call.name != 'query') return null;
  // An own-account key's query carries its SQL first, whatever its form.
  if (call.name == 'query' && isOwnKey(call.target)) {
    return call.positional.first;
  }
  final receiver = call.target?.toSource().toLowerCase() ?? '';
  if (call.name == 'query' && isScopeReceiver(call.target)) {
    return call.positional.length > 1 ? call.positional[1] : null;
  }
  final first = call.positional.first;
  final looksLikeSql =
      first is StringLiteral ||
      first is StringInterpolation ||
      (first is MethodInvocation && callsStatic(first, 'Sql'));
  // Any receiver counts, whatever its name (`pool.execute(statement)`): the
  // server has no other `execute` or `query` method.
  return looksLikeSql || receiver.isNotEmpty ? first : null;
}

/// Whether [target] is a privacy scope: named like one, or a parameter or
/// local declared as a `PrivacyScope` whatever its name.
bool isScopeReceiver(Expression? target) {
  if (target == null) return false;
  if (target.toSource().toLowerCase().contains('scope')) return true;
  return target is SimpleIdentifier &&
      declaredTypeOf(target, target.name) == 'PrivacyScope';
}

/// Whether [target] runs its own fragments: a privacy scope or an own-account
/// key, but not a database reached through one.
bool isScopedRunner(Expression? target) =>
    (isScopeReceiver(target) || isOwnKey(target)) &&
    !(target?.toSource().endsWith('.db') ?? false);

/// Whether [target] is an `OwnKey`: declared so, the callback parameter of
/// `OwnRead.run`, or named like a key.
bool isOwnKey(Expression? target) {
  if (target is! SimpleIdentifier) return false;
  final name = target.name;
  if (name.toLowerCase().endsWith('key') ||
      declaredTypeOf(target, name) == 'OwnKey') {
    return true;
  }
  for (final function in enclosingFunctions(target)) {
    if (function is! FunctionExpression) continue;
    final names = function.parameters?.parameters.map((p) => p.name?.lexeme);
    if (names == null || !names.contains(name)) continue;
    final run = function.parent?.parent;
    return run is MethodInvocation &&
        callsStatic(run, 'OwnRead', const {'run'});
  }
  return false;
}

/// The default value of [parameter], or `null`.
Expression? _defaultOf(FormalParameter parameter) =>
    parameter.defaultClause?.value;
