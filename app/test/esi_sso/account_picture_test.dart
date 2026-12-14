import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kaname_app/esi_sso/data/account_picture.dart';
import 'package:kaname_app/esi_sso/ui/account_picture.dart';

void main() {
  test('Optional pictures do not supply app assets', () async {
    final requests = <Uri>[];
    final client = MockClient((request) async {
      requests.add(request.url);
      expect(request.method, 'GET');
      expect(request.followRedirects, isFalse);
      expect(request.headers, isEmpty);
      return http.Response(
        '',
        302,
        headers: {'location': 'https://other.invalid'},
      );
    });
    for (final picture in AccountPicture.values) {
      await expectLater(
        picture.read(123, client),
        throwsA(isA<http.ClientException>()),
      );
    }
    expect(requests.map((request) => request.toString()), [
      'https://images.evetech.net/characters/123/portrait?size=128',
      'https://images.evetech.net/corporations/123/logo?size=64',
      'https://images.evetech.net/alliances/123/logo?size=64',
    ]);
  });

  testWidgets('Partial public data or picture failure', (tester) async {
    final pending = Completer<http.Response>();
    final client = MockClient((_) => pending.future);
    Widget surface(int? id, String label) => Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: AccountImage(
          picture: AccountPicture.corporation,
          id: id,
          size: 32,
          client: client,
          fallback: Text(label),
        ),
      ),
    );
    await tester.pumpWidget(surface(77, 'ABC'));
    expect(find.text('ABC'), findsOneWidget);
    expect(tester.getSize(find.byType(AccountImage)), const Size.square(32));
    pending.complete(http.Response('', 404));
    await tester.pumpAndSettle();
    expect(find.text('ABC'), findsOneWidget);
    expect(tester.getSize(find.byType(AccountImage)), const Size.square(32));
    await tester.pumpWidget(surface(null, ''));
    expect(find.byType(Image), findsNothing);
    expect(tester.getSize(find.byType(AccountImage)), const Size.square(32));
  });

  for (final offline in [true, false]) {
    testWidgets(
      'reopening retries a failed image without a rebuild loop: offline=$offline',
      (tester) async {
        var calls = 0;
        final first = Completer<http.StreamedResponse>();
        final onRetry = Completer<http.StreamedResponse>();
        final client = MockClient.streaming(
          (_, _) => ++calls == 1 ? first.future : onRetry.future,
        );
        http.StreamedResponse unavailable() {
          final body = StreamController<List<int>>(onCancel: () async {});
          addTearDown(body.close);
          return http.StreamedResponse(body.stream, 503);
        }

        Widget card() => Directionality(
          textDirection: TextDirection.ltr,
          child: AccountImage(
            picture: AccountPicture.portrait,
            id: 92,
            size: 42,
            client: client,
            fallback: const Text('AL'),
          ),
        );
        await tester.pumpWidget(card());
        if (offline) {
          first.completeError(http.ClientException('offline'));
        } else {
          first.complete(unavailable());
        }
        await tester.pumpAndSettle();
        expect(find.text('AL'), findsOneWidget);
        await tester.pumpWidget(card());
        expect(calls, 1);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(card());
        await tester.pumpAndSettle();
        expect(calls, 2);
        onRetry.complete(unavailable());
        await tester.pumpAndSettle();
      },
    );
  }
  testWidgets('a late image never replaces a different subject', (
    tester,
  ) async {
    final pending = Completer<http.Response>();
    final client = MockClient((_) => pending.future);
    Widget card(int? id, String initials) => Directionality(
      textDirection: TextDirection.ltr,
      child: AccountImage(
        picture: AccountPicture.portrait,
        id: id,
        size: 42,
        client: client,
        fallback: Text(initials),
      ),
    );
    await tester.pumpWidget(card(78, 'AL'));
    expect(find.text('AL'), findsOneWidget);
    await tester.pumpWidget(card(null, 'BT'));
    pending.complete(http.Response('', 503));
    await tester.pumpAndSettle();
    expect(find.text('BT'), findsOneWidget);
    expect(find.text('AL'), findsNothing);
    expect(find.byType(Image), findsNothing);
  });
}
