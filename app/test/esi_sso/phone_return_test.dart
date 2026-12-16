import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kaname_app/esi_sso/data/phone_return.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = binding.defaultBinaryMessenger;
  const channel = MethodChannel('io.github.sh1ny.kaname/return');
  const prefix = 'io.github.sh1ny.kaname://signin/return?';
  final id = 'a' * 43;
  final code = 'b' * 22;
  final link = '${prefix}attempt=$id&code=$code';
  final navigation = <MethodCall>[];
  late PhoneReturnInbox inbox;
  late List<String> delivered;
  setUp(() {
    navigation.clear();
    delivered = [];
    messenger.setMockMethodCallHandler(SystemChannels.navigation, (call) async {
      navigation.add(call);
      return null;
    });
    messenger.setMockMethodCallHandler(SystemChannels.restoration, (
      call,
    ) async {
      navigation.add(call);
      return null;
    });
    inbox = PhoneReturnInbox((answer) {
      delivered.add('${answer.id}:${answer.code}');
      expect(answer.toString(), isNot(contains(code)));
    });
  });
  tearDown(() {
    inbox.close();
    messenger.setMockMethodCallHandler(channel, null);
    messenger.setMockMethodCallHandler(SystemChannels.navigation, null);
    messenger.setMockMethodCallHandler(SystemChannels.restoration, null);
    expect(navigation, isEmpty);
  });
  Future<void> warm() => messenger.handlePlatformMessage(
    channel.name,
    channel.codec.encodeMethodCall(const MethodCall('available')),
    null,
  );
  test('Only literal app links reach the owner', () async {
    for (final variant in [
      link.replaceFirst('kaname', 'other'),
      link.replaceFirst('signin', 'signIn'),
      link.replaceFirst('signin', 'who@signin'),
      link.replaceFirst('signin', 'signin:80'),
      link.replaceFirst('return?', 'return/?'),
      link.replaceFirst('return?', 'ret%75rn?'),
      link.replaceFirst('attempt=', '%61ttempt='),
      link.replaceFirst('attempt=', 'status=ok&attempt='),
      '$link#',
      '$link&code=$code',
      '$link\n',
      '$link${'x' * 256}',
      link.replaceFirst('a' * 43, 'a' * 42),
      link.replaceFirst(code, 'é' * 22),
      '${prefix}code=$code&attempt=$id',
    ]) {
      expect(parsePhoneReturn(variant), isNull, reason: variant);
    }
    final answer = parsePhoneReturn(link)!;
    expect(answer.id, id);
    expect(answer.code, code);
  });
  test('Initial launch and concurrent warm notification drain once without losing the next answer', () async {
    final entered = Completer<void>();
    final cold = Completer<List<String>>();
    var calls = 0;
    messenger.setMockMethodCallHandler(channel, (request) async {
      expect(request.arguments, isNull);
      expect(request.method, 'drain');
      if (calls++ == 0) {
        entered.complete();
        return cold.future;
      }
      return [link.replaceFirst(id, 'c' * 43)];
    });
    final ready = inbox.start();
    await entered.future;
    await warm();
    await warm();
    expect(delivered, isEmpty);
    cold.complete([link, link]);
    await ready;
    expect(calls, 2);
    expect(delivered, ['$id:$code', '${'c' * 43}:$code']);
  });
  test(
    'A warm batch is bounded and ignores duplicate and oversized launches',
    () async {
      var batch = <Object?>[];
      messenger.setMockMethodCallHandler(channel, (_) async => batch);
      await inbox.start();
      batch = [
        'x' * 257,
        42,
        link,
        link,
        for (final c in ['c', 'd', 'e', 'f']) link.replaceFirst(id, c * 43),
      ];
      await warm();
      expect(delivered, [
        for (final c in ['a', 'c', 'd', 'e']) '${c * 43}:$code',
      ]);
      inbox.close();
      await warm();
      expect(delivered.length, 4);
    },
  );
}
