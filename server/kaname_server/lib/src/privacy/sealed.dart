part of 'privacy_scope.dart';

/// A value read without a privacy scope.
///
/// Only the privacy module's entry points make one, and only an [Opener]
/// inside another entry point's callback, or the privacy module itself for a
/// named delivery case, opens one. It has no public member besides those of
/// `Object`: [toString] is a constant that shows nothing, and equality and
/// hash code are identity, so neither tells one sealed value from another.
/// No [Delivery] call accepts one.
final class Sealed<T> {
  Sealed._(this._value);

  final T _value;

  /// The session of the request an issued credential belongs to.
  Session? _recipient;

  /// Whether [OwnRead.run] made this value for [_recipient].
  bool _ownRead = false;

  /// The credential the run that made this outcome issued, if any.
  Sealed<IssuedCredential>? _credential;

  @override
  String toString() => 'Sealed';
}

/// Seals [value] for a unit test that needs a sealed value without a
/// database.
///
/// Sealing only hides a value; production code gets sealed values from the
/// privacy module's entry points.
@visibleForTesting
Sealed<T> sealForTesting<T>(T value) => Sealed._(value);
