import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

/// The privacy module's sealed value, relative to the server package.
const _sealed = 'lib/src/privacy/sealed.dart';

/// The public members `Sealed` declares, and whether its `toString` returns
/// a constant string.
({List<String> members, bool constantToString}) _shape(String source) {
  final unit = parseString(content: source, throwIfDiagnostics: false).unit;
  final declaration = unit.declarations
      .whereType<ClassDeclaration>()
      .where((node) => node.namePart.typeName.lexeme == 'Sealed')
      .singleOrNull;
  if (declaration == null) fail('no class Sealed');
  final members = <String>[];
  var constantToString = false;
  for (final member in declaration.body.members) {
    switch (member) {
      case ConstructorDeclaration(:final name):
        final named = name?.lexeme ?? '';
        if (!named.startsWith('_')) members.add('Sealed.$named');
      case FieldDeclaration(:final fields):
        for (final variable in fields.variables) {
          if (!variable.name.lexeme.startsWith('_')) {
            members.add(variable.name.lexeme);
          }
        }
      case MethodDeclaration(:final name, :final body):
        if (name.lexeme.startsWith('_')) continue;
        members.add(name.lexeme);
        if (name.lexeme == 'toString') {
          constantToString =
              body is ExpressionFunctionBody &&
              body.expression is SimpleStringLiteral;
        }
      default:
        members.add(member.toSource());
    }
  }
  return (members: members, constantToString: constantToString);
}

void main() {
  test('the check sees a readable or comparable sealed value', () {
    final shape = _shape(r'''
      final class Sealed<T> {
        Sealed(this.value);
        final T value;
        @override
        String toString() => 'Sealed($value)';
        @override
        bool operator ==(Object other) => other is Sealed && other.value == value;
        @override
        int get hashCode => value.hashCode;
        T map() => value;
      }
    ''');
    expect(shape.members, [
      'Sealed.',
      'value',
      'toString',
      '==',
      'hashCode',
      'map',
    ]);
    expect(shape.constantToString, isFalse);
  });

  test('Sealed has no public member besides a constant toString', () {
    final server = p.normalize(p.absolute('../../server/kaname_server'));
    final shape = _shape(File(p.join(server, _sealed)).readAsStringSync());
    expect(shape.members, ['toString']);
    expect(shape.constantToString, isTrue);
  });
}
