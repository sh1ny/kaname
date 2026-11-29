import 'package:kaname_server/src/kaname_serverpod.dart';
import 'package:test/test.dart';

void main() {
  test('invalid member-state rules stop startup with a safe diagnostic', () {
    for (final invalid in [
      'secret-sentinel',
      'tree=owner',
      'tree=member,tree=none',
      'tree=member,',
      'corporation:0=member',
      'alliance:-7=guest',
      'alliance:9223372036854775808=guest',
      'corporation:7=member,corporation:007=guest',
      'alliance:0x5=guest',
      'tree=member=none',
    ]) {
      expect(
        () => KanameServerpod(
          ['--mode', 'test'],
          environment: {'KANAME_MEMBER_STATE_RULES': invalid},
        ),
        throwsA(
          isA<FormatException>().having(
            (error) => error.toString(),
            'startup diagnostic',
            allOf(
              contains('KANAME_MEMBER_STATE_RULES'),
              isNot(contains(invalid)),
            ),
          ),
        ),
      );
    }
  });

  test('valid rules may occupy exactly 16 KiB, but no more', () {
    // The extra zero keeps the same positive decimal ID and selector.
    final atLimit = List.generate(682, (index) {
      final digits = (index + 1).toString().padLeft(index < 17 ? 6 : 5, '0');
      return 'corporation:$digits=guest';
    }).join(',');
    final overLimit = atLimit.replaceFirst('corporation:', 'corporation:0');
    expect(atLimit.length, 16 * 1024);
    expect(overLimit.length, 16 * 1024 + 1);
    KanameServerpod(
      ['--mode', 'test'],
      environment: {'KANAME_MEMBER_STATE_RULES': atLimit},
    );
    expect(
      () => KanameServerpod(
        ['--mode', 'test'],
        environment: {'KANAME_MEMBER_STATE_RULES': overLimit},
      ),
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'startup diagnostic',
          contains('KANAME_MEMBER_STATE_RULES'),
        ),
      ),
    );
  });
}
