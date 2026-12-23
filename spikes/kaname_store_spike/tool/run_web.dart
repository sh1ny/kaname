/// Runs the workload in a real browser, on the release build of the page.
///
///     dart run tool/run_web.dart --browser chrome|firefox|safari
///         [--driver <WebDriver program>] [--binary <browser>]
///
/// Build the page first (README). Writes one result file per candidate and
/// exits with 1 when a step or the check for saving fails. A failure of the
/// browser or the driver never stops the other candidate's run.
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
import 'src/page_server.dart';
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
  final server = await PageServer.start(package);
  try {
    for (final candidate in ['drift', 'serverpod']) {
      stdout.writeln('$candidate in ${browser.name}');
      Map<String, Object?>? report;
      Map<String, Object?>? normal;
      try {
        final session = await start();
        try {
          report = await _runSteps(session, server.page, candidate);
          normal = await _checkSaving(session, server.page, candidate);
        } finally {
          await session.stop();
        }
      } on Object catch (error, stack) {
        stdout.writeln('  the browser failed: $error\n$stack');
        exitCode = 1;
      }
      if (report == null) continue;
      normal ??= {'runError': 'not run'};
      Map<String, Object?>? blocked;
      if (browser.canBlockSiteData) {
        try {
          final session = await start(blockSiteData: true);
          try {
            blocked = await _checkSaving(session, server.page, candidate);
          } finally {
            await session.stop();
          }
        } on Object catch (error) {
          blocked ??= {'runError': '$error'};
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
      if (!allPassed(report) ||
          verdict == SavingVerdict.notMet ||
          normal.containsKey('runError') ||
          (blocked?.containsKey('runError') ?? false)) {
        exitCode = 1;
      }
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

  /// Runs [step] in tab a, together with [other]. Any [earlier] failure that
  /// belongs to the step fails it as well.
  Future<void> run(
    SpikeStep step, {
    Future<void> Function()? other,
    List<String> earlier = const [],
  }) async {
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
    if (earlier.isNotEmpty) {
      result = _failed(step, [...earlier, ?result.error].join('\n'));
    }
    steps.add(result);
    stdout.writeln('  ${step.label}: ${result.error ?? 'passed'}');
  }

  Map<String, Object?> attach(String tab) => {
    'do': 'start',
    'candidate': candidate,
    'state': state,
    'tab': tab,
  };

  await run(SpikeStep.w1);
  await run(SpikeStep.w2);
  await run(SpikeStep.w3);
  await run(SpikeStep.w4);
  await run(SpikeStep.w5);

  // A tab that cannot start fails the steps that need it, not the whole run.
  _Tab? b;
  Object? startFailure;
  Future<void> startB() async {
    startFailure = null;
    try {
      final tab = b ??= await _Tab.open(driver);
      await tab.load(page);
      await tab.ask(attach('b'));
    } on Object catch (error) {
      startFailure = error;
    }
  }

  Future<void> stepInB(SpikeStep step) async {
    final answer = await b!.ask({
      'do': 'step',
      'step': step.label,
      'writer': 'b',
    });
    final result = StepResult.fromJson(answer['step']! as Map<String, Object?>);
    if (!result.passed) throw StateError(result.error!);
  }

  /// Runs [step] in both tabs, or fails it when tab b did not start.
  Future<void> runWithB(
    SpikeStep step,
    Future<void> Function() inB, {
    List<String> earlier = const [],
  }) async {
    if (startFailure == null) return run(step, other: inB, earlier: earlier);
    steps.add(
      _failed(step, [...earlier, 'The second tab: $startFailure'].join('\n')),
    );
    stdout.writeln('  ${step.label}: ${steps.last.error}');
  }

  await startB();
  await runWithB(SpikeStep.w6, () => stepInB(SpikeStep.w6));

  // Both tabs reload without closing the database, as a user would. Then both
  // close it and reload again, because a worker that outlived the first reload
  // could answer from memory. Each tab compares everything on the connection
  // that each reload gave it, and W7 fails for any difference.
  final failures = <String>[];
  Future<void> note(String what, Future<void> Function() body) async {
    try {
      await body();
    } on Object catch (error) {
      failures.add('$what: $error');
    }
  }

  Future<void> reloadAndCompare(String when) async {
    await note('$when, the first tab did not start', () async {
      await a.load(page);
      await a.ask(attach('a'));
    });
    await startB();
    if (startFailure != null) {
      failures.add('$when, the second tab did not start: $startFailure');
    }
    await note(
      '$when, the first tab',
      () async => await a.ask({'do': 'compare'}),
    );
    if (startFailure == null) {
      await note(
        '$when, the second tab',
        () async => await b!.ask({'do': 'compare'}),
      );
    }
  }

  await reloadAndCompare('After the first reload');
  for (final (name, tab) in [
    ('first', a),
    if (b case final b?) ('second', b),
  ]) {
    await note(
      'The $name tab did not close the database',
      () async => await tab.ask({'do': 'close'}),
    );
  }
  await reloadAndCompare('After the second reload');
  await runWithB(SpikeStep.w7, () => stepInB(SpikeStep.w7), earlier: failures);
  await run(SpikeStep.w8);

  await startB();
  await runWithB(
    SpikeStep.w8b,
    () async => await b!.ask({'do': 'add when asked'}),
  );
  await run(SpikeStep.timings);

  Future<Object?> fact(Future<Object?> Function() read) async {
    try {
      await a.focus();
      return await read();
    } on Object catch (error) {
      return 'not read: $error';
    }
  }

  return runReport(
    candidate: candidate,
    buildMode: 'release',
    device: {
      'browser': session.version,
      'userAgent': await fact(
        () => driver.execute('return navigator.userAgent', []),
      ),
      'renderer': renderer,
      'crossOriginIsolated': await fact(
        () => driver.execute('return window.crossOriginIsolated', []),
      ),
      'driftStorage': driftStorage,
      'storage': await fact(() => driver.executeAsync(_listStorage, [])),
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
///
/// It looks twice and keeps both answers. The second time follows a close and
/// another reload, so that a worker that outlived the first reload cannot
/// answer from memory.
Future<Map<String, Object?>> _checkSaving(
  BrowserSession session,
  Uri page,
  String candidate,
) async {
  final start = {
    'do': 'start',
    'candidate': candidate,
    'prefix': 'saving-$candidate',
    'alone': true,
  };
  final looks = <Map<String, Object?>>[];
  final result = <String, Object?>{};
  try {
    final tab = _Tab(session.driver, await session.driver.window);
    await tab.load(page);
    await tab.ask(start);
    result.addAll(await tab.ask({'do': 'ask to save'}));
    for (var reload = 0; reload < 2; reload++) {
      await tab.load(page);
      await tab.ask(start);
      try {
        looks.add(await tab.ask({'do': 'look for the saved row'}));
      } on Object catch (error) {
        looks.add({'error': '$error'});
      }
      await tab.ask({'do': 'close'});
    }
  } on Object catch (error) {
    result['runError'] = '$error';
  }
  return {...result, 'afterReload': looks};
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
