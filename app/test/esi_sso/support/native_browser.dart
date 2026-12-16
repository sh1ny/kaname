import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kaname_app/esi_sso/data/account_types.dart';
import 'package:kaname_app/esi_sso/data/native_return.dart';
import 'package:kaname_app/esi_sso/logic/account.dart';
import 'package:kaname_app/esi_sso/ui/sign_in_keys.dart';
import 'package:kaname_esi_sso/kaname_esi_sso.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/pump_shell.dart';
import 'native_installation.dart';

/// Check the hit boxes, not the glyphs inside the buttons.
void expectPhoneTargets(WidgetTester t, List<String> labels) {
  for (final label in labels) {
    final button = find
        .ancestor(
          of: find.text(label).last,
          matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
        )
        .first;
    final size = t.getSize(button);
    expect(
      size.shortestSide,
      greaterThanOrEqualTo(48),
      reason: '$label has size $size',
    );
  }
}

final class Browser implements DesktopListener {
  final launches = <Uri>[];
  bool blocked = false;
  bool opens = true;
  Completer<bool>? launchReply;
  Completer<void>? begin, release;
  int support = 200;
  bool echo = true;
  final requests = <http.Request>[];
  int get starts =>
      events.where((e) => e == 'begin' || e == 'character-allow').length;
  Iterable<String> get events => requests.map((r) => r.url.pathSegments.last);
  String get id => String.fromCharCode(96 + starts) * 43;
  String? armed;
  Future<NativeReturnPage> Function(NativeAnswer)? callback;
  Future<http.Response> Function(http.Request)? reply;
  late SavedApp app;
  late ShellHarness shell;
  late WidgetTester tester;
  NativeFlow get owner => shell.container.read(nativeFlowProvider.notifier);

  @override
  Future<int> listen(DateTime until) async {
    if (blocked) throw StateError('cannot bind');
    return 45321;
  }

  @override
  Future<void> close() async {
    armed = null;
  }

  @override
  void arm(
    String id,
    Future<NativeReturnPage> Function(NativeAnswer) receive, {
    required bool signingIn,
  }) {
    armed = id;
    callback = receive;
  }

  @override
  void retire(String id) {
    if (id == armed) armed = null;
  }

  Future<bool> open(Uri url) async {
    launches.add(url);
    return launchReply?.future ?? Future.value(opens);
  }

  Future<NativeReturnPage> answer({String? attempt}) => callback!(
    NativeAnswer.parse(
      'attempt=${attempt ?? id}&code=${'s' * 22}',
      prefix: '',
    )!,
  );
  Future<void> pump(
    WidgetTester t, {
    DesktopAccount? desktop,
    bool saved = false,
    bool phone = false,
  }) async {
    tester = t;
    app = await SavedApp.create(t, saved: saved);
    shell = await app.pump(
      t,
      send,
      phone: phone,
      browser: this,
      launch: open,
      desktop: desktop,
    );
    app.up();
    await t.pumpAndSettle();
  }

  Future<void> press(String text) async {
    final button = find.text(text).last;
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
  }

  Future<void> start() async {
    await tester.tap(find.byKey(SignInKeys.button));
    await tester.pumpAndSettle();
  }

  Future<http.Response> send(http.Request r) async {
    requests.add(r);
    switch (r.url.pathSegments.last) {
      case 'native-return':
        if (support == 0) throw http.ClientException('offline');
        return http.Response('{"nativeReturn":1}', support);
      case 'begin':
      case 'character-allow':
        final body = jsonDecode(r.body) as Map<String, Object?>;
        await begin?.future;
        return http.Response(
          jsonEncode({
            'attemptId': id,
            'authorizationUrl':
                'https://login.eveonline.com/authorize?state=$starts',
            if (echo) ...{'nativeReturn': 1, 'delivery': body['delivery']},
          }),
          200,
        );
      case 'native-cancel':
        await release?.future;
        return http.Response('{"status":"ok"}', 200);
      default:
        return (reply ?? app.auth)(r);
    }
  }
}

const waiting = 'Finish on EVE Online in your browser';
const help = "The browser didn't hand back to Kaname?";
const reopen = 'Open the page again';
const retry = 'Try again';
const cancel = 'Cancel';
