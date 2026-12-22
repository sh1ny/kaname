/// Writes the result files and the facts that only the host knows.
library;

import 'dart:convert';
import 'dart:io';

import 'package:kaname_store_spike/src/data.dart';
import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

/// The packages whose versions a result file names.
const reportedPackages = [
  'drift',
  'drift_dev',
  'serverpod_client',
  'serverpod_database',
  'sqlite3',
  'sqlite3_web',
  'sqlite_async',
];

/// What a run used, as far as the host can tell.
typedef HostFacts = ({
  String commit,
  String? runUrl,
  String machine,
  Map<String, String> packages,
});

/// Reads the facts for the package in [packageDirectory].
///
/// A commit with local changes is marked, because it does not identify what
/// ran. [deviceNote] names an emulator or simulator on this machine.
Future<HostFacts> readHostFacts(
  String packageDirectory, {
  String? deviceNote,
}) async {
  final environment = Platform.environment;
  final commit = await _git(packageDirectory, ['rev-parse', 'HEAD']);
  final changes = await _git(packageDirectory, ['status', '--porcelain']);
  final runUrl = switch (environment) {
    {
      'GITHUB_SERVER_URL': final server,
      'GITHUB_REPOSITORY': final repository,
      'GITHUB_RUN_ID': final run,
    } =>
      '$server/$repository/actions/runs/$run',
    _ => null,
  };
  // The names GitHub gives its hosted machine images.
  final image = switch (environment) {
    {'ImageOS': final os, 'ImageVersion': final version} =>
      'GitHub-hosted $os $version, ',
    _ => '',
  };
  return (
    commit: changes.isEmpty ? commit : '$commit with local changes',
    runUrl: runUrl,
    machine:
        '$image${Platform.operatingSystem} '
        '${Platform.operatingSystemVersion}, '
        '${Platform.numberOfProcessors} processors'
        '${deviceNote == null ? '' : '; $deviceNote'}',
    packages: packageVersions(
      File(p.join(packageDirectory, '..', '..', 'pubspec.lock'))
          .readAsStringSync(),
    ),
  );
}

Future<String> _git(String directory, List<String> arguments) async {
  final result = await Process.run(
    'git',
    arguments,
    workingDirectory: directory,
  );
  if (result.exitCode != 0) {
    throw ProcessException('git', arguments, '${result.stderr}');
  }
  return '${result.stdout}'.trim();
}

/// The versions of [reportedPackages] in the text of a `pubspec.lock`.
Map<String, String> packageVersions(String lockFile) {
  final packages = switch (loadYaml(lockFile)) {
    {'packages': final YamlMap packages} => packages,
    _ => throw const FormatException('pubspec.lock has no packages'),
  };
  return {
    for (final name in reportedPackages)
      name: switch (packages[name]) {
        {'version': final String version} => version,
        _ => throw FormatException('pubspec.lock does not name $name'),
      },
  };
}

/// Writes the result file of one candidate on one target.
///
/// [report] is what the program under test reported. The timings move out of
/// the steps to a field of their own.
File writeResultFile(
  Directory directory, {
  required Map<String, Object?> report,
  required String target,
  required String command,
  required HostFacts host,
}) {
  final steps = [
    for (final step in report['steps']! as List<Object?>)
      step! as Map<String, Object?>,
  ];
  final timings = steps
      .where((step) => step['step'] == SpikeStep.timings.label)
      .firstOrNull;
  return writeJson(
    File(p.join(directory.path, '${report['candidate']}-$target.json')),
    {
      'candidate': report['candidate'],
      'target': target,
      'buildMode': report['buildMode'],
      'commit': host.commit,
      'command': command,
      'runUrl': host.runUrl,
      'machine': host.machine,
      'device': report['device'],
      'packages': host.packages,
      'steps': [
        for (final step in steps)
          if (step != timings || step['passed'] == false) step,
      ],
      'timings': timings?['details'],
      'savingCheck': ?report['savingCheck'],
    },
  );
}

/// Writes [content] to [file] as indented JSON.
File writeJson(File file, Map<String, Object?> content) => file
  ..createSync(recursive: true)
  ..writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert(content)}\n',
  );

/// Whether every step in [report] passed.
bool allPassed(Map<String, Object?> report) => [
  for (final step in report['steps']! as List<Object?>)
    (step! as Map<String, Object?>)['passed'],
].every((passed) => passed == true);

/// What W9 shows about H7.
enum SavingVerdict {
  /// The page knew when it could save and when it could not.
  met,

  /// The page was wrong about saving.
  notMet,

  /// Nothing showed what happens when the browser cannot save.
  unproven,
}

/// Judges W9 from its run in a normal profile and in one that blocks site data.
///
/// The answer must be "yes" where the row survived the reload, and "no" where
/// it did not or where the browser refused to store anything. A run that shows
/// neither proves nothing. [blocked] is `null` when there was no such run.
SavingVerdict savingVerdict({
  required Map<String, Object?> normal,
  required Map<String, Object?>? blocked,
}) {
  final saves = _saves(normal);
  if (saves != null && normal['canSave'] != saves) return SavingVerdict.notMet;
  // A blocked profile that still saves is no test of a browser that cannot.
  if (blocked == null || _saves(blocked) != false) {
    return SavingVerdict.unproven;
  }
  if (blocked['canSave'] != false) return SavingVerdict.notMet;
  return saves == true ? SavingVerdict.met : SavingVerdict.unproven;
}

/// Whether the browser saved in [run], or `null` when the run did not show it.
///
/// A missing row only counts when it was written without an error, and a saved
/// one only when both reloads found it.
bool? _saves(Map<String, Object?> run) {
  final errors = [?run['openError'], ?run['writeError']];
  if (errors.isNotEmpty) {
    // The browser's own error for a page that may not store anything.
    return errors.any((error) => '$error'.contains('SecurityError'))
        ? false
        : null;
  }
  final looks = [
    for (final look in run['afterReload'] as List<Object?>? ?? const [])
      (look! as Map<String, Object?>)['found'],
  ];
  if (looks.contains(false)) return false;
  return looks.length == 2 && !looks.contains(null) ? true : null;
}
