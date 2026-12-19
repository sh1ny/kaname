/// The parsed server tree the privacy bypass check reads (ADR 0027, design
/// D2). Nothing here resolves types: every rule works on syntax.
library;

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/source/line_info.dart';
import 'package:path/path.dart' as p;

/// One finding of the check.
final class Finding {
  /// Creates a finding of [rule] at [file]:[line].
  const Finding(this.file, this.line, this.rule, this.detail);

  /// The path relative to the server package, with forward slashes.
  final String file;

  /// The one-based line.
  final int line;

  /// The number of the rule in design D2.
  final int rule;

  /// What the rule found.
  final String detail;

  @override
  String toString() => '$file:$line rule $rule: $detail';
}

/// One parsed Dart file.
final class SourceFile {
  /// Parses [content] as the file at [path].
  factory SourceFile(String path, String content) {
    final result = parseString(content: content, throwIfDiagnostics: false);
    return SourceFile._(path, result.unit, result.lineInfo);
  }

  SourceFile._(this.path, this.unit, this._lines);

  /// The path relative to the server package.
  final String path;

  /// The parsed unit.
  final CompilationUnit unit;

  final LineInfo _lines;

  /// Whether the file belongs to the privacy module.
  bool get isPrivacy => path.startsWith('lib/src/privacy/');

  /// The one-based line of [node].
  int lineOf(AstNode node) => _lines.getLocation(node.offset).lineNumber;

  /// Records a finding of [rule] at [node].
  Finding find(AstNode node, int rule, String detail) =>
      Finding(path, lineOf(node), rule, detail);
}

/// Every parsed file of the tree and what rules look up across files.
final class Tree {
  /// Indexes [files].
  Tree(this.files) {
    for (final file in files) {
      _libraries[file.unit] = _libraryOf(file);
      for (final declaration in file.unit.declarations) {
        _index(declaration, file);
      }
    }
  }

  /// The files, in a stable order.
  final List<SourceFile> files;

  /// Top-level and static `const` or `final` initializers by name, with the
  /// library and the type that declare each.
  final Map<String, List<_Constant>> _constants = {};

  /// The library each parsed unit belongs to: its own path, or for a part
  /// file the path of the library it is part of.
  final Map<CompilationUnit, String> _libraries = {};

  /// The initializer [name] refers to at [from], or `null` when no
  /// declaration matches or more than one could.
  ///
  /// [owner] is the type a prefixed reference names. Unprefixed, a static
  /// field of the enclosing type wins, then a top-level constant of the same
  /// library. A private name never resolves to another library; a public one
  /// resolves there only when exactly one library declares it.
  Expression? constant(String name, AstNode from, {String? owner}) {
    final all = _constants[name] ?? const <_Constant>[];
    final library = _libraries[from.root];
    Expression? only(Iterable<_Constant> found) =>
        found.length == 1 ? found.single.init : null;
    bool here(_Constant c) => c.library == library;
    if (owner != null) {
      final typed = all.where((c) => c.owner == owner);
      final local = typed.where(here);
      return only(local.isNotEmpty ? local : typed);
    }
    final enclosing = from
        .thisOrAncestorOfType<ClassDeclaration>()
        ?.namePart
        .typeName
        .lexeme;
    if (enclosing != null) {
      final field = all.where((c) => here(c) && c.owner == enclosing);
      if (field.isNotEmpty) return only(field);
    }
    final top = all.where((c) => c.owner.isEmpty);
    final local = top.where(here);
    if (local.isNotEmpty) return only(local);
    return name.startsWith('_') ? null : only(top);
  }

  /// Variables annotated `@admissionSlot`, each as its library, the class it
  /// is a field of (empty at top level) and its name.
  final Set<(String, String, String)> admissionSlots = {};

  /// Whether the variable [name], written from [file] inside the class
  /// [owner] (empty outside a class), is an annotated admission slot: a field
  /// of that class, or a top-level variable of the same library.
  bool isAdmissionSlot(SourceFile file, String owner, String name) {
    final library = _libraryOf(file);
    return admissionSlots.contains((library, owner, name)) ||
        admissionSlots.contains((library, '', name));
  }

  /// The valid `@AttemptSlot(T)` maps by file path, then field name, with the
  /// class that declares each.
  ///
  /// A slot is valid when it is a field of a class, its map's value type is
  /// the type `T` the annotation names, and `T` is a class declared in the
  /// same file.
  final Map<String, Map<String, String>> attemptSlots = {};

