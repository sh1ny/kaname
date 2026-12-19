/// The class catalogue and the model files, read as syntax (ADR 0027, design
/// D2 rules 1 and 4). `catalogue.dart` is `const`, so nothing here runs it.
library;

import 'package:analyzer/dart/ast/ast.dart';
import 'package:yaml/yaml.dart';

import 'ast.dart';
import 'tree.dart';

/// One condition of a personal table's visibility predicate.
typedef Condition = ({String kind, Map<String, String> arguments});

/// One personal table's catalogue entry.
final class PersonalEntry {
  /// Creates an entry read at [line].
  PersonalEntry(this.line, this.columns, this.conditions, this.facts);

  /// The line of the entry in the catalogue.
  final int line;

  /// Each column's class: `internal`, `steering`, `org`, `personal:<name>`
  /// or `null` for a value the check cannot read.
  final Map<String, String?> columns;

  /// The visibility conditions.
  final List<Condition> conditions;

  /// Derived facts as `name -> internal column`.
  final Map<String, String> facts;
}

/// The catalogue file and the fragments file, parsed.
final class CatalogueModel {
  CatalogueModel._(
    this.file,
    this.personal,
    this.shared,
    this.models,
    this.serverOutcomes,
    this.liveSources,
    this.sqlNames,
    this.fragments,
    this.ownFragments,
    this.problems,
  );

