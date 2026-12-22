/// Runs the workload in a real browser, on the release build of the page.
///
///     dart run tool/run_web.dart --browser chrome|firefox|safari
///         [--driver <WebDriver program>] [--binary <browser>]
///
/// Build the page first (README). Writes one result file per candidate and
/// exits with 1 when a step or the check for saving fails.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:args/args.dart';
import 'package:kaname_store_spike/src/data.dart';
import 'package:kaname_store_spike/src/result.dart';
import 'package:path/path.dart' as p;
import 'package:webdriver/async_io.dart' hide Browser;

import 'src/browser.dart';
import 'src/results.dart';

Future<void> main(List<String> arguments) async {
  final options =
      (ArgParser()
            ..addOption(
              'browser',
              allowed: [for (final browser in Browser.values) browser.name],
              mandatory: true,
            )
            ..addOption('driver')
            ..addOption('binary'))
          .parse(arguments);
  final browser = Browser.values.byName(options.option('browser')!);
  Future<BrowserSession> start({bool blockSiteData = false}) =>
      BrowserSession.start(
        browser,
        program: options.option('driver'),
        binary: options.option('binary'),
        blockSiteData: blockSiteData,
      );

  final package = p.dirname(p.dirname(p.fromUri(Platform.script)));
  final host = await readHostFacts(package);
  final server = await _PageServer.start(package);
  try {
    for (final candidate in ['drift', 'serverpod']) {
      stdout.writeln('$candidate in ${browser.name}');
      final session = await start();
      final Map<String, Object?> report;
      final Map<String, Object?> normal;
      try {
        report = await _runSteps(session, server.page, candidate);
        normal = await _checkSaving(session, server.page, candidate);
      } finally {
        await session.stop();
      }
      Map<String, Object?>? blocked;
      if (browser.canBlockSiteData) {
        final session = await start(blockSiteData: true);
        try {
          blocked = await _checkSaving(session, server.page, candidate);
        } finally {
          await session.stop();
        }
      }
      final verdict = savingVerdict(normal: normal, blocked: blocked);
      stdout.writeln('  W9: $verdict\n    $normal\n    $blocked');
      final file = writeResultFile(
        Directory(p.join(package, 'results')),
        report: {
          ...report,
          'savingCheck': {
            'verdict': verdict.name,
            'normalProfile': normal,
            'blockedProfile': blocked,
          },
        },
        target: 'web-${browser.name}',
        command: 'dart run tool/run_web.dart --browser ${browser.name}',
        host: host,
      );
      stdout.writeln('  wrote ${p.relative(file.path)}');
      if (!allPassed(report) || verdict == SavingVerdict.notMet) exitCode = 1;
    }
  } finally {
    await server.stop();
  }
}

/// Runs W1 to W8b and the timings with two tabs.
Future<Map<String, Object?>> _runSteps(
  BrowserSession session,
  Uri page,
  String candidate,
) async {
  final driver = session.driver;
  final a = _Tab(driver, await driver.window);
  await a.load(page);
  final started = await a.ask({
    'do': 'start',
    'candidate': candidate,
    'prefix': 'spike-$candidate',
  });
  final renderer = started['renderer'];
  Object? state = started['state'];
  Object? driftStorage;
  final steps = <StepResult>[];

  /// Runs [step] in tab a, together with [other].
  Future<void> run(SpikeStep step, {Future<void> Function()? other}) async {
    StepResult result;
    try {
      await a.begin({'do': 'step', 'step': step.label});
      // Both are waited for, whichever fails.
      final failure = await other?.call().then<Object?>(
        (_) => null,
        onError: (Object error) => error,
      );
      final answer = await a.answer();
      state = answer['state'];
      driftStorage = answer['driftStorage'] ?? driftStorage;
      result = StepResult.fromJson(answer['step']! as Map<String, Object?>);
      if (failure != null && result.passed) {
        result = _failed(step, 'The second tab: $failure');
      }
    } on Object catch (error) {
      result = _failed(step, '$error');
    }
    steps.add(result);
    stdout.writeln('  ${step.label}: ${result.error ?? 'passed'}');
  }

  Map<String, Object?> attach() => {
    'do': 'start',
    'candidate': candidate,
    'state': state,
  };

  await run(SpikeStep.w1);
  await run(SpikeStep.w2);
  await run(SpikeStep.w3);
  await run(SpikeStep.w4);
  await run(SpikeStep.w5);

  final b = await _Tab.open(driver);
  Future<void> inB(Map<String, Object?> command) async {
    await b.begin(command);
    await b.answer();
  }

  // A tab that cannot start fails the steps that need it, not the whole run.
  Object? startFailure;
  Future<void> startB() async {
    startFailure = null;
    try {
      await b.load(page);
      await b.ask(attach());
    } on Object catch (error) {
      startFailure = error;
    }
  }

  Future<void> withB(Map<String, Object?> command) =>
      startFailure == null ? inB(command) : Future.error(startFailure!);

  await startB();
  if (startFailure == null) {
    await run(SpikeStep.w6, other: () => withB({'do': 'write as b'}));
  } else {
    steps.add(_failed(SpikeStep.w6, 'The second tab: $startFailure'));
    stdout.writeln('  W6: ${steps.last.error}');
  }

  // Both tabs reload, then each compares everything.
  await a.load(page);
  await startB();
  try {
    await a.ask(attach());
  } on Object catch (error) {
    stdout.writeln('  The first tab did not start again: $error');
  }
  await run(
    SpikeStep.w7,
    other: () async {
      if (startFailure != null) throw startFailure!;
      await b.begin({'do': 'step', 'step': SpikeStep.w7.label});
      final answer = await b.answer();
      final result = StepResult.fromJson(
        answer['step']! as Map<String, Object?>,
      );
      if (!result.passed) throw StateError(result.error!);
    },
  );
  await run(SpikeStep.w8);

  await startB();
  if (startFailure == null) {
    await run(SpikeStep.w8b, other: () => withB({'do': 'add when asked'}));
  } else {
    steps.add(_failed(SpikeStep.w8b, 'The second tab: $startFailure'));
  }
  await run(SpikeStep.timings);

  await a.focus();
  return runReport(
    candidate: candidate,
    buildMode: 'release',
    device: {
      'browser': session.version,
      'userAgent': await driver.execute('return navigator.userAgent', []),
      'renderer': renderer,
      'crossOriginIsolated': await driver.execute(
        'return window.crossOriginIsolated',
        [],
      ),
      'driftStorage': driftStorage,
      'storage': await driver.executeAsync(_listStorage, []),
    },
    steps: steps,
  );
}

