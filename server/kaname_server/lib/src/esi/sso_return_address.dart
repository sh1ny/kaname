import 'dart:convert';

/// Normalises the address a web sign-in returns to (design D4).
abstract final class SsoReturnAddress {
  /// The address stored for anything that is not an acceptable path.
  static const fallback = '/';

  /// The most UTF-8 bytes the JSON encoding of an address may take.
  ///
  /// The count includes the two quotation marks and every escape, so a
  /// maximal address still fits a `begin` body of 2,048 bytes.
  static const maxJsonBytes = 1024;

  /// Returns [raw] when it is a same-origin path with query and fragment,
  /// and [fallback] otherwise.
  ///
  /// An acceptable address is a string that starts with one `/`, holds no
  /// backslash or control character, and whose JSON encoding is at most
  /// [maxJsonBytes] UTF-8 bytes. It therefore names no scheme or host.
  static String normalise(Object? raw) {
    if (raw is! String || !raw.startsWith('/') || raw.startsWith('//')) {
      return fallback;
    }
    for (final unit in raw.codeUnits) {
      if (unit < 0x20 || (unit >= 0x7f && unit <= 0x9f) || unit == 0x5c) {
        return fallback;
      }
    }
    return utf8.encode(jsonEncode(raw)).length <= maxJsonBytes ? raw : fallback;
  }
}
