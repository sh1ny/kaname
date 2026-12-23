/// Downloads a file only if its content is the expected one.
library;

import 'dart:io';

import 'package:crypto/crypto.dart';

/// A download whose content has the wrong SHA-256.
final class WrongChecksum implements Exception {
  /// Creates the error.
  const WrongChecksum(this.source, this.expected, this.actual);

  /// Where the content came from.
  final Uri source;

  /// The SHA-256 it should have.
  final String expected;

  /// The SHA-256 it has.
  final String actual;

  @override
  String toString() => '$source has SHA-256 $actual, expected $expected';
}

/// Downloads [source] to [target] if its SHA-256 is [expected].
///
/// Throws a [WrongChecksum] for any other content and an [HttpException] for
/// any answer but 200. In both cases [target] does not exist afterwards.
Future<void> downloadChecked(Uri source, File target, String expected) async {
  if (target.existsSync()) target.deleteSync();
  final client = HttpClient();
  try {
    final response = await (await client.getUrl(source)).close();
    if (response.statusCode != HttpStatus.ok) {
      throw HttpException('HTTP ${response.statusCode}', uri: source);
    }
    final bytes = [await for (final chunk in response) ...chunk];
    final actual = sha256.convert(bytes).toString();
    if (actual != expected) throw WrongChecksum(source, expected, actual);
    target.parent.createSync(recursive: true);
    target.writeAsBytesSync(bytes);
  } finally {
    client.close(force: true);
  }
}
