import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kaname_app/esi_sso/data/connected_account.dart';
import 'package:kaname_app/esi_sso/logic/account.dart';
import 'package:kaname_app/server/data/server_address.dart';
import 'package:kaname_app/server/logic/server_status.dart';
import 'package:kaname_app/static_data/data/admin_client.dart';
import 'package:kaname_app/static_data/data/report_client.dart';
import 'package:kaname_client/kaname_client.dart';
import 'package:material_ui/material_ui.dart';

import '../access_control/corp_support.dart'
    show Fields, groupRow, pageOf, peopleOf, person;
import '../server/fake_server_health.dart';
import '../static_data/server_static_data_status_notifier_test.dart'
    show FakeStatusClient;
import 'pump_shell.dart';

final _origin = Uri.parse('https://kaname.test/api/');
const _account = '901';
const _proof = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';

/// Encodes an actual generated RPC response for the test transport.
http.Response adminReply(Object? body, {int status = 200}) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json'},
);

final _actor = NotifierProvider<_Actor, ConnectedSession?>(_Actor.new);

final class _Target extends ServerTargetNotifier {
  @override
  ServerTarget build() => ConfiguredServer(_origin);

  void replace(Uri server) => state = ConfiguredServer(server);
}

final class _Actor extends Notifier<ConnectedSession?> {
  @override
  ConnectedSession? build() => null;

  void set(ConnectedSession? session) => state = session;
}

/// Controlled responses at the wire boundary of the real Admin routes.
final class InstallAdminHarness {
  InstallAdminHarness._(this.grants);

  final List<String> grants;
  final health = FakeServerHealth();
  final status = FakeStatusClient();
  final requests = <({String method, Map<String, Object?> body})>[];
  DateTime now = DateTime.utc(2026, 12, 14, 14, 7);
  late final ShellHarness shell;

  FutureOr<http.Response> Function()? summary;
  FutureOr<http.Response> Function(String, Fields)? group;

  /// The viewer's access. [rights] replaces the grants the fixture began with.
  http.Response accessAnswer({bool manages = true, List<String>? rights}) =>
      adminReply(
        AccessSummary(
          status: AccessStatus.ok,
          accountId: _account,
          capabilityIds: rights ?? (manages ? grants : []),
          managesGroups: manages,
          ordinaryCapabilities: const [],
          groupProtocol: 1,
        ),
      );
  FutureOr<http.Response> Function()? sweep;
  FutureOr<http.Response> Function(Map<String, Object?>)? policy;
  FutureOr<http.Response> Function(String, Map<String, Object?>)?
  staticOperation;
  FutureOr<http.Response> Function(String, Map<String, Object?>)? callLog;
  MemberRosterPage? roster;

  static Future<ConnectedSession> _login(String token) async {
    final viewer = {
      'memberId': _account,
      'characterId': '415',
      'characterName': 'Fixture Pilot',
      'admin': true,
    };
    final httpClient = MockClient(
      (r) async => switch (r.url.pathSegments.last) {
        'begin' => adminReply({
          'attemptId': _proof,
          'authorizationUrl': 'https://login.eveonline.com/oauth',
        }),
        'complete' => adminReply({...viewer, 'session': token}),
        'viewer' => adminReply(viewer),
        _ => fail('Unexpected login request: ${r.url.path}'),
      },
    );
    try {
      final account = ConnectedAccount(_origin, httpClient, native: false);
      final (_, attempt) = await account.start(delivery: NativeDelivery.code);
      final (_, session) = await account.complete(attempt!, code: 'a' * 22);
      return session!;
    } finally {
      httpClient.close();
    }
  }

  /// Rebinds the socket to a new credential for the same account.
  Future<void> replaceViewer() async {
    final fresh = await _login('baaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa');
    shell.container.read(_actor.notifier).set(fresh);
  }

  /// Moves this visit to a different target without signing it in there.
  void changeServer(Uri server) =>
      (shell.container.read(serverTargetProvider.notifier) as _Target).replace(
        server,
      );

  int count(String method) => requests.where((r) => r.method == method).length;

  HealthReport healthy() => HealthReport(
    version: '0.2.0',
    postgres: DependencyStatus.up,
    redis: DependencyStatus.up,
  );

  Future<http.Response> _serve(http.Request request) async {
    if (request.url.host == 'images.evetech.net') {
      return http.Response('', 404);
    }
    final method = request.url.pathSegments.last;
    final raw = request.body.isNotEmpty
        ? jsonDecode(request.body) as Map<String, Object?>
        : const <String, Object?>{};
    requests.add((method: method, body: raw));
    return switch (method) {
      'summary' => summary?.call() ?? accessAnswer(),
      'groupIndex' =>
        group?.call(method, raw) ??
            pageOf([
              groupRow(
                '8',
                'Data team',
                count: 1,
                admin: grants.contains('access.admin'),
              ),
            ], admin: grants.contains('access.admin')),
      'groupPeople' =>
        group?.call(method, raw) ??
            peopleOf([
              if (raw['role'] == 'member')
                person('First member', admin: grants.contains('access.admin')),
            ], admin: grants.contains('access.admin')),
      'sharingPolicy' => adminReply(
        SharingPolicyPage(
          status: AccessStatus.ok,
          groups: const [],
          historyDays: 7,
        ),
      ),
      'affiliationSweep' =>
        sweep?.call() ??
            adminReply(
              AffiliationSweepReport(
                status: AccessStatus.ok,
                phase: AffiliationSweepPhase.disabled,
              ),
            ),
      'installedPolicy' => policy!(raw),
      'updateNow' ||
      'rollBack' ||
      'operation' ||
      'setAutoUpdate' => staticOperation!(method, raw),
      'ownRows' || 'routeCounts' => callLog!(method, raw),
      'page' when roster != null => adminReply(roster),
      _ => fail('Unexpected Admin method: $method'),
    };
  }
}

/// Boots the shipped shell, keeping all transport inside the fixture zone.
Future<void> withInstallAdmin(
  WidgetTester tester, {
  required String location,
  List<String> grants = const ['access.admin'],
  Size size = const Size(1440, 900),
  void Function(InstallAdminHarness)? configure,
  StaticDataReportClient? reportClient,
  required Future<void> Function(InstallAdminHarness) run,
}) async {
  final fixture = InstallAdminHarness._(grants);
  final initial = await InstallAdminHarness._login(_proof);
  configure?.call(fixture);
  final admin = fixture.staticOperation == null
      ? null
      : ClientStaticDataAdmin(
          _origin,
          httpClientOverride: MockClient(fixture._serve),
        );
  if (admin != null) addTearDown(admin.close);
  await http.runWithClient(() async {
    try {
      fixture.shell = await pumpShell(
        tester,
        location: location,
        size: size,
        targetNotifier: _Target.new,
        health: fixture.health,
        statusClient: fixture.status,
        adminClient: admin,
        reportClient: reportClient,
        extraOverrides: [
          accountProvider.overrideWithBuild(
            (ref, _) => AccountIdle(connected: ref.watch(_actor) ?? initial),
          ),
          serverCheckClockProvider.overrideWithValue(() => fixture.now),
        ],
      );
      await run(fixture);
    } finally {
      for (final check in fixture.health.pending) {
        if (!check.isCompleted) check.complete(fixture.healthy());
      }
      await tester.pump();
    }
  }, () => MockClient(fixture._serve));
}
