/// Starts a browser through its WebDriver program.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:webdriver/async_io.dart' hide Browser, TimeoutException;

/// The browsers that the web run covers.
enum Browser {
  /// Google Chrome through chromedriver.
  chrome('chromedriver', _chrome),

  /// Mozilla Firefox through geckodriver.
  firefox('geckodriver', _firefox),

  /// Apple Safari through safaridriver. It cannot block site data.
  safari('safaridriver', _safari);

  const Browser(this.driver, this._capabilities);

  /// The name of its WebDriver program.
  final String driver;

  final Map<String, Object?> Function({
    required String? binary,
    required bool blockSiteData,
  })
  _capabilities;

  /// Whether a run can switch on a setting that blocks site data.
  bool get canBlockSiteData => this != safari;
}

Map<String, Object?> _chrome({
  required String? binary,
  required bool blockSiteData,
}) => {
  'browserName': 'chrome',
  'goog:chromeOptions': {
    // Flutter runs the wasm build only with WebGL, and machines without a
    // graphics card have that only in software.
    'args': ['--headless=new', '--enable-unsafe-swiftshader'],
    'binary': ?binary,
    if (blockSiteData)
      'prefs': {
        // 2 blocks cookies and all other site data.
        'profile.default_content_setting_values.cookies': 2,
      },
  },
};

Map<String, Object?> _firefox({
  required String? binary,
  required bool blockSiteData,
}) => {
  'browserName': 'firefox',
  'moz:firefoxOptions': {
    'args': ['-headless'],
    'binary': ?binary,
    if (blockSiteData)
      'prefs': {
        // 2 blocks cookies and all other site data.
        'network.cookie.cookieBehavior': 2,
      },
  },
};

Map<String, Object?> _safari({
  required String? binary,
  required bool blockSiteData,
}) => {'browserName': 'safari'};

/// One running browser with a new profile.
final class BrowserSession {
  BrowserSession._(this._process, this.driver);

  final Process _process;

  /// The connection to the browser.
  final WebDriver driver;

  /// The browser's name and version.
  String get version =>
      '${driver.capabilities['browserName']} '
      '${driver.capabilities['browserVersion']}';

  /// Starts [browser].
  ///
  /// [program] is its WebDriver program, when it is not on the path.
  static Future<BrowserSession> start(
    Browser browser, {
    String? program,
    String? binary,
    bool blockSiteData = false,
  }) async {
    final port = await _freePort();
    final process = await Process.start(program ?? browser.driver, [
      if (browser == Browser.chrome) '--port=$port' else ...['--port', '$port'],
    ]);
    // Reads the output so that the program never blocks on it.
    for (final output in [process.stdout, process.stderr]) {
      output.transform(utf8.decoder).listen((_) {});
    }
    try {
      final uri = Uri.parse('http://127.0.0.1:$port/');
      await _untilReady(uri, process);
      final driver = await createDriver(
        uri: uri,
        spec: WebDriverSpec.W3c,
        desired: browser._capabilities(
          binary: binary,
          blockSiteData: blockSiteData,
        ),
      );
      // A step has its own, shorter limit. This only stops a hang.
      await driver.timeouts.setScriptTimeout(const Duration(minutes: 8));
      return BrowserSession._(process, driver);
    } on Object {
      process.kill();
      rethrow;
    }
  }

  static Future<int> _freePort() async {
    final socket = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final port = socket.port;
    await socket.close();
    return port;
  }

  static Future<void> _untilReady(Uri uri, Process process) async {
    final client = HttpClient();
    int? exited;
    unawaited(process.exitCode.then((code) => exited = code));
    final waited = Stopwatch()..start();
    try {
      while (true) {
        if (exited != null) {
          throw StateError('The WebDriver program exited with $exited');
        }
        try {
          final request = await client.getUrl(uri.resolve('status'));
          final response = await request.close();
          await response.drain<void>();
          if (response.statusCode == 200) return;
        } on IOException {
          // It does not listen yet.
        }
        if (waited.elapsed > const Duration(minutes: 3)) {
          throw TimeoutException('The WebDriver program is not ready');
        }
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    } finally {
      client.close(force: true);
    }
  }

  /// Closes the browser and waits for its WebDriver program to exit.
  Future<void> stop() async {
    try {
      await driver.quit();
    } finally {
      _process.kill();
      await _process.exitCode;
    }
  }
}
