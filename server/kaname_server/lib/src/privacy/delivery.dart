part of 'privacy_scope.dart';

/// The exits through which data reaches a person (design D2).
///
/// Every endpoint return, route response, stream send and public bus
/// delivery takes its value from one of these calls. The calls hand the value
/// through; the bypass check reads them to match each exit with what the
/// function holds. None accepts a [Sealed] value, whatever its type.
abstract final class Delivery {
  /// Sends [value] to [scope]'s own viewer.
  ///
  /// [value] is read through [scope]'s tables or derived from them, so it
  /// belongs to that viewer. Throws an [ArgumentError] for a [Sealed] value.
  static T scoped<T>(PrivacyScope scope, T value) => _plain(value);

  /// Sends public or org data, which holds no personal field.
  ///
  /// Throws an [ArgumentError] for a [Sealed] value.
  static T public<T>(T value) => _plain(value);

  /// Sends an outcome without personal fields, or an empty reply whose
  /// personal fields are all absent, `null` or empty.
  ///
  /// Throws an [ArgumentError] for a [Sealed] value.
  static T status<T>(T value) => _plain(value);

  static T _plain<T>(T value) {
    if (value is Sealed<Object?>) {
      throw ArgumentError('A sealed value is never delivered.');
    }
    return value;
  }
}
