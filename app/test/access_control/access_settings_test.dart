import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kaname_app/access_control/data/access_client.dart';
import 'package:kaname_app/access_control/logic/access_visibility.dart';
import 'package:kaname_app/access_control/logic/connected_access.dart';
import 'package:kaname_app/access_control/ui/access_management_page.dart';
import 'package:kaname_app/app.dart';
import 'package:kaname_app/esi_sso/data/connected_account.dart';
import 'package:kaname_app/esi_sso/data/session_credential.dart';
import 'package:kaname_app/esi_sso/logic/account.dart';
import 'package:kaname_app/esi_sso/logic/session_gate.dart';
import 'package:kaname_app/esi_sso/ui/account_page.dart';
import 'package:kaname_app/l10n/generated/app_localizations.dart';
import 'package:kaname_app/server/data/server_address.dart';
import 'package:kaname_app/server/logic/server_status.dart';
import 'package:kaname_app/settings/data/theme_choice.dart';
import 'package:kaname_app/settings/logic/app_version.dart';
import 'package:kaname_app/settings/logic/theme_choice_notifier.dart';
import 'package:kaname_app/settings/settings_module.dart';
import 'package:kaname_app/shell/logic/area_registry.dart';
import 'package:kaname_app/shell/logic/area_visibility.dart';
import 'package:kaname_app/shell/logic/shell_commands.dart';
import 'package:kaname_app/shell/ui/shell_keys.dart';
import 'package:kaname_app/static_data/logic/admin_session_notifier.dart';
import 'package:kaname_app/static_data/logic/server_static_data_status_notifier.dart';
import 'package:kaname_app/static_data/logic/static_data_notifier.dart';
import 'package:kaname_client/kaname_client.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../esi_sso/support/web_session_support.dart' show FakeTimers;
import '../static_data/server_static_data_status_notifier_test.dart'
    show FakeStaticDataNotifier, FakeStatusClient;
import '../support/admin_pages.dart';
import '../support/state_probe.dart';

final _origin = Uri.parse('https://kaname.test/api/');
const _account = '9007199254740993';
const _token = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
const _admin = 'access.admin';
const _staticData = 'static-data.admin';
const _gated = 'logistics.read';

Future<ConnectedSession> _login({
  String character = '10',
  String token = _token,
}) async {
  final viewer = {
    'memberId': _account,
    'characterId': character,
    'characterName': 'Pilot $character',
    'admin': true,
  };
  final client = MockClient(
    (r) async => switch (r.url.pathSegments.last) {
      'begin' => _json({
        'attemptId': _token,
        'authorizationUrl': 'https://login.eveonline.com/oauth',
      }),
      'complete' => _json({...viewer, 'session': token}),
      'viewer' => _json(viewer),
      _ => _json({}),
    },
  );
  addTearDown(client.close);
  final account = ConnectedAccount(_origin, client, native: false);
  final (_, attempt) = await account.start();
  final (_, session) = await account.complete(attempt!);
  return session!;
}

http.Response _json(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json'},
);

final _viewer = NotifierProvider<_Viewer, ConnectedSession?>(_Viewer.new);

final class _Viewer extends Notifier<ConnectedSession?> {
  @override
  ConnectedSession? build() => null;
  void use(ConnectedSession? session) => state = session;
}

final _target = NotifierProvider<_Target, ServerTarget>(_Target.new);

final class _Target extends Notifier<ServerTarget> {
  @override
  ServerTarget build() => ConfiguredServer(_origin);
  void changeHost() =>
      state = ConfiguredServer(Uri.parse('https://other.test/api/'));
}

ProviderContainer _container(
  ConnectedSession session, {
  bool page = false,
  bool realRouter = false,
  List<Override> extra = const [],
}) {
  final container = ProviderContainer.test(
    overrides: [
      ...extra,
      connectedAccountSessionProvider.overrideWith((ref) => ref.watch(_viewer)),
      serverTargetProvider.overrideWithBuild((ref, _) => ref.watch(_target)),
      desktopAccountProvider.overrideWith((_) async => null),
      if (realRouter) ...[
        gateProvider.overrideWith((ref) => const GateOpen()),
        serverStatusProvider.overrideWithBuild((_, _) => const Unreachable()),
        appVersionProvider.overrideWithValue('fixture'),
        themeChoiceProvider.overrideWithBuild((_, _) => ThemeChoice.light),
        staticDataProvider.overrideWith(FakeStaticDataNotifier.new),
        staticDataStatusClientProvider.overrideWithValue(FakeStatusClient()),
      ],
    ],
  );
  container.read(_viewer.notifier).use(session);
  if (page) {
    container
        .read(connectedAccessVisibilityProvider.notifier)
        .show(accessManagementPath);
  }
  return container;
}

AccessSummary _reply(List<String> grants, {bool delegate = false}) =>
    AccessSummary(
      status: AccessStatus.ok,
      accountId: _account,
      capabilityIds: grants,
      managesGroups: delegate || grants.contains(_admin),
      ordinaryCapabilities: grants.contains(_admin) ? [_staticData] : [],
    );

String _method(http.Request request) {
  final method = request.url.pathSegments.last;
  return method == 'accessControl'
      ? (jsonDecode(request.body) as Map<String, Object?>)['method'] as String
      : method;
}

Future<void> _mount(
  WidgetTester tester,
  ProviderContainer container,
  Widget child,
) => tester.pumpWidget(
  UncontrolledProviderScope(
    container: container,
    child: MaterialApp(
      theme: EmberTheme.light(),
      darkTheme: EmberTheme.dark(),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    ),
  ),
);

Future<void> _tap(WidgetTester tester, String label) async {
  final element = find.text(label).last;
  await tester.ensureVisible(element);
  await tester.tap(element);
  await tester.pump();
}

