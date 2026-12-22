/// Design D14's checks: own-account keys, credentials, the proven key and
/// the sign-in attempts. Findings carry the D2 rule they extend: 8 for
/// stored values and attempt maps, 15 for where the named cases may run.
library;

import 'package:analyzer/dart/ast/ast.dart';

import 'ast.dart';
import 'rules.dart';
import 'tree.dart';

/// Types no field or top-level variable outside the privacy module may hold.
const _held = {
  'PrivacyScope',
  'SessionCredential',
  'RequestCredential',
  'KeyCredential',
  'LiveViewer',
  'OwnKey',
  'MutationTarget',
  'OwnCharacter',
  'ProvenCharacter',
};

/// Types a key holder may not take or reach.
const _handles = {
  'Session',
  'Transaction',
  'Opener',
  'DatabaseSession',
  'Database',
  'Serverpod',
};

/// Database calls a key holder may make only on its key.
const _queries = {
  'unsafeQuery',
  'unsafeExecute',
  'unsafeSimpleQuery',
  'unsafeSimpleExecute',
  'execute',
  'query',
};

/// The session-row readers that may call `LiveSessions.found`.
const _finders = {
  ('sso_sessions.dart', 'SsoSessions', '_live'),
  ('sso_sessions.dart', 'SsoSessions', '_select'),
  ('sso_sessions.dart', 'SsoSessions', 'readExactProjection'),
  ('session_management.dart', 'SessionManagement', '_pageActor'),
};

/// The file, class or extension, and name of the function enclosing [node]
/// that declares a method or function by name.
(String, String, String?) _placeOf(String file, AstNode node) {
  final function = enclosingFunctions(node)
      .where((f) => functionName(f) != '(closure)')
      .firstOrNull;
  final container = switch (node.thisOrAncestorMatching(
    (n) => n is ClassDeclaration || n is ExtensionDeclaration,
  )) {
    ClassDeclaration(:final namePart) => namePart.typeName.lexeme,
    ExtensionDeclaration(:final name?) => name.lexeme,
    _ => '',
  };
  return (file, container, function == null ? null : functionName(function));
}

/// Sign-in issuance and transfer, which take verified claims with an opener.
const _claimTakers = {'signIn', '_signIn', 'transferRefresh', 'transferLocked'};

/// Reads an `@AttemptSlot` map may make outside the expiry sweep.
const _slotReads = {'remove', 'containsKey', 'length'};

Iterable<T> _every<T extends AstNode>(AstNode root) =>
    nodesWhere(root, (node) => node is T).cast<T>();

