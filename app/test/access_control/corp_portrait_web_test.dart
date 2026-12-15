@TestOn('browser')
library;

import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kaname_app/access_control/data/corp_portrait_web.dart';
import 'package:web/web.dart' as web;

@JS('Promise.reject')
external JSPromise<web.Response> _reject(web.DOMException error);

void main() {
  for (final reading in [false, true]) {
    test(
      'a rejected browser ${reading ? 'read' : 'fetch'} is a recoverable picture error',
      () async {
        final original = web.window.getProperty<JSFunction>('fetch'.toJS);
        JSPromise<web.Response> answer(JSAny input) {
          final abort = web.DOMException('Aborted', 'AbortError');
          if (!reading) return _reject(abort);
          void start(web.ReadableStreamDefaultController controller) =>
              controller.error(abort);
          final body = web.ReadableStream(
            JSObject()..setProperty('start'.toJS, start.toJS),
          );
          return Future.value(web.Response(body)).toJS;
        }

        web.window.setProperty('fetch'.toJS, answer.toJS);
        addTearDown(() => web.window.setProperty('fetch'.toJS, original));
        await expectLater(
          PortraitRequest().read(111),
          throwsA(isA<http.ClientException>()),
        );
      },
    );
  }
  test('Corp requests public portraits with no-store', () async {
    final requests = <web.Request>[];
    final original = web.window.getProperty<JSFunction>('fetch'.toJS);
    JSPromise<web.Response> answer(JSAny input, [web.RequestInit? init]) {
      final request = web.Request(input, init ?? web.RequestInit());
      requests.add(request);
      return Future.value(
        web.Response(Uint8List(requests.length == 1 ? 4 : 262145).toJS),
      ).toJS;
    }

    web.window.setProperty('fetch'.toJS, answer.toJS);
    addTearDown(() => web.window.setProperty('fetch'.toJS, original));
    expect(await PortraitRequest().read(111), hasLength(4));
    final req = requests.single;
    expect(
      req.url,
      'https://images.evetech.net/characters/111/portrait?size=128',
    );
    expect(req.cache, 'no-store');
    expect(req.credentials, 'omit');
    expect(req.redirect, 'error');
    expect(req.referrerPolicy, 'no-referrer');
    expect(req.headers.has('authorization'), isFalse);
    expect(req.headers.has('x-kaname-session'), isFalse);
    await expectLater(
      PortraitRequest().read(111),
      throwsA(isA<http.ClientException>()),
    );
    expect(requests, hasLength(2));
    expect(requests.last.signal.aborted, isTrue);
  });
}
