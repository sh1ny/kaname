import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../tool/src/checked_download.dart';

void main() {
  late Directory directory;
  late HttpServer server;
  final content = utf8.encode('a small fixture');
  final right = sha256.convert(content).toString();

  setUp(() async {
    directory = Directory.systemTemp.createTempSync('store-spike-download-');
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) {
      request.response
        ..statusCode = request.uri.path == '/file' ? 200 : 404
        ..add(content)
        ..close();
    });
  });
  tearDown(() async {
    await server.close(force: true);
    directory.deleteSync(recursive: true);
  });

  Uri at(String path) =>
      Uri.http('${server.address.address}:${server.port}', path);
  File target() => File(p.join(directory.path, 'web', 'file'));

  test('keeps a file with the right checksum', () async {
    await downloadChecked(at('/file'), target(), right);
    expect(target().readAsBytesSync(), content);
  });

  test('keeps nothing when the checksum is wrong', () async {
    target()
      ..createSync(recursive: true)
      ..writeAsStringSync('an older file');
    await expectLater(
      downloadChecked(at('/file'), target(), '0' * 64),
      throwsA(isA<WrongChecksum>()),
    );
    expect(target().parent.listSync(), isEmpty);
  });

  test('keeps nothing when the server has no such file', () async {
    await expectLater(
      downloadChecked(at('/missing'), target(), right),
      throwsA(isA<HttpException>()),
    );
    expect(target().existsSync(), isFalse);
  });
}
