import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../privacy/privacy_scope.dart' show Opener;
import 'access_capabilities.dart';

/// Claims the permanent Administrators marker in an eligible sign-in commit.
///
/// Ordinary verified sign-in is the only caller. It has already locked the
/// account and written its session. A second claim cannot add a member.
Future<void> claimInitialAdministrator(
  Opener open,
  int account,
  int signer,
) async {
  final session = open.session;
  final transaction = open.transaction;
  final inserted = await session.db.unsafeQuery(
    '''
    INSERT INTO access_group (label, "systemKey")
    VALUES ('Administrators', @key)
    ON CONFLICT ("systemKey") DO NOTHING
    RETURNING id
    ''',
    parameters: QueryParameters.named({'key': administratorsGroupKey}),
    transaction: transaction,
  );
  if (inserted.isEmpty) return;
  await AccessGroupMemberRow.db.insertRow(
    session,
    AccessGroupMemberRow(
      groupId: inserted.single.single as int,
      accountId: account,
      addedIdentityId: signer,
    ),
    transaction: transaction,
  );
}
