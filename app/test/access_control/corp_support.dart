import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kaname_app/access_control/logic/connected_access.dart';
import 'package:kaname_app/access_control/ui/corp_page.dart';
import 'package:kaname_app/access_control/ui/sharing_policy_screen.dart';
import 'package:kaname_app/esi_sso/data/connected_account.dart';
import 'package:kaname_app/esi_sso/logic/account.dart';
import 'package:kaname_app/l10n/generated/app_localizations.dart';
import 'package:kaname_app/server/data/server_address.dart';
import 'package:kaname_app/server/logic/server_status.dart';
import 'package:kaname_app/shell/ui/foreground_route_binding.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../esi_sso/support/gate_support.dart';
import '../esi_sso/support/web_session_support.dart' show refOf;
import '../support/test_sessions.dart';

const corp = '/corp/access';
const policyPage = '/corp/sharing-policy';
const policyRight = 'sharing-policy.manage';
const detail = '$corp?group=8';
const viewerId = '9007199254740993';
final origin = Uri.parse('https://kaname.test/api/');
typedef Fields = Map<String, Object?>;
typedef Respond = FutureOr<http.Response> Function(Fields);
http.Response reply(Object body, [int code = 200]) => http.Response(
  jsonEncode(body),
  code,
  headers: {'content-type': 'application/json'},
);
http.Response failure([int code = 503]) => reply({}, code);
Fields groupRow(
  String id,
  String label, {
  bool admin = true,
  bool protected = false,
  int count = 0,
  int managers = 0,
  List<String> grants = const [],
}) => {
  'id': id,
  'label': label,
  'memberCount': count,
  'isProtected': protected,
  if (admin) ...{
    'grants': grants,
    if (!protected) 'managerCount': managers,
    if (protected) 'activeAdmins': count,
  },
};
Fields person(
  String name, {
  String? key,
  bool admin = true,
  bool own = false,
  String state = 'member',
  bool eligible = true,
}) => {
  'key': key ?? name,
  'remove': 'remove-${key ?? name}',
  'own': own,
  if (name.isNotEmpty) ...{'name': name, 'portrait': '111'},
  if (admin) 'account': {'eligible': eligible, 'state': state},
};
http.Response pageOf(
  List<Fields> rows, {
  bool admin = true,
  bool people = false,
  String? next,
  String revision = 'r1',
}) => reply({
  'status': 'ok',
  'admin': admin,
  'revision': revision,
  'next': ?next,
  (people ? 'people' : 'groups'): rows,
});
http.Response peopleOf(
  List<Fields> rows, {
  bool admin = true,
  String? next,
  String revision = 'r1',
}) => pageOf(rows, admin: admin, next: next, people: true, revision: revision);
Fields hit(
  String name, {
  String? main,
  int? number,
  int count = 2,
  bool admin = true,
  bool assigned = false,
  String status = 'member',
  String? selection,
}) => {
  'name': name,
  'portrait': '111',
  'assigned': assigned,
  if (!assigned) 'selection': selection ?? 'choice-$name',
  if (admin) ...{
    'isMain': main == null,
    'main': main ?? name,
    'state': status,
    if (number != null) ...{'position': number, 'equalNames': count},
  },
};
http.Response found(
  List<Fields> matches, {
  bool more = false,
  bool ambiguous = false,
}) => reply({
  'status': 'ok',
  'matches': matches,
  'more': more,
  'ambiguous': ambiguous,
});
http.Response changed({Fields? row, bool? inserted, String revision = 'r2'}) =>
    reply({
      'status': 'ok',
      'groupId': '8',
      'person': ?row,
      'inserted': ?inserted,
      'revision': revision,
    });

final _viewer = NotifierProvider<_Viewer, ConnectedSession?>(_Viewer.new);

final class _Viewer extends Notifier<ConnectedSession?> {
  @override
  ConnectedSession? build() => null;
  void use(ConnectedSession s) => state = s;
}

