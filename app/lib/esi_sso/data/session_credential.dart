/// The credential a connected session acts with (design D8).
library;

/// The header a web tab names its session in on every cookie call except the
/// viewer check (design D9).
const sessionRefHeader = 'x-kaname-session';

/// The header that tells the server a request is authenticated by the cookie.
const authModeHeader = 'x-serverpod-auth-mode';

/// The value of [authModeHeader] for a cookie-authenticated request.
const authModeCookie = 'cookie';

final _refShape = RegExp(r'^[0-9a-f]{32}$');

/// Whether [value] has the shape of a session reference: 32 lowercase hex.
bool isSessionRef(Object? value) =>
    value is String && _refShape.hasMatch(value);

/// How a connected session authenticates its calls.
///
/// A native app holds a bearer in memory; a web tab holds only a non-secret
/// reference, because the browser keeps the cookie where script cannot read it.
sealed class SessionCredential {
  const SessionCredential();
}

/// A native app's bearer, sent as an `Authorization` header.
final class BearerCredential extends SessionCredential {
  /// Holds [token] for one session.
  const BearerCredential(this.token);

  /// The 43-character session value. Never logged or shown.
  final String token;

  @override
  bool operator ==(Object other) =>
      other is BearerCredential && other.token == token;

  @override
  int get hashCode => Object.hash(BearerCredential, token);
}

/// A web tab's session: the cookie travels by itself, and the tab names the
/// session it shows by [sessionRef].
final class BrowserCookieCredential extends SessionCredential {
  /// Names one session by its non-secret reference.
  const BrowserCookieCredential(this.sessionRef);

  /// The first 32 hex characters of a digest of the session. It cannot
  /// authenticate a call.
  final String sessionRef;

  @override
  bool operator ==(Object other) =>
      other is BrowserCookieCredential && other.sessionRef == sessionRef;

  @override
  int get hashCode => Object.hash(BrowserCookieCredential, sessionRef);
}

/// What an HTTP status says about the caller's session (design D8).
enum SessionRefusal {
  /// 409 `sessionChanged` or 401: the tab checks the viewer and adopts what it
  /// reports.
  checkSession,

  /// 403: a capability refusal the caller shows. The session is untouched.
  capability,
}

/// Classifies [status], or returns null when it says nothing about the
/// session.
SessionRefusal? sessionRefusalOf(int status) => switch (status) {
  401 || 409 => SessionRefusal.checkSession,
  403 => SessionRefusal.capability,
  _ => null,
};
