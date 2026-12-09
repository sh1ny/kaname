import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/credential_client.dart';
import '../data/sign_in_channel.dart';
import '../data/web_session_platform.dart';
import '../data/window_opener.dart';

/// Starts a timer. Tests override [accountTimersProvider] with a fake clock.
typedef AccountTimerFactory = Timer Function(Duration delay, void Function());

/// The browser's session platform, or null in a native app.
///
/// Tests override it with a hand-written fake to run the web paths on the VM.
final webSessionPlatformProvider = Provider<WebSessionPlatform?>(
  (ref) => createWebSessionPlatform(),
);

/// The one factory every generated client is built with (design D8).
final kanameClientFactoryProvider = Provider<KanameClientFactory>(
  (ref) => KanameClientFactory(web: ref.watch(webSessionPlatformProvider)),
);

/// The timers of sign-out and recovery retries (design D9); tests override it
/// with a fake clock.
final accountTimersProvider = Provider<AccountTimerFactory>(
  (ref) =>
      (delay, run) => Timer(delay, run),
);

/// The `kaname-sign-in` channel, or null where there is none. Tests override
/// it with a hand-written fake.
final signInChannelProvider = Provider<SignInChannel?>((ref) {
  final channel = createSignInChannel();
  if (channel != null) ref.onDispose(channel.close);
  return channel;
});

/// Opens the EVE tab during a press. Tests override it with a fake.
final windowOpenerProvider = Provider<WindowOpener>(
  (ref) => createWindowOpener(),
);