StepResult _failed(SpikeStep step, String error) => StepResult(
  label: step.label,
  title: step.title,
  passed: false,
  milliseconds: 0,
  error: error,
);

/// W9: asks whether the browser can save, writes a row, reloads and looks.
Future<Map<String, Object?>> _checkSaving(
  BrowserSession session,
  Uri page,
  String candidate,
) async {
  final tab = _Tab(session.driver, await session.driver.window);
  final start = {
    'do': 'start',
    'candidate': candidate,
    'prefix': 'saving-$candidate',
    'alone': true,
  };
  await tab.load(page);
  await tab.ask(start);
  final asked = await tab.ask({'do': 'ask to save'});
  await tab.load(page);
  await tab.ask(start);
  try {
    return {
      ...asked,
      ...await tab.ask({'do': 'look for the saved row'}),
    };
  } on Object catch (error) {
    return {...asked, 'found': false, 'lookError': '$error'};
  }
}

/// Lists the files and databases that the page left in the browser.
const _listStorage = r'''
const done = arguments[arguments.length - 1];
(async () => {
  const files = [];
  const walk = async (folder, path) => {
    for await (const [name, handle] of folder.entries()) {
      if (handle.kind === 'directory') await walk(handle, path + name + '/');
      else files.push(path + name);
    }
  };
  let opfs;
  try {
    await walk(await navigator.storage.getDirectory(), '');
    opfs = files.sort();
  } catch (error) { opfs = String(error); }
  let indexedDb;
  try {
    indexedDb = (await indexedDB.databases()).map((d) => d.name).sort();
  } catch (error) { indexedDb = String(error); }
  return {opfs, indexedDb};
})().then(done, (error) => done(String(error)));
''';

/// One tab with the page.
final class _Tab {
  _Tab(this._driver, this._window);

  static Future<_Tab> open(WebDriver driver) async {
    final before = {await for (final window in driver.windows) window.id};
    await driver.postRequest('window/new', {'type': 'tab'});
    final added = [
      await for (final window in driver.windows)
        if (!before.contains(window.id)) window,
    ];
    return _Tab(driver, added.single);
  }

  final WebDriver _driver;
  final Window _window;

  Future<void> focus() => _window.setAsActive();

  /// Loads [page] again and waits until it takes commands.
  Future<void> load(Uri page) async {
    await focus();
    await _driver.get(page);
    await _driver.executeAsync('''
const done = arguments[arguments.length - 1];
const look = () => window.spikeRun ? done(true) : setTimeout(look, 50);
look();
''', []);
  }

  /// Gives the page [command] and does not wait for the answer.
  Future<void> begin(Map<String, Object?> command) async {
    await focus();
    await _driver.execute(
      'window.spikeAnswer = window.spikeRun(arguments[0]).then('
      '(answer) => ({answer}), (error) => ({error: String(error)}));',
      [jsonEncode(command)],
    );
  }

  /// Waits for the answer to the last command.
  Future<Map<String, Object?>> answer() async {
    await focus();
    final answer = await _driver.executeAsync(
      'window.spikeAnswer.then(arguments[arguments.length - 1]);',
      [],
    );
    return switch (answer) {
      {'answer': final String json} => jsonDecode(json) as Map<String, Object?>,
      {'error': final String error} => throw StateError(error),
      _ => throw StateError('The page answered $answer'),
    };
  }

  Future<Map<String, Object?>> ask(Map<String, Object?> command) async {
    await begin(command);
    return answer();
  }
}

/// Serves the built page without isolation headers, like the app's web host.
final class _PageServer {
  _PageServer._(this._process, this.page);

  final Process _process;

  /// Where the page is.
  final Uri page;

  static Future<_PageServer> start(String package) async {
    final root = p.dirname(p.dirname(package));
    final process = await Process.start(Platform.resolvedExecutable, [
      p.join(root, 'tools', 'kaname_tools', 'bin', 'kaname_tools.dart'),
      'serve',
      p.join(package, 'build', 'web'),
      '--port',
      '0',
      '--no-isolation',
    ], workingDirectory: root);
    final address = Completer<Uri>();
    unawaited(
      process.exitCode.then((code) {
        if (!address.isCompleted) {
          address.completeError(StateError('The web server exited with $code'));
        }
      }),
    );
    process.stderr.transform(utf8.decoder).listen(stderr.write);
    process.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen((line) {
          final match = RegExp(r'http://\S+').firstMatch(line);
          if (match != null && !address.isCompleted) {
            address.complete(Uri.parse(match[0]!));
          }
        });
    return _PageServer._(process, await address.future);
  }

  Future<void> stop() async {
    _process.kill();
    await _process.exitCode;
  }
}
