import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kaname_app/esi_sso/data/call_log_client.dart';
import 'package:kaname_app/esi_sso/logic/call_log.dart';
import 'package:kaname_app/server/data/server_address.dart';
import 'package:kaname_app/server/logic/server_status.dart';
import 'package:kaname_client/kaname_client.dart';

final _fixture = NotifierProvider<_Access, CallLogAccess?>(_Access.new);

final class _Access extends Notifier<CallLogAccess?> {
  @override
  CallLogAccess? build() => null;
  void use(CallLogAccess? source) => state = source;
}

final class _Reader implements CallLogAccess {
  final reply = Completer<EsiCallLogPage>();

  @override
  Future<EsiCallLogPage> own(EsiCallLogCursor? after) => reply.future;

  @override
  Future<EsiRouteCountPage> totals() async =>
      fail('private history must not read aggregates');
}

void main() {
  test('A reply arrives after sign-out or server change', () async {
    final old = _Reader();
    final current = _Reader();
    final container = ProviderContainer.test(
      overrides: [
        serverTargetProvider.overrideWithBuild((_, _) => const NoServer()),
        callLogAccessProvider.overrideWith((ref) => ref.watch(_fixture)),
      ],
    );
    final access = container.read(_fixture.notifier);
    access.use(old);
    final listener = container.listen(callLogProvider, (_, _) {});
    addTearDown(listener.close);
    final pending = container.read(callLogProvider.notifier).own();
    access.use(null);
    expect(container.read(callLogProvider), isA<CallLogHidden>());
    access.use(current);
    container.read(callLogProvider);
    old.reply.complete(EsiCallLogPage(status: 'ok', rows: []));
    await pending;
    expect(container.read(callLogProvider), isA<CallLogIdle>());
    final newLoad = container.read(callLogProvider.notifier).own();
    current.reply.complete(EsiCallLogPage(status: 'ok', rows: []));
    await newLoad;
    expect(container.read(callLogProvider), isA<CallLogOwn>());
  });
}
