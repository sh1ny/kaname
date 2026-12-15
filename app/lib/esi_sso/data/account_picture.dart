import 'dart:typed_data';

import 'package:http/http.dart' as http;

/// The only off-install pictures a connected account may request (ADR 0005).
enum AccountPicture {
  /// Public character portrait.
  portrait('characters', 'portrait', 128),

  /// Public corporation logo.
  corporation('corporations', 'logo', 64),

  /// Public alliance logo.
  alliance('alliances', 'logo', 64);

  const AccountPicture(this._group, this._variant, this._size);

  final String _group;
  final String _variant;
  final int _size;

  /// Bound both native and browser transfers before decoding.
  static const maxBytes = 256 * 1024;
  static const deadline = Duration(seconds: 15);

  /// Fixed public source shared with uncached assignment portraits.
  Uri url(int id) => Uri.https('images.evetech.net', '/$_group/$id/$_variant', {
    'size': '$_size',
  });

  /// Request a fixed public variant without credentials or redirects.
  ///
  /// The optional client is for fixture transport, never an account client.
  /// Failed or excessive responses throw [http.ClientException].
  Future<Uint8List> read(int id, [http.Client? client]) async {
    final transport = client ?? http.Client();
    try {
      final request = http.Request('GET', url(id))..followRedirects = false;
      return await _bytes(transport, request).timeout(deadline);
    } finally {
      if (client == null) transport.close();
    }
  }

  static Future<Uint8List> _bytes(
    http.Client client,
    http.Request request,
  ) async {
    final response = await client.send(request);
    if (response.statusCode != 200) {
      await response.stream.listen(null).cancel();
      throw http.ClientException('Picture unavailable');
    }
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in response.stream) {
      if (bytes.length + chunk.length > maxBytes) {
        throw http.ClientException('Picture exceeds the public variant limit');
      }
      bytes.add(chunk);
    }
    return bytes.takeBytes();
  }
}
