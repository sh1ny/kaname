import 'package:web/web.dart' as web;

import 'window_opener.dart';

/// The browser's `window.open`.
WindowOpener createWindowOpener() => const _BrowserWindows();

final class _BrowserWindows implements WindowOpener {
  const _BrowserWindows();

  @override
  OpenedWindow? open() {
    try {
      final opened = web.window.open('about:blank', '_blank');
      if (opened == null) return null;
      opened.opener = null;
      return _BrowserWindow(opened);
    } on Object {
      return null;
    }
  }
}

final class _BrowserWindow implements OpenedWindow {
  _BrowserWindow(this._window);

  final web.Window _window;

  @override
  void navigate(Uri url) {
    try {
      _window.location.href = url.toString();
    } on Object {
      // A tab the pilot already closed has nothing to load.
    }
  }

  @override
  void close() {
    try {
      _window.close();
    } on Object {
      // Already gone.
    }
  }
}