/// D14's checks on [file].
List<Finding> ownRule(Context context, SourceFile file) {
  final findings = <Finding>[];
  void add(AstNode node, int rule, String what) =>
      findings.add(file.find(node, rule, what));
  final shipped = file.path.startsWith('lib/') || file.path.startsWith('bin/');
  final name = file.path.split('/').last;
  if (!file.isPrivacy) _declarations(context, file, add);
  for (final call in _every<MethodInvocation>(file.unit)) {
    final method = call.methodName.name;
    final owner = call.target?.toSource();
    if (shipped &&
        method == 'forTest' &&
        owner != 'Opener' &&
        context.tree.privacyTypes.contains(owner)) {
      add(call, 15, '$owner.forTest in shipped code');
    }
    if (method == 'readKey' && owner != null && !_isRunKey(call)) {
      add(call, 15, 'readKey() outside the key argument of OwnRead.run');
    }
    if (method == 'SessionKey' &&
        owner == null &&
        name != 'sso_sessions.dart') {
      if (name != 'sso_route.dart' || !_fromAttemptDigest(call)) {
        add(call, 15, 'SessionKey made outside the bearer lookup');
      }
    }
    if (method == 'CcpJwtVerifier' && name != 'server_sso.dart') {
      add(call, 15, 'CcpJwtVerifier built outside server_sso.dart');
    }
    final place = _placeOf(name, call);
    if ((method == 'AuthenticationInfo' && owner == null ||
            method == 'updateAuthenticated') &&
        place != ('sso_sessions.dart', 'SsoSessions', 'authenticate')) {
      add(call, 15, '$method outside SsoSessions.authenticate');
    }
    if (method == 'found' &&
        owner == 'LiveSessions' &&
        !_finders.contains(place)) {
      add(call, 15, 'LiveSessions.found outside the session-row readers');
    }
    if (method == 'fromProof' &&
        owner == 'ProvenCharacter' &&
        !_fromVerify(call)) {
      add(call, 15, 'ProvenCharacter.fromProof on a value verify did not make');
    }
    if (owner == 'OwnRead' && method == 'run') {
      final read = call.argumentList.arguments.elementAtOrNull(2);
      if (read is FunctionExpression) _keyHolder(read, add, callback: true);
    }
    if (owner == 'PrivacyScopes' && method == 'mutateProven') {
      final work = call.argumentList.arguments.elementAtOrNull(4);
      if (work is FunctionExpression) _proven(work, add);
    }
  }
  for (final function in _every<AstNode>(file.unit).where(isFunctionLike)) {
    if (hasParameterOf(function, const {'OwnKey'}) && !file.isPrivacy) {
      _keyHolder(function, add, callback: false);
    }
    if (hasParameterOf(function, const {'ProvenCharacter'})) {
      _proven(function, add);
    }
    if (hasParameterOf(function, const {'Opener'}) &&
        hasParameterOf(function, const {'CcpVerifiedIdentity'}) &&
        !_claimTakers.contains(functionName(function))) {
      add(
        function,
        15,
        '${functionName(function)} takes verified claims with an opener',
      );
    }
  }
  for (final node in _every<AstNode>(file.unit)) {
    final type = switch (node) {
      AsExpression(:final type) || IsExpression(:final type) => type,
      DeclaredVariablePattern(:final type?) => type,
      ObjectPattern(:final type) => type,
      _ => null,
    };
    if (typeName(type) == 'SessionKey' && name != 'sso_sessions.dart') {
      add(node, 15, 'a SessionKey cast or pattern');
    }
  }
  _attemptReads(context, file, add);
  return findings;
}

/// Whether [call] is the key argument of `OwnRead.run`.
bool _isRunKey(MethodInvocation call) {
  final list = call.parent;
  final run = list?.parent;
  return list is ArgumentList &&
      run is MethodInvocation &&
      run.methodName.name == 'run' &&
      run.target?.toSource() == 'OwnRead' &&
      list.arguments.indexOf(call) == 1;
}

/// Whether [call]'s argument is a local read from an attempt's
/// `sourceSessionDigest`.
bool _fromAttemptDigest(MethodInvocation call) {
  final argument = call.argumentList.arguments.singleOrNull;
  if (argument is! SimpleIdentifier) return false;
  final value = localInitializer(call, argument.name);
  return value != null && value.toSource().endsWith('.sourceSessionDigest');
}

/// Whether [call]'s argument is a final local made by `verify` on a
/// `CcpJwtVerifier` field of the enclosing class, in the same function.
bool _fromVerify(MethodInvocation call) {
  final argument = call.argumentList.arguments.firstOrNull;
  if (argument is! SimpleIdentifier) return false;
  final function = enclosingFunctions(call).lastOrNull;
  if (function == null) return false;
  final declaration = nodesWhere(
    function,
    (n) => n is VariableDeclaration && n.name.lexeme == argument.name,
  ).cast<VariableDeclaration>().singleOrNull;
  final list = declaration?.parent;
  if (list is! VariableDeclarationList || !list.isFinal) return false;
  var value = declaration!.initializer;
  if (value is AwaitExpression) value = value.expression;
  if (value is! MethodInvocation || value.methodName.name != 'verify') {
    return false;
  }
  final field = value.target;
  if (field is! SimpleIdentifier) return false;
  final owner = call.thisOrAncestorOfType<ClassDeclaration>();
  final body = owner?.body;
  if (body is! BlockClassBody) return false;
  return body.members.whereType<FieldDeclaration>().any(
    (member) =>
        !member.isStatic &&
        typeName(member.fields.type) == 'CcpJwtVerifier' &&
        member.fields.variables.any((v) => v.name.lexeme == field.name),
  );
}

