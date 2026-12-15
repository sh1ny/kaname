import 'package:http/http.dart' as http;
import 'package:kaname_client/kaname_client.dart';

import '../../esi_sso/data/credential_client.dart';
import '../../esi_sso/data/session_credential.dart';

/// The connected access API, bound to the exact viewer's server and credential.
final class AccessClient {
  /// Opens a generated client; the caller checks the server origin first.
  AccessClient(
    Uri server,
    SessionCredential credential, {
    this._factory = const KanameClientFactory(),
  }) : _server = server,
       _credential = credential;

  final Uri _server;
  final SessionCredential _credential;
  final KanameClientFactory _factory;
  Client? _shared;
  Client get _client => _shared ??= open();

  /// An independent transport lets a deadline cancel just this operation.
  Client open() => _factory.build(
    _server,
    _credential,
    connectionTimeout: budget,
    httpClient: _credential is BearerCredential ? http.Client() : null,
  );

  /// Covers admission, the optional delay, and receipt of the final byte.
  static const budget = Duration(seconds: 10);

  /// Reads only configured subjects, one slice from a single server boot.
  Future<InstalledPolicyPage> installedPolicy(
    InstallPolicyKind kind,
    String? after,
  ) => _client.accessControl.installedPolicy(kind, after);

  /// Reports the latest full sweep if this session can read Install health.
  Future<AffiliationSweepReport> affiliationSweep() =>
      _client.accessControl.affiliationSweep();

  /// Reads one bounded page of manageable groups.
  Future<AccessGroupPage> groups(String? after) =>
      _client.accessControl.groups(after);

  /// Reads IDs from only the selected group and assignment role.
  Future<AccessAssignmentPage> assignments(
    String group,
    AccessAssignmentKind kind,
    String? after,
  ) => _client.accessControl.assignments(group, kind, after);

  /// Saves the label and ordinary grants for a new or existing group.
  Future<AccessMutation> save(
    String? group,
    String label,
    List<String> grants,
  ) => _write(
    group == null
        ? _client.accessControl.create(label, grants)
        : _client.accessControl.edit(group, label, grants),
  );

  /// Archives the group and removes all its assignments.
  Future<AccessMutation> archive(String group) =>
      _write(_client.accessControl.archive(group));

  /// Sets or clears exactly one account assignment.
  Future<AccessMutation> assign(
    AccessGroup group,
    AccessAssignmentKind kind,
    String account,
    bool present,
  ) => _write(switch (kind) {
    AccessAssignmentKind.member when group.isProtected =>
      _client.accessControl.setAdministrator(account, present),
    AccessAssignmentKind.member => _client.accessControl.setMember(
      group.id,
      account,
      present,
    ),
    AccessAssignmentKind.manager => _client.accessControl.setManager(
      group.id,
      account,
      present,
    ),
  });

  Future<AccessMutation> _write(Future<AccessMutation> request) async {
    try {
      return await request;
    } on ServerpodClientHttpException catch (error) {
      // Ingress refuses 429 before forwarding the write.
      if (error.statusCode == 429) {
        return AccessMutation(status: AccessStatus.busy);
      }
      rethrow;
    }
  }

  /// Cancels this viewer's transport when the session or server changes.
  void close() => _shared?.close();
}
