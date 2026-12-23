/// Runs the workload in a debug app on a device, then makes a release build.
///
///     dart run tool/run_native.dart --target <name> --device <flutter device>
///         [--device-note <text>] [--build <arguments of flutter build>]
///
/// The note names an emulator or simulator in the result files.
///
/// Writes `results/<candidate>-<target>.json` for each candidate and
/// `results/build-<target>.json` for the release build. Exits with 1 when a
/// step, a report or the build fails, after writing what there is.
library;

import 'dart:convert';
import 'dart:io';

import 'package:args/args.dart';
import 'package:kaname_store_spike/src/native/handover.dart';
import 'package:path/path.dart' as p;

import 'src/results.dart';

Future<void> main(List<String> arguments) async {
  final options =
      (ArgParser()
            ..addOption('target', mandatory: true)
            ..addOption('device', mandatory: true)
            ..addOption('device-note')
            ..addOption('build'))
          .parse(arguments);
  final target = options.option('target')!;
  final package = p.dirname(p.dirname(p.fromUri(Platform.script)));
  final results = Directory(p.join(package, 'results'));
  final host = await readHostFacts(
    package,
    deviceNote: options.option('device-note'),
  );

  final test = [
    'test',
    'integration_test/workload_test.dart',
    '--device-id',
    options.option('device')!,
    '--reporter',
    'expanded',
  ];
  final reader = ReportReader();
  if (await _flutter(package, test, reader.add) != 0) exitCode = 1;
  for (final candidate in ['drift', 'serverpod']) {
    final report = reader.reports[candidate];
    if (report == null) {
      stderr.writeln('$candidate handed over no complete report.');
      exitCode = 1;
      continue;
    }
    final file = writeResultFile(
      results,
      report: report,
      target: target,
      command: 'flutter ${test.join(' ')}',
      host: host,
    );
    stdout.writeln('Wrote ${p.relative(file.path)}.');
    if (!allPassed(report)) exitCode = 1;
  }

  if (options.option('build') case final build?) {
    final command = ['build', ...build.split(' ')];
    final built = await _flutter(package, command, (_) => false) == 0;
    if (!built) exitCode = 1;
    writeJson(File(p.join(results.path, 'build-$target.json')), {
      'target': target,
      'built': built,
      'commit': host.commit,
      'command': 'flutter ${command.join(' ')}',
      'runUrl': host.runUrl,
      'machine': host.machine,
      'packages': host.packages,
      // The code that Flutter puts into the app for package:sqlite3 and for
      // sqlite_async's connection pool.
      'nativeFiles': built ? await _libraries(package, target) : null,
    });
  }
}

/// Runs Flutter, shows its output and returns its exit code.
///
/// Lines that [take] accepts are not shown.
Future<int> _flutter(
  String directory,
  List<String> arguments,
  bool Function(String line) take,
) async {
  stdout.writeln('flutter ${arguments.join(' ')}');
  final process = await Process.start(
    'flutter',
    arguments,
    workingDirectory: directory,
    // On Windows `flutter` is a batch file.
    runInShell: Platform.isWindows,
  );
  Future<void> show(Stream<List<int>> output, IOSink sink) => output
      .transform(const Utf8Decoder(allowMalformed: true))
      .transform(const LineSplitter())
      .forEach((line) {
        if (!take(line)) sink.writeln(line);
      });
  final (_, _, code) = await (
    show(process.stdout, stdout),
    show(process.stderr, stderr),
    process.exitCode,
  ).wait;
  return code;
}

/// The SQLite libraries in the release build, with their sizes.
///
/// Each platform keeps them somewhere else.
Future<Map<String, int>> _libraries(String package, String target) async {
  final build = p.join(package, 'build');
  if (target == 'android') {
    return _librariesInApk(
      p.join(build, 'app', 'outputs', 'flutter-apk', 'app-release.apk'),
    );
  }
  final directory = Directory(
    p.joinAll([
      build,
      ...switch (target) {
        'ios' => ['ios', 'iphoneos', 'Runner.app', 'Frameworks'],
        'macos' => [
          'macos',
          'Build',
          'Products',
          'Release',
          'kaname_store_spike.app',
          'Contents',
          'Frameworks',
        ],
        _ => ['native_assets', target],
      },
    ]),
  );
  return {
    for (final file
        in directory
            .listSync(recursive: true, followLinks: false)
            .whereType<File>())
      if (p.basename(file.path).contains('sqlite'))
        p.basename(file.path): file.lengthSync(),
  };
}

Future<Map<String, int>> _librariesInApk(String apk) async {
  final result = await Process.run('unzip', ['-l', apk]);
  final line = RegExp(
    r'^\s*(\d+)\s.*\s(lib/\S*sqlite\S*\.so)$',
    multiLine: true,
  );
  return {
    for (final match in line.allMatches('${result.stdout}'))
      match[2]!: int.parse(match[1]!),
  };
}