  /// Reads [catalogue] (`catalogue.dart`) and [fragments] (`fragments.dart`).
  factory CatalogueModel.parse(String catalogue, String fragments) {
    final file = SourceFile('lib/src/privacy/catalogue.dart', catalogue);
    final problems = <Finding>[];
    final classes = <String, String>{};
    for (final declaration in file.unit.declarations) {
      if (declaration is! TopLevelVariableDeclaration) continue;
      for (final variable in declaration.variables.variables) {
        final init = variable.initializer;
        if (init == null) continue;
        final call = callOf(init);
        if (call?.name == 'PersonalColumn') {
          classes[variable.name.lexeme] =
              'personal:${call!.positional.first.toSource()}';
        } else if (init is SimpleIdentifier) {
          classes[variable.name.lexeme] = init.name;
        } else if (call?.name == 'OrgColumn._' ||
            variable.name.lexeme == 'org') {
          classes[variable.name.lexeme] = 'org';
        } else if (call != null &&
            (call.name == 'InternalColumn._' ||
                call.name == '_' &&
                    call.target?.toSource() == 'InternalColumn')) {
          classes[variable.name.lexeme] =
              call.named['steering'] is BooleanLiteral &&
                  (call.named['steering']! as BooleanLiteral).value
              ? 'steering'
              : 'internal';
        } else if (variable.name.lexeme == 'internal') {
          classes[variable.name.lexeme] = 'internal';
        }
      }
    }
    String? label(Expression value) {
      final name = value is SimpleIdentifier ? value.name : null;
      return name == null ? null : classes[name];
    }

    final personal = <String, PersonalEntry>{};
    final shared = <String, Map<String, String?>>{};
    final models = <String, String>{};
    final outcomes = <String>{};
    final live = <String, String>{};

    Map<String, String?> columns(SetOrMapLiteral map, String where) {
      final result = <String, String?>{};
      for (final element in map.elements) {
        if (element is! MapLiteralEntry ||
            element.key is! SimpleStringLiteral) {
          problems.add(file.find(element, 1, 'unreadable column in $where'));
          continue;
        }
        final name = (element.key as SimpleStringLiteral).value;
        if (result.containsKey(name)) {
          problems.add(file.find(element, 1, '$where.$name is classed twice'));
        }
        result[name] = label(element.value);
        if (result[name] == null) {
          problems.add(file.find(element, 1, '$where.$name has no class'));
        }
      }
      return result;
    }

    for (final declaration in file.unit.declarations) {
      if (declaration is! TopLevelVariableDeclaration) continue;
      for (final variable in declaration.variables.variables) {
        final init = variable.initializer;
        if (init is! SetOrMapLiteral) continue;
        switch (variable.name.lexeme) {
          case 'personalTables':
            for (final element in init.elements.whereType<MapLiteralEntry>()) {
              final key = _enumName(element.key);
              final call = callOf(element.value);
              if (key == null || call == null) {
                problems.add(file.find(element, 1, 'unreadable table entry'));
                continue;
              }
              final facts = <String, String>{};
              for (final fact in _list(call.named['facts'])) {
                final factCall = callOf(fact);
                if (factCall != null && factCall.positional.length == 2) {
                  facts[_string(factCall.positional[0])] = _string(
                    factCall.positional[1],
                  );
                }
              }
              personal[key] = PersonalEntry(
                file.lineOf(element),
                call.named['columns'] is SetOrMapLiteral
                    ? columns(call.named['columns']! as SetOrMapLiteral, key)
                    : {},
                [
                  for (final condition in _list(call.named['visibility']))
                    _condition(condition),
                ],
                facts,
              );
            }
          case 'sharedTables':
            for (final element in init.elements.whereType<MapLiteralEntry>()) {
              final key = _enumName(element.key);
              if (key == null || element.value is! SetOrMapLiteral) {
                problems.add(file.find(element, 1, 'unreadable table entry'));
                continue;
              }
              shared[key] = columns(element.value as SetOrMapLiteral, key);
            }
          case 'protocolModels':
            for (final element in init.elements.whereType<MapLiteralEntry>()) {
              models[_string(element.key)] = element.value
                  .toSource()
                  .replaceFirst('ModelKind.', '');
            }
          case 'serverOutcomes':
            for (final element in init.elements) {
              if (element is Expression) outcomes.add(_string(element));
            }
          case 'liveSources':
            for (final element in init.elements.whereType<MapLiteralEntry>()) {
              live[_string(element.key)] = element.value
                  .toSource()
                  .replaceFirst('DataClass.', '');
            }
        }
      }
    }
    final sqlNames = <String, String>{};
    final fragmentNames = <String, String>{};
    final ownNames = <String, String>{};
    final fragmentFile = SourceFile(
      'lib/src/privacy/fragments.dart',
      fragments,
    );
    final constants = <String, String>{};
    for (final declaration in fragmentFile.unit.declarations) {
      if (declaration is! TopLevelVariableDeclaration) continue;
      for (final variable in declaration.variables.variables) {
        if (variable.initializer case SimpleStringLiteral(:final value)) {
          constants[variable.name.lexeme] = value;
        }
      }
    }
    for (final node in nodesWhere(
      fragmentFile.unit,
      (n) => n is SwitchExpression,
    )) {
      // Key fragments are the cases of `ownFragment` (design D14); every
      // other identifier case is a scope fragment.
      final own =
          node.thisOrAncestorOfType<FunctionDeclaration>()?.name.lexeme ==
          'ownFragment';
      for (final switchCase in (node as SwitchExpression).cases) {
        final key = switchCase.guardedPattern.pattern.toSource();
        switch (switchCase.expression) {
          case SimpleStringLiteral(:final value):
            sqlNames[key] = value;
          case SimpleIdentifier(:final name):
            (own ? ownNames : fragmentNames)[key] = name;
        }
      }
    }
    final scopeFragments = {
      for (final MapEntry(:key, :value) in fragmentNames.entries)
        key.substring(key.indexOf('.') + 1): ?constants[value],
    };
    return CatalogueModel._(
      file,
      personal,
      shared,
      models,
      outcomes,
      live,
      sqlNames,
      scopeFragments,
      {
        // A table without its own case reads the scope fragment rebound to
        // the key's parameter, as `ownFragment`'s default case does.
        for (final MapEntry(:key, :value) in scopeFragments.entries)
          key: value.replaceAll('@scope_account', '@own_account'),
        for (final MapEntry(:key, :value) in ownNames.entries)
          key.substring(key.indexOf('.') + 1): ?constants[value],
      },
      problems,
    );
  }

  /// The parsed catalogue file.
  final SourceFile file;

  /// Personal tables by enum value name.
  final Map<String, PersonalEntry> personal;

  /// Org and public tables by enum value name, with their columns.
  final Map<String, Map<String, String?>> shared;

  /// Protocol models by name, with their `ModelKind` name.
  final Map<String, String> models;

  /// The server types that hold only a mutation's outcome.
  final Set<String> serverOutcomes;

  /// Live EVE operations by generated client method, with their `DataClass`
  /// name.
  final Map<String, String> liveSources;

  /// SQL names by `PersonalTable.x` or `SharedTable.x`.
  final Map<String, String> sqlNames;

  /// Fragment SQL by personal table enum value name.
  final Map<String, String> fragments;

  /// Key fragment SQL (`ownFragment`, design D14) by personal table enum
  /// value name.
  final Map<String, String> ownFragments;

  /// Entries the check could not read.
  final List<Finding> problems;

  /// The SQL names of the personal tables.
  Set<String> get personalSql => {
    for (final name in personal.keys) ?sqlNames['PersonalTable.$name'],
  };