/// Rule 8's declaration check: no field or top-level variable holds a
/// scope, credential, viewer, key or target, except an attempt's proven key.
///
/// A value class (a `final` class with a `const` constructor and only
/// `final` instance fields) may carry one for a call; it then counts as one
/// itself, and so does a sealed class it extends.
void _declarations(
  Context context,
  SourceFile file,
  void Function(AstNode, int, String) add,
) {
  final attempts = {
    for (final annotation in nodesWhere(
      file.unit,
      (n) => n is Annotation && n.name.name == 'AttemptSlot',
    ))
      ?(annotation as Annotation).arguments?.arguments.firstOrNull?.toSource(),
  };
  final aliases = <String, TypeAnnotation>{};
  final classes = <String, ClassDeclaration>{};
  for (final entry in context.tree.declarations) {
    switch (entry.node) {
      case final GenericTypeAlias alias:
        aliases[entry.name] = alias.type;
      case final ClassDeclaration declaration:
        classes[entry.name] = declaration;
    }
  }
  final held = {..._held};
  bool holds(TypeAnnotation? type, Set<String> seen) => switch (type) {
    NamedType(:final name, :final typeArguments) =>
      held.contains(name.lexeme) ||
          (seen.add(name.lexeme) && holds(aliases[name.lexeme], seen)) ||
          (typeArguments?.arguments.any((t) => holds(t, seen)) ?? false),
    RecordTypeAnnotation(:final positionalFields, :final namedFields) =>
      positionalFields.any((f) => holds(f.type, seen)) ||
          (namedFields?.fields.any((f) => holds(f.type, seen)) ?? false),
    _ => false,
  };
  Iterable<FieldDeclaration> fields(ClassDeclaration c) => switch (c.body) {
    BlockClassBody(:final members) =>
      members.whereType<FieldDeclaration>().where((f) => !f.isStatic),
    _ => const [],
  };
  bool isValue(ClassDeclaration c) =>
      c.finalKeyword != null &&
      fields(c).every((f) => f.fields.isFinal) &&
      switch (c.body) {
        BlockClassBody(:final members) =>
          members.whereType<ConstructorDeclaration>().any(
            (k) => k.constKeyword != null,
          ),
        _ => false,
      };
  for (var grew = true; grew;) {
    grew = false;
    for (final MapEntry(key: name, value: c) in classes.entries) {
      if (held.contains(name) ||
          attempts.contains(name) ||
          !fields(c).any((f) => holds(f.fields.type, {}))) {
        continue;
      }
      held.add(name);
      final parent = c.extendsClause?.superclass.name.lexeme;
      if (parent != null && classes[parent]?.sealedKeyword != null) {
        held.add(parent);
      }
      grew = true;
    }
  }
  void check(VariableDeclarationList list, ClassDeclaration? owner) {
    final type = list.type;
    final ownerName = owner?.namePart.typeName.lexeme;
    if (owner != null && isValue(owner)) return;
    for (final variable in list.variables) {
      final slot =
          list.parent is FieldDeclaration &&
          (list.parent! as FieldDeclaration).metadata.any(
            (m) => m.name.name == 'AttemptSlot',
          );
      final bad = type == null
          ? !slot &&
                nodesWhere(
                  variable.initializer ?? variable,
                  (n) =>
                      n is SimpleIdentifier && held.contains(n.name) ||
                      n is NamedType && held.contains(n.name.lexeme),
                ).isNotEmpty
          : holds(type, {}) &&
                !(attempts.contains(ownerName) &&
                    typeName(type) == 'ProvenCharacter');
      if (bad) {
        add(
          variable,
          8,
          'field ${variable.name.lexeme} holds a scope, credential or key',
        );
      }
    }
  }

  for (final declaration in file.unit.declarations) {
    switch (declaration) {
      case TopLevelVariableDeclaration(:final variables):
        check(variables, null);
      case ClassDeclaration(body: final BlockClassBody body):
        for (final member in body.members.whereType<FieldDeclaration>()) {
          check(member.fields, member.isStatic ? null : declaration);
        }
      default:
    }
  }
}

