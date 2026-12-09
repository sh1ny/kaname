import 'dart:convert';

import 'package:kaname_server/src/esi/sso_return_address.dart';
import 'package:test/test.dart';

int _jsonBytes(String value) => utf8.encode(jsonEncode(value)).length;

/// A `/a...` path whose JSON encoding is exactly [bytes] UTF-8 bytes.
String _pathOfJsonBytes(int bytes, {String filler = 'a'}) {
  var path = '/';
  final step = _jsonBytes(filler) - 2;
  while (_jsonBytes(path) + step <= bytes) {
    path += filler;
  }
  while (_jsonBytes(path) < bytes) {
    path += 'a';
  }
  return path;
}

void main() {
  group('a deep link\'s address', () {
    test('keeps path, query and fragment', () {
      const address = '/settings/access?tab=groups#members';
      expect(SsoReturnAddress.normalise(address), address);
    });

    test('keeps the root and percent escapes', () {
      expect(SsoReturnAddress.normalise('/'), '/');
      expect(
        SsoReturnAddress.normalise('/a%5Cb%2F%2F?x=%0A'),
        '/a%5Cb%2F%2F?x=%0A',
      );
    });

    test('keeps markup as data', () {
      const address = '/x?q=</script><b>';
      expect(SsoReturnAddress.normalise(address), address);
    });

    test('keeps a second slash after the first segment', () {
      expect(SsoReturnAddress.normalise('/a//b'), '/a//b');
    });
  });

  group('an address that leaves the origin', () {
    const rejected = <String, Object?>{
      'protocol-relative': '//evil.example/',
      'absolute': 'https://evil.example/',
      'backslash host': r'/\evil.example',
      'backslash later': r'/a\b',
      'no leading slash': 'settings',
      'empty': '',
      'scheme': 'javascript:alert(1)',
      'newline': '/a\nb',
      'tab': '/a\tb',
      'nul': '/a\u0000b',
      'delete': '/a\u007fb',
      'c1 control': '/a\u0085b',
      'carriage return': '/a\rb',
      'null': null,
      'number': 7,
      'list': ['/a'],
    };
    for (final MapEntry(:key, :value) in rejected.entries) {
      test('$key becomes /', () {
        expect(SsoReturnAddress.normalise(value), '/');
      });
    }
  });

  group('the length limit', () {
    test('1,024 JSON bytes is kept', () {
      final path = _pathOfJsonBytes(1024);
      expect(_jsonBytes(path), 1024);
      expect(SsoReturnAddress.normalise(path), path);
    });

    test('1,025 JSON bytes becomes /', () {
      final path = '${_pathOfJsonBytes(1024)}a';
      expect(_jsonBytes(path), 1025);
      expect(SsoReturnAddress.normalise(path), '/');
    });

    test('multi-byte characters count their UTF-8 bytes', () {
      final kept = _pathOfJsonBytes(1024, filler: 'é');
      expect(_jsonBytes(kept), 1024);
      expect(kept.length, lessThan(1024));
      expect(SsoReturnAddress.normalise(kept), kept);
      final over = '$kepté';
      expect(_jsonBytes(over), greaterThan(1024));
      expect(SsoReturnAddress.normalise(over), '/');
      final emoji = _pathOfJsonBytes(1024, filler: '\u{1F600}');
      expect(SsoReturnAddress.normalise(emoji), emoji);
      expect(SsoReturnAddress.normalise('$emoji\u{1F600}'), '/');
    });

    test('escapes count their encoded length', () {
      // Each quote encodes as two bytes (\").
      final path = _pathOfJsonBytes(1024, filler: '"');
      expect(_jsonBytes(path), 1024);
      expect(SsoReturnAddress.normalise(path), path);
      expect(SsoReturnAddress.normalise('$path"'), '/');
      expect(path.length, lessThan(600));
    });

    test('query and fragment count toward the limit', () {
      final base = _pathOfJsonBytes(1000);
      expect(SsoReturnAddress.normalise('$base?q=1#frag'), '$base?q=1#frag');
      final over = '$base?q=${'a' * 30}#frag';
      expect(_jsonBytes(over), greaterThan(1024));
      expect(SsoReturnAddress.normalise(over), '/');
    });
  });

  test('a maximal begin body stays within 2,048 bytes', () {
    final worst = _pathOfJsonBytes(1024, filler: '"');
    final body = jsonEncode({
      'proofDigest': 'f' * 64,
      'native': false,
      'scoped': false,
      'link': false,
      'returnTo': worst,
    });
    expect(utf8.encode(body).length, lessThanOrEqualTo(2048));
    final multi = jsonEncode({
      'proofDigest': 'f' * 64,
      'native': false,
      'scoped': false,
      'link': false,
      'returnTo': _pathOfJsonBytes(1024, filler: '\u{1F600}'),
    });
    expect(utf8.encode(multi).length, lessThanOrEqualTo(2048));
  });
}
