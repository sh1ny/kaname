import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:kaname_esi_sso/kaname_esi_sso.dart';

import 'native_return.dart';

const _maxHeader = 8192;
final _field = RegExp(r"^([!#$%&'*+.^_`|~0-9a-zA-Z-]+):([\t -~]*)$");

/// Checks the original request bytes, not a decoded or normalized URI.
NativeAnswer? parseDesktopRequest(String raw, int port, InternetAddress peer) {
  if (!peer.isLoopback ||
      raw.length > _maxHeader ||
      !raw.endsWith('\r\n\r\n')) {
    return null;
  }
  final lines = raw.split('\r\n');
  final request = lines.first.split(' ');
  if (request case ['GET', final target, 'HTTP/1.1']) {
    final names = <String>{};
    for (var i = 1; i < lines.length - 2; i++) {
      final field = _field.firstMatch(lines[i]);
      if (field == null) return null;
      final name = field[1]!.toLowerCase();
      if (!names.add(name)) return null;
      switch (name) {
        case 'host':
          if (field[2]!.trim() != '127.0.0.1:$port') return null;
        case 'content-length':
          if (field[2]!.trim() != '0') return null;
        // Browsers send unrelated loopback cookies across ports. Ignore them.
        case 'authorization' ||
            'proxy-authorization' ||
            'transfer-encoding' ||
            'upgrade' ||
            'expect' ||
            'trailer':
          return null;
      }
    }
    if (names.contains('host')) {
      return NativeAnswer.parse(target, prefix: '/kaname/return?');
    }
  }
  return null;
}

typedef _Cancel = void Function();
typedef _Schedule = _Cancel Function(Duration, void Function());
_Cancel _timer(Duration d, void Function() expire) => Timer(d, expire).cancel;

/// A connected approval never shares the local PKCE listener or its port.
final class DesktopReturn implements DesktopListener {
  /// The test clock controls acceptance, response and idle deadlines separately.
  DesktopReturn({
    DateTime Function()? now,
    void Function() Function(Duration, void Function())? schedule,
  }) : _now = now ?? DateTime.now,
       _schedule = schedule ?? _timer;
  final DateTime Function() _now;
  final _Schedule _schedule;
  ServerSocket? _server;
  Future<ServerSocket>? _opening;
  DateTime? _until;
  _Cancel? _idle;
  bool _disposed = false;
  final _clients = <Socket>{};
  String? _current;
  late NativeDesktopResult _timeout;
  Future<NativeReturnPage> Function(NativeAnswer)? _receive;
  Future<void> _closed = Future.value();

  /// Completes when the idle listener has released its port.
  Future<void> get closed => _closed;

  @override
  Future<int> listen(DateTime until) async {
    if (_disposed) throw StateError('Listener disposed');
    final server = _server ?? await (_opening ??= _bind());
    if (_disposed) throw StateError('Listener disposed');
    if (_until == null || until.isAfter(_until!)) {
      _until = until;
      _idle?.call();
      _idle = _schedule(until.difference(_now()), _stop);
    }
    return server.port;
  }

  Future<ServerSocket> _bind() async {
    try {
      final s = await ServerSocket.bind(
        InternetAddress.loopbackIPv4,
        0,
        backlog: 8,
      );
      if (_disposed) {
        await s.close();
        throw StateError('Listener disposed');
      }
      _server = s;
      s.listen(
        (socket) {
          if (_server != s ||
              _clients.length >= 8 ||
              !socket.remoteAddress.isLoopback) {
            socket.destroy();
            return;
          }
          _clients.add(socket);
          unawaited(_serve(socket, s.port));
        },
        onError: (Object error) {
          if (_server == s) _stop();
        },
      );
      return s;
    } finally {
      _opening = null;
    }
  }

  @override
  void arm(
    String id,
    Future<NativeReturnPage> Function(NativeAnswer) receive, {
    required bool signingIn,
  }) {
    _current = id;
    _timeout = signingIn
        ? NativeDesktopResult.uncertain
        : NativeDesktopResult.uncertainChange;
    _receive = receive;
  }

  @override
  void retire(String id) {
    if (_current == id) {
      _current = null;
      _receive = null;
    }
  }

  void _stop() {
    _current = null;
    _receive = null;
    _until = null;
    final server = _server;
    _server = null;
    if (server != null) _closed = server.close().then<void>((_) {});
  }

  @override
  Future<void> close() {
    _disposed = true;
    _idle?.call();
    _stop();
    for (final socket in _clients) {
      socket.destroy();
    }
    return _closed;
  }

  Future<NativeReturnPage> _answer(NativeAnswer answer) async {
    final receive = _receive;
    if (receive == null || answer.id != _current || !_now().isBefore(_until!)) {
      return NativeReturnPage.ended;
    }
    _receive = null;
    final timeout = _timeout;
    final elapsed = Completer<NativeReturnPage>();
    final cancel = _schedule(
      const Duration(seconds: 10),
      () => elapsed.complete(NativeReturnPage.desktop(timeout)),
    );
    try {
      return await Future.any([receive(answer), elapsed.future]);
    } finally {
      cancel();
      if (_current == answer.id && _receive == null) _receive = receive;
    }
  }

  Future<void> _serve(Socket socket, int port) async {
    final stop = _schedule(const Duration(seconds: 3), socket.destroy);
    try {
      final buffer = Uint8List(_maxHeader);
      var used = 0;
      await for (final bytes in socket) {
        if (bytes.length > buffer.length - used) return;
        for (var i = 0; i < bytes.length; i++) {
          final b = bytes[i];
          if (b > 126 ||
              b == 10 && (used == 0 || buffer[used - 1] != 13) ||
              used > 0 && buffer[used - 1] == 13 && b != 10) {
            return;
          }
          buffer[used++] = b;
          if (used < 4 ||
              b != 10 ||
              buffer[used - 3] != 10 ||
              buffer[used - 4] != 13) {
            continue;
          }
          if (i != bytes.length - 1) return;
          stop();
          final request = parseDesktopRequest(
            String.fromCharCodes(buffer, 0, used),
            port,
            socket.remoteAddress,
          );
          if (request == null) return;
          final response = await _answer(request);
          if (_disposed) return;
          final body = utf8.encode(response.html);
          final end = _schedule(const Duration(seconds: 3), socket.destroy);
          try {
            socket.write(
              'HTTP/1.1 200 OK\r\nConnection: close\r\nContent-Type: text/html; charset=utf-8\r\n'
              'Content-Length: ${body.length}\r\nCache-Control: no-store\r\nReferrer-Policy: no-referrer\r\n'
              'X-Content-Type-Options: nosniff\r\nContent-Security-Policy: ${response.policy}\r\n\r\n',
            );
            socket.add(body);
            await socket.flush();
            await socket.close();
          } finally {
            end();
          }
          return;
        }
      }
    } on SocketException {
      // A disconnected tab cannot roll back an admitted operation.
    } finally {
      stop();
      _clients.remove(socket);
      socket.destroy();
    }
  }
}