/// Whether [id] is a reference to a variable, not a member name, label or
/// declaration.
bool _isReference(SimpleIdentifier id) {
  final parent = id.parent;
  return switch (parent) {
    PropertyAccess(:final propertyName) => propertyName != id,
    PrefixedIdentifier(:final identifier) => identifier != id,
    MethodInvocation(:final methodName) => methodName != id,
    Label() || NamedType() || ConstructorName() => false,
    _ => true,
  };
}

/// Where [name] is declared in the functions enclosing [holder] (not in
/// [holder] itself): its declared type, whether it has one, and whether it
/// is an untyped parameter of a function literal. `null` when it is not a
/// local or parameter there.
({String? type, bool typed, bool literalParameter})? _outer(
  AstNode holder,
  String name,
) {
  for (final function in enclosingFunctions(holder)) {
    for (final FormalParameter parameter
        in parametersOf(function)?.parameters ?? const <FormalParameter>[]) {
      if (parameter.name?.lexeme != name) continue;
      final type = parameterType(parameter);
      return (
        type: typeName(type),
        typed: type != null,
        literalParameter: type == null && function is FunctionExpression,
      );
    }
    final candidates = [
      for (final node in nodesWhere(
        function,
        (n) =>
            (n is VariableDeclaration && n.name.lexeme == name) ||
            (n is DeclaredVariablePattern && n.name.lexeme == name),
      ))
        if (node.offset < holder.offset && _inScope(node, holder)) node,
    ];
    if (candidates.isNotEmpty) {
      final node = candidates.last;
      final type = switch (node) {
        VariableDeclaration(parent: final VariableDeclarationList list) =>
          list.type,
        DeclaredVariablePattern(:final type) => type,
        _ => null,
      };
      return (
        type: typeName(type),
        typed: type != null,
        literalParameter: false,
      );
    }
  }
  return null;
}

/// Whether the declaration [node] is visible at [holder]: [holder] lies
/// inside the block, case or loop that scopes [node].
bool _inScope(AstNode node, AstNode holder) {
  for (AstNode? scope = node.parent; scope != null; scope = scope.parent) {
    if (scope is Block ||
        scope is SwitchExpressionCase ||
        scope is SwitchPatternCase ||
        scope is ForStatement ||
        scope is ForElement ||
        scope is IfStatement ||
        scope is IfElement ||
        scope is CatchClause ||
        scope is FunctionBody) {
      for (AstNode? at = holder; at != null; at = at.parent) {
        if (identical(at, scope)) return true;
      }
      return false;
    }
  }
  return false;
}

/// The declared type of the field [name] of [holder]'s class, or `null`.
String? _fieldType(AstNode holder, String name) {
  final body = holder.thisOrAncestorOfType<ClassDeclaration>()?.body;
  if (body is! BlockClassBody) return null;
  for (final member in body.members.whereType<FieldDeclaration>()) {
    if (member.fields.variables.any((v) => v.name.lexeme == name)) {
      return typeName(member.fields.type);
    }
  }
  return null;
}

