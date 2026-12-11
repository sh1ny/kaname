import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'sign_in_channel.dart';

/// The browser's `kaname-sign-in` BroadcastChannel.
SignInChannel? createSignInChannel() {
  try {
    return _BroadcastSignInChannel(web.BroadcastChannel('kaname-sign-in'));
  } on Object {
    return null;
  }
}

final class _BroadcastSignInChannel implements SignInChannel {
  _BroadcastSignInChannel(this._channel);

  final web.BroadcastChannel _channel;

  @override
  late final Stream<SignInMessage> messages = web
      .EventStreamProviders
      .messageEvent
      .forTarget(_channel)
      .map((event) => SignInMessage.tryParse(event.data.dartify()))
      .where((message) => message != null)
      .cast<SignInMessage>();

  @override
  void answer(String notice) {
    try {
      _channel.postMessage(
        <String, String>{'type': signInSeenType, 'notice': notice}.jsify(),
      );
    } on Object {
      // The page then navigates, which is the safe outcome.
    }
  }

  @override
  void close() => _channel.close();
}
