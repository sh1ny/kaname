// Target checks come before any character lock (privacy-scope design D8,
// "Target checks before locks"). A foreign or a missing target is refused with
// the same result while another transaction holds that character's lock, so
// the refusal neither waits for the lock nor tells the two cases apart.
import 'dart:async';
import 'dart:convert';

import 'package:kaname_esi_sso/kaname_esi_sso.dart';
import 'package:kaname_server/src/esi/esi_call_log_store.dart';
import 'package:kaname_server/src/esi/member_accounts.dart';
import 'package:kaname_server/src/esi/sso_sessions.dart';
import 'package:kaname_server/src/generated/protocol.dart';
import 'package:kaname_server/src/privacy/privacy_scope.dart';
import 'package:serverpod/serverpod.dart' show Session;
import 'package:test/test.dart';

import '../support/account_change.dart';
import '../support/account_link.dart';
import '../support/character_fixture.dart';
import '../support/ordered_account.dart';
import '../support/test_access.dart';

/// A character on another account.
const _foreign = 500;

/// A character number no identity holds.
const _missing = 777;

/// Only a hang guard: nothing here is timed.
const _hangGuard = Timeout(Duration(minutes: 3));

void main() {
  late CharacterFixture f;

  setUp(() async {
    f = CharacterFixture();
    await f.start(policy: ScopePolicy.personalSkills);
    f.skills = false;
    await f.use(
      (s) => addTestSigner(
        s,
        character: _foreign,
        digest: ssoDigest('foreign-bearer'),
        admin: false,
      ),
    );
  });

  /// Holds the advisory locks of [characters] in another transaction while
  /// [act] runs, so a path that locks a target before checking it waits.
  Future<T> holding<T>(List<int> characters, Future<T> Function() act) async {
    final held = Completer<void>();
    final release = Completer<void>();
    final holder = f.use(
      (s) => s.db.transaction((tx) async {
        for (final character in characters) {
          await SsoSessions.lockCharacter(Opener.forTest(s, tx), character);
        }
        held.complete();
        await release.future;
      }),
    );
    await Future.any([held.future, holder]);
    try {
      return await act();
    } finally {
      release.complete();
      await holder;
    }
  }

  Map<String, Object?> unlinkBody(int character) => {
    'characterId': '$character',
    'revision': '0',
    'assignmentGeneration': '0',
    'phase': 'unassigned',
    'removePermissions': false,
  };

  Map<String, Object?> removalSnapshot(int character) => {
    'characterId': '$character',
    'revision': '0',
    'generation': '0',
    'phase': 'unassigned',
    'rank': 'none',
    'remainingRank': 'none',
  };

  /// Every request form for main selection and unlink, as a status.
  final forms = <String, Future<String> Function(int character)>{
    'main selection': (c) => f.mutate('makeMain', {'characterId': '$c'}),
    'main selection with the shown page': (c) => f.promote(c, '409'),
    'unlink': (c) => f.mutate('unlinkCharacter', unlinkBody(c)),
    'unlink with the shown consequence': (c) =>
        f.detachChecked(removalSnapshot(c)),
  };

  for (final MapEntry(key: name, value: change) in forms.entries) {
    test('$name refuses a foreign and a missing target alike, without the '
        'target lock', () async {
      final replies = await holding([_foreign, _missing], () async {
        return [await change(_foreign), await change(_missing)];
      });
      expect(replies, ['refused', 'refused']);
      expect((await f.ordered()).ids, ['409', '410']);
    }, timeout: _hangGuard);
  }

  test('Undo refuses a foreign and a missing target alike, without the '
      'target lock', () async {
    final replies = await holding([_foreign, _missing], () async {
      final bodies = <String>[];
      for (final character in [_foreign, _missing]) {
        final reply = await f.post('undo-link', {
          'characterId': '$character',
          'proof': newOAuthProof(),
        });
        expect(reply.statusCode, 200, reason: reply.body);
        bodies.add(reply.body);
      }
      return bodies;
    });
    expect(jsonDecode(replies.first), {'status': 'refused'});
    expect(replies.last, replies.first);
  }, timeout: _hangGuard);

  test('permission removal refuses a foreign and a missing target alike, '
      'without the target lock', () async {
    final replies = await holding([_foreign, _missing], () async {
      return [await f.remove(id: _foreign), await f.remove(id: _missing)];
    });
    expect(replies.map((r) => r.statusCode), [403, 403]);
    expect(replies.last.body, replies.first.body);
  }, timeout: _hangGuard);

  group('an expired actor', () {
    final farFuture = DateTime.utc(2101);

    Future<int> sessionRows() => f.use(
      (s) async =>
          (await s.db.unsafeQuery('SELECT count(*) FROM esi_session'))
                  .single
                  .single!
              as int,
    );

    Future<MemberActor> actor() => f.use((s) async {
      final viewer = (await f.sessions.viewer(s, f.main))!;
      return (
        account: viewer.accountId,
        session: viewer.sessionId,
        character: viewer.identity.characterId,
        live: LiveViewer.forTest(viewer.accountId, viewer.sessionId),
      );
    });

    Future<List<Object?>> state() => f.use(
      (s) async => (await s.db.unsafeQuery('''
        SELECT (SELECT string_agg("characterId"::text || ':' || coalesce("accountId"::text, '-'), ',' ORDER BY "characterId") FROM esi_identity),
               (SELECT string_agg("mainIdentityId"::text, ',' ORDER BY id) FROM member_account)
        ''')).single.toList(),
    );

    for (final target in [_foreign, _missing]) {
      test(
        'permission removal answers 401 for ${target == _foreign ? 'a foreign' : 'a missing'} '
        'target and takes no target lock',
        () async {
          final before = await state();
          final live = await sessionRows();
          final original = f.now;
          var calls = 0;
          // The request's own admission sees a live session; the removal's
          // lookup sees it expired.
          f.beforeSession = () async {
            if (++calls == 2) f.now = farFuture;
          };
          await holding([target], () async {
            expect((await f.remove(id: target)).statusCode, 401);
            expect(await sessionRows(), live - 1);
            f.beforeSession = null;
            f.now = original;
            expect((await f.remove(id: target)).statusCode, 401);
          });
          expect(await state(), before);
        },
        timeout: _hangGuard,
      );
      test(
        'makeMain is denied for ${target == _foreign ? 'a foreign' : 'a missing'} '
        'target, its row stays deleted after a backward clock step and no '
        'target lock is taken',
        () async {
          final member = await actor();
          final before = await state();
          final live = await sessionRows();
          final accounts = MemberAccounts(f.sessions, EsiCallLogStore());
          final original = f.now;
          await holding([target], () async {
            f.now = farFuture;
            expect(
              await f.use(
                (s) => statusOf(accounts.makeMain(s, byId(member), target)),
              ),
              MemberAccountStatus.denied,
            );
            // The deletion committed before expiry was reported.
            expect(await sessionRows(), live - 1);
            f.now = original;
            expect(
              await f.use(
                (s) => statusOf(accounts.makeMain(s, byId(member), target)),
              ),
              MemberAccountStatus.denied,
            );
          });
          expect(await state(), before);
        },
        timeout: _hangGuard,
      );

      final kind = target == _foreign ? 'a foreign' : 'a missing';
      // Undo has its own transaction; unlink shares makeMain's path.
      final denials = <String, Future<String> Function(Session, MemberActor)>{
        'Undo': (s, member) async => (await undoOf(
          MemberAccounts(
            f.sessions,
            EsiCallLogStore(),
          ).undo(s, byId(member), target, newOAuthProof()),
        )).name,
        'unlink': (s, member) async => (await statusOf(
          MemberAccounts(f.sessions, EsiCallLogStore()).unlink(
            s,
            byId(member),
            target,
            (revision: 0, generation: 0, phase: 'unassigned', remove: false),
          ),
        )).name,
      };
      for (final MapEntry(key: name, value: deny) in denials.entries) {
        test('$name is denied for $kind target, its row stays deleted after a '
            'backward clock step and no target lock is taken', () async {
          final member = await actor();
          final before = await state();
          final live = await sessionRows();
          final original = f.now;
          await holding([target], () async {
            f.now = farFuture;
            expect(await f.use((s) => deny(s, member)), 'denied');
            // The deletion committed before expiry was reported.
            expect(await sessionRows(), live - 1);
            f.now = original;
            expect(await f.use((s) => deny(s, member)), 'denied');
          });
          expect(await state(), before);
        }, timeout: _hangGuard);
      }
    }
  });
}
