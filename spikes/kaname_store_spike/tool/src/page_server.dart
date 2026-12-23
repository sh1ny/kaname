/// Serves the built page.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

/// Serves the built page without isolation headers, like the app's web host.
final class PageServer {
  PageServer._(this._process, this.page);

  final Process _process;

  /// Where the page is.
  final Uri page;

  /// Serves the page of the spike in the folder [package].
  static Future<PageServer> start(String package) async {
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
    return PageServer._(process, await address.future);
  }

  /// Stops the server.
  Future<void> stop() async {
    _process.kill();
    await _process.exitCode;
  }
}
