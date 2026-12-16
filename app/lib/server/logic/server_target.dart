/// The server target the app talks to, and the notifier that owns it.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../esi_sso/logic/native_installation.dart';
import '../data/server_address.dart';
import '../data/server_address_store.dart';
import '../data/server_health.dart';

/// Why [ServerTargetNotifier.change] did not take an address.
enum AddressRefusal {
  /// The address was empty.
  empty,

  /// The address is not an absolute `http` or `https` URL.
  invalid,

  /// This build does not let the address be changed (the web).
  unavailable,

  /// The address could not be stored on this device.
  notSaved,
}

/// The outcome of [ServerTargetNotifier.change].
sealed class AddressChange {
  const AddressChange();
}

/// The address was stored and is now the target.
final class AddressChanged extends AddressChange {
  /// Creates the outcome.
  const AddressChanged();
}

/// The address was not taken; the target is unchanged.
final class AddressRefused extends AddressChange {
  /// Creates a refusal for [reason].
  const AddressRefused(this.reason);

  /// Why the address was refused.
  final AddressRefusal reason;
}

/// The platform inputs the address is resolved from.
///
/// Has no default: `main()` and tests override it.
final serverAddressInputsProvider = Provider<ServerAddress>(
  (ref) => throw UnimplementedError(
    'serverAddressInputsProvider must be overridden',
  ),
);

/// Where a chosen address is kept.
///
/// Has no default: `main()` and tests override it.
final serverAddressStoreProvider = Provider<ServerAddressStore>(
  (ref) =>
      throw UnimplementedError('serverAddressStoreProvider must be overridden'),
);

/// Builds the health call for a server base address.
final serverHealthFactoryProvider = Provider<ServerHealth Function(Uri)>(
  (ref) => ClientServerHealth.new,
);

/// The resolved server target; replaced when the pilot uses Change.
final serverTargetProvider =
    NotifierProvider<ServerTargetNotifier, ServerTarget>(
      ServerTargetNotifier.new,
    );

/// The health call for the current target.
///
/// Rebuilds with the target, so a changed address gets its own client.
final serverHealthProvider = Provider<ServerHealth>((ref) {
  final target = ref.watch(serverTargetProvider);
  return switch (target) {
    ConfiguredServer(:final uri) => ref.watch(serverHealthFactoryProvider)(uri),
    NoServer() || InvalidServer() => const UnavailableServerHealth(),
  };
});

/// Owns the [ServerTarget].
///
/// On native builds [build] prefers an address the pilot stored with
/// [change] over the build-time define. The web never reads storage: its
/// target is the page origin (or, in a debug build, the define), and
/// [change] is refused there (D11).
class ServerTargetNotifier extends Notifier<ServerTarget> {
  bool _changing = false;
  @override
  ServerTarget build() {
    final inputs = ref.watch(serverAddressInputsProvider);
    if (!inputs.isWeb) {
      final stored = ref.watch(serverAddressStoreProvider).read();
      if (stored != null && stored.isNotEmpty) {
        final target = _resolve(inputs, stored);
        if (target is ConfiguredServer) return target;
      }
    }
    return inputs.resolve();
  }

  /// Validates [raw], stores it and makes it the target.
  ///
  /// Refuses an empty address, so a connected app cannot drop to no server,
  /// and one that is not an absolute `http` or `https` URL. Leaves the target
  /// as it was whenever it refuses.
  Future<AddressChange> change(String raw) async {
    final inputs = ref.read(serverAddressInputsProvider);
    if (inputs.isWeb) return const AddressRefused(AddressRefusal.unavailable);
    final ConfiguredServer target;
    switch (_resolve(inputs, raw.trim())) {
      case NoServer():
        return const AddressRefused(AddressRefusal.empty);
      case InvalidServer():
        return const AddressRefused(AddressRefusal.invalid);
      case final ConfiguredServer configured:
        target = configured;
    }
    if (_changing) return const AddressRefused(AddressRefusal.notSaved);
    if (state case ConfiguredServer(:final uri) when uri == target.uri) {
      return const AddressChanged();
    }
    _changing = true;
    try {
      final native = ref.read(nativeInstallationProvider);
      final addresses = ref.read(serverAddressStoreProvider);
      Future<void> save() => addresses.save(target.uri.toString());
      if (native == null) {
        await save();
      } else {
        await native.change(target.uri, save);
      }
    } on Object {
      return const AddressRefused(AddressRefusal.notSaved);
    } finally {
      _changing = false;
    }
    if (ref.mounted) state = target;
    return const AddressChanged();
  }

  static ServerTarget _resolve(ServerAddress inputs, String address) =>
      ServerAddress(
        isWeb: false,
        isDebug: inputs.isDebug,
        define: address,
        base: inputs.base,
      ).resolve();
}
