import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart' show addTearDown;
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kaname_app/esi_sso/data/account_types.dart';
import 'package:kaname_app/esi_sso/data/connected_account.dart';
import 'package:kaname_app/esi_sso/data/session_credential.dart';
import 'package:kaname_app/esi_sso/data/web_session_platform.dart';
import 'package:kaname_app/esi_sso/logic/account.dart';
import 'package:kaname_app/esi_sso/logic/session_platform.dart';
import 'package:kaname_app/server/data/server_address.dart';
import 'package:kaname_app/server/logic/server_target.dart';
import 'package:kaname_client/kaname_client.dart';

/// Checks the target before the browser races a membership write.
Future<UnlinkReview> removalReview(
  FakeBrowserServer server,
  AccountNotifier account,
  String id,
) async {
  server.routes['/auth/esi/character-access'] = (request) => json({
    'characterId': id,
    'characterName': 'Alt',
    'blocked': false,
    'phase': 'serverHeld',
    'generation': '1',
    'revision': '2',
    'permission': 'saved',
    'policy': 'optional',
    'canAllow': true,
    'canMove': true,
    'canRead': true,
    'canRemove': true,
  });
  return (await account.checkUnlink(
    MemberCharacter(characterId: id, name: 'Alt', blocked: false),
  ))!;
}

/// The server's origin in web tests, which is also the page's origin.
final webServerBase = Uri.parse('https://kaname.test/api/');

/// A session reference for [letter], in the shape the server issues.
String refOf(String letter) => letter * 32;

/// A hand-written server for one browser: the cookie names one session, and a
/// route or generated call answers as scripted.
final class FakeBrowserServer {
  /// The reference the browser's cookie names, or null with no cookie.
  String? cookie;

  /// Omission represents a server predating ordered account reads.
  Object? accountVersion;

  /// The sessions the server holds, by reference.
  final live = <String, ({String name, String characterId, String memberId})>{};

  /// Every request, in order.
  final requests = <http.Request>[];

  /// Scripted answers by path. A route answers 200 with `{}` by default.
  final routes = <String, FutureOr<http.Response> Function(http.Request)>{};

  /// The standing the viewer reports by session reference; `member` when
  /// absent.
  final standings = <String, String>{};

  /// When true, every request fails as an unreachable server does.
  bool down = false;

  /// When true, only the viewer request fails as an unreachable server does.
  bool viewerDown = false;

  /// When set, a viewer request waits for it, as a slow server does.
  Completer<void>? holdViewer;

  /// Signals that a response has captured the current browser session.
  void Function()? viewerArrived;

  /// The bodies the end-by-reference route received.
  final ended = <String>[];

  /// Answers to the end route, consumed one per request. An empty queue ends
  /// the session and answers `ended`.
  final endAnswers = <ScriptedEnd>[];

  /// What a sign-in from another tab does: the session exists and the cookie
  /// names it.
  void signIn(
    String ref, {
    String name = 'Aster Vey',
    String characterId = '2112000001',
    String memberId = '9007199254740993',
  }) {
    live[ref] = (name: name, characterId: characterId, memberId: memberId);
    cookie = ref;
  }

  /// The requests that went to [path].
  List<http.Request> to(String path) => [
    for (final request in requests)
      if (request.url.path == path) request,
  ];

  /// Answers one request.
  Future<http.Response> handle(http.Request request) async {
    requests.add(request);
    if (down) throw http.ClientException('unreachable');
    switch (request.url.path) {
      case '/auth/esi/viewer':
        if (viewerDown) throw http.ClientException('viewer unreachable');
        // The server answers from what it holds when the request arrives; a
        // held request only delays the reply.
        final session = live[cookie];
        final reply = cookie == null || session == null
            ? json({'status': 'signInRequired'}, 401)
            : json({
                'memberId': session.memberId,
                'characterId': session.characterId,
                'characterName': session.name,
                'admin': false,
                'sessionRef': cookie,
                'standing': standings[cookie] ?? 'member',
                'accountVersion': ?accountVersion,
              });
        final hold = holdViewer;
        viewerArrived?.call();
        if (hold != null) await hold.future;
        return reply;
      case '/auth/esi/session/end':
        final body = jsonDecode(request.body) as Map<String, Object?>;
        final ref = body['sessionRef']! as String;
        // The cookie the request carried when it reached the server. The
        // reply clears the browser's cookie by that, whenever it arrives.
        final carried = cookie;
        ended.add(ref);
        final answer = endAnswers.isEmpty
            ? const ScriptedEnd.ended()
            : endAnswers.removeAt(0);
        if (answer.holdFor case final hold?) await hold.future;
        if (answer.applies) {
          live.remove(ref);
          if (cookie == ref) cookie = null;
        }
        if (answer.holdFor != null && answer.applies && carried == ref) {
          // A late reply still clears the cookie, even one set meanwhile.
          cookie = null;
        }
        if (answer.lost) throw http.ClientException('lost reply');
        return answer.status == 200
            ? json({'status': 'ended'})
            : json({'status': 'retry'}, answer.status);
    }
    final route = routes[request.url.path];
    if (route != null) return route(request);
    return json(const <String, Object?>{});
  }
}

