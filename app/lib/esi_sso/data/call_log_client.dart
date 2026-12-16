import 'package:http/http.dart' as http;
import 'package:kaname_client/kaname_client.dart';

import 'credential_client.dart';
import 'session_credential.dart';

/// A generated client bound to one verified viewer and origin.
abstract interface class CallLogAccess {
  /// Lists one page for this viewer without a caller-supplied filter.
  Future<EsiCallLogPage> own(EsiCallLogCursor? after);

  /// Reads the released aggregate window without a period filter.
  Future<EsiRouteCountPage> totals();
}

/// A viewer-scoped generated client for own receipts and released totals.
final class ClientCallLog implements CallLogAccess {
  /// Binds the client to [base] and a credential already checked for that
  /// origin.
  ClientCallLog(
    Uri base,
    SessionCredential credential, {
    KanameClientFactory factory = const KanameClientFactory(),
  }) : _client = factory.build(
         base,
         credential,
         httpClient: credential is BearerCredential ? http.Client() : null,
       );

  final Client _client;

  @override
  Future<EsiCallLogPage> own(EsiCallLogCursor? after) =>
      _client.esiCallLog.ownRows(after);

  @override
  Future<EsiRouteCountPage> totals() => _client.esiCallLog.routeCounts();

  /// Drops this viewer's client on sign-out or server change.
  void close() => _client.close();
}
