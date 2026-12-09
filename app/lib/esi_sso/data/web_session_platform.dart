/// The browser's part of web sessions, behind one seam so the logic is tested
/// on the VM with hand-written fakes (design D8, D9).
library;

import 'package:http/http.dart' as http;
import 'package:kaname_client/kaname_client.dart';

import 'web_session_platform_io.dart'
    if (dart.library.js_interop) 'web_session_platform_web.dart'
    as platform;

/// Where a tab keeps the marker of an unlink it has sent, in `sessionStorage`.
abstract interface class RecoveryMarkerStore {
  /// Writes the reference of the session whose unlink is about to be sent.
  /// Returns false when the write did not take, in which case the unlink must
  /// not be sent.
  bool write(String sessionRef);

  /// The reference of an unlink this tab may have sent, or null.
  String? read();

  /// Removes the marker once the unlink is settled or the session is ended.
  void clear();
}

/// Events that make a tab retry a sign-out or a recovery.
abstract interface class BrowserWakeups {
  /// The window regained focus.
  Stream<void> get focus;

  /// The browser came back online.
  Stream<void> get online;
}

/// The browser transport and storage a web tab uses.
abstract interface class WebSessionPlatform {
  /// The origin of the page, which the app's server must share.
  String get pageOrigin;

  /// A credentialed client for the `/auth/esi/*` routes.
  http.Client routeClient();

  /// A credentialed client for generated calls that adds
  /// `x-kaname-session: <sessionRef>` to every request.
  http.Client generatedClient(String sessionRef);

  /// Sets `cookieAuth` on a generated client built over [generatedClient].
  void enableCookies(Client client);

  /// The recovery marker in `sessionStorage`.
  RecoveryMarkerStore get markers;

  /// Focus and online events.
  BrowserWakeups get wakeups;
}

/// The platform of this build: the browser's on the web, null elsewhere.
WebSessionPlatform? createWebSessionPlatform() =>
    platform.createWebSessionPlatform();
