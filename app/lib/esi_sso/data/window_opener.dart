/// Opening the EVE tab during the press that starts a web sign-in.
library;

import 'window_opener_io.dart'
    if (dart.library.js_interop) 'window_opener_web.dart'
    as platform;

/// A tab the press opened, before its address is known.
abstract interface class OpenedWindow {
  /// Loads [url] in the tab.
  void navigate(Uri url);

  /// Closes the tab.
  void close();
}

/// Opens tabs. It must be called synchronously inside the user's press: a
/// browser may refuse a tab opened after a network wait (design D10).
abstract interface class WindowOpener {
  /// Opens a blank tab that cannot reach this one, or returns null when the
  /// browser refuses.
  OpenedWindow? open();
}

/// The platform's opener: the browser's on the web, one that never opens a
/// tab elsewhere.
WindowOpener createWindowOpener() => platform.createWindowOpener();
