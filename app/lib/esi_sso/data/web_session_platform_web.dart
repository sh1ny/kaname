import 'dart:async';

import 'package:http/browser_client.dart';
import 'package:http/http.dart' as http;
import 'package:kaname_client/kaname_client.dart';
import 'package:web/web.dart' as web;

import 'session_credential.dart';
import 'web_session_platform.dart';

/// The browser's own session platform.
WebSessionPlatform? createWebSessionPlatform() => _BrowserPlatform();

final class _BrowserPlatform implements WebSessionPlatform {
  @override
  final markers = _SessionStorageMarker();

  @override
  final landing = _SessionStorageLanding();

  @override
  final wakeups = _WindowWakeups();

  @override
  String get pageOrigin => web.window.location.origin;

  @override
  http.Client routeClient() => BrowserClient()..withCredentials = true;

  @override
  http.Client generatedClient(String sessionRef) =>
      _NamedSessionClient(sessionRef);

  @override
  void enableCookies(Client client) => client.cookieAuth = true;
}

/// A browser client for one session. It must be a [BrowserClient] so that
/// Serverpod can turn credentials on.
final class _NamedSessionClient extends BrowserClient {
  _NamedSessionClient(this._sessionRef);

  final String _sessionRef;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers[sessionRefHeader] = _sessionRef;
    return super.send(request);
  }
}

final class _SessionStorageMarker implements RecoveryMarkerStore {
  static const _key = 'kaname-unlink-recovery';

  @override
  bool write(String sessionRef) {
    try {
      web.window.sessionStorage.setItem(_key, sessionRef);
      return web.window.sessionStorage.getItem(_key) == sessionRef;
    } on Object {
      return false;
    }
  }

  @override
  String? read() {
    try {
      final value = web.window.sessionStorage.getItem(_key);
      return isSessionRef(value) ? value : null;
    } on Object {
      return null;
    }
  }

  @override
  void clear() {
    try {
      web.window.sessionStorage.removeItem(_key);
    } on Object {
      // A marker that cannot be removed is read again, and ends with the tab.
    }
  }
}

final class _SessionStorageLanding implements LandingStore {
  static const _key = 'kaname-landing';

  @override
  Landing? take() {
    try {
      final raw = web.window.sessionStorage.getItem(_key);
      web.window.sessionStorage.removeItem(_key);
      if (raw == null || raw.length > 1024) return null;
      return parseLanding(raw);
    } on Object {
      return null;
    }
  }
}

final class _WindowWakeups implements BrowserWakeups {
  @override
  Stream<void> get focus =>
      web.EventStreamProviders.focusEvent.forTarget(web.window);

  @override
  Stream<void> get online =>
      const web.EventStreamProvider<web.Event>('online').forTarget(web.window);
}
