import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../../esi_sso/data/account_picture.dart';

/// One row owns the connection, including when it leaves before a reply.
final class PortraitRequest {
  final _client = http.Client();
  Future<Uint8List> read(int id) =>
      AccountPicture.portrait.read(id, _client).whenComplete(cancel);
  void cancel() => _client.close();
}
