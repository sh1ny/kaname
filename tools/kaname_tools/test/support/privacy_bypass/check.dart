/// Runs the privacy bypass rules over a parsed tree and loads the real server
/// tree (ADR 0027, design D2).
library;

import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:path/path.dart' as p;

import 'ast.dart';
import 'catalogue_model.dart';
import 'own_rules.dart';
import 'rules.dart';
import 'tree.dart';

export 'catalogue_model.dart';
export 'rules.dart';
export 'tree.dart';

/// Runs rules 2, 3 and 5 to 15 over every file of [tree], and rules 1 and 4
/// over the catalogue of [facts].
List<Finding> checkTree(Tree tree, Facts facts, {bool catalogue = true}) {
  final context = Context(tree, facts);
  final findings = <Finding>[
    if (catalogue) ...[
      ...catalogueRule(
        facts.visibility,
        facts.model,
        declaredTypes: tree.typeNames,
      ),
      ...fragmentRule(facts.visibility),
    ],
  ];
  for (final file in tree.files) {
    findings
      ..addAll(sqlRules(context, file))
      ..addAll(exitRule(context, file))
      ..addAll(holderRule(context, file))
      ..addAll(sealedRule(context, file))
      ..addAll(sharedCopyRule(context, file))
      ..addAll(busRule(context, file))
      ..addAll(workerRule(context, file))
      ..addAll(namesRule(context, file))
      ..addAll(liveDataRule(context, file))
      ..addAll(bindingRule(context, file))
      ..addAll(mutationRule(context, file))
      ..addAll(backgroundRule(context, file))
      ..addAll(ownRule(context, file));
  }
  findings.sort((a, b) {
    final byFile = a.file.compareTo(b.file);
    return byFile != 0 ? byFile : a.line.compareTo(b.line);
  });
  return findings;
}

/// The methods of the generated ESI client that need a character's token.
Set<String> authenticatedCalls(String catalogueSource) {
  final unit = parseString(
    content: catalogueSource,
    throwIfDiagnostics: false,
  ).unit;
  final names = <String>{};
  for (final node in nodesWhere(unit, (n) => callOf(n)?.name == 'EsiRoute')) {
    final call = callOf(node)!;
    final id = call.named['operationId'];
    if (id is SimpleStringLiteral &&
        call.named['requiresAuthentication']?.toSource() == 'true') {
      names.add('${id.value[0].toLowerCase()}${id.value.substring(1)}');
    }
  }
  return names;
}

/// The real server tree and its facts.
({
  Tree tree,
  Facts facts,
  Map<String, String> yaml,
  String catalogue,
  String fragments,
})
loadServer(String serverRoot, String esiCatalogue) {
  final files = <SourceFile>[];
  final yaml = <String, String>{};
  for (final directory in ['lib', 'bin']) {
    final root = Directory(p.join(serverRoot, directory));
    final entries = root.listSync(recursive: true, followLinks: false)
      ..sort((a, b) => a.path.compareTo(b.path));
    for (final file in entries.whereType<File>()) {
      final relative = p
          .split(p.relative(file.path, from: serverRoot))
          .join('/');
      if (relative.startsWith('lib/src/generated/')) continue;
      if (relative.endsWith('.dart')) {
        files.add(SourceFile(relative, file.readAsStringSync()));
      } else if (relative.endsWith('.spy.yaml')) {
        yaml[relative] = file.readAsStringSync();
      }
    }
  }
  String read(String relative) =>
      File(p.join(serverRoot, relative)).readAsStringSync();
  final catalogue = read('lib/src/privacy/catalogue.dart');
  final fragments = read('lib/src/privacy/fragments.dart');
  final model = CatalogueModel.parse(catalogue, fragments);
  return (
    yaml: yaml,
    catalogue: catalogue,
    fragments: fragments,
    tree: Tree(files),
    facts: Facts.of(
      model,
      ModelSchema.parse(yaml),
      authenticatedCalls(esiCatalogue),
    ),
  );
}
