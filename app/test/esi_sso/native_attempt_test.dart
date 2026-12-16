import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'support/native_browser.dart';

void main() {
  testWidgets('Repeated cancellations free capacity', (t) async {
    final b = Browser();
    await b.pump(t);
    for (var i = 1; i <= 3; i++) {
      await b.start();
      await b.press(cancel);
      expect(b.events.last, 'native-cancel');
      expect(b.starts, i);
      final body = jsonDecode(b.requests.last.body) as Map<String, Object?>;
      expect(body.keys, unorderedEquals(['attemptId', 'proof']));
      expect(body['attemptId'], b.id);
    }
    await b.start();
    await b.press(help);
    await b.press('Open EVE Online');
    expect(b.events.where((e) => e == 'native-cancel'), hasLength(4));
    expect(b.starts, 5);
    expect(jsonDecode(b.requests.last.body), containsPair('delivery', 'code'));
    await b.press(cancel);
  });
  testWidgets(
    'An unanswered release holds the next reservation only through the call limit',
    (t) async {
      final b = Browser()..release = Completer();
      await b.pump(t);
      await b.start();
      await b.press(cancel);
      await b.start();
      expect(b.starts, 1);
      await t.pump(const Duration(seconds: 10));
      await t.pumpAndSettle();
      expect(b.starts, 2);
      b.release!.complete();
      await t.pumpAndSettle();
      expect(b.armed, b.id);
      await b.press(cancel);
    },
  );
}
