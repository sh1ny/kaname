import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:kaname_app/shell/logic/area_visibility.dart';

/// The capabilities a test sets; null stands for unconfirmed.
final class FakeCapabilities extends Notifier<Set<String>?> {
  @override
  Set<String>? build() => null;

  /// Replaces the confirmed capabilities; null makes them unconfirmed.
  void set(Set<String>? capabilities) => state = capabilities;
}

/// The test's capability source.
final fakeCapabilitiesProvider =
    NotifierProvider<FakeCapabilities, Set<String>?>(FakeCapabilities.new);

/// Binds [shellCapabilitiesProvider] to [fakeCapabilitiesProvider].
final Override fakeCapabilitiesOverride = shellCapabilitiesProvider
    .overrideWith((ref) => ref.watch(fakeCapabilitiesProvider));
