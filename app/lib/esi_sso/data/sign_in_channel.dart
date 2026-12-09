/// The same-origin channel a callback page tells the starting tab on.
library;

import 'sign_in_channel_io.dart'
    if (dart.library.js_interop) 'sign_in_channel_web.dart'
    as platform;

/// The `type` of a message the callback page posts.
const signInMessageType = 'kaname-sign-in';

/// The `type` of the answer the starting tab posts back.
const signInSeenType = 'kaname-sign-in-seen';

/// What the callback page said: which attempt, and how it ended.
///
/// Both values are hints. [outcome] is never shown; the receiver asks the
/// server for its attempt's real outcome.
final class SignInMessage {
  /// Creates a message for the attempt named by [notice].
  const SignInMessage({required this.notice, required this.outcome});

  /// The attempt's non-secret notice value.
  final String notice;

  /// The outcome kind the page claims.
  final String outcome;

  /// Reads a posted value, or returns null when it is not a well-formed
  /// message of this channel.
  static SignInMessage? tryParse(Object? data) {
    if (data
        case {
          'type': signInMessageType,
          'notice': final String notice,
          'outcome': final String outcome,
        }
        when notice.isNotEmpty &&
            notice.length <= 128 &&
            outcome.length <= 32) {
      return SignInMessage(notice: notice, outcome: outcome);
    }
    return null;
  }
}

/// The `kaname-sign-in` BroadcastChannel, as the starting tab uses it.
///
/// C5: The callback page's message carries no secret; a receiver asks the
/// server for its attempt's outcome before showing any result. A message from
/// any same-origin script is therefore only a prompt to ask, and the answer a
/// tab gives ([answer]) is coordination between cooperating tabs, never proof
/// of who sent it.
abstract interface class SignInChannel {
  /// Messages the callback page posts. Malformed values are dropped.
  Stream<SignInMessage> get messages;

  /// Tells the callback page that this tab holds the attempt named by
  /// [notice], so the page stays where it is.
  void answer(String notice);

  /// Stops listening.
  void close();
}

/// The browser's channel, or null where there is none (native apps).
SignInChannel? createSignInChannel() => platform.createSignInChannel();
