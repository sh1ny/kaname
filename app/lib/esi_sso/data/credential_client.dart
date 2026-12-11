import 'package:http/http.dart' as http;
import 'package:kaname_client/kaname_client.dart';

import 'session_credential.dart';
import 'web_session_platform.dart';

/// Serverpod emits an auth header, never a bearer in an RPC parameter.
final class KanameRpcBearer implements ClientAuthKeyProvider {
  /// Captures one bearer for this request or bound viewer client.
  const KanameRpcBearer(this._token);

  final String _token;

  @override
  Future<String> get authHeaderValue async =>
      wrapAsBearerAuthHeaderValue(_token);
}

/// Builds every generated client from a [SessionCredential] (design D8).
///
/// A bearer sets `authKeyProvider`. A web cookie sets `cookieAuth`, sends no
/// auth header and names its session in `x-kaname-session`. No caller builds a
/// generated client any other way.
final class KanameClientFactory {
  /// [web] is the browser platform, or null in a native app.
  const KanameClientFactory({this._web});

  final WebSessionPlatform? _web;

  /// Builds a client for [base]. A null [credential] makes a public client.
  ///
  /// [httpClient] replaces the transport for a bearer or public client. A
  /// cookie client always uses the browser platform's own client.
  Client build(
    Uri base,
    SessionCredential? credential, {
    Duration connectionTimeout = const Duration(seconds: 15),
    http.Client? httpClient,
  }) => switch (credential) {
    null => Client(
      base.toString(),
      connectionTimeout: connectionTimeout,
      httpClientOverride: httpClient,
    ),
    BearerCredential(:final token) => Client(
      base.toString(),
      connectionTimeout: connectionTimeout,
      httpClientOverride: httpClient,
    )..authKeyProvider = KanameRpcBearer(token),
    BrowserCookieCredential(:final sessionRef) => _cookieClient(
      base,
      sessionRef,
      connectionTimeout,
    ),
  };

  Client _cookieClient(Uri base, String sessionRef, Duration timeout) {
    final web = _web;
    if (web == null) {
      throw StateError('A browser session needs the browser platform.');
    }
    final client = Client(
      base.toString(),
      connectionTimeout: timeout,
      httpClientOverride: web.generatedClient(sessionRef),
    );
    web.enableCookies(client);
    return client;
  }
}
