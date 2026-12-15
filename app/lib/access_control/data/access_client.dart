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

  /// Cancels this viewer's transport when the session or server changes.
  void close() => _shared?.close();
}
