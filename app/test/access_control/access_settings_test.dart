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
        'nativeReturn': 1,
        'delivery': 'code',
        'authorizationUrl': 'https://login.eveonline.com/oauth',
      }),
      'complete' => _json({...viewer, 'session': token}),
      'viewer' => _json(viewer),
      _ => _json({}),
    },
  );
  addTearDown(client.close);
  final account = ConnectedAccount(_origin, client, native: false);
  final (_, attempt) = await account.start(delivery: NativeDelivery.code);
  final (_, session) = await account.complete(attempt!, code: 'a' * 22);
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
        .show(settingsPath);
  }
  return container;
}

AccessSummary _reply(List<String> grants) => AccessSummary(
  status: AccessStatus.ok,
  accountId: _account,
  capabilityIds: grants,
  managesGroups: grants.contains(_admin),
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

void main() {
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

  test('Concurrent refreshes share one pending viewer summary', () async {
    final session = await _login();
    final sent = Completer<void>();
    final response = Completer<http.Response>();
    var reads = 0;
    await http.runWithClient(
      () async {
        final container = _container(session);
        final controls = container.read(connectedAccessProvider.notifier);
        final initial = controls.refresh();
        await sent.future;
        for (var i = 0; i < 5; i++) {
          await controls.refresh();
        }
        expect(container.read(connectedAccessProvider), isA<AccessLoading>());
        response.complete(_json(_reply([_admin]).toJson()));
        await initial;
        expect(container.read(connectedAccessProvider).allows(_admin), isTrue);
        expect(reads, 1);
      },
      () => MockClient((request) {
        expect(_method(request), 'summary');
        reads++;
        if (!sent.isCompleted) sent.complete();
        return response.future;
      }),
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
          visibility.show(settingsPath);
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
            await account.complete(
              (await account.reserve(delivery: NativeDelivery.code)).$2!,
              code: 'sign-in',
            );
            await tester.pumpAndSettle();
            expect(find.text(_account), findsNothing);
            expect(
              container.read(accountProvider).connected!.pilot.memberId,
              _account,
            );
            expect(find.text('Copy account ID'), findsNothing);

            final (_, attempt) = await account.reserve(
              delivery: NativeDelivery.code,
              link: true,
            );
            final completing = account.complete(attempt!, code: 'link-alt');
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
                'nativeReturn': 1,
                'delivery': 'code',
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
}