  /// The `@AttemptSlot` annotations that are not valid, with the file that
  /// holds each and why.
  final List<({SourceFile file, AstNode node, String slot, String why})>
  _badSlots = [];

  final List<({SourceFile file, Annotation node, String slot, String type})>
  _slotTypes = [];

  /// Every invalid `@AttemptSlot`: the annotation does not bind a map of the
  /// named class, or that class has a field of a type not allowed in an
  /// attempt.
  late final List<({SourceFile file, AstNode node, String slot, String why})>
  badAttemptSlots = [..._badSlots, ..._fieldProblems()];

  /// The types an attempt's field may have, besides enums declared in the
  /// tree and records of these (design D14: the source numbers and the
  /// proven key, never a viewer or the verified identity).
  static const attemptFieldTypes = {
    'int',
    'String',
    'bool',
    'DateTime',
    'SsoRequestedGrant',
    'LinkSource',
    'ClientKey',
    'ProvenCharacter',
    'CcpGrant',
    'NativeRefusal',
  };

  List<({SourceFile file, AstNode node, String slot, String why})>
  _fieldProblems() {
    final enums = {
      for (final entry in declarations)
        if (entry.node is EnumDeclaration) entry.name,
    };
    bool allowed(TypeAnnotation? type) => switch (type) {
      NamedType(:final name, :final typeArguments) when name.lexeme == 'Set' =>
        switch (typeArguments?.arguments) {
          [NamedType(:final name)] => name.lexeme == 'String',
          _ => false,
        },
      NamedType(:final name) =>
        attemptFieldTypes.contains(name.lexeme) || enums.contains(name.lexeme),
      RecordTypeAnnotation(:final positionalFields, :final namedFields) =>
        positionalFields.every((field) => allowed(field.type)) &&
            (namedFields?.fields.every((field) => allowed(field.type)) ?? true),
      _ => false,
    };
    final problems =
        <({SourceFile file, AstNode node, String slot, String why})>[];
    final seen = <String>{};
    final typedefs = {
      for (final entry in declarations)
        if (entry.node case final GenericTypeAlias alias
            when const {'SsoRequestedGrant', 'LinkSource'}.contains(entry.name))
          entry.name: alias,
    };
    for (final (:file, :node, :slot, :type) in _slotTypes) {
      if (!seen.add('${file.path}|$slot')) continue;
      void report(String why) =>
          problems.add((file: file, node: node, slot: slot, why: why));
      final classes = file.unit.declarations.whereType<ClassDeclaration>();
      for (final declaration in classes) {
        final name = declaration.namePart.typeName.lexeme;
        final supers = <String?>[
          declaration.extendsClause?.superclass.name.lexeme,
          ...?declaration.withClause?.mixinTypes.map((t) => t.name.lexeme),
          ...?declaration.implementsClause?.interfaces.map(
            (t) => t.name.lexeme,
          ),
        ].whereType<String>().toList();
        if (name == type) {
          if (declaration.finalKeyword == null ||
              declaration.abstractKeyword != null) {
            report('$type is not a final class');
          }
          if (supers.isNotEmpty) {
            report('$type has an extends, with or implements clause');
          }
        } else if (supers.contains(type)) {
          report('$name extends or implements $type');
        }
        if (name != type || declaration.body is! BlockClassBody) continue;
        for (final member in (declaration.body as BlockClassBody).members) {
          if (member is! FieldDeclaration || member.isStatic) continue;
          if (allowed(member.fields.type)) continue;
          for (final variable in member.fields.variables) {
            report(
              '$type.${variable.name.lexeme} is not a type an attempt '
              'may hold',
            );
          }
        }
      }
      for (final MapEntry(:key, :value) in typedefs.entries) {
        final fields = switch (value.type) {
          RecordTypeAnnotation(:final positionalFields, :final namedFields) => [
            ...positionalFields,
            ...?namedFields?.fields,
          ],
          _ => const <RecordTypeAnnotationField>[],
        };
        for (final field in fields) {
          if (!allowed(field.type)) {
            report(
              '$key.${field is RecordTypeAnnotationNamedField ? field.name.lexeme : ''} is not a type an attempt may hold',
            );
          }
        }
      }
    }
    return problems;
  }

  /// Every method, getter and top-level function declared in the tree, by
  /// name, as its function-like node.
  ///
  /// Used to read SQL a helper builds: a helper's text counts only when every
  /// declaration of its name reads cleanly.
  late final Map<String, List<AstNode>> callables = _callables();

