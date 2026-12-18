import 'package:kaname_core/kaname_core.dart';
import 'package:test/test.dart';

/// A viewer scope that passes only messages about account 7.
final class _AccountSeven implements DeliveryScope<ScopedMessage> {
  const _AccountSeven();

  @override
  bool passes(ScopedMessage message) => message.account == 7;
}

void main() {
  group('DataClass', () {
    test('declares the seven classes in their fixed order', () {
      expect(DataClass.values.map((c) => c.name), [
        'charactersAndAlts',
        'corporationAndAlliance',
        'memberStateAndGroups',
        'esiRequestHistory',
        'skills',
        'signedInDevices',
        'permissions',
      ]);
    });

    test('only signed-in devices and permissions are own-only', () {
      expect(DataClass.values.where((c) => c.ownOnly), [
        DataClass.signedInDevices,
        DataClass.permissions,
      ]);
    });
  });

  group('ScopedMessage', () {
    test('names a class and an account and nothing else', () {
      const message = ScopedMessage(DataClass.esiRequestHistory, 42);
      expect(message.dataClass, DataClass.esiRequestHistory);
      expect(message.account, 42);
      expect(message, const ScopedMessage(DataClass.esiRequestHistory, 42));
      expect(message == const ScopedMessage(DataClass.skills, 42), isFalse);
      expect(
        message == const ScopedMessage(DataClass.esiRequestHistory, 43),
        isFalse,
      );
    });
  });

  group('resolveDeliveryScope with a privacy scope', () {
    const topic = Topic<ScopedMessage>(
      name: 'test.scoped',
      version: 1,
      visibility: TopicVisibility.scoped,
    );

    test(
      'a scoped topic with the viewer scope is accepted with that scope',
      () {
        final resolution = resolveDeliveryScope(
          topic,
          privacy: const _AccountSeven(),
        );
        switch (resolution) {
          case DeliveryScopeAccepted(:final scope):
            expect(
              scope.passes(const ScopedMessage(DataClass.skills, 7)),
              isTrue,
            );
            expect(
              scope.passes(const ScopedMessage(DataClass.skills, 8)),
              isFalse,
            );
          case DeliveryScopeRefused():
            fail('a scoped topic with a privacy scope was refused');
        }
      },
    );

    test('a public topic ignores a privacy scope and passes every message', () {
      const public = Topic<ScopedMessage>(
        name: 'test.public',
        version: 1,
        visibility: TopicVisibility.public,
      );
      final resolution = resolveDeliveryScope(
        public,
        privacy: const _AccountSeven(),
      );
      switch (resolution) {
        case DeliveryScopeAccepted(:final scope):
          expect(
            scope.passes(const ScopedMessage(DataClass.skills, 8)),
            isTrue,
          );
        case DeliveryScopeRefused():
          fail('a public topic was refused');
      }
    });
  });
}