/// Routes through the frame's visibility binding and the generated RPC client.
base class CorpRig {
  CorpRig(this.t);
  final WidgetTester t;
  late final ProviderContainer container;
  late final GoRouter router;
  bool admin = true, allowed = true, modern = true;
  bool standalone = false;

  /// Whether the server knows the sharing policy, and whether the viewer has it.
  bool offersPolicy = false, managesPolicy = false;
  Uri server = origin;
  Size surface = const Size(1280, 920);
  bool dark = false;
  double textScale = 1;
  GateRig? browser;
  GateRig web() {
    final tab = browser = GateRig();
    tab.server.signIn(refOf('a'));
    for (final method in [
      'summary',
      'groupIndex',
      'groupPeople',
      'groupAssignment',
      'groupAssignmentCheck',
      'groupSearch',
      'sharingPolicy',
    ]) {
      tab.server.routes['/api/accessControl/$method'] = _answer;
    }
    return tab;
  }

  Future<void> typeName(String value, {bool pause = true}) async {
    await t.enterText(find.byType(EditableText).last, value);
    await t.pump();
    if (pause) {
      await t.pump(const Duration(milliseconds: 300));
      await t.pumpAndSettle();
    }
  }

  final replies = <String, Respond>{};
  final calls = <(String, Fields)>[];
  final pictures = <http.Request>[];
  Future<http.Response> Function(http.Request)? picture;
  List<String> get methods => [for (final call in calls) call.$1];
  List<Fields> sent(String method) => [
    for (final call in calls)
      if (call.$1 == method) call.$2,
  ];
  Uri get location => router.routerDelegate.state.uri;
  http.Response summary() => reply({
    'accountId': viewerId,
    'status': 'ok',
    'capabilityIds': [
      if (admin && allowed) 'access.admin',
      if (managesPolicy) policyRight,
    ],
    'ordinaryCapabilities': [
      if (admin && allowed) ...[
        if (offersPolicy) policyRight,
        'static-data.admin',
      ],
    ],
    'managesGroups': allowed,
    if (modern) 'groupProtocol': 1,
  });
  Future<http.Response> _answer(http.Request request) async {
    if (request.url.host == 'images.evetech.net') {
      pictures.add(request);
      return picture?.call(request) ?? failure(404);
    }
    final method = request.url.pathSegments.last;
    final data = jsonDecode(request.body) as Fields;
    calls.add((method, data));
    if (replies[method] case final f?) return f(data);
    return switch (method) {
      'summary' => summary(),
      'groupIndex' => pageOf([
        groupRow(
          (data['groupId'] ?? '8') as String,
          'Data team',
          admin: admin,
          count: 1,
        ),
      ], admin: admin),
      'groupPeople' => peopleOf([
        if (data['role'] == 'member') person('First member', admin: admin),
      ], admin: admin),
      'sharingPolicy' => reply({'status': 'ok', 'groups': <Fields>[]}),
      _ => failure(404),
    };
  }

  void replace(ConnectedSession next) =>
      container.read(_viewer.notifier).use(next);
  Future<void> tap(String label) async {
    final item = find.text(label).last;
    if (item.hitTestable().evaluate().isEmpty) {
      await t.ensureVisible(item);
    }
    await t.pumpAndSettle();
    await t.tap(item);
    await t.pumpAndSettle();
  }

  Future<void> open(String path, Future<void> Function() inspect) async {
    t.view.physicalSize = surface;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final session = await testSession();
    container = ProviderContainer.test(
      overrides: [
        if (browser case final tab?) ...[
          ...tab.overrides,
          serverHealthFactoryProvider.overrideWithValue((_) => tab.health),
        ] else
          connectedAccountSessionProvider.overrideWith(
            (ref) => ref.watch(_viewer),
          ),
        serverTargetProvider.overrideWithBuild(
          (_, _) => standalone ? const NoServer() : ConfiguredServer(server),
        ),
        accessSummaryRetryDelayProvider.overrideWithValue(
          () => const Duration(seconds: 2),
        ),
      ],
    );
    if (browser == null) {
      replace(session);
    } else {
      await container.read(accountProvider.notifier).checkViewer();
    }
    router = GoRouter(
      initialLocation: path,
      routes: [
        GoRoute(path: '/', builder: (_, _) => const Text('Start')),
        GoRoute(
          path: corp,
          builder: (_, state) => Scaffold(body: CorpPage(location: state.uri)),
        ),
        GoRoute(
          path: policyPage,
          builder: (_, _) => const Scaffold(body: SharingPolicyScreen()),
        ),
      ],
    );
    addTearDown(router.dispose);
    await http.runWithClient(() async {
      await t.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            routerConfig: router,
            theme: dark ? EmberTheme.dark() : EmberTheme.light(),
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(textScale)),
              child: ForegroundRouteBinding(router: router, child: child!),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      await inspect();
      await t.pumpWidget(const SizedBox.shrink());
      await t.pumpAndSettle();
    }, () => MockClient(_answer));
  }
}