  Map<String, List<AstNode>> _callables() {
    final found = <String, List<AstNode>>{};
    for (final file in files) {
      for (final node in file.unit.declarations) {
        final members = switch (node) {
          ClassDeclaration(:final body) ||
          MixinDeclaration(:final body) ||
          ExtensionDeclaration(:final body) => switch (body) {
            BlockClassBody(:final members) => members,
            _ => const <ClassMember>[],
          },
          _ => const <ClassMember>[],
        };
        if (node is FunctionDeclaration) {
          (found[node.name.lexeme] ??= []).add(node.functionExpression);
        }
        for (final member in members) {
          if (member is MethodDeclaration) {
            (found[member.name.lexeme] ??= []).add(member);
          }
        }
      }
    }
    return found;
  }

  /// The names of methods and functions declared in the tree whose declared
  /// return type visibly contains `PrivacyScope`, such as
  /// `Future<PrivacyScope?>` or a record with a `PrivacyScope` field.
  ///
  /// A name counts only when every declaration of it returns one, so a
  /// same-named method that returns something else is not a scope maker.
  late final Set<String> scopeMakers = _scopeMakers();

  /// Every top-level declaration with its name.
  final List<({String name, AstNode node, SourceFile file, bool type})>
  declarations = [];

  /// The public class-like names the privacy module declares.
  Set<String> get privacyTypes => {
    for (final entry in declarations)
      if (entry.type && entry.file.isPrivacy && !entry.name.startsWith('_'))
        entry.name,
  };

  /// Every class-like name declared anywhere in the tree.
  Set<String> get typeNames => {
    for (final entry in declarations)
      if (entry.type) entry.name,
  };

  Set<String> _scopeMakers() {
    final returns = <String, List<bool>>{};
    for (final file in files) {
      for (final node in file.unit.declarations) {
        final members = switch (node) {
          ClassDeclaration(:final body) ||
          MixinDeclaration(:final body) ||
          ExtensionDeclaration(:final body) => switch (body) {
            BlockClassBody(:final members) => members,
            _ => const <ClassMember>[],
          },
          _ => const <ClassMember>[],
        };
        if (node is FunctionDeclaration) {
          (returns[node.name.lexeme] ??= []).add(
            _mentionsScope(node.returnType, scopeAliases),
          );
        }
        for (final member in members) {
          if (member is MethodDeclaration && !member.isGetter) {
            (returns[member.name.lexeme] ??= []).add(
              _mentionsScope(member.returnType, scopeAliases),
            );
          }
        }
      }
    }
    return {
      for (final MapEntry(:key, :value) in returns.entries)
        if (value.every((returnsScope) => returnsScope)) key,
    };
  }

  /// The typedef names whose aliased type visibly contains `PrivacyScope`,
  /// such as `typedef Read<T> = ({PrivacyScope? scope, T page})`.
  ///
  /// A function that returns `Read<Page>` returns a scope as much as one
  /// that spells the record out.
  late final Set<String> scopeAliases = _scopeAliases();

  Set<String> _scopeAliases() {
    final aliases = <String>{};
    var grew = true;
    while (grew) {
      grew = false;
      for (final entry in declarations) {
        if (entry.node case GenericTypeAlias(:final type)
            when !aliases.contains(entry.name) &&
                _mentionsScope(type, aliases)) {
          aliases.add(entry.name);
          grew = true;
        }
      }
    }
    return aliases;
  }

  static bool _mentionsScope(
    TypeAnnotation? type, [
    Set<String> aliases = const {},
  ]) => switch (type) {
    NamedType(:final name, :final typeArguments) =>
      name.lexeme == 'PrivacyScope' ||
          aliases.contains(name.lexeme) ||
          (typeArguments?.arguments.any((a) => _mentionsScope(a, aliases)) ??
              false),
    RecordTypeAnnotation(:final positionalFields, :final namedFields) =>
      positionalFields.any((f) => _mentionsScope(f.type, aliases)) ||
          (namedFields?.fields.any((f) => _mentionsScope(f.type, aliases)) ??
              false),
    _ => false,
  };

