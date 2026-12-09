import 'package:serverpod/serverpod.dart';

/// The cross-site checks and cookie reading for a session-cookie request
/// (design D2).
///
/// A request authenticates by cookie only when it carries one Serverpod
/// cookie-mode marker, one `Origin` equal to the install origin and no
/// `Authorization` header. The caller still checks the method and, for
/// Serverpod RPCs, that the session is not a streaming session.
abstract final class SsoCookieRequest {
  /// The `__Host-` session cookie: Secure, HttpOnly, SameSite=Strict, `/`.
  static const cookieName = '__Host-kaname-session';

  /// Serverpod's header naming how a call authenticates.
  static const markerHeader = 'x-serverpod-auth-mode';

  /// The marker value of an authenticated cookie call.
  ///
  /// Serverpod's `cookie-transport` marks an anonymous call and is refused.
  static const markerValue = 'cookie';

  static final _bearerShape = RegExp(r'^[A-Za-z0-9_-]{43}$');

  /// Whether [request] has exactly one cookie marker, exactly one `Origin`
  /// equal to [installOrigin] and no `Authorization` header.
  static bool passesChecks(Request request, {required String installOrigin}) =>
      _only(request, markerHeader) == markerValue &&
      _only(request, 'origin') == installOrigin &&
      request.headers['authorization'] == null;

  /// The session value from the one session cookie in [request], or `null`
  /// when the request has no cookie, several, or one of the wrong shape.
  static String? sessionValue(Request request) {
    final header = _only(request, 'cookie');
    if (header == null) return null;
    final values = [
      for (final part in header.split(';'))
        if (part.trim().startsWith('$cookieName='))
          part.trim().substring(cookieName.length + 1),
    ];
    return switch (values) {
      [final value] when _bearerShape.hasMatch(value) => value,
      _ => null,
    };
  }

  /// The `Set-Cookie` value that removes the session cookie.
  static const clearing =
      '$cookieName=; Path=/; Secure; HttpOnly; SameSite=Strict; Max-Age=0';

  static String? _only(Request request, String name) {
    final values = request.headers[name];
    return values?.length == 1 ? values!.single : null;
  }
}
