// A vault refresh gets its right only from a vault operation an admitted read
// opened (design D8): no request read refreshes, and no refresh runs outside
// that operation or for another character.
import 'dart:async';

import 'package:kaname_esi_vault/kaname_esi_vault.dart';
import 'package:kaname_server/src/privacy/privacy_scope.dart';
import 'package:test/test.dart';

import '../support/character_fixture.dart';

const _character = 90100;

void main() {
  late CharacterFixture f;

  setUp(() async {
    f = CharacterFixture();
    await f.start();
  });

  test('refreshOf outside an admitted vault operation throws', () {
    expect(() => PrivacyScopes.refreshOf(_character), throwsStateError);
  });

  test(
    'a vault operation admits a refresh only for its own character',
    () async {
      final steps = <int>[];
      final result = await CharacterRead.forTest(1, _character).vault(() async {
        expect(() => PrivacyScopes.refreshOf(_character + 1), throwsStateError);
        final value = await f.use(
          (s) =>
              PrivacyScopes.refreshOf(_character)
                  .refresh(s, 'test: refresh', (open) async {
                    steps.add(_character);
                    return _character;
                  }),
        );
        return VaultSuccess<int>(value);
      });
      expect(steps, [_character]);
      expect(result, isA<VaultSuccess<int>>());
    },
  );

  test('a refresh read used after its operation ends throws', () async {
    late CharacterRead escaped;
    await CharacterRead.forTest(1, _character).vault(() async {
      escaped = PrivacyScopes.refreshOf(_character);
      return const VaultSuccess<int>(0);
    });
    var ran = false;
    await expectLater(
      f.use(
        (s) => escaped.refresh(s, 'test: escaped', (open) async => ran = true),
      ),
      throwsStateError,
    );
    expect(ran, isFalse);
  });

  test('a refresh read kept from one operation fails in the next', () async {
    final read = CharacterRead.forTest(1, _character);
    late CharacterRead kept;
    await read.vault(() async {
      kept = PrivacyScopes.refreshOf(_character);
      return const VaultSuccess<int>(0);
    });
    var ran = false;
    await read.vault(() async {
      await expectLater(
        f.use((s) => kept.refresh(s, 'test: kept', (open) async => ran = true)),
        throwsStateError,
      );
      return const VaultSuccess<int>(0);
    });
    expect(ran, isFalse);
  });

  test(
    'a continuation left running after its operation is not admitted',
    () async {
      final settled = Completer<void>();
      final attempted = Completer<Object?>();
      await CharacterRead.forTest(1, _character).vault(() async {
        unawaited(
          settled.future.then((_) {
            try {
              PrivacyScopes.refreshOf(_character);
              attempted.complete(null);
            } on StateError catch (error) {
              attempted.complete(error);
            }
          }),
        );
        return const VaultSuccess<int>(0);
      });
      settled.complete();
      expect(await attempted.future, isA<StateError>());
    },
  );

  test('a request read does not refresh, even inside its operation', () async {
    final read = CharacterRead.forTest(1, _character);
    var ran = false;
    await read.vault(() async {
      await expectLater(
        f.use(
          (s) => read.refresh(s, 'test: request', (open) async => ran = true),
        ),
        throwsStateError,
      );
      return const VaultSuccess<int>(0);
    });
    expect(ran, isFalse);
  });

  test('a refresh read does not open a vault operation', () async {
    await CharacterRead.forTest(1, _character).vault(() async {
      final refresh = PrivacyScopes.refreshOf(_character);
      expect(
        () => refresh.vault(() async => const VaultSuccess<int>(0)),
        throwsStateError,
      );
      return const VaultSuccess<int>(0);
    });
  });
}