/// D14's key-holder rules on [holder]: an `OwnRead` callback, or a function
/// with an `OwnKey` parameter.
void _keyHolder(
  AstNode holder,
  void Function(AstNode, int, String) add, {
  required bool callback,
}) {
  final body = bodyOf(holder);
  if (body == null) return;
  final label = callback ? 'an OwnRead callback' : functionName(holder);
  final List<FormalParameter> parameters =
      parametersOf(holder)?.parameters.toList() ?? const [];
  final key = parameters
      .where((p) => callback || typeName(parameterType(p)) == 'OwnKey')
      .firstOrNull
      ?.name
      ?.lexeme;
  for (final FormalParameter parameter
      in parametersOf(holder)?.parameters ?? const <FormalParameter>[]) {
    final type = typeName(parameterType(parameter));
    if (_handles.contains(type)) {
      add(parameter, 15, '$label takes a $type');
    }
  }
  final own = declaredNames(holder);
  for (final node in _every<AstNode>(body)) {
    switch (node) {
      case PropertyAccess(propertyName: SimpleIdentifier(name: 'db')) ||
          PrefixedIdentifier(identifier: SimpleIdentifier(name: 'db')):
        add(node, 15, '$label reaches .db');
      case MethodInvocation(:final methodName, :final target)
          when _queries.contains(methodName.name) && target?.toSource() != key:
        add(node, 15, '$label runs ${methodName.name} on another runner');
      case NamedType(:final name) when name.lexeme == 'Serverpod':
        add(node, 15, '$label names Serverpod');
      case SimpleIdentifier(:final name)
          when _isReference(node) && !own.contains(name):
        if (name == 'Serverpod') {
          add(node, 15, '$label names Serverpod');
          continue;
        }
        final outer = _outer(holder, name);
        if (outer == null) {
          final field = _fieldType(holder, name);
          if (_handles.contains(field)) {
            add(node, 15, '$label reaches the $field field $name');
          }
        } else if (_handles.contains(outer.type)) {
          add(node, 15, '$label reaches the ${outer.type} $name');
        } else if (callback && outer.literalParameter) {
          add(node, 15, '$label reaches the untyped parameter $name');
        } else if (!outer.typed && !outer.literalParameter) {
          add(node, 15, '$label reaches the inferred local $name');
        }
      default:
    }
  }
}

/// D14's proven-key rules on [function]: a `mutateProven` callback or a
/// function with a `ProvenCharacter` parameter.
void _proven(AstNode function, void Function(AstNode, int, String) add) {
  final body = bodyOf(function);
  if (body == null) return;
  final label =
      function is FunctionExpression && function.parent is! FunctionDeclaration
      ? 'a mutateProven callback'
      : functionName(function);
  if (hasParameterOf(function, const {'CcpVerifiedIdentity'})) {
    add(function, 15, '$label takes verified claims besides the key');
  }
  final own = declaredNames(function);
  for (final node in _every<SimpleIdentifier>(body)) {
    if (!_isReference(node) || own.contains(node.name)) continue;
    final outer = _outer(function, node.name);
    if (outer == null) continue;
    if (outer.type == 'CcpVerifiedIdentity') {
      add(node, 15, '$label reaches outer verified claims ${node.name}');
    } else if (!outer.typed) {
      add(node, 15, '$label reaches the inferred local ${node.name}');
    }
  }
}

/// Rule 8's attempt-map reads: only by key outside the expiry sweep.
void _attemptReads(
  Context context,
  SourceFile file,
  void Function(AstNode, int, String) add,
) {
  final slots = context.tree.attemptSlots[file.path]?.keys.toSet() ?? {};
  if (slots.isEmpty) return;
  bool sweep(AstNode node) =>
      enclosingFunctions(node).any((f) => functionName(f) == '_sweepExpired');
  String? slotOf(Expression? e) => switch (e) {
    SimpleIdentifier(:final name) when slots.contains(name) => name,
    PropertyAccess(:final propertyName)
        when slots.contains(propertyName.name) =>
      propertyName.name,
    PrefixedIdentifier(:final identifier)
        when slots.contains(identifier.name) =>
      identifier.name,
    _ => null,
  };
  for (final node in _every<AstNode>(file.unit)) {
    final (slot, member) = switch (node) {
      PropertyAccess(:final target, :final propertyName) => (
        slotOf(target),
        propertyName.name,
      ),
      PrefixedIdentifier(:final prefix, :final identifier) => (
        slotOf(prefix),
        identifier.name,
      ),
      MethodInvocation(:final target, :final methodName) => (
        slotOf(target),
        methodName.name,
      ),
      ForEachParts(:final iterable) => (slotOf(iterable), 'in'),
      _ => (null, ''),
    };
    if (slot == null || _slotReads.contains(member) || sweep(node)) continue;
    add(node, 8, 'reads the attempt map $slot by $member');
  }
}