  void _index(CompilationUnitMember declaration, SourceFile file) {
    void add(String name, {bool type = false}) => declarations.add((
      name: name,
      node: declaration,
      file: file,
      type: type,
    ));
    switch (declaration) {
      case ClassDeclaration(:final namePart):
        add(namePart.typeName.lexeme, type: true);
      case EnumDeclaration(:final namePart):
        add(namePart.typeName.lexeme, type: true);
      case ExtensionTypeDeclaration(:final namePart):
        add(namePart.typeName.lexeme, type: true);
      case MixinDeclaration(:final name):
        add(name.lexeme, type: true);
      case TypeAlias(:final name):
        add(name.lexeme, type: true);
      case FunctionDeclaration(:final name):
        add(name.lexeme);
      case TopLevelVariableDeclaration(:final variables):
        for (final variable in variables.variables) {
          add(variable.name.lexeme);
        }
      default:
    }
    switch (declaration) {
      case TopLevelVariableDeclaration(:final variables):
        _variables(variables, file);
      case ClassDeclaration(:final body, :final namePart):
        if (body is BlockClassBody) {
          for (final member in body.members) {
            if (member is FieldDeclaration) {
              _variables(member.fields, file, namePart.typeName.lexeme);
            }
          }
        }
      case ExtensionDeclaration(:final body):
        if (body is BlockClassBody) {
          for (final member in body.members) {
            if (member is FieldDeclaration) _variables(member.fields, file);
          }
        }
      default:
    }
  }

  void _variables(
    VariableDeclarationList list,
    SourceFile file, [
    String owner = '',
  ]) {
    final metadata = (list.parent as AnnotatedNode).metadata;
    final slot = metadata.any(
      (annotation) => annotation.name.name == 'admissionSlot',
    );
    final attempt = metadata
        .where((annotation) => annotation.name.name == 'AttemptSlot')
        .firstOrNull;
    for (final variable in list.variables) {
      if (slot) {
        admissionSlots.add((_libraryOf(file), owner, variable.name.lexeme));
      }
      if (attempt != null) _attemptSlot(attempt, list, variable, file, owner);
      if ((list.isConst || list.isFinal) && variable.initializer != null) {
        (_constants[variable.name.lexeme] ??= []).add((
          init: variable.initializer!,
          library: _libraryOf(file),
          owner: owner,
        ));
      }
    }
  }

  void _attemptSlot(
    Annotation annotation,
    VariableDeclarationList list,
    VariableDeclaration variable,
    SourceFile file,
    String owner,
  ) {
    void bad(String why) => _badSlots.add((
      file: file,
      node: annotation,
      slot: variable.name.lexeme,
      why: '${variable.name.lexeme}: $why',
    ));
    final named = switch (annotation.arguments?.arguments) {
      [SimpleIdentifier(:final name)] => name,
      _ => null,
    };
    if (named == null) return bad('the annotation names no type');
    if (owner.isEmpty) return bad('it is not a field of a class');
    final declared = file.unit.declarations.any(
      (member) => switch (member) {
        ClassDeclaration(:final namePart) => namePart.typeName.lexeme == named,
        _ => false,
      },
    );
    if (!declared) return bad('$named is not a class declared in this file');
    // `Map<String, T>`, declared so or inferred from a `<String, T>{}`
    // literal: no other container or key type (design D2 rule 8).
    final arguments = switch ((list.type, variable.initializer)) {
      (NamedType(:final name, :final typeArguments?), _)
          when name.lexeme == 'Map' =>
        typeArguments.arguments,
      (null, SetOrMapLiteral(:final typeArguments?)) => typeArguments.arguments,
      _ => const <TypeAnnotation>[],
    };
    final value = switch (arguments) {
      [NamedType(name: Token(lexeme: 'String')), NamedType(:final name)] =>
        name.lexeme,
      _ => null,
    };
    if (value != named) {
      return bad('it is not a Map<String, $named>');
    }
    _slotTypes.add((
      file: file,
      node: annotation,
      slot: variable.name.lexeme,
      type: named,
    ));
    (attemptSlots[file.path] ??= {})[variable.name.lexeme] = owner;
  }
}

/// A `const` or `final` initializer, the library that declares it and the
/// type it is a field of (empty at top level).
typedef _Constant = ({Expression init, String library, String owner});

/// The library [file] belongs to: its own path, or the path its `part of`
/// directive names.
String _libraryOf(SourceFile file) {
  for (final directive in file.unit.directives) {
    if (directive case PartOfDirective(:final uri?)) {
      final target = uri.stringValue;
      if (target != null) {
        return p.posix.normalize(
          p.posix.join(p.posix.dirname(file.path), target),
        );
      }
    }
  }
  return file.path;
}
