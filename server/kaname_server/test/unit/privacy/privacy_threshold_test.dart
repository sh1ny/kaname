import 'package:kaname_server/src/privacy/privacy_threshold.dart';
import 'package:test/test.dart';

void main() {
  const setting = 'KANAME_PRIVACY_MINIMUM_MEMBERS';

  PrivacyThreshold read(String? value) =>
      readPrivacyThreshold({setting: ?value});

  Matcher stopsStartNamingTheSetting() => throwsA(
    isA<StateError>().having((e) => e.message, 'message', contains(setting)),
  );

  test('the variable is the documented setting', () {
    expect(privacyThresholdVariable, setting);
  });

  test('unset value means 5', () {
    expect(read(null).minimumMembers, 5);
    expect(readPrivacyThreshold(const {}).minimumMembers, 5);
  });

  // Scenario: Empty value. Compose forwards an unset variable as empty.
  test('empty value means 5', () {
    expect(read('').minimumMembers, 5);
    expect(read('  ').minimumMembers, 5);
  });

  test('value 8 raises the threshold', () {
    expect(read('8').minimumMembers, 8);
    expect(read(' 8 ').minimumMembers, 8);
    expect(read('5').minimumMembers, 5);
  });

  // Scenario: Value below five.
  test('value 3 stops start naming the setting', () {
    expect(() => read('3'), stopsStartNamingTheSetting());
    expect(() => read('4'), stopsStartNamingTheSetting());
    expect(() => read('0'), stopsStartNamingTheSetting());
    expect(() => read('-8'), stopsStartNamingTheSetting());
  });

  // Scenario: Not a number.
  test('value five stops start naming the setting', () {
    for (final value in ['five', '8.0', '0x10', '1e1', '8 members']) {
      expect(() => read(value), stopsStartNamingTheSetting(), reason: value);
    }
  });

  test('a row is released only at or above the threshold', () {
    final standard = read(null);
    expect(standard.released(4), isFalse);
    expect(standard.released(5), isTrue);
    expect(standard.released(6), isTrue);

    final raised = read('8');
    expect(raised.released(7), isFalse);
    expect(raised.released(8), isTrue);
  });
}
