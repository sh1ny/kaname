import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:kaname_app/static_data/logic/static_data_notifier.dart';
import 'package:kaname_app/static_data/logic/static_data_state.dart';
import 'package:kaname_static_data_bundle/kaname_static_data_bundle.dart';

import '../static_data/support/bundle_fixture.dart';

/// Static data the test sets by hand, starting from [initial].
final class ManualStaticData extends StaticDataNotifier {
  /// Creates the notifier.
  ManualStaticData(this.initial);

  /// The state [build] starts from.
  final StaticDataState initial;

  @override
  StaticDataState build() => initial;

  /// Replaces the state with [next].
  void set(StaticDataState next) => state = next;
}

/// The static data the test set, to change it with [ManualStaticData.set].
ManualStaticData manualStaticData(ProviderContainer container) =>
    container.read(staticDataProvider.notifier) as ManualStaticData;

/// The override that makes the app's static data start from [initial].
Override manualStaticDataOverride([
  StaticDataState initial = const NoBundle(Starting()),
]) => staticDataProvider.overrideWith(() => ManualStaticData(initial));

/// A bundle in use, with [notice] and [lastDownload].
BundleReady readyBundle({
  BundleNotice? notice,
  LastDownload lastDownload = const NoDownloadYet(),
}) {
  final copy = fixtureBundle(100);
  final bundle = switch (openBundle(
    copy.bytes,
    build: 100,
    sha256: copy.identity.sha256,
  )) {
    BundleOpened(:final bundle) => bundle,
    BundleRefused(:final refusal) => fail('refused: $refusal'),
  };
  return BundleReady(
    identity: copy.identity,
    bundle: bundle,
    index: SearchIndex.of(bundle),
    updating: false,
    notice: notice,
    lastDownload: lastDownload,
  );
}
