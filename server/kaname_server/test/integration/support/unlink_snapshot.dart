import 'package:kaname_server/src/esi/member_accounts.dart';
import 'package:kaname_server/src/generated/protocol.dart';
import 'package:serverpod/serverpod.dart';

/// The exact keep-permissions choice seen before a membership operation.
Future<UnlinkChoice> keepAccess(Session session, int character) async {
  final identity = await SsoIdentityRow.db.findFirstRow(
    session,
    where: (t) => t.characterId.equals(character),
  );
  final holder = await SsoHolderRow.db.findFirstRow(
    session,
    where: (t) => t.characterId.equals(character),
  );
  return (
    revision: identity?.authorityRevision ?? 0,
    phase: holder?.phase ?? 'unassigned',
    generation: holder?.generation ?? 0,
    remove: false,
  );
}
