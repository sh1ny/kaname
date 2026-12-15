import 'package:test/test.dart';

import '../support/scratch_database.dart';
import 'access_test_install.dart';

void main() {
  late AccessTestInstall install;

  setUpAll(() async {
    install = AccessTestInstall(await ScratchDatabase.create());
    await install.start();
  });
  tearDownAll(() async {
    await install.stop();
    await install.database.drop();
  });

  test(
    'legacy rows and departed characters keep grants without inventing a name',
    () async {
      final first = await install.signIn(11);
      Future<List<Object?>> assigned() => install.db((s) async {
        final row = (await s.db.unsafeQuery('''
        SELECT m."accountId", i."characterId" FROM access_group_member m
        LEFT JOIN esi_identity i ON i.id=m."addedIdentityId"
          AND i."accountId"=m."accountId"
      ''')).single;
        return [row.first.toString(), row.last];
      });
      expect(await assigned(), [first.account, 11]);
      final newOwner = await install.signIn(11, owner: 'transferred');
      expect(newOwner.account, isNot(first.account));
      expect(await assigned(), [first.account, null]);
      expect((await install.summary(newOwner)).managesGroups, isFalse);
    },
  );
}
