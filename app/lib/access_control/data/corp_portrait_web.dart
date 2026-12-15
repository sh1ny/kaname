import 'dart:js_interop';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:web/web.dart' as web;

import '../../esi_sso/data/account_picture.dart';

/// Corp portraits never consult the browser cache or carry a referring URL.
final class PortraitRequest {
  final _abort = web.AbortController();
  Future<Uint8List> read(int id) =>
      _read(id).timeout(AccountPicture.deadline).whenComplete(cancel);
  void cancel() => _abort.abort();
  Future<Uint8List> _read(int id) async {
    final request = web.Request(
      AccountPicture.portrait.url(id).toString().toJS,
      web.RequestInit(
        signal: _abort.signal,
        cache: 'no-store',
        credentials: 'omit',
        referrerPolicy: 'no-referrer',
        redirect: 'error',
      ),
    );
    final reply = await web.window.fetch(request).toDart;
    if (reply.status != 200 || reply.body == null) {
      throw http.ClientException('Picture unavailable');
    }
    final reader = web.ReadableStreamDefaultReader(reply.body!);
    final bytes = BytesBuilder(copy: false);
    try {
      while (true) {
        final next = await reader.read().toDart;
        if (next.done) return bytes.takeBytes();
        final chunk = (next.value! as JSUint8Array).toDart;
        if (chunk.length + bytes.length > AccountPicture.maxBytes) {
          throw http.ClientException(
            'Picture exceeds the public variant limit',
          );
        }
        bytes.add(chunk);
      }
    } finally {
      reader.releaseLock();
    }
  }
}
