import 'package:kaname_app/esi_sso/data/account_types.dart';

final class ReturningComputer implements CharacterDesktop {
  bool returned = false;
  @override
  Future<LocalReading> localReading(String origin, String character) async => (
    phase: returned ? LocalPhase.absent : LocalPhase.reserved,
    assignment: returned ? null : 2,
    revision: 0,
    generation: null,
    canRemove: false,
    needsApproval: false,
  );
  @override
  Future<AccountNotice> returnTo(HolderRemote remote) =>
      remote.release('a' * 43, '2');
  @override
  bool permitsServerGrant(String characterId) => true;
  @override
  Object? noSuchMethod(Invocation invocation) =>
      throw StateError('Unexpected desktop command: ${invocation.memberName}');
}
