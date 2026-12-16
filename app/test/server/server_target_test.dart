import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kaname_app/server/data/server_address.dart';
import 'package:kaname_app/server/logic/server_status.dart';
import 'package:kaname_client/kaname_client.dart';

import 'fake_server_address_store.dart';
import 'fake_server_health.dart';

final _up = HealthReport(
  version: '0.1.0',
  postgres: DependencyStatus.up,
  redis: DependencyStatus.up,
);

/// Opens a container over platform inputs and a fake store; every health
/// client the app builds is a [FakeServerHealth] recorded by address.
({
  ProviderContainer container,
  FakeServerAddressStore store,
  Map<Uri, FakeServerHealth> health,
})
_open({
  bool isWeb = false,
  bool isDebug = false,
  String define = '',
  String? stored,
}) {
  final store = FakeServerAddressStore(stored: stored);
  final health = <Uri, FakeServerHealth>{};
  final container = ProviderContainer.test(
    overrides: [
      serverAddressInputsProvider.overrideWithValue(
        ServerAddress(
          isWeb: isWeb,
          isDebug: isDebug,
          define: define,
          base: Uri.parse('https://kaname.example/some/page?x=1#f'),
        ),
      ),
      serverAddressStoreProvider.overrideWithValue(store),
      serverHealthFactoryProvider.overrideWithValue(
        (uri) => health[uri] = FakeServerHealth(),
      ),
    ],
  );
  return (container: container, store: store, health: health);
}

Matcher _configuredAt(String uri) =>
    isA<ConfiguredServer>().having((s) => s.uri, 'uri', Uri.parse(uri));

void main() {
  test('A server changes during a check', () async {
    final opened = _open(define: 'https://one.test/api/');
    final notifier = opened.container.read(serverTargetProvider.notifier);
    final old = opened.container.read(serverTargetProvider);
    expect(
      await notifier.change('https://one.test/api'),
      isA<AddressChanged>(),
    );
    expect(opened.container.read(serverTargetProvider), same(old));
    expect(opened.store.saves, isEmpty);
    final changing = notifier.change('https://one.test/other/');
    final second = notifier.change('https://two.test/');
    expect(await changing, isA<AddressChanged>());
    expect(await second, isA<AddressRefused>());
    expect(opened.store.saves, ['https://one.test/other/']);
    expect(
      opened.container.read(serverTargetProvider),
      _configuredAt('https://one.test/other/'),
    );
  });
  test('a stored address wins over the define', () {
    final open = _open(
      define: 'http://define.example:1/',
      stored: 'http://stored.example:2/',
    );
    expect(
      open.container.read(serverTargetProvider),
      _configuredAt('http://stored.example:2/'),
    );
    // The health call goes to the stored address too.
    open.container.listen(serverStatusProvider, (_, _) {});
    expect(open.health.keys, [Uri.parse('http://stored.example:2/')]);
  });

  test('a stored address that is not usable falls back to the define', () {
    final open = _open(define: 'http://define.example:1/', stored: 'nope');
    expect(
      open.container.read(serverTargetProvider),
      _configuredAt('http://define.example:1/'),
    );
  });

  test('Change validates and stores the address', () async {
    final open = _open(define: 'http://define.example:1/');
    final notifier = open.container.read(serverTargetProvider.notifier);

    final refused = await notifier.change('localhost');
    expect(refused, isA<AddressRefused>());
    expect((refused as AddressRefused).reason, AddressRefusal.invalid);
    expect(open.store.saves, isEmpty);
    expect(
      open.container.read(serverTargetProvider),
      _configuredAt('http://define.example:1/'),
    );

    final changed = await notifier.change(' http://new.example:3/api ');
    expect(changed, isA<AddressChanged>());
    expect(open.store.saves, ['http://new.example:3/api/']);
    expect(
      open.container.read(serverTargetProvider),
      _configuredAt('http://new.example:3/api/'),
    );
  });

  test(
    'Change reports a store that cannot save and keeps the target',
    () async {
      final open = _open(define: 'http://define.example:1/')
        ..store.saveError = StateError('disk');
      final result = await open.container
          .read(serverTargetProvider.notifier)
          .change('http://new.example:3/');
      expect(result, isA<AddressRefused>());
      expect((result as AddressRefused).reason, AddressRefusal.notSaved);
      expect(
        open.container.read(serverTargetProvider),
        _configuredAt('http://define.example:1/'),
      );
    },
  );

  test('an empty address is refused', () async {
    for (final define in ['http://define.example:1/', '']) {
      final open = _open(define: define);
      final before = open.container.read(serverTargetProvider);
      final notifier = open.container.read(serverTargetProvider.notifier);
      for (final raw in ['', '   ']) {
        final result = await notifier.change(raw);
        expect(result, isA<AddressRefused>());
        expect((result as AddressRefused).reason, AddressRefusal.empty);
      }
      expect(open.store.saves, isEmpty);
      expect(open.container.read(serverTargetProvider), same(before));
    }
  });

  test('the web ignores storage', () async {
    final open = _open(isWeb: true, stored: 'http://stored.example:2/');
    expect(
      open.container.read(serverTargetProvider),
      _configuredAt('https://kaname.example/api/'),
    );
    expect(open.store.reads, 0);
    final result = await open.container
        .read(serverTargetProvider.notifier)
        .change('http://new.example:3/');
    expect(result, isA<AddressRefused>());
    expect((result as AddressRefused).reason, AddressRefusal.unavailable);
    expect(open.store.saves, isEmpty);
  });

  test('a debug web build keeps its define', () {
    final open = _open(
      isWeb: true,
      isDebug: true,
      define: 'http://define.example:1/',
      stored: 'http://stored.example:2/',
    );
    expect(
      open.container.read(serverTargetProvider),
      _configuredAt('http://define.example:1/'),
    );
    expect(open.store.reads, 0);
  });

  test('a Change while a health reply is held drops that reply and starts '
      'one check for the new target', () async {
    final open = _open(define: 'http://old.example:1/');
    final seen = <ServerStatus>[];
    open.container.listen(
      serverStatusProvider,
      (_, next) => seen.add(next),
      fireImmediately: true,
    );
    final oldHealth = open.health[Uri.parse('http://old.example:1/')]!;
    expect(oldHealth.calls, 1);

    await open.container
        .read(serverTargetProvider.notifier)
        .change('http://new.example:2/');
    // Read to let the status notifier rebuild for the new target.
    expect(open.container.read(serverStatusProvider), isA<Checking>());
    final newHealth = open.health[Uri.parse('http://new.example:2/')]!;
    expect(newHealth.calls, 1);

    oldHealth.answer(_up);
    await Future<void>.delayed(Duration.zero);
    expect(open.container.read(serverStatusProvider), isA<Checking>());
    expect(seen.whereType<Connected>(), isEmpty);
    expect(newHealth.calls, 1);

    newHealth.answer(_up);
    await open.container.read(serverStatusProvider.notifier).check();
    expect(open.container.read(serverStatusProvider), isA<Connected>());
    expect(oldHealth.calls, 1);
  });
}
