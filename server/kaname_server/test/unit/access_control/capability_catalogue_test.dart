import 'package:kaname_server/src/access_control/capability_catalogue.dart';
import 'package:kaname_server/src/access_control/capability_gate.dart';
import 'package:kaname_server/src/kaname_serverpod.dart';
import 'package:test/test.dart';

void main() {
  const ordinary = Capability('first.change', CapabilityKind.ordinary);
  test('An undeclared capability is requested', () {
    final catalogue = CapabilityCatalogue([ordinary]);
    expect(catalogue.lookup('other.change'), isNull);
  });

  test('A second module declares an existing ID', () {
    expect(
      () => CapabilityCatalogue([
        ordinary,
        const Capability('first.change', CapabilityKind.administrator),
      ]),
      throwsStateError,
    );
  });

  test('The server declares both ordinary rights', () {
    final pod = KanameServerpod(['--mode', 'test'], environment: const {});
    final catalogue = CapabilityGate.forPod(pod)!.catalogue;
    expect(
      [
        for (final right in catalogue.declarations)
          if (right.kind == CapabilityKind.ordinary) right.id,
      ],
      ['static-data.admin', 'sharing-policy.manage'],
    );
    expect(
      catalogue.lookup('sharing-policy.manage')?.protectedGroupGrant,
      isTrue,
    );
  });

  test('The policy cannot grant a capability', () {
    const setting = 'KANAME_STATE_CAPABILITY_GRANTS';
    const grant = 'member:static-data.admin';
    const limit = 16 * 1024;
    KanameServerpod(
      ['--mode', 'test'],
      environment: {setting: grant.padRight(limit)},
    );
    for (final invalid in [
      'none:static-data.admin',
      'member:wrong.module',
      'guest:access.admin',
      'member:esi.call-log.totals',
      'member:static-data.admin, member:static-data.admin',
      'member:static-data.admin,',
      'guest:static-data.admin:extra',
      'guest:',
      ':static-data.admin',
      grant.padRight(limit + 1),
      grant + '\u2003' * (limit ~/ 3),
    ]) {
      expect(
        () => KanameServerpod(
          ['--mode', 'test'],
          environment: {setting: invalid},
        ),
        throwsA(
          isA<FormatException>().having(
            (error) => error.toString(),
            'a safe startup diagnostic',
            allOf(contains(setting), isNot(contains(invalid))),
          ),
        ),
        reason: 'Rejected configuration case ${invalid.length} bytes long',
      );
    }
  });
}
