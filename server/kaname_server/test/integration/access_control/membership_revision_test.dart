import 'package:kaname_server/src/esi/esi_call_log_store.dart';
import 'package:kaname_server/src/esi/member_accounts.dart';
import 'package:kaname_server/src/esi/sso_sessions.dart';
import 'package:kaname_server/src/generated/protocol.dart';
import 'package:kaname_server/src/privacy/privacy_scope.dart'
    show Delivery, Issuance, LiveViewer, commit;
import 'package:serverpod/serverpod.dart';
import 'package:test/test.dart';

import '../support/account_change.dart';
import '../support/opener.dart';
import '../support/scratch_database.dart';
import 'access_test_install.dart';

void main() {
  late AccessTestInstall install;
  late AccessPilot admin, manager, owner;
  setUpAll(() async {
    install = AccessTestInstall(await ScratchDatabase.create());
    await install.start();
  });
  tearDownAll(() async {
    await install.stop();
    await install.database.drop();
  });
  setUp(() async {
    await install.reset();
    admin = await install.signIn(11);
    manager = await install.signIn(12);
    owner = await install.signIn(13);
    await install.db(
      (s) => s.db.unsafeExecute('''
      INSERT INTO access_group (id,label) VALUES (10,'Ten');
      INSERT INTO access_group_manager ("groupId","accountId") VALUES (10,${manager.account});
    '''),
    );
  });

  Future<int?> accountOf(int character) => install.db(
    (s) async =>
        (await s.db.unsafeQuery(
              'SELECT "accountId" FROM esi_identity WHERE "characterId"=@c',
              parameters: QueryParameters.named({'c': character}),
            )).single.single
            as int?,
  );

  // Links through the real writer and keeps the private result, which holds
  // the Undo proof.
  Future<String> linkWithUndo(AccessPilot actor, int character) async {
    final verified = await install.claims(character);
    return install.db((s) async {
      final viewer = (await install.sso.viewerForRefresh(s, actor.bearer))!;
      final result = await linkIssuedOf(
        s,
        linkAs(
          MemberAccounts(install.sso, EsiCallLogStore()),
          s,
          (
            account: viewer.accountId,
            session: viewer.sessionId,
            character: viewer.identity.characterId,
            live: LiveViewer.forTest(viewer.accountId, viewer.sessionId),
          ),
          verified,
          verified.expiresAt,
          () => install.now,
          install.sso.registerBrowserAttempt(),
          issueUndo: true,
        ),
      );
      return result.proof!;
    });
  }

  test('the Undo proof reaches only the request that linked', () async {
    final verified = await install.claims(14);
    final change = await install.db((s) async {
      final viewer = (await install.sso.viewerForRefresh(s, owner.bearer))!;
      final change = await linkAs(
        MemberAccounts(install.sso, EsiCallLogStore()),
        s,
        (
          account: viewer.accountId,
          session: viewer.sessionId,
          character: viewer.identity.characterId,
          live: LiveViewer.forTest(viewer.accountId, viewer.sessionId),
        ),
        verified,
        verified.expiresAt,
        () => install.now,
        install.sso.registerBrowserAttempt(),
        issueUndo: true,
      );
      final outcome = (change as ChangeSettled<MemberLinkResult>).outcome;
      final reply = Delivery.issued(s, outcome)!;
      expect(reply.keys, [
        'status',
        'characterId',
        'characterName',
        'undoProof',
        'expiresAt',
      ]);
      expect(reply['status'], 'added');
      expect(reply['characterId'], '14');
      // The result itself carries no proof, only that one was issued.
      expect(Delivery.outcome(outcome), isA<Linked>());
      expect((Delivery.outcome(outcome) as Linked).undoIssued, isTrue);
      return outcome;
    });
    await install.db((other) async {
      expect(() => Delivery.issued(other, change), throwsArgumentError);
      // Held for the tab that proves it, it opens for nobody until collected.
      final held = Issuance.held(change)!;
      expect(() => Delivery.issue(other, held), throwsArgumentError);
      final taken = await Issuance.run(
        other,
        'test: collect',
        (open) async => commit(open(held)),
      );
      expect(Delivery.issue(other, taken!)['undoProof'], isA<String>());
    });
  });

  test('a new membership starts at zero', () async {
    expect(await install.link(owner, 14), isTrue);
    expect(await install.membership(14), 0);
  });

  test('unlink advances the membership revision once', () async {
    expect(await install.link(owner, 14), isTrue);
    final before = await install.membership(14);
    expect(await install.unlink(owner, 14), MemberAccountStatus.unlinked);
    expect(await accountOf(14), isNull);
    expect(await install.membership(14), before + 1);
  });

  test('Undo advances the membership revision once', () async {
    final linked = await linkWithUndo(owner, 14);
    final before = await install.membership(14);
    final undone = await install.db((s) async {
      final viewer = (await install.sso.viewerForRefresh(s, owner.bearer))!;
      return undoOf(
        MemberAccounts(install.sso, EsiCallLogStore()).undo(
          s,
          SessionById(LiveViewer.forTest(viewer.accountId, viewer.sessionId)),
          14,
          linked,
        ),
      );
    });
    expect(undone, UndoResult.undone);
    expect(await accountOf(14), isNull);
    expect(await install.membership(14), before + 1);
  });

  test(
    'absorbing a standalone account advances the membership revision',
    () async {
      final alone = await install.signIn(14);
      final before = await install.membership(14);
      expect(await accountOf(14), int.parse(alone.account));
      expect(await install.link(owner, 14), isTrue);
      expect(await accountOf(14), int.parse(owner.account));
      expect(await install.membership(14), before + 1);
    },
  );

  test(
    'relinking a detached character advances the membership revision',
    () async {
      expect(await install.link(owner, 14), isTrue);
      expect(await install.unlink(owner, 14), MemberAccountStatus.unlinked);
      final before = await install.membership(14);
      expect(await install.link(owner, 14), isTrue);
      expect(await accountOf(14), int.parse(owner.account));
      expect(await install.membership(14), before + 1);
    },
  );

  test(
    'a transfer found while linking advances the membership revision',
    () async {
      await install.signIn(14);
      final before = await install.membership(14);
      expect(await install.link(owner, 14, owner: 'new-owner'), isFalse);
      expect(await accountOf(14), isNull);
      expect(await install.membership(14), before + 1);
    },
  );

  test('sign-in of a transferred character advances it for the detach and the new account', () async {
    await install.signIn(14);
    final before = await install.membership(14);
    await install.signIn(14, owner: 'new-owner');
    expect(await accountOf(14), isNotNull);
    expect(await install.membership(14), before + 2);
  });

  test(
    'changes that leave the account alone keep the membership revision',
    () async {
      expect(await install.link(owner, 14), isTrue);
      final before = await install.membership(14);
      await install.db(
        (s) => inOpener(s, (open) => SsoSessions.advanceAuthority(open, 14)),
      );
      await install.db(
        (s) => s.db.unsafeExecute(
          'UPDATE esi_identity SET "characterName"=\'Renamed\' WHERE "characterId"=14',
        ),
      );
      final status = await install.db(
        (s) async => statusOf(
          MemberAccounts(install.sso, EsiCallLogStore()).makeMain(
            s,
            byId((
              account: int.parse(owner.account),
              session: int.parse(owner.auth.authId),
              character: 13,
              live: LiveViewer.forTest(
                int.parse(owner.account),
                int.parse(owner.auth.authId),
              ),
            )),
            14,
          ),
        ),
      );
      expect(status, MemberAccountStatus.mainChanged);
      expect(await install.membership(14), before);
    },
  );

  test('an old selection whose revision equals the membership revision cannot authorize Add', () async {
    expect(await install.link(owner, 14), isTrue);
    expect(await install.unlink(owner, 14), MemberAccountStatus.unlinked);
    expect(await install.link(owner, 14), isTrue);
    // Make the two revisions equal, so the old format's field also matches
    // what the new format would compare.
    await install.db(
      (s) => s.db.unsafeExecute(
        'UPDATE esi_identity SET "membershipRevision"="authorityRevision" WHERE "characterId"=14',
      ),
    );
    final collision = await install.legacySelection(
      manager,
      14,
      admin: false,
      revision: await install.membership(14),
    );
    final added = await install.assignment(manager, collision, admin: false);
    expect(added['issue'], 'moved');
    expect(added['person'], isNull);
    final people = await install.asPilot(
      admin,
      (s) => install.endpoint.groupPeople(s, '10', GroupRole.member, null),
    );
    expect(people.people, isEmpty);
    // The current format still works.
    final fresh = await install.selection(manager, 14, admin: false);
    expect(
      (await install.assignment(manager, fresh, admin: false))['inserted'],
      true,
    );
  });
}
