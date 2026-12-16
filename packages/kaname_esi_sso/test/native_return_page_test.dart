import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:html/dom.dart';
import 'package:html/parser.dart';
import 'package:kaname_esi_sso/kaname_esi_sso.dart';
import 'package:test/test.dart';

final _id = 'a' * 43;
final _answer = 'b' * 22;
const _hostile =
    'Vey <img src="https://assets.test/" onerror="x()"> & </style><script>alert(1)</script>';

Document _parse(NativeReturnPage page) {
  final html = page.html;
  expect(utf8.encode(html).length, lessThanOrEqualTo(128 * 1024));
  final document = parse(html);
  expect(document.querySelector('title')!.text, 'Kaname sign-in');
  expect(
    document.querySelector('meta[charset]')!.attributes['charset'],
    'utf-8',
  );
  expect(
    document.querySelector('meta[name=viewport]')!.attributes['content'],
    contains('width=device-width'),
  );
  final css = document.querySelectorAll('style').single.text;
  final hash = base64Encode(sha256.convert(utf8.encode(css)).bytes);
  expect(
    page.policy,
    "default-src 'none'; script-src 'none'; base-uri 'none'; frame-ancestors 'none'; form-action 'none'; style-src 'sha256-$hash'; font-src data:",
  );
  expect(css, contains('prefers-color-scheme: dark'));
  for (final color in ['#0c0c0e', '#f7f6f3', '#1d1b18', '#e8e6e1']) {
    expect(css, contains(color));
  }
  expect(css, contains('SIL OPEN FONT LICENSE'));
  expect(css, contains('Geist Project Authors'));
  expect(css, isNot(contains('@import')));
  final url = RegExp(r'url\(([^)]+)\)').allMatches(css).single.group(1)!;
  expect(url, startsWith('data:font/woff2;base64,'));
  expect(utf8.decode(base64Decode(url.split(',').last).sublist(0, 4)), 'wOF2');
  for (final e in document.querySelectorAll('*')) {
    expect(
      e.localName,
      isIn([
        'html',
        'head',
        'title',
        'meta',
        'style',
        'body',
        'main',
        'p',
        'a',
        'code',
      ]),
    );
    for (final attr in e.attributes.keys) {
      expect(
        attr,
        isIn([
          'lang',
          'charset',
          'name',
          'content',
          'http-equiv',
          'class',
          'href',
        ]),
      );
    }
  }
  return document;
}

void main() {
  test('The computer answers the browser', () {
    for (final result in NativeDesktopResult.values) {
      final page = _parse(
        NativeReturnPage.desktop(result, name: result.named ? _hostile : null),
      );
      expect(page.querySelectorAll('a,code,meta[http-equiv]'), isEmpty);
      if (result.named) expect(page.body!.text, contains(_hostile));
      if (result == NativeDesktopResult.guest) {
        expect(page.body!.text, contains('as a guest.'));
      }
      if (result == NativeDesktopResult.noAccess) {
        expect(page.body!.text, contains('no access yet.'));
      }
      if (result == NativeDesktopResult.uncertain) {
        expect(page.body!.text, contains("couldn't confirm"));
      }
      expect(page.body!.text, contains('Kaname'));
    }
  });
  test('The phone browser stays open', () {
    for (final failure in <NativeRefusal?>[null, ...NativeRefusal.values]) {
      final page = _parse(
        NativeReturnPage.phone(
          attemptId: _id,
          code: _answer,
          name: failure == null ? _hostile : null,
          refusal: failure,
        ),
      );
      final link = page.querySelectorAll('a').single;
      final target =
          'io.github.sh1ny.kaname://signin/return?attempt=$_id&code=$_answer';
      expect(link.text, 'Open Kaname');
      expect(link.attributes['href'], target);
      final refresh = page.querySelectorAll('meta[http-equiv]');
      if (failure == null) {
        expect(refresh.single.attributes['content'], '0;url=$target');
        expect(page.body!.text, contains('Approved as $_hostile.'));
      } else {
        expect(refresh, isEmpty);
        expect(page.body!.text, isNot(contains(_hostile)));
      }
      expect(page.body!.text, isNot(contains('Signed in')));
      expect(page.body!.text, isNot(contains(_answer)));
      expect(page.querySelector('style')!.text, contains('min-height:44px'));
    }
  });
  test('A requested code is shown once', () {
    final page = _parse(NativeReturnPage.typed(name: _hostile, code: _answer));
    expect(page.querySelectorAll('code').single.text, _answer);
    expect(page.querySelectorAll('a,meta[http-equiv]'), isEmpty);
    expect(page.body!.text, contains('Do not share it.'));
    expect(page.querySelector('style')!.text, contains('user-select:all'));
    for (final refusal in NativeRefusal.values) {
      final denied = _parse(NativeReturnPage.typed(refusal: refusal));
      expect(denied.querySelectorAll('code,a,meta[http-equiv]'), isEmpty);
      expect(denied.body!.text, contains('press Cancel'));
    }
  });
  test('Unsafe content reaches the callback', () {
    for (final page in [
      NativeReturnPage.ended,
      NativeReturnPage.typed(name: 'x' * 201, code: _answer),
      NativeReturnPage.typed(name: 'A', code: '" onload="x'),
      NativeReturnPage.phone(
        attemptId: '$_id&extra=1',
        code: _answer,
        name: 'A',
      ),
      NativeReturnPage.phone(attemptId: _id, code: '$_answer#', name: 'A'),
      NativeReturnPage.desktop(NativeDesktopResult.signedIn),
      NativeReturnPage.desktop(NativeDesktopResult.cancelled, name: _hostile),
    ]) {
      final d = _parse(page);
      expect(d.querySelectorAll('code,a,meta[http-equiv]'), isEmpty);
      expect(d.body!.text, contains('already finished or ended'));
      expect(page.html, isNot(contains(_answer)));
    }
  });
}
