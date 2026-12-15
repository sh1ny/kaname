import 'dart:async';

import 'package:kaname_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../support/observed_database_session.dart';
import '../support/scratch_database.dart';
import 'access_test_install.dart';

void main() {
  late AccessTestInstall install;
  late AccessPilot admin;
  setUpAll(() async {
    install = AccessTestInstall(await ScratchDatabase.create());
    await install.start();
  });
  setUp(() async {
    await install.reset();
    admin = await install.signIn(11);
  });
  tearDownAll(() async {
    await install.stop();
    await install.database.drop();
  });

  test('two first reads share one usable session context across concurrent commits', () async {
    await install.db(
      (s) => s.db.unsafeExecute('''
      INSERT INTO access_group (label)
      SELECT 'Test ' || lpad(i::text,2,'0') FROM generate_series(1,50) i
    '''),
    );
    final both = Completer<void>();
    var started = 0;
    Future<String> first() => install.asPilot(admin, (s) async {
      final probe = ObservedDatabaseSession(
        s,
        afterBegin: (_) async {
          if (++started == 2) both.complete();
          await both.future;
        },
      );
      try {
        final page = await install.endpoint.groups(probe, null);
        expect(page.status, AccessStatus.ok);
        return page.next!;
      } finally {
        await probe.close();
      }
    });
    final cursors = await Future.wait([first(), first()]);
    expect(cursors.first, isNot(cursors.last));
    final other = await install.signIn(11);
    await install.start();
    Future<AccessGroupPage> read(AccessPilot viewer, String cursor) =>
        install.asPilot(viewer, (s) => install.endpoint.groups(s, cursor));
    for (final cursor in cursors) {
      expect(cursor.length, lessThan(1024));
      expect((await read(admin, cursor)).groups.single.label, 'Test 50');
      expect((await read(other, cursor)).status, AccessStatus.invalid);
      final flipped =
          '${cursor.startsWith('A') ? 'B' : 'A'}${cursor.substring(1)}';
      expect((await read(admin, flipped)).status, AccessStatus.invalid);
    }
    expect((await read(admin, 'x' * 1025)).status, AccessStatus.invalid);
    await install.db((s) async {
      await s.db.unsafeExecute('DELETE FROM esi_session');
      expect(await GroupSessionRow.db.count(s), 0);
    });
    expect((await read(admin, cursors.first)).status, AccessStatus.denied);
  }, timeout: const Timeout(Duration(minutes: 3)));
}
