import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kaname_app/server/data/server_address.dart';
import 'package:kaname_app/server/logic/server_problems.dart';
import 'package:kaname_app/server/logic/server_status.dart';
import 'package:kaname_app/settings/settings_sections.dart';
import 'package:kaname_app/shell/logic/problems.dart';
import 'package:kaname_app/static_data/data/bundle_store.dart';
import 'package:kaname_app/static_data/logic/static_data_state.dart'
    hide Connected;
import 'package:kaname_client/kaname_client.dart';

import '../server/fake_server_health.dart';
import '../support/manual_static_data.dart';

HealthReport _report({
  DependencyStatus postgres = DependencyStatus.up,
  DependencyStatus redis = DependencyStatus.up,
}) => HealthReport(version: '1', postgres: postgres, redis: redis);

final _degraded = _report(redis: DependencyStatus.down);

/// A container whose server is [target], answered through [health], and
/// whose static data starts from [staticData].
ProviderContainer _container({
  ServerTarget target = const NoServer(),
  FakeServerHealth? health,
  StaticDataState staticData = const NoBundle(Starting()),
}) {
  final container = ProviderContainer(
    overrides: [
      serverTargetProvider.overrideWithBuild((_, _) => target),
      serverHealthProvider.overrideWithValue(health ?? FakeServerHealth()),
      manualStaticDataOverride(staticData),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

final _server = ConfiguredServer(Uri.parse('http://localhost:8080/'));

List<String> _ids(ProviderContainer container) => [
  for (final problem in container.read(shellProblemsProvider)) problem.id,
];

/// Settles the server's first check with [report], or fails it.
Future<void> _settle(
  ProviderContainer container,
  FakeServerHealth health, {
  HealthReport? report,
}) async {
  container.listen(shellProblemsProvider, (_, _) {});
  final status = container.read(serverStatusProvider);
  expect(status, isA<Checking>());
  if (report == null) {
    health.fail(StateError('down'));
  } else {
    health.answer(report);
  }
  await container.read(serverStatusProvider.notifier).check();
}

void main() {
  group('server sources', () {
    test('an unreachable server is a problem at the server section', () async {
      final health = FakeServerHealth();
      final container = _container(target: _server, health: health);
      await _settle(container, health);

      expect(_ids(container), ['server.unreachable']);
      expect(
        container.read(shellProblemsProvider).single.location,
        serverSectionLocation,
      );
    });

    test('a degraded server is a problem; a healthy one is not', () async {
      final health = FakeServerHealth();
      final container = _container(target: _server, health: health);
      await _settle(container, health, report: _degraded);
      expect(_ids(container), ['server.degraded']);

      final done = container.read(serverStatusProvider.notifier).check();
      health.answer(_report());
      await done;
      expect(_ids(container), isEmpty);
    });

    test('no server configured is not a problem', () {
      final container = _container();
      expect(container.read(serverStatusProvider), isA<NotConfigured>());
      expect(_ids(container), isEmpty);
    });

    test('an invalid address leads to the server section', () {
      final container = _container(target: const InvalidServer('not a url'));

      final problem = container.read(shellProblemsProvider).single;
      expect(problem.id, 'server.invalid-address');
      expect(problem.location, serverSectionLocation);
    });
  });

  group('a check started from a problem', () {
    test('an unreachable problem stays counted while the check runs and '
        'leaves when it answers', () async {
      final health = FakeServerHealth();
      final container = _container(target: _server, health: health);
      await _settle(container, health);

      final done = container.read(serverStatusProvider.notifier).check();
      expect(container.read(serverStatusProvider), isA<Checking>());
      expect(_ids(container), ['server.unreachable']);

      health.answer(_report());
      await done;
      expect(_ids(container), isEmpty);
    });

    test('a degraded problem stays counted while the check runs and stays '
        'when the check fails', () async {
      final health = FakeServerHealth();
      final container = _container(target: _server, health: health);
      await _settle(container, health, report: _degraded);

      final done = container.read(serverStatusProvider.notifier).check();
      expect(
        container.read(serverStatusProvider),
        isA<Checking>().having((s) => s.previous, 'previous', isNotNull),
      );
      expect(_ids(container), ['server.degraded']);

      health.fail(StateError('down'));
      await done;
      expect(_ids(container), ['server.unreachable']);
    });

    test(
      'a reader that comes back mid-check still counts the problem',
      () async {
        final health = FakeServerHealth();
        final container = _container(target: _server, health: health);
        // Settled with the server source as the only reader: the shell's
        // aggregate is never read, so it cannot keep the source alive.
        final first = container.listen(serverProblemsProvider, (_, _) {});
        health.fail(StateError('down'));
        await container.read(serverStatusProvider.notifier).check();
        expect(first.read().map((problem) => problem.id), [
          'server.unreachable',
        ]);

        final done = container.read(serverStatusProvider.notifier).check();
        // The last reader leaves during the check, and the container gets
        // the turn it would use to dispose what no one reads.
        first.close();
        await pumpEventQueue();
        expect(container.read(serverStatusProvider), isA<Checking>());
        final again = container.listen(serverProblemsProvider, (_, _) {});
        expect(again.read().map((problem) => problem.id), [
          'server.unreachable',
        ]);

        health.answer(_report());
        await done;
        expect(again.read(), isEmpty);
      },
    );
  });

  group('game data', () {
    test('refused with no bundle is a problem at the game data section', () {
      final container = _container(
        staticData: const NoBundle(BundleRefusedReason()),
      );

      final problem = container.read(shellProblemsProvider).single;
      expect(problem.id, 'game-data.refused');
      expect(problem.location, gameDataSectionLocation);
    });

    test('a refused replacement with a working bundle is not a problem', () {
      final container = _container(
        staticData: readyBundle(
          lastDownload: DownloadFailed(
            101,
            DateTime.utc(2026, 12),
            1,
            DownloadFailure.refused,
          ),
        ),
      );

      expect(_ids(container), isEmpty);
    });

    test('an app update is a problem with or without a bundle in use', () {
      final container = _container(
        staticData: const NoBundle(AppUpdateNeededReason()),
      );
      expect(_ids(container), ['game-data.app-update']);

      manualStaticData(container)
          .set(readyBundle(notice: const AppUpdateNeeded()));
      expect(_ids(container), ['game-data.app-update']);
    });

    test('the refused problem clears once a bundle is in use', () {
      final container = _container(
        staticData: const NoBundle(BundleRefusedReason()),
      );
      container.listen(shellProblemsProvider, (_, _) {});
      expect(_ids(container), ['game-data.refused']);

      manualStaticData(container).set(readyBundle());
      expect(_ids(container), isEmpty);
    });

    test('the refused problem stays while the refused download is retried, '
        'and clears when the retry fails another way', () {
      final refused = DownloadFailed(
        100,
        DateTime.utc(2026, 12),
        1,
        DownloadFailure.refused,
      );
      final container = _container(
        staticData: NoBundle(
          const BundleRefusedReason(),
          lastDownload: refused,
        ),
      );
      container.listen(shellProblemsProvider, (_, _) {});
      expect(_ids(container), ['game-data.refused']);

      // The retry starts: still no usable game data, still refused last.
      manualStaticData(container).set(
        NoBundle(
          const Downloading(retryingRefused: true),
          announced: _build(100),
          lastDownload: refused,
        ),
      );
      expect(_ids(container), ['game-data.refused']);

      // The retry fails on the network: the refusal is no longer the cause.
      manualStaticData(container).set(
        NoBundle(
          const ServerUnreachable(),
          lastDownload: DownloadFailed(
            100,
            DateTime.utc(2026, 12, 1, 0, 1),
            2,
            DownloadFailure.network,
          ),
        ),
      );
      expect(_ids(container), isEmpty);
    });

    test('a newly announced bundle that starts downloading clears an older '
        'bundle\'s refusal', () {
      final refused = DownloadFailed(
        100,
        DateTime.utc(2026, 12),
        1,
        DownloadFailure.refused,
      );
      final container = _container(
        staticData: NoBundle(
          const BundleRefusedReason(),
          announced: _build(100),
          lastDownload: refused,
        ),
      );
      container.listen(shellProblemsProvider, (_, _) {});
      expect(_ids(container), ['game-data.refused']);

      manualStaticData(container).set(
        NoBundle(
          const Downloading(),
          announced: _build(101),
          lastDownload: refused,
        ),
      );
      expect(_ids(container), isEmpty);
    });

    test('a new bundle under the same build number clears the older '
        'bundle\'s refusal', () {
      final refused = DownloadFailed(
        100,
        DateTime.utc(2026, 12),
        1,
        DownloadFailure.refused,
      );
      final container = _container(
        staticData: NoBundle(
          const BundleRefusedReason(),
          announced: _build(100),
          lastDownload: refused,
        ),
      );
      container.listen(shellProblemsProvider, (_, _) {});
      expect(_ids(container), ['game-data.refused']);

      // The sync's new attempt, for another hash, has no refusal yet.
      manualStaticData(container).set(
        NoBundle(
          const Downloading(),
          announced: BundleIdentity(build: 100, sha256: 'f' * 64),
          lastDownload: refused,
        ),
      );
      expect(_ids(container), isEmpty);
    });
  });

  test('problems from every source are listed in source order', () async {
    final health = FakeServerHealth();
    final container = _container(
      target: _server,
      health: health,
      staticData: const NoBundle(AppUpdateNeededReason()),
    );
    await _settle(container, health, report: _degraded);

    expect(_ids(container), ['server.degraded', 'game-data.app-update']);
  });
}

BundleIdentity _build(int build) =>
    BundleIdentity(build: build, sha256: '0' * 64);
