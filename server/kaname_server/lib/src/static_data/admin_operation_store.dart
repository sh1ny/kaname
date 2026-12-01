import 'package:serverpod/serverpod.dart';

import '../access_control/capability_gate.dart';
import '../generated/protocol.dart';
import 'public_reason.dart';
import 'static_data_capabilities.dart';

final _uuidV4 = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
  caseSensitive: false,
);

/// Canonicalizes a UUID v4 identifying exactly one app press or setting write.
String? adminRequestId(String raw) =>
    _uuidV4.hasMatch(raw) ? raw.toLowerCase() : null;

/// The id, action and revision bound to one operation (D21, C15).
typedef AdminOperationKey = ({
  String id,
  SdeAdminOperationKind kind,
  int? revision,
});

/// Reads one current operation by its unique id, including open older jobs.
Future<SdeAdminOperation?> readAdminOperation(
  Session session,
  String id, {
  Transaction? transaction,
}) async {
  final row = await SdeAdminOperation.db.findFirstRow(
    session,
    where: (t) => t.operationId.equals(UuidValue.fromString(id)),
    transaction: transaction,
  );
  if (row case SdeAdminOperation(
    state: SdeAdminOperationState.ended,
    endedAt: final endedAt?,
  )) {
    final cutoff = DateTime.now().toUtc().subtract(const Duration(days: 30));
    if (endedAt.isBefore(cutoff)) return null;
  }
  return row;
}

/// Stores a new admitted operation, or replaces an expired use of its ID.
///
/// The caller holds the shared admission lock and current permit. The first
/// statement is the insert; a failure after it starts is not a known refusal.
Future<bool> insertAdmittedAdminOperation(
  Session session,
  Transaction transaction,
  AdminOperationKey key,
  CapabilityAdmission permit,
) async {
  permit.require(staticDataAdminCapability);
  final inserted = await session.db.unsafeQuery(
    '''
    INSERT INTO sde_admin_operation
      ("operationId", kind, "expectedRevision", state, "createdAt")
    VALUES (@id::text::uuid, @kind::text, @revision::bigint, 'waiting',
      clock_timestamp() AT TIME ZONE 'UTC')
    ON CONFLICT ("operationId") DO UPDATE SET
      id = excluded.id, kind = excluded.kind,
      "expectedRevision" = excluded."expectedRevision", state = 'waiting',
      "createdAt" = excluded."createdAt", "endedAt" = NULL, outcome = NULL,
      "failureReason" = NULL, "activeBuild" = NULL, "changedBuilds" = false
    WHERE sde_admin_operation.state = 'ended'
      AND sde_admin_operation."endedAt" <
        (clock_timestamp() AT TIME ZONE 'UTC') - interval '30 days'
    RETURNING id
    ''',
    parameters: QueryParameters.named({
      'id': key.id,
      'kind': key.kind.name,
      'revision': key.revision,
    }),
    transaction: transaction,
  );
  await session.db.unsafeExecute('''
    DELETE FROM sde_admin_operation WHERE state = 'ended'
      AND "endedAt" < (clock_timestamp() AT TIME ZONE 'UTC')
        - interval '30 days'
    ''', transaction: transaction);
  return inserted.isNotEmpty;
}

/// Projects the authoritative end into the public RPC surface (D15, D21).
AdminOperationView adminOperationView(SdeAdminOperation row) =>
    AdminOperationView(
      outcome: row.outcome!,
      reason: publicReasonOf(row.failureReason),
      activeBuild: row.activeBuild,
      changedBuilds: row.changedBuilds,
    );
