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
      'tree=member,${'x' * (16 * 1024)}',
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
}
