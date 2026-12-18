/// The aggregate threshold, read from `KANAME_PRIVACY_MINIMUM_MEMBERS` at
/// start (ADR 0027, design D3).
library;

import 'package:serverpod/serverpod.dart';

/// The environment variable that raises the aggregate threshold.
const String privacyThresholdVariable = 'KANAME_PRIVACY_MINIMUM_MEMBERS';

/// Reads the threshold from [environment]'s [privacyThresholdVariable].
///
/// `serve` calls it with the process environment before the pod starts, so
/// a bad value stops start with the [StateError] that
/// [PrivacyThreshold.parse] throws.
PrivacyThreshold readPrivacyThreshold(Map<String, String> environment) =>
    PrivacyThreshold.parse(environment[privacyThresholdVariable]);

/// The least number of eligible distinct accounts an aggregate needs before
/// it is released, and the release rule.
///
/// An aggregate is a count or sum over personal rows the reader may not see
/// one by one. Alts count once: the count is of accounts, not characters.
/// Every aggregate uses this one value; there is no per-aggregate setting.
final class PrivacyThreshold {
  const PrivacyThreshold._(this.minimumMembers);

  /// The threshold when the setting is unset or empty, and its floor.
  static const int floor = 5;

  /// The default threshold of [floor] accounts.
  static const PrivacyThreshold standard = PrivacyThreshold._(floor);

  static final _installed = Expando<PrivacyThreshold>();

  /// Parses [setting], a whole number of at least [floor].
  ///
  /// A `null`, empty or blank setting means [standard], because Compose
  /// forwards an unset variable as empty. Throws a [StateError] naming
  /// [privacyThresholdVariable] when the setting is not a whole decimal
  /// number or is below [floor].
  factory PrivacyThreshold.parse(String? setting) {
    final text = setting?.trim() ?? '';
    if (text.isEmpty) return standard;
    return switch (int.tryParse(text, radix: 10)) {
      final value? when value >= floor => PrivacyThreshold._(value),
      final _? => throw StateError(
        '$privacyThresholdVariable must be at least $floor '
        '(configured: "$text")',
      ),
      null => throw StateError(
        '$privacyThresholdVariable must be a whole number '
        '(configured: "$text")',
      ),
    };
  }

  /// The threshold bound to [pod], or [standard] when none was bound.
  ///
  /// [standard] is the floor, so a pod started without `serve` never
  /// releases an aggregate below it.
  static PrivacyThreshold forPod(Serverpod pod) => _installed[pod] ?? standard;

  /// The least number of eligible distinct accounts for a release.
  final int minimumMembers;

  /// Binds this threshold to [pod] before it accepts requests.
  void bind(Serverpod pod) => _installed[pod] = this;

  /// Whether an aggregate over [eligibleAccounts] distinct accounts may be
  /// released.
  bool released(int eligibleAccounts) => eligibleAccounts >= minimumMembers;
}