  /// The enum value name of the table called [sql], or `null`.
  String? enumOf(String sql) {
    for (final MapEntry(:key, :value) in sqlNames.entries) {
      if (value == sql) return key.substring(key.indexOf('.') + 1);
    }
    return null;
  }

  /// Every type name a `Delivery.outcome` may carry.
  Set<String> get outcomeTypes => {
    ...serverOutcomes,
    for (final MapEntry(:key, :value) in models.entries)
      if (value == 'outcome') key,
  };

  static String? _enumName(Expression key) => switch (key) {
    PrefixedIdentifier(:final identifier) => identifier.name,
    _ => null,
  };

  static String _string(Expression e) =>
      e is SimpleStringLiteral ? e.value : '';

  static List<Expression> _list(Expression? e) =>
      e is ListLiteral ? e.elements.whereType<Expression>().toList() : const [];

  static Condition _condition(Expression e) {
    final call = callOf(e);
    if (call == null) return (kind: e.toSource(), arguments: const {});
    final arguments = <String, String>{
      for (final MapEntry(:key, :value) in call.named.entries)
        key: value is SimpleStringLiteral
            ? value.value
            : value is PrefixedIdentifier
            ? value.identifier.name
            : value.toSource(),
      for (final (index, value) in call.positional.indexed)
        '$index': value is SimpleStringLiteral ? value.value : value.toSource(),
    };
    return (kind: call.name, arguments: arguments);
  }
}

/// One table of a Serverpod model file.
typedef ModelTable = ({String className, String path, Set<String> columns});

/// The model files (`*.spy.yaml`) read as classes, enums, exceptions and
/// tables.
final class ModelSchema {
  ModelSchema._(this.tables, this.models);

  /// Reads [files], a map from path to YAML text.
  factory ModelSchema.parse(Map<String, String> files) {
    final tables = <String, ModelTable>{};
    final models = <String, ({String kind, String path})>{};
    for (final MapEntry(key: path, value: text) in files.entries) {
      final document = loadYaml(text);
      if (document is! YamlMap) continue;
      for (final kind in const ['class', 'enum', 'exception']) {
        final name = document[kind];
        if (name is! String) continue;
        final table = document['table'];
        if (table is String) {
          final fields = document['fields'];
          tables[table] = (
            className: name,
            path: path,
            columns: {
              'id',
              if (fields is YamlMap)
                for (final MapEntry(:key, :value) in fields.entries)
                  if (!'$value'.contains('!persist')) '$key',
            },
          );
        } else {
          models[name] = (kind: kind, path: path);
        }
      }
    }
    return ModelSchema._(tables, models);
  }

  /// Tables by SQL name.
  final Map<String, ModelTable> tables;

  /// Classes, enums and exceptions without a table, by name.
  final Map<String, ({String kind, String path})> models;
}

/// Everything the rules look up from the catalogue and the models.
final class Facts {
  /// Creates the facts a rule set needs.
  const Facts({
    required this.personalSql,
    required this.personalRows,
    required this.outcomeTypes,
    required this.replyClasses,
    required this.authenticatedCalls,
    required this.visibility,
    required this.model,
  });

  /// Reads the facts of [model] and [schema].
  factory Facts.of(
    CatalogueModel model,
    ModelSchema schema,
    Set<String> authenticatedCalls,
  ) {
    final personalSql = model.personalSql;
    return Facts(
      personalSql: personalSql,
      personalRows: {
        for (final MapEntry(:key, :value) in schema.tables.entries)
          if (personalSql.contains(key)) ...{
            value.className: key,
            '${value.className}Table': key,
          },
      },
      outcomeTypes: model.outcomeTypes,
      replyClasses: {
        for (final MapEntry(:key, :value) in schema.models.entries)
          if (value.kind != 'enum' && model.models.containsKey(key)) key,
        for (final MapEntry(:key, :value) in schema.tables.entries)
          if (model.enumOf(key) != null) value.className,
      },
      authenticatedCalls: authenticatedCalls,
      visibility: model,
      model: schema,
    );
  }

  /// SQL names of the personal tables.
  final Set<String> personalSql;

  /// Generated row and table class names of the personal tables, with their
  /// SQL names.
  final Map<String, String> personalRows;

  /// Type names `Delivery.outcome` may carry.
  final Set<String> outcomeTypes;

  /// Serializable classes a worker must not name.
  final Set<String> replyClasses;

  /// Methods that read EVE data with a character's token.
  final Set<String> authenticatedCalls;

  /// The catalogue, for rule 4.
  final CatalogueModel visibility;

  /// The model files.
  final ModelSchema model;
}
