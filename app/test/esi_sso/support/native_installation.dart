import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kaname_app/esi_sso/data/account_types.dart';
import 'package:kaname_app/esi_sso/data/connected_account.dart';
import 'package:kaname_app/esi_sso/data/device_store.dart';
import 'package:kaname_app/esi_sso/data/native_installation.dart';
import 'package:kaname_app/esi_sso/data/native_records.dart';
import 'package:kaname_app/esi_sso/data/native_return.dart';
import 'package:kaname_app/esi_sso/data/native_session_store.dart';
import 'package:kaname_app/esi_sso/logic/account.dart';
import 'package:kaname_app/esi_sso/logic/native_installation.dart';
import 'package:kaname_app/esi_sso/logic/session_platform.dart';
import 'package:kaname_app/server/data/server_address.dart';
import 'package:kaname_app/server/logic/server_status.dart';
import 'package:kaname_client/kaname_client.dart';
import 'package:material_ui/material_ui.dart';

import '../../server/fake_server_address_store.dart';
import '../../server/fake_server_health.dart';
import '../../support/pump_shell.dart';

final class SavedApp {
  SavedApp._(this.directory);
  final Directory directory;
  final keys = TestKeys();
  late NativeSessionStore store;
  final base = Uri.parse('https://kaname.test/api/');
  final token = 's' * 43;
  final addresses = FakeServerAddressStore();
  final requests = <http.Request>[];
  String standing = 'member';
  String? replacement;
  Future<http.Response> auth(http.Request request) async =>
      switch (request.url.pathSegments.last) {
        'begin' => http.Response(
          jsonEncode({
            'attemptId': 'a' * 43,
            'nativeReturn': 1,
            'delivery': 'code',
            'authorizationUrl': 'https://login.eveonline.com/oauth',
          }),
          200,
        ),
        'complete' => viewer(
          standing: standing,
          overrides: {'session': replacement ?? token},
        ),
        'viewer' => viewer(standing: standing),
        _ => http.Response('{}', 404),
      };
  Future<void> login(WidgetTester t, ShellHarness h) async {
    final owner = h.container.read(accountProvider.notifier);
    await owner.complete(
      (await owner.reserve(delivery: NativeDelivery.code)).$2!,
      code: 'a' * 22,
    );
    await t.pumpAndSettle();
  }

  Future<void> signInAgain(WidgetTester t, ShellHarness h) async {
    final before = requests.where((r) => r.url.path.endsWith('/begin')).length;
    replacement = 'r' * 43;
    await login(t, h);
    expect(h.container.read(accountProvider).connected?.pilot.name, 'Native');
    expect(
      requests.where((r) => r.url.path.endsWith('/begin')),
      hasLength(before + 1),
    );
    expect(store.slot(SessionSlot.session).state, SlotState.eligible);
    final value = await store.restore(SessionSlot.session, base);
    expect((value! as SavedSession).bearer, replacement);
  }

  late FakeServerHealth health;
  static Future<SavedApp> create(
    WidgetTester tester, {
    bool saved = true,
  }) async {
    final app = (await tester.runAsync(() async {
      final fixture = SavedApp._(
        await Directory.systemTemp.createTemp('kaname-restart-'),
      );
      fixture.store = await NativeSessionStore.open(
        fixture.directory,
        fixture.keys,
      );
      return fixture;
    }))!;
    addTearDown(() async {
      await app.store.close();
      await app.directory.delete(recursive: true);
    });
    if (saved) await app.save();
    return app;
  }

  Future<void> save() async {
    final saved = await store.save(
      store.slot(SessionSlot.session),
      SavedSession(base, token),
    );
    expect(saved?.state, SlotState.eligible);
  }

  Future<void> restart(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    // Drain in the fake clock zone before runAsync closes the OS lock.
    await store.lease!.run((_) async {});
    await tester.runAsync(() async {
      await store.close();
      store = await NativeSessionStore.open(directory, keys);
    });
  }

  http.Response viewer({
    String standing = 'member',
    Map<String, Object?> overrides = const {},
  }) {
    final digest = sha256.convert(utf8.encode(replacement ?? token));
    final reference = sha256
        .convert(utf8.encode('kaname-session-ref-v1\n$digest'))
        .toString()
        .substring(0, 32);
    return http.Response(
      jsonEncode({
        'standing': standing,
        'memberId': '42',
        'characterId': '31',
        'characterName': 'Native',
        'sessionRef': reference,
        ...overrides,
      }),
      200,
    );
  }

  void up() {
    for (final check in health.pending) {
      if (!check.isCompleted) {
        check.complete(
          HealthReport(
            version: '1',
            postgres: DependencyStatus.up,
            redis: DependencyStatus.up,
          ),
        );
      }
    }
  }

  Future<ShellHarness> pump(
    WidgetTester tester,
    Future<http.Response> Function(http.Request) reply, {
    ServerTarget? target,
    bool phone = false,
    bool localTest = false,
    String location = '/settings/appearance',
    DateTime Function()? clock,
    DesktopAccount? desktop,
    DesktopListener? browser,
    NativeInstallation? installation,
    Future<bool> Function(Uri)? launch,
  }) async {
    health = FakeServerHealth();
    final h = await pumpShell(
      tester,
      location: location,
      realGate: true,
      settle: false,
      health: health,
      target: target ?? ConfiguredServer(base),
      extraOverrides: [
        if (clock != null) nativeClockProvider.overrideWithValue(clock),
        if (desktop != null)
          desktopAccountProvider.overrideWith((_) async => desktop),
        if (browser != null) desktopListenerProvider.overrideWithValue(browser),
        if (launch != null) nativeLauncherProvider.overrideWithValue(launch),
        nativeInstallationProvider.overrideWithValue(
          installation ??
              NativeInstallation(
                store: store,
                phone: phone,
                localTest: localTest,
              ),
        ),
        connectedTransportProvider.overrideWithValue(
          () => MockClient((request) {
            requests.add(request);
            return reply(request);
          }),
        ),
        serverAddressInputsProvider.overrideWithValue(
          ServerAddress(
            isWeb: false,
            isDebug: false,
            define: base.toString(),
            base: base,
          ),
        ),
        serverAddressStoreProvider.overrideWithValue(addresses),
        webSessionPlatformProvider.overrideWithValue(null),
        signInChannelProvider.overrideWithValue(null),
      ],
    );
    await tester.pump();
    return h;
  }
}

final class TestKeys implements DeviceSecrets {
  final values = <String, String>{};
  bool locked = false;
  Future<void> Function()? beforeDelete;
  Future<void> Function()? beforeWrite;
  Future<void> Function()? beforeRead;
  int operations = 0;
  void _access() {
    operations++;
    if (locked) throw StateError('locked');
  }

  @override
  Future<String?> read(String name) async {
    if (beforeRead case final wait?) await wait();
    _access();
    return values[name];
  }

  @override
  Future<bool> contains(String name) async {
    _access();
    return values.containsKey(name);
  }

  @override
  Future<void> write(String name, String secret) async {
    if (beforeWrite case final wait?) await wait();
    _access();
    values[name] = secret;
  }

  @override
  Future<void> delete(String name) async {
    if (beforeDelete case final wait?) await wait();
    _access();
    values.remove(name);
  }
}
