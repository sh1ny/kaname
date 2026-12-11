import 'package:kaname_app/server/data/server_address_store.dart';

/// A hand-written [ServerAddressStore] that keeps its address in memory.
class FakeServerAddressStore implements ServerAddressStore {
  /// Creates a store holding [stored], if any.
  FakeServerAddressStore({this.stored});

  /// The address currently kept.
  String? stored;

  /// Every address passed to [save], in order.
  final List<String> saves = [];

  /// How many times [read] was called.
  int reads = 0;

  /// When set, [save] fails with it.
  Object? saveError;

  @override
  String? read() {
    reads++;
    return stored;
  }

  @override
  Future<void> save(String address) async {
    final error = saveError;
    if (error != null) throw error;
    saves.add(address);
    stored = address;
  }
}
