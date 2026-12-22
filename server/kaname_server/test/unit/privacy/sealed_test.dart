// `tools/kaname_tools/test/privacy_sealed_test.dart` checks that `Sealed`
// declares no public member besides `toString`.
import 'package:kaname_server/src/privacy/privacy_scope.dart';
import 'package:test/test.dart';

void main() {
  group('Sealed', () {
    test('toString is a constant that shows no value', () {
      final secret = sealForTesting('esi-session-digest');
      final number = sealForTesting(90000001);
      expect(secret.toString(), number.toString());
      expect(secret.toString(), isNot(contains('esi-session-digest')));
      expect(number.toString(), isNot(contains('90000001')));
      expect('$secret', secret.toString());
    });

    test('equality and hash code are identity', () {
      final first = sealForTesting(7);
      final second = sealForTesting(7);
      expect(first == second, isFalse);
      expect(first == first, isTrue);
      expect(first.hashCode, identityHashCode(first));
      expect(second.hashCode, identityHashCode(second));
    });

    test('a sealed value is never delivered as a plain value', () {
      expect(() => Delivery.status(sealForTesting(7)), throwsArgumentError);
      expect(
        () => Delivery.public<Object>(sealForTesting('secret')),
        throwsArgumentError,
      );
    });

    test('a sealed value has no public way to read it', () {
      final sealed = sealForTesting('secret') as dynamic;
      for (final read in <Object? Function()>[
        () => sealed.value,
        () => sealed.open(),
        () => sealed.map((Object? v) => v),
        () => sealed.call(),
      ]) {
        expect(read, throwsNoSuchMethodError);
      }
    });
  });
}