/// One scripted answer of the end-by-reference route.
final class ScriptedEnd {
  const ScriptedEnd.ended() : this._(status: 200, applies: true);

  /// The session ends on the server, but the reply never arrives.
  const ScriptedEnd.lost() : this._(status: 200, applies: true, lost: true);

  /// The server answers [status] without ending anything.
  const ScriptedEnd.refused(int status) : this._(status: status);

  const ScriptedEnd._({
    required this.status,
    this.applies = false,
    this.lost = false,
    this.holdFor,
  });

  /// Holds the reply until [hold] completes, after applying the end.
  ScriptedEnd held(Completer<void> hold) => ScriptedEnd._(
    status: status,
    applies: applies,
    lost: lost,
    holdFor: hold,
  );

  final int status;
  final bool applies;
  final bool lost;
  final Completer<void>? holdFor;
}

/// The answers the end route can give.
abstract final class EndAnswer {
  /// The session ends and the server says `ended`.
  static const ended = ScriptedEnd.ended();

  /// The session ends, but the reply is lost.
  static const lost = ScriptedEnd.lost();

  /// An unavailable server: nothing ends.
  static const retry = ScriptedEnd.refused(503);

  /// A reverse proxy's failure: nothing ends.
  static const badGateway = ScriptedEnd.refused(502);

  /// An answer that is not `ended`, such as 401 or 409: nothing ends.
  static ScriptedEnd refused(int status) => ScriptedEnd.refused(status);
}

/// A JSON reply.
http.Response json(Object? body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json'},
);

/// The marker store of a tab, with a log of what was done to it.
final class FakeMarkers implements RecoveryMarkerStore {
  /// The reference stored now.
  String? value;

  /// When true, a write does not take.
  bool failWrites = false;

  /// What happened, in order: `write:<ref>`, `refused:<ref>` and `clear`.
  final log = <String>[];

  @override
  bool write(String sessionRef) {
    if (failWrites) {
      log.add('refused:$sessionRef');
      return false;
    }
    log.add('write:$sessionRef');
    value = sessionRef;
    return true;
  }

  @override
  String? read() => value;

  @override
  void clear() {
    log.add('clear');
    value = null;
  }
}

/// The landing entry of a tab, read once.
final class FakeLanding implements LandingStore {
  /// The entry the EVE tab left, or null.
  Landing? entry;

  /// How many times the tab read it.
  int takes = 0;

  @override
  Landing? take() {
    takes++;
    final value = entry;
    entry = null;
    return value;
  }
}

/// Focus and online events fired by the test.
final class FakeWakeups implements BrowserWakeups {
  final _focus = StreamController<void>.broadcast(sync: true);
  final _online = StreamController<void>.broadcast(sync: true);

  @override
  Stream<void> get focus => _focus.stream;

  @override
  Stream<void> get online => _online.stream;

  /// The window regains focus.
  void focusWindow() => _focus.add(null);

  /// The browser comes back online.
  void comeOnline() => _online.add(null);
}

/// A web platform over a [FakeBrowserServer].
final class FakeWebPlatform implements WebSessionPlatform {
  /// Serves every client of this tab from [server]. A reloaded tab passes the
  /// [markers] of the tab it replaces, since `sessionStorage` survives a
  /// reload.
  FakeWebPlatform(this.server, {FakeMarkers? markers})
    : markers = markers ?? FakeMarkers();

  /// The server this tab talks to.
  final FakeBrowserServer server;

  @override
  final FakeMarkers markers;

  @override
  final FakeWakeups wakeups = FakeWakeups();

  @override
  final FakeLanding landing = FakeLanding();

  /// The generated clients that had cookie auth turned on.
  final enabled = <Client>[];

  /// The references generated clients were built for.
  final generatedFor = <String>[];

  @override
  String get pageOrigin => webServerBase.origin;

  @override
  http.Client routeClient() => MockClient(server.handle);

  @override
  http.Client generatedClient(String sessionRef) {
    generatedFor.add(sessionRef);
    return _NamedSessionMock(sessionRef, server);
  }

