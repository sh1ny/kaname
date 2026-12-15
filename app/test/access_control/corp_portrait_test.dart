import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kaname_app/access_control/logic/connected_access.dart';
import 'package:kaname_app/access_control/ui/corp_portrait.dart';
import 'package:kaname_app/esi_sso/data/account_picture.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../support/test_sessions.dart';
import 'corp_support.dart';

ui.Image _image(int size) {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawColor(const Color(0xffcc8822), ui.BlendMode.src);
  final picture = recorder.endRecording();
  try {
    return picture.toImageSync(size, size);
  } finally {
    picture.dispose();
  }
}

Widget _surface(Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: Theme(
    data: EmberTheme.dark(),
    child: Center(child: child),
  ),
);

void main() {
  for (final failureCase in ['oversize', 'deadline', 'redirect', 'invalid']) {
    testWidgets(
      'portrait failure keeps the generic picture without retry: $failureCase',
      (t) async {
        final wait = Completer<http.Response>();
        var reads = 0;
        var decodes = 0;
        await http.runWithClient(
          () async {
            await t.pumpWidget(
              _surface(
                CorpPortrait(
                  '111',
                  decode: (_) async {
                    decodes++;
                    throw const FormatException('invalid fixture');
                  },
                ),
              ),
            );
            if (failureCase == 'deadline') {
              await t.pump(const Duration(seconds: 15));
            }
            wait.complete(
              http.Response.bytes(
                failureCase == 'oversize' ? List.filled(262145, 0) : [0],
                failureCase == 'redirect' ? 302 : 200,
              ),
            );
            await t.pumpAndSettle();
            expect(reads, 1);
            expect(decodes, failureCase == 'invalid' ? 1 : 0);
            expect(find.byType(RawImage), findsNothing);
            expect(t.getSize(find.byType(CorpPortrait)), const Size.square(32));
          },
          () => MockClient((_) async {
            reads++;
            return wait.future;
          }),
        );
      },
    );
  }
  testWidgets(
    'A late decoded portrait is disposed instead of replacing its successor',
    (t) async {
      final pending = Completer<ui.Image>();
      final first = _image(13), second = _image(19);
      var decodes = 0;
      Widget show(String id) => _surface(
        CorpPortrait(
          id,
          decode: (_) async => ++decodes == 1 ? pending.future : second,
        ),
      );
      await http.runWithClient(() async {
        await t.pumpWidget(show('111'));
        await t.pumpAndSettle();
        expect(decodes, 1);
        await t.pumpWidget(show('112'));
        await t.pumpAndSettle();
        expect(decodes, 2);
        pending.complete(first);
        await t.pumpAndSettle();
        expect(first.debugDisposed, isTrue);
        expect(t.widget<RawImage>(find.byType(RawImage)).image, same(second));
        await t.pumpWidget(const SizedBox.shrink());
        expect(second.debugDisposed, isTrue);
      }, () => MockClient((_) async => http.Response.bytes([1], 200)));
    },
  );
  for (final change in ['navigation', 'session', 'rights', 'removal']) {
    testWidgets(
      'Corp bypasses shared image caches and drops late decodes: $change',
      (t) async {
        final cache = PaintingBinding.instance.imageCache;
        const key = (AccountPicture.portrait, 111, null);
        final cached = _image(7);
        cache.putIfAbsent(
          key,
          () => OneFrameImageStreamCompleter(
            Future.value(ImageInfo(image: cached)),
          ),
        );
        addTearDown(() => cache.evict(key));
        await t.pump();
        expect(cache.statusForKey(key).keepAlive, isTrue);
        final r = CorpRig(t);
        final hold = Completer<http.Response>();
        r.picture = (request) => hold.future;
        await r.open(detail, () async {
          expect(
            r.pictures.single.url.toString(),
            'https://images.evetech.net/characters/111/portrait?size=128',
          );
          expect(r.pictures.single.headers, isEmpty);
          expect(r.pictures.single.followRedirects, isFalse);
          expect(find.byType(RawImage), findsNothing);
          switch (change) {
            case 'navigation':
              r.router.go(corp);
            case 'session':
              r.allowed = false;
              r.replace(await testSession(token: 'c' * 43));
            case 'rights':
              r.allowed = false;
              await r.container
                  .read(connectedAccessProvider.notifier)
                  .refresh();
            case 'removal':
              r.replies['groupPeople'] = (_) => peopleOf([]);
              await r.container
                  .read(connectedAccessProvider.notifier)
                  .refresh();
          }
          await t.pumpAndSettle();
          hold.complete(http.Response.bytes([1, 2], 200));
          await t.pumpAndSettle();
          expect(find.byType(RawImage), findsNothing);
          expect(cache.statusForKey(key).keepAlive, isTrue);
          expect(cached.debugDisposed, isFalse);
          r.allowed = true;
          r.replies.remove('groupPeople');
          r.picture = (_) async => failure();
          if (change == 'navigation') {
            r.router.go(detail);
          } else {
            await r.container.read(connectedAccessProvider.notifier).refresh();
          }
          await t.pumpAndSettle();
          expect(r.pictures, hasLength(2));
          expect(cache.statusForKey(key).keepAlive, isTrue);
        });
      },
    );
  }
}
