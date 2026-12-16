import 'package:flutter/services.dart';

import 'native_return.dart';

/// Rejects foreign or encoded addresses before the router sees a URI.
NativeAnswer? parsePhoneReturn(String value) => NativeAnswer.parse(
  value,
  prefix: 'io.github.sh1ny.kaname://signin/return?',
);

/// Drains the runner's bounded inbox only once the owner can receive answers.
/// The notification carries no link; a notification during a read requests
/// one more drain rather than racing the initial delivery.
final class PhoneReturnInbox {
  /// Delivers untrusted candidates. The owner checks the current wait.
  PhoneReturnInbox(this._receive);
  final void Function(NativeAnswer) _receive;
  static const _channel = MethodChannel('io.github.sh1ny.kaname/return');
  bool _active = false;
  bool _reading = false;
  bool _again = false;

  /// Includes launches delivered before Flutter attached to the engine.
  Future<void> start() {
    _active = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'available') await _drain();
    });
    return _drain();
  }

  Future<void> _drain() async {
    if (_reading) {
      _again = true;
      return;
    }
    _reading = true;
    try {
      do {
        _again = false;
        final batch = await _channel.invokeListMethod<Object?>('drain');
        if (!_active || batch == null) return;
        final seen = <String>{};
        for (final value in batch) {
          if (value is! String || value.length > 256 || seen.contains(value)) {
            continue;
          }
          final answer = parsePhoneReturn(value);
          if (answer == null) continue;
          seen.add(value);
          _receive(answer);
          if (!_active || seen.length == 4) break;
        }
      } while (_active && _again);
    } on PlatformException {
      // A fresh code remains available when the platform channel cannot drain.
    } on MissingPluginException {
      // A phone build without a receiver cannot deliver automatic links.
    } finally {
      _reading = false;
    }
  }

  /// Detaches without keeping a launch or writing any navigation state.
  void close() {
    if (!_active) return;
    _active = false;
    _channel.setMethodCallHandler(null);
  }
}