void main() {
  testWidgets('The exact assignment is removed or refused', (t) async {
    final session = await _login();
    final writes = <Object?>[];
    await http.runWithClient(
      () async {
        final c = _container(session, page: true);
        await _mount(t, c, const AccessManagementPage());
        await t.pumpAndSettle();
        await _tap(t, 'Administrators');
        await t.pumpAndSettle();
        expect(find.text('You'), findsOneWidget);
        expect(find.text(_account), findsNothing);
        await _tap(t, 'Remove');
        await t.pumpAndSettle();
        await _tap(t, 'Remove anyway');
        await t.pumpAndSettle();
        expect(writes, [_account]);
        expect(
          find.text('You cannot remove the last active administrator.'),
          findsOneWidget,
        );
        expect(find.text('You'), findsOneWidget);
        expect(Focus.of(t.element(find.text('Remove'))).hasFocus, isTrue);
      },
      () => MockClient(
        (request) async => switch (_method(request)) {
          'summary' => _json(_reply([_admin]).toJson()),
          'groups' => _json(
            AccessGroupPage(
              status: AccessStatus.ok,
              groups: [
                AccessGroup(
                  id: '8',
                  label: 'Administrators',
                  isProtected: true,
                ),
              ],
            ).toJson(),
          ),
          'assignments' => _json(
            AccessAssignmentPage(
              status: AccessStatus.ok,
              accountIds: [_account],
            ).toJson(),
          ),
          _ => () {
            writes.add(
              (jsonDecode(request.body) as Map<String, Object?>)['accountId'],
            );
            return _json(
              AccessMutation(status: AccessStatus.lastAdministrator).toJson(),
            );
          }(),
        },
      ),
    );
  });
  test('A user refreshes access with the same bearer', () async {
    final session = await _login();
    var grants = <String>[];
    await http.runWithClient(
      () async {
        final container = _container(session);
        final controls = container.read(connectedAccessProvider.notifier);
        for (final allowed in [false, true, false]) {
          grants = allowed ? [_staticData] : [];
          await controls.refresh();
          expect(
            container.read(connectedAccessProvider).allows(_staticData),
            allowed,
          );
          expect(
            container.read(staticDataAdminAuthorityProvider)?.credential,
            allowed ? const BearerCredential(_token) : null,
          );
          expect(
            container.read(connectedAccountSessionProvider),
            same(session),
          );
        }
      },
      () => MockClient((request) async {
        expect(request.url.origin, _origin.origin);
        expect(request.headers['authorization'], 'Bearer $_token');
        expect(_method(request), 'summary');
        return _json(_reply(grants).toJson());
      }),
    );
  });

  testWidgets('Repeated refresh presses share one pending viewer summary', (
    tester,
  ) async {
    final session = await _login();
    final released = Completer<http.Response>();
    var pendingReads = 0;
    var hold = false;
    await http.runWithClient(
      () async {
        final container = _container(session, page: true);
        await _mount(tester, container, const AccessManagementPage());
        await tester.pumpAndSettle();
        expect(find.text('Create group'), findsOneWidget);

        hold = true;
        await _tap(tester, 'Refresh access');
        expect(pendingReads, 1);
        expect(find.text('Create group'), findsNothing);
        for (var press = 0; press < 5; press++) {
          await _tap(tester, 'Refresh access');
        }
        expect(pendingReads, 1);
        released.complete(_json(_reply([_admin]).toJson()));
        await tester.pumpAndSettle();
        expect(find.text('Create group'), findsOneWidget);
        expect(pendingReads, 1);
      },
      () => MockClient(
        (request) async => switch (_method(request)) {
          'groups' => _json(
            AccessGroupPage(status: AccessStatus.ok, groups: []).toJson(),
          ),
          'summary' when hold =>
            ++pendingReads == 1
                ? released.future
                : _json({'status': 'busy'}, 429),
          'summary' => _json(_reply([_admin]).toJson()),
          final method => fail('Unexpected access method: $method'),
        },
      ),
    );
  });

  testWidgets(
    'Returning to Settings waits for the old summary before rechecking',
    (tester) async {
      final session = await _login();
      final started = Completer<void>();
      final stale = Completer<http.Response>();
      final reopened = Completer<http.Response>();
      var reads = 0;
      await http.runWithClient(
        () async {
          final container = _container(session, page: true);
          final visibility = container.read(
            connectedAccessVisibilityProvider.notifier,
          );
          final states = <ConnectedAccessState>[];
          container.listen(
            connectedAccessProvider,
            (_, next) => states.add(next),
          );
          await started.future;
          visibility.show(null);
          visibility.show(accessManagementPath);
          await tester.pump();
          expect(reads, 1);
          final completed = Completer<void>();
          final subscription = container.listen(connectedAccessProvider, (
            _,
            next,
          ) {
            if (next is AccessReady && !completed.isCompleted) {
              completed.complete();
            }
          });
          addTearDown(subscription.close);
          stale.complete(_json(_reply([_admin]).toJson()));
          reopened.complete(_json(_reply([]).toJson()));
          await completed.future;
          expect(reads, 2);
          expect(states.where((state) => state.allows(_admin)), isEmpty);
        },
        () => MockClient((request) {
          expect(_method(request), 'summary');
          if (++reads == 1) {
            started.complete();
            return stale.future;
          }
          return reopened.future;
        }),
      );
    },
  );

  for (final signOut in [true, false]) {
    test(
      'A delayed access reply follows a server or session change (sign out: $signOut)',
      () async {
        final session = await _login();
        final started = Completer<void>();
        final release = Completer<http.Response>();
        await http.runWithClient(
          () async {
            final container = _container(session);
            final pending = container
                .read(connectedAccessProvider.notifier)
                .refresh();
            await Future.any([
              started.future,
              pending.then((_) => fail('Summary never sent')),
            ]);
            if (signOut) {
              container.read(_viewer.notifier).use(null);
            } else {
              container.read(_target.notifier).changeHost();
            }
            expect(
              container.read(connectedAccessProvider),
              isA<AccessDisconnected>(),
            );
            release.complete(_json(_reply([_admin]).toJson()));
            await pending;
            expect(
              container.read(connectedAccessProvider).allows(_admin),
              isFalse,
            );
            await container.read(connectedAccessProvider.notifier).refresh();
            expect(
              container.read(connectedAccessProvider),
              isA<AccessDisconnected>(),
            );
          },
          () => MockClient((request) {
            expect(request.url.origin, _origin.origin);
            started.complete();
            return release.future;
          }),
        );
      },
    );
  }

  for (final busyAgain in [false, true]) {
    test(
      'An access check hits the server work limit: busy again=$busyAgain',
      () async {
        final session = await _login();
        final armed = Completer<void>();
        final timers = FakeTimers();
        var reads = 0;
        await http.runWithClient(
          () async {
            final container = _container(
              session,
              extra: [
                accessSummaryRetryDelayProvider.overrideWithValue(
                  () => const Duration(seconds: 2),
                ),
                accessSummaryRetryTimerProvider.overrideWithValue((delay, run) {
                  final timer = timers.create(delay, run);
                  if (delay != AccessClient.budget) armed.complete();
                  return timer;
                }),
              ],
            );
            final access = container.read(connectedAccessProvider.notifier);
            final pending = access.refresh();
            await Future.any([
              armed.future,
              pending.then(
                (_) => fail('The busy answer did not schedule a retry'),
              ),
            ]);
            expect(reads, 1);
            expect(
              container.read(connectedAccessProvider).allows(_admin),
              isFalse,
            );

            timers.fireDelayed(const Duration(seconds: 2));
            await pending;
            expect(reads, 2);
            expect(timers.waiting, isEmpty);
            expect(
              container.read(connectedAccessProvider).allows(_admin),
              !busyAgain,
            );

            if (busyAgain) {
              expect(
                container.read(connectedAccessProvider),
                isA<AccessUnavailable>(),
              );
              await access.refresh();
              expect(reads, 3);
              expect(
                container.read(connectedAccessProvider).allows(_admin),
                isTrue,
              );
            }
          },
          () => MockClient((request) async {
            expect(_method(request), 'summary');
            return ++reads <= (busyAgain ? 2 : 1)
                ? _json({'status': 'busy'}, 429)
                : _json(_reply([_admin]).toJson());
          }),
        );
      },
    );
  }

  test(
    'A hidden app confirms access again when a personal page becomes visible',
    () async {
      final session = await _login();
      var reads = 0;
      await http.runWithClient(
        () async {
          final container = _container(session);
          final visibility = container.read(
            connectedAccessVisibilityProvider.notifier,
          );
          final ready = StreamController<AccessReady>();
          addTearDown(ready.close);
          final checks = StreamIterator(ready.stream);
          addTearDown(checks.cancel);
          container.listen(connectedAccessProvider, (_, next) {
            if (next is AccessReady) ready.add(next);
          });
          visibility.show('/settings/licences');
          expect(await checks.moveNext(), isTrue);
          expect(checks.current.allows(_admin), isTrue);
          visibility.show(null);
          expect(
            container.read(connectedAccessProvider).allows(_admin),
            isFalse,
          );
          visibility.show('/settings/licences');
          expect(await checks.moveNext(), isTrue);
          expect(checks.current.allows(_admin), isFalse);
          expect(reads, 2);
        },
        () => MockClient((request) async {
          expect(_method(request), 'summary');
          return _json(_reply(++reads == 1 ? [_admin] : []).toJson());
        }),
      );
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );

  for (final timerFired in [false, true]) {
    test(
      'A queued busy retry cannot follow a signed-out viewer: timer fired=$timerFired',
      () async {
        final session = await _login();
        final armed = Completer<void>();
        final timers = FakeTimers();
        var reads = 0;
        await http.runWithClient(
          () async {
            final container = _container(
              session,
              extra: [
                accessSummaryRetryTimerProvider.overrideWithValue((delay, run) {
                  final timer = timers.create(delay, run);
                  if (delay != AccessClient.budget) armed.complete();
                  return timer;
                }),
              ],
            );
            final pending = container
                .read(connectedAccessProvider.notifier)
                .refresh();
            await Future.any([
              armed.future,
              pending.then(
                (_) => fail('The busy answer did not schedule a retry'),
              ),
            ]);
            // Even after the timer's callback, sign-out can win before the
            // awaiting read sends its retry.
            if (timerFired) timers.fireDelayed(timers.armed.last);
            container.read(_viewer.notifier).use(null);
            expect(
              container.read(connectedAccessProvider),
              isA<AccessDisconnected>(),
            );
            await pending;
            expect(timers.waiting, isEmpty);
            expect(reads, 1);
          },
          () => MockClient((request) async {
            expect(_method(request), 'summary');
            reads++;
            return _json({'status': 'busy'}, 429);
          }),
        );
      },
    );
  }

  testWidgets('An authority check does not belong to one page', (tester) async {
    final session = await _login();
    var reads = 0;
    await http.runWithClient(
      () async {
        final container = _container(session, realRouter: true);
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const KanameApp(initialLocation: '/settings/licences'),
          ),
        );
        await tester.pumpAndSettle();
        expect(reads, 1);
        expect(container.read(connectedAccessProvider).allows(_admin), isTrue);

        final context = tester.element(find.byType(Scaffold).first);
        GoRouter.of(context).go('/settings/licences?note=1');
        await tester.pumpAndSettle();
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        await tester.pumpAndSettle();
        expect(reads, 1);
        expect(container.read(connectedAccessProvider).allows(_admin), isTrue);

        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        await tester.pump();
        expect(container.read(connectedAccessProvider).allows(_admin), isFalse);
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        await tester.pumpAndSettle();
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pumpAndSettle();
        expect(
          container.read(connectedAccessVisibilityProvider),
          '/settings/licences',
        );
      },
      () => MockClient((request) async {
        expect(_method(request), 'summary');
        reads++;
        return _json(_reply([_admin]).toJson());
      }),
    );
  });

  for (final phone in [false, true]) {
    testWidgets('Going between Admin pages rechecks access: phone=$phone', (
      tester,
    ) async {
      final session = await _login();
      final old = Completer<http.Response>();
      final latest = Completer<http.Response>();
      final grants = _reply([_admin, _staticData]);
      var reads = 0;
      tester.view.physicalSize = phone
          ? const Size(390, 844)
          : const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await http.runWithClient(
        () async {
          final container = _container(
            session,
            realRouter: true,
            extra: [
              areaRegistryProvider.overrideWithValue(
                AreaRegistry(
                  modules: [adminTestModule, settingsModule],
                  shellCommands: shellCommands,
                ),
              ),
            ],
          );
          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: container,
              child: const KanameApp(initialLocation: '/admin/health'),
            ),
          );
          await tester.pumpAndSettle();
          expect(reads, 1);
          expect(find.text('Database tile'), findsOneWidget);

          Future<void> choose(String path) async {
            if (phone) {
              await tester.tap(find.byKey(ShellKeys.drawerToggle));
              await tester.pumpAndSettle();
            }
            await tester.tap(find.byKey(ValueKey(path)));
            await tester.pumpAndSettle();
          }

          await choose('/admin/organisation');
          expect(reads, 2);
          expect(find.text('Database tile'), findsNothing);
          expect(find.text('Installed policy rows'), findsNothing);
          expect(find.text('Checking what you may open…'), findsOneWidget);

          await choose('/admin/static-data');
          expect(reads, 2);
          old.complete(_json(grants.toJson()));
          await tester.pumpAndSettle();
          expect(reads, 3);
          expect(find.text('Installed policy rows'), findsNothing);
          expect(find.text('Build controls'), findsNothing);

          latest.complete(_json(grants.toJson()));
          await tester.pumpAndSettle();
          expect(find.text('Build controls'), findsOneWidget);
          expect(find.text('Database tile'), findsNothing);
          expect(find.text('Installed policy rows'), findsNothing);
        },
        () => MockClient((request) async {
          expect(_method(request), 'summary');
          return switch (++reads) {
            1 => _json(grants.toJson()),
            2 => old.future,
            3 => latest.future,
            _ => fail('Unexpected access summary'),
          };
        }),
      );
    });
  }

  testWidgets('Losing access during an Admin recheck', (tester) async {
    final session = await _login();
    final pending = Completer<http.Response>();
    var reads = 0;
    await http.runWithClient(
      () async {
        final container = _container(
          session,
          realRouter: true,
          extra: [
            areaRegistryProvider.overrideWithValue(
              AreaRegistry(modules: [adminTestModule, settingsModule]),
            ),
          ],
        );
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const KanameApp(initialLocation: '/admin/health'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Database tile'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('/admin/organisation')));
        await tester.pumpAndSettle();
        expect(reads, 2);
        expect(find.byKey(ShellKeys.rail('admin')), findsOneWidget);
        expect(find.text('Database tile'), findsNothing);

        pending.complete(_json({}, 503));
        await tester.pumpAndSettle();
        expect(find.byKey(ShellKeys.rail('admin')), findsNothing);
        expect(
          find.text("Kaname couldn't check what you may open"),
          findsOneWidget,
        );
        expect(find.text('Installed policy rows'), findsNothing);
      },
      () => MockClient((request) async {
        expect(_method(request), 'summary');
        return ++reads == 1 ? _json(_reply([_admin]).toJson()) : pending.future;
      }),
    );
  });

  test('The access summary is unavailable', () async {
    final session = await _login();
    await http.runWithClient(() async {
      final container = _container(session);
      await container.read(connectedAccessProvider.notifier).refresh();
      expect(container.read(connectedAccessProvider), isA<AccessUnavailable>());
      expect(container.read(connectedAccessProvider).allows(_admin), isFalse);
      expect(container.read(connectedAccountSessionProvider), same(session));
    }, () => MockClient((_) async => _json({'error': 'legacy endpoint'}, 404)));
  });

  testWidgets('An assignment read cannot follow a changed group selection', (
    tester,
  ) async {
    final session = await _login();
    final pending = Completer<http.Response>();
    final reads = <String>[];
    final groups = AccessGroupPage(
      status: AccessStatus.ok,
      groups: [
        AccessGroup(id: '1', label: 'First group', isProtected: false),
        AccessGroup(id: '2', label: 'Second group', isProtected: false),
      ],
    );
    await http.runWithClient(
      () async {
        final container = _container(session, page: true);
        await _mount(tester, container, const AccessManagementPage());
        await tester.pumpAndSettle();
        await _tap(tester, 'First group');
        final back = find.widgetWithText(TextButton, 'Back to groups');
        expect(tester.widget<TextButton>(back).onPressed, isNull);
        expect(reads, ['1']);
        // Refresh replaces the assignment visit even when the grant stays.
        await _tap(tester, 'Refresh access');
        await tester.pumpAndSettle();
        await _tap(tester, 'Second group');
        await tester.pumpAndSettle();
        expect(reads, ['1', '2']);
        expect(find.text('Second group'), findsOneWidget);
        pending.complete(
          _json(
            AccessAssignmentPage(
              status: AccessStatus.busy,
              accountIds: [],
            ).toJson(),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Second group'), findsOneWidget);
        expect(find.text('The server is busy. Try again.'), findsNothing);
      },
      () => MockClient(
        (request) async => switch (_method(request)) {
          'summary' => _json(_reply([], delegate: true).toJson()),
          'groups' => _json(groups.toJson()),
          'assignments' => () async {
            final body = jsonDecode(request.body) as Map<String, Object?>;
            final id = body['groupId'] as String;
            reads.add(id);
            return id == '1'
                ? await pending.future
                : _json(
                    AccessAssignmentPage(
                      status: AccessStatus.ok,
                      accountIds: [],
                    ).toJson(),
                  );
          }(),
          _ => fail('Unexpected access method: ${_method(request)}'),
        },
      ),
    );
  });

  testWidgets('A late group reply cannot restore revoked access', (
    tester,
  ) async {
    final session = await _login();
    final groups = Completer<http.Response>();
    var groupReads = 0;
    var manage = true;
    await http.runWithClient(
      () async {
        final container = _container(session, page: true);
        await _mount(tester, container, const AccessManagementPage());
        await tester.pump();
        expect(groupReads, 1);
        manage = false;
        await _tap(tester, 'Refresh access');
        await tester.pump();
        groups.complete(
          _json(
            AccessGroupPage(
              status: AccessStatus.ok,
              groups: [
                AccessGroup(
                  id: '1',
                  label: 'Old delegated group',
                  isProtected: false,
                ),
              ],
            ).toJson(),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Old delegated group'), findsNothing);
        expect(
          find.text('You do not manage any access groups.'),
          findsOneWidget,
        );
      },
      () => MockClient(
        (request) async => switch (_method(request)) {
          'summary' => _json(_reply([], delegate: manage).toJson()),
          'groups' => () {
            groupReads++;
            return groups.future;
          }(),
          _ => fail('Unexpected access request ${request.body}'),
        },
      ),
    );
  });

  testWidgets(
    'Pushing Access and returning with system Back each recheck grants',
    (tester) async {
      final session = await _login();
      var summaries = 0;
      var allowed = true;
      await http.runWithClient(
        () async {
          final container = _container(session, realRouter: true);
          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: container,
              child: const KanameApp(initialLocation: '/settings'),
            ),
          );
          await tester.pumpAndSettle();
          expect(summaries, 1);
          await _tap(tester, 'Groups and access');
          await tester.pumpAndSettle();
          expect(summaries, 2);
          expect(find.text('Create group'), findsOneWidget);
          expect(container.read(staticDataAdminVisibleProvider), isFalse);
          allowed = false;
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
          expect(summaries, 3);
          expect(container.read(staticDataAdminVisibleProvider), isFalse);
          expect(find.byKey(const ValueKey('/settings/access')), findsNothing);
          expect(
            container.read(connectedAccessProvider).allows(_admin),
            isFalse,
          );
        },
        () => MockClient(
          (request) async => switch (_method(request)) {
            'summary' => () {
              summaries++;
              return _json(_reply(allowed ? [_admin] : []).toJson());
            }(),
            'groups' => _json(
              AccessGroupPage(status: AccessStatus.ok, groups: []).toJson(),
            ),
            _ => _json({}, 404),
          },
        ),
      );
    },
  );

  testWidgets(
    'Access management opened directly at its address checks access in place',
    (tester) async {
      final session = await _login();
      var summaries = 0;
      var allowed = true;
      await http.runWithClient(
        () async {
          final container = _container(session, realRouter: true);
          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: container,
              child: const KanameApp(initialLocation: accessManagementPath),
            ),
          );
          await tester.pumpAndSettle();
          expect(summaries, 1);
          expect(find.byType(AccessManagementPage), findsOneWidget);
          expect(find.text('Create group'), findsOneWidget);

          allowed = false;
          await _tap(tester, 'Refresh access');
          await tester.pumpAndSettle();
          expect(summaries, 2);
          expect(find.byType(AccessManagementPage), findsOneWidget);
          expect(find.text('Create group'), findsNothing);
        },
        () => MockClient(
          (request) async => switch (_method(request)) {
            'summary' => () {
              summaries++;
              return _json(_reply(allowed ? [_admin] : []).toJson());
            }(),
            'groups' => _json(
              AccessGroupPage(status: AccessStatus.ok, groups: []).toJson(),
            ),
            _ => _json({}, 404),
          },
        ),
      );
    },
  );

  testWidgets('Manage access groups in Settings puts the page\'s address in '
      'the browser, and its Back returns to Settings', (tester) async {
    final session = await _login();
    await http.runWithClient(
      () async {
        final container = _container(session, realRouter: true);
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const KanameApp(initialLocation: '/settings'),
          ),
        );
        await tester.pumpAndSettle();
        GoRouter router() =>
            GoRouter.of(tester.element(find.byType(Scaffold).first));

        await _tap(tester, 'Groups and access');
        await tester.pumpAndSettle();
        expect(find.byType(AccessManagementPage), findsOneWidget);
        expect(
          router().routeInformationProvider.value.uri.path,
          accessManagementPath,
        );

        await _tap(tester, 'Back to Settings');
        await tester.pumpAndSettle();
        expect(find.byType(AccessManagementPage), findsNothing);
        expect(
          router().routeInformationProvider.value.uri.path,
          '/settings/appearance',
        );
      },
      () => MockClient(
        (request) async => switch (_method(request)) {
          'summary' => _json(_reply([_admin]).toJson()),
          'groups' => _json(
            AccessGroupPage(status: AccessStatus.ok, groups: []).toJson(),
          ),
          _ => _json({}, 404),
        },
      ),
    );
  });

  testWidgets('A confirmed area grant remains usable after leaving Settings', (
    tester,
  ) async {
    final session = await _login();
    await http.runWithClient(
      () async {
        final container = _container(
          session,
          realRouter: true,
          extra: [
            areaRegistryProvider.overrideWithValue(
              AreaRegistry(
                modules: [
                  testAreaModule('logistics', 'Logistics', capability: _gated),
                  settingsModule,
                ],
                shellCommands: shellCommands,
              ),
            ),
          ],
        );
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const KanameApp(initialLocation: '/settings'),
          ),
        );
        await tester.pumpAndSettle();
        expect(container.read(shellCapabilitiesProvider), contains(_gated));
        final rail = find.byKey(ShellKeys.rail('logistics'));
        expect(rail, findsOneWidget);

        await tester.tap(rail);
        await tester.pumpAndSettle();

        expect(container.read(shellCapabilitiesProvider), contains(_gated));
        expect(find.byKey(ShellKeys.rail('logistics')), findsOneWidget);
        final page = find.text('Logistics page');
        expect(page, findsOneWidget);
        final router = GoRouter.of(tester.element(page));
        expect(router.routeInformationProvider.value.uri.path, '/logistics');
      },
      () => MockClient(
        (request) async => switch (_method(request)) {
          'summary' => _json(_reply([_gated]).toJson()),
          _ => _json({}, 404),
        },
      ),
    );
  });

  testWidgets('Refresh waits for a submitted group write before rereading', (
    tester,
  ) async {
    final session = await _login();
    final creation = Completer<http.Response>();
    var started = false;
    var created = false;
    var groupReads = 0;
    await http.runWithClient(
      () async {
        final container = _container(session, page: true);
        await _mount(tester, container, const AccessManagementPage());
        await tester.pumpAndSettle();
        expect(groupReads, 1);
        await _tap(tester, 'Create group');
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'Release engineers');
        await _tap(tester, 'Save group');
        await tester.pumpAndSettle();
        expect(started, isTrue);
        await _tap(tester, 'Refresh access');
        await tester.pumpAndSettle();
        expect(groupReads, 1);
        expect(find.text('Create group'), findsNothing);
        expect(container.read(connectedAccessProvider).allows(_admin), isFalse);
        created = true;
        creation.complete(
          _json(AccessMutation(status: AccessStatus.ok, groupId: '4').toJson()),
        );
        await tester.pumpAndSettle();
        expect(groupReads, 2);
        expect(find.text('Release engineers'), findsOneWidget);
        expect(find.text('Changes saved.'), findsOneWidget);
      },
      () => MockClient(
        (request) async => switch (_method(request)) {
          'summary' => _json(_reply([_admin]).toJson()),
          'groups' => () {
            groupReads++;
            return _json(
              AccessGroupPage(
                status: AccessStatus.ok,
                groups: [
                  if (created)
                    AccessGroup(
                      id: '4',
                      label: 'Release engineers',
                      isProtected: false,
                    ),
                ],
              ).toJson(),
            );
          }(),
          'create' => () {
            started = true;
            return creation.future;
          }(),
          final method => fail('Unexpected access method: $method'),
        },
      ),
    );
  });

  testWidgets('Ingress rate limit says busy, not write unconfirmed', (
    tester,
  ) async {
    final session = await _login();
    var groupReads = 0;
    await http.runWithClient(
      () async {
        final container = _container(session, page: true);
        await _mount(tester, container, const AccessManagementPage());
        await tester.pumpAndSettle();
        await _tap(tester, 'Create group');
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'Release engineers');
        await _tap(tester, 'Save group');
        await tester.pumpAndSettle();
        expect(find.text('The server is busy. Try again.'), findsOneWidget);
        expect(groupReads, 1);
      },
      () => MockClient(
        (request) async => switch (_method(request)) {
          'summary' => _json(_reply([_admin]).toJson()),
          'groups' => () {
            groupReads++;
            return _json(
              AccessGroupPage(status: AccessStatus.ok, groups: []).toJson(),
            );
          }(),
          'create' => _json({'status': 'busy'}, 429),
          final method => fail('Unexpected access method: $method'),
        },
      ),
    );
  });

  for (final change in ['sign-out', 'a server change']) {
    testWidgets(
      'A late link reply cannot restore the account ID after $change',
      (tester) async {
        final link = Completer<http.Response>();
        final linkSent = Completer<void>();
        final viewer = {
          'memberId': _account,
          'characterId': '10',
          'characterName': 'Pilot 10',
        };
        await http.runWithClient(
          () async {
            final container = ProviderContainer.test(
              overrides: [
                serverTargetProvider.overrideWithBuild(
                  (ref, _) => ref.watch(_target),
                ),
                desktopAccountProvider.overrideWith((_) async => null),
              ],
            );
            await _mount(
              tester,
              container,
              const CustomScrollView(slivers: [AccountCharacters()]),
            );
            final account = container.read(accountProvider.notifier);
            await account.start();
            await account.complete(code: 'sign-in');
            await tester.pumpAndSettle();
            expect(find.text(_account), findsNothing);
            expect(
              container.read(accountProvider).connected!.pilot.memberId,
              _account,
            );
            expect(find.text('Copy account ID'), findsNothing);

            await account.linkCharacter();
            final completing = account.complete(code: 'link-alt');
            await Future.any([
              linkSent.future,
              completing.then((_) => fail('The link reply was not held')),
            ]);
            if (change == 'sign-out') {
              await account.signOut();
            } else {
              container.read(_target.notifier).changeHost();
            }
            await tester.pumpAndSettle();
            expect(find.text(_account), findsNothing);

            link.complete(_json({'status': 'linked'}));
            await completing;
            await tester.pumpAndSettle();
            expect(container.read(accountProvider).connected, isNull);
            expect(find.text(_account), findsNothing);
            expect(find.text('Copy account ID'), findsNothing);
          },
          () => MockClient(
            (request) async => switch (_method(request)) {
              'begin' => _json({
                'attemptId': _token,
                'authorizationUrl': 'https://login.eveonline.com/oauth',
              }),
              'complete'
                  when (jsonDecode(request.body)
                          as Map<String, Object?>)['link'] ==
                      true =>
                () {
                  linkSent.complete();
                  return link.future;
                }(),
              'complete' => _json({...viewer, 'session': _token}),
              'viewer' => _json(viewer),
              'sign-out' => _json({'status': 'signedOut'}),
              final method => fail('Unexpected account action: $method'),
            },
          ),
        );
      },
    );
  }

  testWidgets('A busy next page leaves the current page and permits retry', (
    tester,
  ) async {
    final session = await _login();
    var thirdPageRequests = 0;
    await http.runWithClient(
      () async {
        final container = _container(session, page: true);
        await _mount(tester, container, const AccessManagementPage());
        await tester.pumpAndSettle();
        await _tap(tester, 'Next page');
        await tester.pumpAndSettle();
        expect(find.text('Group 2'), findsOneWidget);

        await _tap(tester, 'Next page');
        await tester.pumpAndSettle();
        expect(find.text('The server is busy. Try again.'), findsOneWidget);
        expect(find.text('Group 2'), findsOneWidget);
        expect(find.text('First page'), findsOneWidget);

        await _tap(tester, 'Next page');
        await tester.pumpAndSettle();
        expect(find.text('Group 3'), findsOneWidget);
        expect(find.text('The server is busy. Try again.'), findsNothing);
        await _tap(tester, 'First page');
        await tester.pumpAndSettle();
        expect(find.text('Group 1'), findsOneWidget);
      },
      () => MockClient((request) async {
        switch (_method(request)) {
          case 'summary':
            return _json(_reply([_admin]).toJson());
          case 'groups':
            final body = jsonDecode(request.body) as Map<String, Object?>;
            final id = switch (body['after']) {
              null => '1',
              '1' => '2',
              '2' => '3',
              final cursor => fail('Unexpected group cursor: $cursor'),
            };
            if (id == '3' && ++thirdPageRequests == 1) {
              return _json(
                AccessGroupPage(status: AccessStatus.busy, groups: []).toJson(),
              );
            }
            return _json(
              AccessGroupPage(
                status: AccessStatus.ok,
                groups: [
                  AccessGroup(id: id, label: 'Group $id', isProtected: false),
                ],
                next: id == '3' ? null : id,
              ).toJson(),
            );
          default:
            fail('Unexpected access method: ${_method(request)}');
        }
      }),
    );
  });

  testWidgets('A match appears after another page', (tester) async {
    final session = await _login();
    var busyNext = true;
    final inputs = <(Object?, Object?, Object?)>[];
    await http.runWithClient(
      () async {
        final container = _container(session, page: true);
        await _mount(tester, container, const AccessManagementPage());
        await tester.pumpAndSettle();
        await _tap(tester, 'Publishers');
        await tester.pumpAndSettle();
        final field = find.byType(TextField).last;
        await tester.enterText(field, '102');
        await _tap(tester, 'Find in this list');
        await tester.pumpAndSettle();
        expect(
          find.textContaining('No account in this list matches.'),
          findsOneWidget,
        );
        await _tap(tester, 'Show more');
        await tester.pumpAndSettle();
        await _tap(tester, 'Find in this list');
        await tester.pumpAndSettle();
        expect(find.text('102'), findsNothing);
        expect(find.text('Matches the ID you entered'), findsOneWidget);
        expect(
          Focus.of(tester.element(find.text('Remove').first)).hasFocus,
          isTrue,
        );
        await _tap(tester, 'Show more');
        await tester.pumpAndSettle();
        expect(find.text('The server is busy. Try again.'), findsOneWidget);
        expect(find.text('Kaname account'), findsNWidgets(2));
        await _tap(tester, 'Show more');
        await tester.pumpAndSettle();
        expect(find.text('Kaname account'), findsNWidgets(3));
        expect(find.text('The server is busy. Try again.'), findsNothing);
        await tester.enterText(field, '101');
        await tester.pump();
        expect(find.text('Matches the ID you entered'), findsNothing);
        await _tap(tester, 'Managers');
        await tester.pumpAndSettle();
        expect(find.text('Kaname account'), findsNothing);
        expect(find.byType(TextField), findsNothing);
        await _tap(tester, 'Members');
        await tester.pumpAndSettle();
        expect(tester.widget<TextField>(field).controller!.text, isEmpty);
        expect(find.text('Kaname account'), findsOneWidget);
        await _tap(tester, 'Back to groups');
        await _tap(tester, 'Release engineers');
        await tester.pumpAndSettle();
        expect(find.text('Kaname account'), findsNothing);
        expect(inputs, [
          ('1', 'member', null),
          ('1', 'member', '101'),
          ('1', 'member', '102'),
          ('1', 'member', '102'),
          ('1', 'manager', null),
          ('1', 'member', null),
          ('2', 'member', null),
        ]);
      },
      () => MockClient((request) async {
        switch (_method(request)) {
          case 'summary':
            return _json(_reply([_admin]).toJson());
          case 'groups':
            return _json(
              AccessGroupPage(
                status: AccessStatus.ok,
                groups: [
                  AccessGroup(id: '1', label: 'Publishers', isProtected: false),
                  AccessGroup(
                    id: '2',
                    label: 'Release engineers',
                    isProtected: false,
                  ),
                ],
              ).toJson(),
            );
          case 'assignments':
            final body = jsonDecode(request.body) as Map<String, Object?>;
            final query = (body['groupId'], body['kind'], body['after']);
            inputs.add(query);
            final result = switch (query) {
              ('1', 'member', null) => AccessAssignmentPage(
                status: AccessStatus.ok,
                accountIds: ['101'],
                next: '101',
              ),
              ('1', 'member', '101') => AccessAssignmentPage(
                status: AccessStatus.ok,
                accountIds: ['102'],
                next: '102',
              ),
              ('1', 'member', '102') when busyNext => () {
                busyNext = false;
                return AccessAssignmentPage(
                  status: AccessStatus.busy,
                  accountIds: [],
                );
              }(),
              ('1', 'member', '102') => AccessAssignmentPage(
                status: AccessStatus.ok,
                accountIds: ['103'],
              ),
              ('1', 'manager', null) ||
              ('2', 'member', null) => AccessAssignmentPage(
                status: AccessStatus.unavailable,
                accountIds: [],
              ),
              _ => fail('Unexpected assignment request: $query'),
            };
            return _json(result.toJson());
          default:
            fail('Unexpected access method: ${_method(request)}');
        }
      }),
    );
  });

  for (final mode in ['allowed', 'denied', 'new viewer']) {
    testWidgets(
      'Unconfirmed assignment reconciles only for the current authorized viewer ($mode)',
      (tester) async {
        final session = await _login();
        final nextToken = 'b' * 43;
        final alt = await _login(character: '11', token: nextToken);
        final released = Completer<http.Response>();
        final assignmentReads = <(String?, Object?, Object?)>[];
        var sent = false;
        final kind = mode == 'allowed' ? 'manager' : 'member';
        await http.runWithClient(
          () async {
            final container = _container(session, page: true);
            await _mount(tester, container, const AccessManagementPage());
            await tester.pumpAndSettle();
            await _tap(tester, 'Publishers');
            await tester.pumpAndSettle();
            if (kind == 'manager') {
              await _tap(tester, 'Managers');
              await tester.pumpAndSettle();
            }
            await tester.enterText(find.byType(TextField).last, '921');
            await _tap(
              tester,
              kind == 'manager' ? 'Add manager' : 'Add member',
            );
            expect(sent, isTrue);
            assignmentReads.clear();
            if (mode == 'new viewer') {
              container.read(_viewer.notifier).use(alt);
              await tester.pumpAndSettle();
            }
            released.complete(_json({}, 503));
            await tester.pumpAndSettle();

            if (mode == 'allowed') {
              await tester.enterText(find.byType(TextField).last, '921');
              await _tap(tester, 'Find in this list');
              await tester.pumpAndSettle();
              expect(find.text('Matches the ID you entered'), findsOneWidget);
              expect(find.text('921'), findsNothing);
              expect(find.text('100'), findsNothing);
              expect(
                find.textContaining('The server did not confirm the change'),
                findsOneWidget,
              );
              expect(find.text('Add manager'), findsOneWidget);
            } else {
              expect(find.text('Publishers'), findsNothing);
              expect(find.text('100'), findsNothing);
              expect(find.text('921'), findsNothing);
            }
            expect(assignmentReads, [
              if (mode != 'new viewer') ('Bearer $_token', '1', kind),
            ]);
          },
          () => MockClient(
            (request) async => switch (_method(request)) {
              'summary' => _json(_reply([_admin]).toJson()),
              'groups' => _json(
                AccessGroupPage(
                  status: AccessStatus.ok,
                  groups: [
                    if (!sent)
                      AccessGroup(
                        id: '1',
                        label: 'Publishers',
                        isProtected: false,
                      )
                    else
                      AccessGroup(
                        id: '2',
                        label: 'Other group',
                        isProtected: false,
                      ),
                  ],
                ).toJson(),
              ),
              'assignments' => () {
                final body = jsonDecode(request.body) as Map<String, Object?>;
                assignmentReads.add((
                  request.headers['authorization'],
                  body['groupId'],
                  body['kind'],
                ));
                return _json(
                  AccessAssignmentPage(
                    status: sent && mode == 'denied'
                        ? AccessStatus.denied
                        : AccessStatus.ok,
                    accountIds: sent
                        ? (mode == 'denied' ? [] : ['921'])
                        : ['100'],
                  ).toJson(),
                );
              }(),
              'setMember' || 'setManager' => () {
                expect(sent, isFalse);
                sent = true;
                return released.future;
              }(),
              final method => fail('Unexpected access method: $method'),
            },
          ),
        );
      },
    );
  }

  testWidgets('An empty later group page can return to the first page', (
    tester,
  ) async {
    final session = await _login();
    await http.runWithClient(
      () async {
        final container = _container(session, page: true);
        await _mount(tester, container, const AccessManagementPage());
        await tester.pumpAndSettle();
        await _tap(tester, 'Next page');
        await tester.pumpAndSettle();
        expect(find.text('No groups on this page.'), findsOneWidget);
        expect(find.text('You do not manage any access groups.'), findsNothing);
        await _tap(tester, 'First page');
        await tester.pumpAndSettle();
        expect(find.text('Publishers'), findsOneWidget);
      },
      () => MockClient((request) async {
        if (_method(request) == 'summary') {
          return _json(_reply([_admin]).toJson());
        }
        expect(_method(request), 'groups');
        final body = jsonDecode(request.body) as Map<String, Object?>;
        final first = body['after'] == null;
        return _json(
          AccessGroupPage(
            status: AccessStatus.ok,
            groups: [
              if (first)
                AccessGroup(id: '1', label: 'Publishers', isProtected: false),
            ],
            next: first ? '1' : null,
          ).toJson(),
        );
      }),
    );
  });

  testWidgets(
    'Hidden input throughout the operation; Matched and unidentified removal by a delegate after admin archive',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final session = await _login();
      var admin = true;
      var archived = false;
      const target = '9007199254740995';
      var assigned = false;
      final calls = <(String, Object?, Object?, Object?)>[];
      await http.runWithClient(
        () async {
          final container = _container(session, page: true);
          await _mount(tester, container, const AccessManagementPage());
          await tester.pumpAndSettle();
          await _tap(tester, 'Old policy');
          await tester.pumpAndSettle();
          await _tap(tester, 'Archive group');
          await tester.pumpAndSettle();
          expect(
            find.textContaining('permissions, members and managers'),
            findsOneWidget,
          );
          await _tap(tester, 'Cancel');
          await tester.pumpAndSettle();
          expect(calls, isEmpty);
          await _tap(tester, 'Archive group');
          await tester.pumpAndSettle();
          await _tap(tester, 'Archive group');
          await tester.pumpAndSettle();
          expect(find.text('Old policy'), findsNothing);
          admin = false;
          await _tap(tester, 'Refresh access');
          await tester.pumpAndSettle();
          await _tap(tester, 'Publishers');
          await tester.pumpAndSettle();
          expect(find.text('Archive group'), findsNothing);
          expect(find.text('Add manager'), findsNothing);
          await tester.enterText(find.byType(TextField).last, '0');
          await _tap(tester, 'Add member');
          await tester.pumpAndSettle();
          expect(calls, hasLength(1));
          for (final v in ['9', target]) {
            await tester.enterText(find.byType(TextField).last, v);
            await tester.pump();
            final field = tester.widget<TextField>(find.byType(TextField).last);
            expect(field.controller!.text, isNot(contains(v)));
            expect(
              tester.getSemantics(find.byType(TextField).last).value,
              isNot(contains(v)),
            );
          }
          await tester.testTextInput.receiveAction(TextInputAction.done);
          await tester.pumpAndSettle();
          await _tap(tester, 'Publishers');
          await tester.pumpAndSettle();
          await _tap(tester, 'Remove');
          await tester.pumpAndSettle();
          expect(
            find.text('Remove this account from Publishers?'),
            findsOneWidget,
          );
          expect(
            find.textContaining("Kaname can't show whose account"),
            findsOneWidget,
          );
          expect(find.text('Remove anyway'), findsOneWidget);
          expect(
            Focus.of(tester.element(find.text('Cancel'))).hasFocus,
            isTrue,
          );
          await _tap(tester, 'Cancel');
          await tester.pumpAndSettle();
          expect(calls, hasLength(2));
          await tester.enterText(find.byType(TextField).last, target);
          await _tap(tester, 'Find in this list');
          await tester.pumpAndSettle();
          await _tap(tester, 'Remove');
          await tester.pumpAndSettle();
          expect(
            find.textContaining('It matches the ID you entered.'),
            findsOneWidget,
          );
          expect(
            Focus.of(tester.element(find.text('Cancel'))).hasFocus,
            isTrue,
          );
          await _tap(tester, 'Remove account');
          await tester.pumpAndSettle();
          expect(find.text('Account removed from Publishers'), findsOneWidget);
          expect(find.textContaining(target), findsNothing);
          expect(calls, [
            ('archive', '2', null, null),
            ('setMember', '1', target, true),
            ('setMember', '1', target, false),
          ]);
          expect(tester.takeException(), isNull);
        },
        () => MockClient(
          (request) async => switch (_method(request)) {
            'summary' => _json(
              _reply(admin ? [_admin] : [], delegate: true).toJson(),
            ),
            'groups' => _json(
              AccessGroupPage(
                status: AccessStatus.ok,
                groups: [
                  AccessGroup(
                    id: '1',
                    label: 'Publishers',
                    isProtected: false,
                    grants: admin ? [_staticData] : null,
                  ),
                  if (admin && !archived)
                    AccessGroup(
                      id: '2',
                      label: 'Old policy',
                      isProtected: false,
                      grants: [],
                    ),
                ],
              ).toJson(),
            ),
            'assignments' => _json(
              AccessAssignmentPage(
                status: AccessStatus.ok,
                accountIds: [if (assigned) target],
              ).toJson(),
            ),
            final method => () {
              final body = jsonDecode(request.body) as Map<String, Object?>;
              calls.add((
                method,
                body['groupId'],
                body['accountId'],
                body['assigned'],
              ));
              if (method == 'archive') archived = true;
              if (method == 'setMember') assigned = body['assigned'] == true;
              return _json(
                AccessMutation(status: AccessStatus.ok, groupId: '1').toJson(),
              );
            }(),
          },
        ),
      );
    },
  );
}