  @override
  void enableCookies(Client client) => enabled.add(client);
}

/// Stands for the browser client that names its session on every request.
final class _NamedSessionMock extends http.BaseClient {
  _NamedSessionMock(this._ref, this._server);

  final String _ref;
  final FakeBrowserServer _server;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    request.headers[sessionRefHeader] = _ref;
    final body = await (request as http.Request).finalize().bytesToString();
    final copy = http.Request(request.method, request.url)
      ..headers.addAll(request.headers)
      ..body = body;
    final response = await _server.handle(copy);
    return http.StreamedResponse(
      Stream.value(response.bodyBytes),
      response.statusCode,
      headers: response.headers,
    );
  }
}

/// A timer scheduler the test drives by hand.
final class FakeTimers {
  final _pending = <_FakeTimer>[];

  /// The delays of timers armed so far, in order.
  final armed = <Duration>[];

  /// The delays of the timers still waiting.
  List<Duration> get waiting => [
    for (final timer in _pending)
      if (timer.active) timer.delay,
  ];

  /// Arms a timer that fires only when [fire] is called.
  Timer create(Duration delay, void Function() run) {
    armed.add(delay);
    final timer = _FakeTimer(delay, run);
    _pending.add(timer);
    return timer;
  }

  /// Fires the oldest waiting timer armed with [delay].
  void fireDelayed(Duration delay) {
    _pending.firstWhere((timer) => timer.active && timer.delay == delay).fire();
  }

  /// Fires the oldest waiting timer.
  void fire() {
    final timer = _pending.firstWhere((timer) => timer.active);
    timer.fire();
  }
}

final class _FakeTimer implements Timer {
  _FakeTimer(this.delay, this._run);

  final Duration delay;
  final void Function() _run;
  bool _active = true;

  @override
  bool get isActive => _active;

  bool get active => _active;

  @override
  int get tick => 0;

  void fire() {
    _active = false;
    _run();
  }

  @override
  void cancel() => _active = false;
}

/// Lets queued microtasks and zero-delay futures settle.
Future<void> settle() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

/// The overrides that make an app a web tab over [platform], with [timers].
List<Override> webTabOverrides(
  FakeWebPlatform platform,
  FakeTimers timers, {
  Uri? base,
  DesktopAccount? desktop,
}) => [
  serverTargetProvider.overrideWithBuild(
    (_, _) => ConfiguredServer(base ?? webServerBase),
  ),
  webSessionPlatformProvider.overrideWithValue(platform),
  accountTimersProvider.overrideWithValue(timers.create),
  desktopAccountProvider.overrideWith((_) async => desktop),
];

/// One browser tab: its own app state over a shared [server].
final class WebTab {
  WebTab._(this.server, this.platform, this.timers, this.container);

  /// Opens a tab. With [check], it runs a viewer check first, as a page load
  /// does, and so shows the session the browser's cookie holds.
  static Future<WebTab> open(
    FakeBrowserServer server, {
    FakeMarkers? markers,
    bool check = true,
    List<Override> overrides = const [],
  }) async {
    final platform = FakeWebPlatform(server, markers: markers);
    final timers = FakeTimers();
    final container = ProviderContainer(
      overrides: [...webTabOverrides(platform, timers), ...overrides],
    );
    addTearDown(container.dispose);
    container.listen(accountProvider, (_, _) {});
    final tab = WebTab._(server, platform, timers, container);
    if (check) await tab.notifier.checkViewer();
    return tab;
  }

  /// The browser's server, shared by every tab of it.
  final FakeBrowserServer server;

  /// This tab's browser platform.
  final FakeWebPlatform platform;

  /// This tab's clock for retries.
  final FakeTimers timers;

  /// This tab's providers.
  final ProviderContainer container;

  /// The account notifier.
  AccountNotifier get notifier => container.read(accountProvider.notifier);

  /// The account state.
  AccountState get account => container.read(accountProvider);

  /// The session this tab shows, or null.
  ConnectedSession? get session => account.connected;

  /// The reference of the session this tab shows, or null.
  String? get shownRef => switch (session?.credential) {
    BrowserCookieCredential(:final sessionRef) => sessionRef,
    _ => null,
  };

  /// The viewer requests this tab's browser has sent so far.
  int get viewerChecks => server.to('/auth/esi/viewer').length;

  /// Closes this tab and opens another over the same server and the same
  /// `sessionStorage`, as a reload does.
  Future<WebTab> reload({bool check = false}) async {
    container.dispose();
    return WebTab.open(server, markers: platform.markers, check: check);
  }
}
