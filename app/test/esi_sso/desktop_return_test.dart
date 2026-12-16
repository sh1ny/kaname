import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kaname_app/esi_sso/data/desktop_return.dart';
import 'package:kaname_esi_sso/kaname_esi_sso.dart';

final _id = 'a' * 43;
final _answer = 'b' * 22;
final _until = DateTime.utc(2027, 1, 1);

final class _Deadlines {
  final events = <Duration, List<void Function()>>{};
  Completer<void> next = Completer();
  void Function() start(Duration duration, void Function() expire) {
    final bucket = events.putIfAbsent(duration, () => []);
    bucket.add(expire);
    next.complete();
    next = Completer();
    return () => bucket.remove(expire);
  }

  Future<void> wait(Duration duration, int n) async {
    while ((events[duration]?.length ?? 0) < n) {
      await next.future;
    }
  }

  void fire(Duration duration) {
    final callbacks = events[duration]!.toList();
    for (final cb in callbacks) {
      cb();
    }
  }
}

void main() {
  const header = Duration(seconds: 3);
  const settle = Duration(seconds: 10);
  const lifetime = Duration(minutes: 5);
  late DesktopReturn server;
  late int port;
  late _Deadlines clock;
  late List<String> received;
  Future<Socket> connect() async {
    final s = await Socket.connect(InternetAddress.loopbackIPv4, port);
    addTearDown(s.destroy);
    return s;
  }

  String request() =>
      'GET /kaname/return?attempt=$_id&code=$_answer HTTP/1.1\r\nHost: 127.0.0.1:$port\r\n\r\n';
  Future<String> get(String text) async {
    final s = await connect();
    s.write(text);
    await s.flush();
    return utf8.decoder.bind(s).join();
  }

  setUp(() async {
    clock = _Deadlines();
    received = [];
    server = DesktopReturn(
      now: () => _until.subtract(lifetime),
      schedule: clock.start,
    );
    addTearDown(server.close);
    port = await server.listen(_until);
    server.arm(_id, (answer) async {
      received.add(answer.code);
      return NativeReturnPage.desktop(
        NativeDesktopResult.signedIn,
        name: 'Aster <Vey>',
      );
    }, signingIn: true);
  });
  test('The computer answers the browser', () async {
    await expectLater(
      ServerSocket.bind(InternetAddress.loopbackIPv4, port),
      throwsA(isA<SocketException>()),
    );
    expect(await server.listen(_until), port);
    final socket = await connect();
    final text = request();
    socket.write(text.substring(0, 20));
    await socket.flush();
    socket.write(text.substring(20));
    final reply = await utf8.decoder.bind(socket).join();
    expect(received, [_answer]);
    expect(reply, startsWith('HTTP/1.1 200 OK'));
    expect(reply, contains('Signed in as Aster &lt;Vey&gt;.'));
    final blocks = reply.split('\r\n\r\n');
    expect(
      blocks.first,
      contains('Content-Length: ${utf8.encode(blocks.last).length}'),
    );
    for (final h in [
      'Connection: close',
      'Cache-Control: no-store',
      'Referrer-Policy: no-referrer',
      'X-Content-Type-Options: nosniff',
      "script-src 'none'",
      "style-src 'sha256-",
    ]) {
      expect(blocks.first, contains(h));
    }
    expect(reply, isNot(contains(_id)));
    expect(reply, isNot(contains(_answer)));
  });
  test('Another loopback service has a cookie on the same host', () async {
    final html = await get(
      request().replaceFirst(
        'Host: ',
        'Cookie: unrelated=local-secret\r\nHost: ',
      ),
    );
    expect(received, [_answer]);
    expect(html, startsWith('HTTP/1.1 200 OK'));
    expect(html, isNot(contains('local-secret')));
  });
  test('Unsafe content reaches the callback', () async {
    final valid = request();
    expect(
      parseDesktopRequest(valid, port, InternetAddress('192.0.2.1')),
      isNull,
    );
    for (final bad in [
      valid.replaceFirst('GET', 'POST'),
      valid.replaceFirst('/kaname', 'http://127.0.0.1:$port/kaname'),
      valid.replaceFirst('/return', '/ret%75rn'),
      valid.replaceFirst('code=', 'status=ok&code='),
      valid.replaceFirst('code=', 'code=x&code='),
      valid.replaceFirst('127.0.0.1', 'localhost'),
      valid.replaceFirst('Host: ', 'Host: evil.test\r\nhOst: '),
      valid.replaceFirst('Host: ', ' Host: '),
      valid.replaceFirst('Host: ', 'Host : '),
      valid.replaceFirst('HTTP/1.1', 'HTTP/1.0'),
      valid.replaceFirst('Host: ', 'Authorization: Bearer x\r\nHost: '),
      valid.replaceFirst('Host: ', 'Transfer-Encoding: chunked\r\nHost: '),
      valid.replaceFirst('Host: ', 'Content-Length: 4\r\nHost: '),
      valid.replaceFirst('Host: ', 'X-X: 1\r\nx-x: 2\r\nHost: '),
      valid.replaceFirst('Host: ', 'X-X: 1\nHost: '),
      valid.replaceFirst('Host: ', 'X-X: ${'x' * 8192}\r\nHost: '),
      '${valid}body',
      valid + valid,
    ]) {
      try {
        final r = await get(bad);
        expect(r, isNot(contains('Aster')));
        expect(r, isNot(contains(_answer)));
      } on SocketException {
        /* A rejected connection can reset. */
      }
    }
    expect(received, isEmpty);
    final old = await get(valid.replaceFirst(_id, 'c' * 43));
    expect(old, contains('ended'));
    expect(received, isEmpty);
    expect(await get(valid), contains('Signed in as'));
    expect(received, [_answer]);
  });
  test('Eight unparsed connections bound the header readers', () async {
    final sockets = [for (var i = 0; i < 8; i++) await connect()];
    await clock.wait(header, 8);
    final closed = sockets.map((s) => s.drain<void>()).toList();
    final extra = await connect();
    try {
      expect(await extra.isEmpty, isTrue);
    } on SocketException {
      /* Closed at admission. */
    }
    clock.fire(header);
    await Future.wait(closed);
    expect(await get(request()), contains('Signed in as'));
    expect(received, [_answer]);
  });
  test(
    'The computer answers the browser: uncertainty, disconnect and duplicate',
    () async {
      final done = Completer<NativeReturnPage>();
      server.arm(_id, (answer) {
        received.add(answer.code);
        return done.future;
      }, signingIn: true);
      final pending = get(request());
      await clock.wait(settle, 1);
      expect(await get(request()), contains('ended'));
      expect(received, [_answer]);
      clock.fire(settle);
      expect(await pending, contains("couldn't confirm the sign-in"));
      done.complete(NativeReturnPage.ended);
      final settled = Completer<NativeReturnPage>();
      server.arm(_id, (_) => settled.future, signingIn: true);
      final s = await connect();
      s.write(request());
      await s.flush();
      await clock.wait(settle, 1);
      s.destroy();
      settled.complete(NativeReturnPage.ended);
    },
  );
  test('An overdue character approval reports an uncertain change, even after a new sign-in arms', () async {
    final done = Completer<NativeReturnPage>();
    server.arm(_id, (_) => done.future, signingIn: false);
    final pending = get(request());
    await clock.wait(settle, 1);
    server.arm('n' * 43, (_) async => NativeReturnPage.ended, signingIn: true);
    clock.fire(settle);
    final page = await pending;
    done.complete(NativeReturnPage.ended);
    expect(page, contains("couldn't confirm the change"));
    expect(page, isNot(contains("couldn't confirm the sign-in")));
  });
  test('A desktop process exits', () async {
    server.retire(_id);
    expect(await get(request()), contains('ended'));
    expect(received, isEmpty);
    await server.close();
    await expectLater(connect(), throwsA(isA<SocketException>()));
    final restart = DesktopReturn(
      now: () => _until.subtract(lifetime),
      schedule: clock.start,
    );
    addTearDown(restart.close);
    port = await restart.listen(_until);
    expect(await get(request()), contains('ended'));
    clock.fire(lifetime);
    await restart.closed;
    await expectLater(connect(), throwsA(isA<SocketException>()));
  });
}
