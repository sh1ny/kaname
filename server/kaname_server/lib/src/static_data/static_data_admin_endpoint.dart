import 'package:serverpod/serverpod.dart';

import '../esi/sso_sessions.dart';
import '../generated/protocol.dart';
import '../privacy/privacy_scope.dart';
import 'admin_operation_store.dart';
import 'auto_update_setting_writer.dart';
import 'read_work_tokens.dart';
import 'static_data_access.dart';

/// Static-data mutations require live account authority (ADR 0022).
///
/// C11: check the operation id before taking the slot and before dispatch.
/// C21: settlement owns an admin job from before its admission insert until
/// its durable row ends; an RPC timeout does not release the slot.
/// C27: each admin database call takes one of two work tokens through its
/// session cleanup; admission checks its deadline before the slot and insert.
class StaticDataAdminEndpoint extends Endpoint {
  /// Starts an admitted CCP check (D4). The row owns its terminal outcome.
  Future<AdminAnswer> updateNow(Session session, String operationId) async {
    if (SsoSessions.authenticationUnavailable(session)) {
      return Delivery.status(_jobUnavailable(AdminAnswerOutcome.updateFailed));
    }
    final auth = SessionCredential.ofRequest(session);
    if (auth == null) return Delivery.status(_denied());
    return Delivery.status(
      await StaticDataAccess.forPod(session.serverpod).admission.request(
        operationId,
        kind: SdeAdminOperationKind.updateNow,
        caller: auth,
      ),
    );
  }

  /// Restores only the build revision confirmed by the caller (D5, C14).
  Future<AdminAnswer> rollBack(
    Session session,
    String operationId,
    int expectedRevision,
  ) async {
    if (SsoSessions.authenticationUnavailable(session)) {
      return Delivery.status(
        _jobUnavailable(AdminAnswerOutcome.rollbackFailed),
      );
    }
    final auth = SessionCredential.ofRequest(session);
    if (auth == null) return Delivery.status(_denied());
    return Delivery.status(
      await StaticDataAccess.forPod(session.serverpod).admission.request(
        operationId,
        kind: SdeAdminOperationKind.rollback,
        caller: auth,
        revision: expectedRevision,
      ),
    );
  }

  /// C31: applies a setting only at the confirmed revision. A replay of the
  /// exact write id confirms the current value and revision, never overwrites.
  Future<AdminAnswer> setAutoUpdate(
    Session session,
    bool value,
    SettingRevision expectedRevision,
    String writeId,
  ) async {
    if (SsoSessions.authenticationUnavailable(session)) {
      return Delivery.status(
        AdminAnswer(outcome: AdminAnswerOutcome.settingNotSaved),
      );
    }
    final auth = SessionCredential.ofRequest(session);
    if (auth == null) return Delivery.status(_denied());
    final access = StaticDataAccess.forPod(session.serverpod);
    try {
      final invalidRevision = switch (expectedRevision) {
        WriteRevision(id: <= 0) => true,
        _ => false,
      };
      final canonicalId = adminRequestId(writeId);
      if (canonicalId == null || invalidRevision) {
        return Delivery.status<AdminAnswer>(
          AdminAnswer(outcome: AdminAnswerOutcome.malformed),
        );
      }
      AutoUpdateSettingResult completed = const SettingNotSaved();
      final pending = access.tokens.tryRun(
        ReadWorkKind.admin,
        (_) => access.withSession((owner) async {
          completed = await const AutoUpdateSettingWriter().write(
            owner,
            caller: auth,
            value: value,
            expectedRevision: expectedRevision,
            writeId: canonicalId,
          );
          return completed;
        }),
      );
      if (pending == null) {
        return Delivery.status<AdminAnswer>(
          AdminAnswer(outcome: AdminAnswerOutcome.adminBusy),
        );
      }
      try {
        await pending;
      } on Object {
        // Session checkout or cleanup does not change transaction evidence.
      }
      return Delivery.status<AdminAnswer>(switch (completed) {
        SettingDenied() => _denied(),
        SettingConfirmed(:final value, :final revision) => AdminAnswer(
          outcome: AdminAnswerOutcome.settingConfirmed,
          autoUpdate: value,
          settingRevision: revision,
        ),
        SettingChanged(:final value, :final revision) => AdminAnswer(
          outcome: AdminAnswerOutcome.settingChanged,
          autoUpdate: value,
          settingRevision: revision,
        ),
        SettingNotSaved() => AdminAnswer(
          outcome: AdminAnswerOutcome.settingNotSaved,
        ),
        SettingNotConfirmed() => AdminAnswer(
          outcome: AdminAnswerOutcome.settingNotConfirmed,
        ),
      });
    } finally {
      access.status.invalidate();
    }
  }
}

AdminAnswer _jobUnavailable(AdminAnswerOutcome outcome) =>
    AdminAnswer(outcome: outcome, reason: PublicReason.postgresUnreachable);

AdminAnswer _denied() => AdminAnswer(outcome: AdminAnswerOutcome.notAuthorized);
