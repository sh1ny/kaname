import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kaname_app/esi_sso/data/sign_in_channel.dart';
import 'package:kaname_app/esi_sso/data/window_opener.dart';
import 'package:kaname_app/esi_sso/logic/account.dart';
import 'package:kaname_app/esi_sso/logic/session_platform.dart';
import 'package:kaname_app/server/data/server_address.dart';
import 'package:kaname_app/server/data/server_health.dart';
import 'package:kaname_client/kaname_client.dart';
import 'package:material_ui/material_ui.dart' show Size;

import '../../support/pump_shell.dart';
import 'web_session_support.dart';

/// A channel the test drives: it delivers messages and records answers.
final class FakeSignInChannel implements SignInChannel {
  final _messages = StreamController<SignInMessage>.broadcast(sync: true);

  /// The notices this tab answered.
  final answers = <String>[];

  @override
  Stream<SignInMessage> get messages => _messages.stream;

  /// The callback page posts a message.
  void deliver(String notice, {String outcome = 'signedIn'}) =>
      _messages.add(SignInMessage(notice: notice, outcome: outcome));

  @override
  void answer(String notice) => answers.add(notice);

  @override
  void close() {}
}

/// A tab the press opened.
final class FakeWindow implements OpenedWindow {
  /// Creates a window that records into [log].
  FakeWindow(this.log);

  /// The shared event log.
  final List<String> log;

  /// The address it was sent to.
  Uri? url;

  /// Whether it was closed.
  bool closed = false;

  @override
  void navigate(Uri url) {
    this.url = url;
    log.add('navigate');
  }

  @override
  void close() {
    closed = true;
    log.add('close');
  }
}

/// An opener that records, in one log with the server's requests, what the
/// press did and in what order.
final class FakeWindowOpener implements WindowOpener {
  /// The events of the press: `open`, `begin`, `navigate`, `close`.
  final log = <String>[];

  /// When true the browser refuses the tab.
  bool refuse = false;

  /// Every window opened.
  final windows = <FakeWindow>[];

  @override
  OpenedWindow? open() {
    log.add('open');
    if (refuse) return null;
    final window = FakeWindow(log);
    windows.add(window);
    return window;
  }
}

/// A health call that answers at once, or fails while [down].
final class AnsweringHealth implements ServerHealth {
  /// Whether calls fail.
  bool down = false;

  /// How many calls were made.
  int calls = 0;

  @override
  Future<HealthReport> check() async {
    calls++;
    if (down) throw StateError('down');
    return HealthReport(
      version: '0.0.1',
      postgres: DependencyStatus.up,
      redis: DependencyStatus.up,
    );
  }
}

/// The notice the fake server's `begin` hands out.
const attemptNotice = 'notice-of-this-attempt';

final _attemptId = 'A' * 43;

/// What the fake server answers about web attempts.
final class FakeAttempts {
  /// Creates the routes on [server].
  FakeAttempts(this.server, this.opener) {
    server.routes['/auth/esi/begin'] = _begin;
    server.routes['/auth/esi/character-allow'] = _begin;
    server.routes['/auth/esi/complete'] = _complete;
  }

  /// The browser's server.
  final FakeBrowserServer server;

  /// Logs `begin` in order with the press.
  final FakeWindowOpener opener;

  /// The bodies `begin` received.
  final begins = <Map<String, Object?>>[];

  /// The bodies `complete` received.
  final completes = <Map<String, Object?>>[];

  /// The status `begin` answers; 200 starts an attempt.
  int beginStatus = 200;

  /// Held until completed, when set, before `begin` answers.
  Completer<void>? holdBegin;

  /// Answers to `complete`, one per request. An empty queue answers pending.
  final outcomes = <FutureOr<http.Response> Function()>[];

  /// The next `complete` answers [reply].
  void answerWith(http.Response reply) => outcomes.add(() => reply);

  Future<http.Response> _begin(http.Request request) async {
    opener.log.add('begin');
    begins.add(jsonDecode(request.body) as Map<String, Object?>);
    await holdBegin?.future;
    if (beginStatus != 200) return json({'status': 'refused'}, beginStatus);
    return json({
      'attemptId': _attemptId,
      'authorizationUrl': 'https://login.eveonline.com/v2/oauth/authorize?x=1',
      'notice': attemptNotice,
    });
  }

  FutureOr<http.Response> _complete(http.Request request) {
    completes.add(jsonDecode(request.body) as Map<String, Object?>);
    return outcomes.isEmpty ? pending() : outcomes.removeAt(0)();
  }
}

/// The server says the attempt is still live.
http.Response pending() => json({'status': 'pending'}, 202);

/// The server says the attempt settled as [outcome].
http.Response settled(String outcome, {String? name, String? ref}) => json({
  'status': 'settled',
  'outcome': outcome,
  'characterName': ?name,
  'sessionRef': ?ref,
});

/// The server does not know the attempt.
http.Response lost() => json({'status': 'unknown'});

/// One browser tab over the fakes, with its pieces in reach.
final class GateRig {
  /// Creates the rig.
  GateRig() {
    attempts = FakeAttempts(server, opener);
  }

  /// The browser's server.
  final server = FakeBrowserServer();

  /// This tab's browser.
  late final platform = FakeWebPlatform(server);

  /// The BroadcastChannel.
  final channel = FakeSignInChannel();

  /// The window opener.
  final opener = FakeWindowOpener();

  /// The tab's clock.
  final timers = FakeTimers();

  /// The health call.
  final health = AnsweringHealth();

  /// The server's answers about attempts.
  late final FakeAttempts attempts;

  /// The overrides of a web tab with the real gate.
  List<Override> get overrides => [
    webSessionPlatformProvider.overrideWithValue(platform),
    accountTimersProvider.overrideWithValue(timers.create),
    desktopAccountProvider.overrideWith((_) async => null),
    signInChannelProvider.overrideWithValue(channel),
    windowOpenerProvider.overrideWithValue(opener),
  ];

  /// Pumps the app in this tab at [location] with the real gate.
  Future<ShellHarness> pump(
    WidgetTester tester, {
    String location = '/settings',
    Size size = const Size(1440, 900),
    bool settle = true,
  }) => pumpShell(
    tester,
    location: location,
    size: size,
    target: ConfiguredServer(webServerBase),
    health: health,
    extraOverrides: overrides,
    realGate: true,
    settle: settle,
  );
}
