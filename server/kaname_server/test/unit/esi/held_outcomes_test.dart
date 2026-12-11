import 'package:kaname_server/src/esi/sso_held_outcomes.dart';
import 'package:test/test.dart';

void main() {
  var now = DateTime.utc(2026, 12, 9);
  late SsoHeldOutcomes held;
  setUp(() {
    now = DateTime.utc(2026, 12, 9);
    held = SsoHeldOutcomes(() => now);
  });

  bool same(String a, String b) => a == b;

  test('a stored outcome is read with its proof digest', () {
    held.store(
      'a',
      'p',
      const SsoHeldOutcome(
        SsoOutcomeKind.signedIn,
        characterName: 'Pilot',
        sessionRef: 'r',
      ),
    );
    expect(held.read('a', (d) => same(d, 'p'))?.kind, SsoOutcomeKind.signedIn);
    expect(held.read('a', (d) => same(d, 'x')), isNull);
    expect(held.read('b', (_) => true), isNull);
  });

  test('held for five minutes by the injected clock, then gone', () {
    held.store('a', 'p', const SsoHeldOutcome(SsoOutcomeKind.linked));
    now = now
        .add(const Duration(minutes: 5))
        .subtract(const Duration(microseconds: 1));
    expect(held.read('a', (_) => true), isNotNull);
    now = now.add(const Duration(microseconds: 1));
    expect(held.read('a', (_) => true), isNull);
    expect(held.length, 0);
  });

  test('a hold counts from the settlement, not from the store call', () {
    final settled = now;
    now = now.add(const Duration(minutes: 4));
    held.store(
      'a',
      'p',
      const SsoHeldOutcome(SsoOutcomeKind.ended),
      settledAt: settled,
    );
    expect(held.read('a', (_) => true), isNotNull);
    now = settled.add(const Duration(minutes: 5));
    expect(held.read('a', (_) => true), isNull);
  });

  test('an outcome whose hold already ended is not stored', () {
    final settled = now;
    now = now.add(const Duration(hours: 3));
    held.store(
      'a',
      'p',
      const SsoHeldOutcome(SsoOutcomeKind.ended),
      settledAt: settled,
    );
    expect(held.length, 0);
    expect(held.holds('a'), isFalse);
  });

  test('a late sweep of old outcomes evicts no recent outcome', () {
    final old = now;
    now = now.add(const Duration(minutes: 4));
    held.store('recent', 'p', const SsoHeldOutcome(SsoOutcomeKind.linked));
    for (var i = 0; i < 200; i++) {
      held.store(
        'old$i',
        'p',
        const SsoHeldOutcome(SsoOutcomeKind.ended),
        settledAt: old,
      );
    }
    expect(held.read('recent', (_) => true), isNotNull);
  });

  test('capped at 128, oldest dropped first', () {
    for (var i = 0; i < 129; i++) {
      held.store('a$i', 'p', const SsoHeldOutcome(SsoOutcomeKind.failed));
    }
    expect(held.length, 128);
    expect(held.read('a0', (_) => true), isNull);
    expect(held.read('a1', (_) => true), isNotNull);
    expect(held.read('a128', (_) => true), isNotNull);
  });

  test('answers are typed and unknown is its own status', () {
    expect(const SsoCompletionPending().toJson(), {'status': 'pending'});
    expect(const SsoCompletionUnknown().toJson(), {'status': 'unknown'});
    expect(
      const SsoCompletionSettled(
        SsoHeldOutcome(
          SsoOutcomeKind.signedIn,
          characterName: 'P',
          sessionRef: 'r',
        ),
      ).toJson(),
      {
        'status': 'settled',
        'outcome': 'signedIn',
        'characterName': 'P',
        'sessionRef': 'r',
      },
    );
  });
}
