/// Shows what each candidate does when the browser's workers answer late.
///
///     dart run tool/slow_worker_check.dart --browser chrome|firefox|safari
///         [--driver <WebDriver program>] [--binary <browser>]
///
/// Saves a row, reloads the page and looks for the row while messages to the
/// workers arrive three seconds late. It shows one way to the trace that a
/// failed W7 left in Safari: two databases of one name in two kinds of storage.
/// It cannot show that the workers were late in that run. It records what it
/// sees in a result file and never fails for it.
library;

import 'dart:convert';
import 'dart:io';

import 'package:args/args.dart';
import 'package:path/path.dart' as p;

import 'src/browser.dart';
import 'src/page_server.dart';
import 'src/results.dart';

const _late = '''
const late = (send) => (...a) => setTimeout(() => send(...a), 3000);
if (arguments[0] !== 'none') {
  const W = window.Worker;
  window.Worker = function (...a) {
    const w = new W(...a);
    w.postMessage = late(w.postMessage.bind(w));
    return w;
  };
}
if (arguments[0] === 'all workers') {
  const S = window.SharedWorker;
  window.SharedWorker = function (...a) {
    const s = new S(...a);
    const port = s.port;
    port.postMessage = late(port.postMessage.bind(port));
    return s;
  };
}
''';

const _storage = r'''
const done = arguments[arguments.length - 1];
(async () => {
  const opfs = [];
  try {
    const root = await navigator.storage.getDirectory();
    for await (const [n, h] of root.entries()) {
      if (h.kind !== 'directory') continue;
      for await (const [m] of h.entries()) opfs.push(m);
    }
  } catch (e) { opfs.push(String(e)); }
  return {opfs, indexedDb: (await indexedDB.databases()).map((d) => d.name)};
})().then(done, (error) => done({error: String(error)}));
''';

Future<void> main(List<String> arguments) async {
  final options =
      (ArgParser()
            ..addOption('browser', mandatory: true)
            ..addOption('driver')
            ..addOption('binary'))
          .parse(arguments);
  final browser = Browser.values.byName(options.option('browser')!);
  final package = p.dirname(p.dirname(p.fromUri(Platform.script)));
  final host = await readHostFacts(package);
  final server = await PageServer.start(package);
  final runs = <Map<String, Object?>>[];
  try {
    for (final candidate in ['drift', 'serverpod']) {
      for (final late in ['none', 'dedicated worker', 'all workers']) {
        final run = <String, Object?>{'candidate': candidate, 'late': late};
        try {
          final session = await BrowserSession.start(
            browser,
            program: options.option('driver'),
            binary: options.option('binary'),
          );
          try {
            run['browser'] = session.version;
            await _look(session, server.page, candidate, late, run);
          } finally {
            await session.stop();
          }
        } on Object catch (error) {
          run['runError'] = '$error';
        }
        stdout.writeln(jsonEncode(run));
        runs.add(run);
      }
    }
  } finally {
    await server.stop();
  }
  writeJson(File(p.join(package, 'results', 'late-${browser.name}.json')), {
    'commit': host.commit,
    'command': 'dart run tool/slow_worker_check.dart --browser ${browser.name}',
    'runUrl': host.runUrl,
    'machine': host.machine,
    'packages': host.packages,
    'runs': runs,
  });
}

/// Saves a row, reloads, and looks for it with the workers named by [late]
/// answering late. Writes every answer to [run], errors included.
Future<void> _look(
  BrowserSession session,
  Uri page,
  String candidate,
  String late,
  Map<String, Object?> run,
) async {
  final driver = session.driver;
  Future<Object?> ask(Map<String, Object?> command) async {
    final answer = await driver.executeAsync(
      'const done = arguments[1]; window.spikeRun(arguments[0])'
      '.then(done, (error) => done(JSON.stringify({error: String(error)})));',
      [jsonEncode(command)],
    );
    return jsonDecode(answer as String);
  }

  Future<void> load() async {
    await driver.get(page);
    await driver.executeAsync(
      'const done = arguments[0]; const look = () => '
      'window.spikeRun ? done() : setTimeout(look, 50); look();',
      [],
    );
  }

  final start = {
    'do': 'start',
    'candidate': candidate,
    // Safari keeps its profile between runs.
    'prefix': 'late-$candidate-${late.replaceAll(' ', '-')}',
    'alone': true,
  };
  Future<Object?> storage() => driver.executeAsync(_storage, []);

  await load();
  run['start'] = await ask(start);
  run['saved'] = await ask({'do': 'ask to save'});
  run['close'] = await ask({'do': 'close'});
  run['storageBefore'] = await storage();
  await load();
  await driver.execute(_late, [late]);
  run['startAgain'] = await ask(start);
  run['afterReload'] = await ask({'do': 'look for the saved row'});
  run['storageAfter'] = await storage();
}
