// Session ends wake their account's scoped streams (sharing-policies design
// D8). Every wait is for a stream event or a returned call; the only real-time
// limit is the hang guard.
@Tags(['settlement-gate'])
library;

import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jose/jose.dart';
import 'package:kaname_core/kaname_core.dart';
import 'package:kaname_esi_sso/kaname_esi_sso.dart';
import 'package:kaname_esi_vault/kaname_esi_vault.dart';
import 'package:kaname_server/src/esi/esi_call_log_store.dart';
import 'package:kaname_server/src/esi/member_accounts.dart';
import 'package:kaname_server/src/esi/proof_admission.dart';
import 'package:kaname_server/src/esi/server_esi_vault.dart';
import 'package:kaname_server/src/esi/server_sso_grants.dart';
import 'package:kaname_server/src/esi/sso_sessions.dart';
import 'package:kaname_server/src/generated/protocol.dart';
import 'package:kaname_server/src/privacy/privacy_scope.dart';
import 'package:kaname_server/src/sharing/sharing_policy_store.dart';
import 'package:serverpod/serverpod.dart';
import 'package:test/test.dart';

import '../support/account_change.dart';
import '../support/cookie_session_pod.dart';
import '../support/scoped_fixture.dart';
import '../support/unlink_snapshot.dart';

/// A signed-in session with the viewer its stream reads for.
typedef _SignedIn = ({CookiePilot pilot, LiveViewer viewer});

/// The session a path ends, and the call that ends it.
typedef _Path = ({_SignedIn ended, Future<void> Function() end});

void main() {
  late ScopedFixture f;
  late MemberAccounts accounts;

  setUp(() async {
    f = ScopedFixture();
    await f.start();
    accounts = MemberAccounts(f.cookies.sessions, EsiCallLogStore());
  });

  /// Everything published so far, by account and class.
  List<(int, DataClass)> published() => [
    for (final message in f.bus.published.cast<ScopedMessage>())
      (message.account, message.dataClass),
  ];

  /// One wake-up of every class of [account], each once.
  Matcher wokeOnly(int account) => unorderedEquals([
    for (final dataClass in DataClass.values) (account, dataClass),
  ]);

  MemberActor actor(_SignedIn signedIn) => (
    account: signedIn.viewer.account,
    session: signedIn.viewer.session,
    character: signedIn.pilot.character,
    live: signedIn.viewer,
  );

  /// Links [character] to [main]'s account and returns the Undo proof.
  Future<String> link(_SignedIn main, int character) async {
    final claims = await f.cookies.claims(character);
    final (:result, :proof) = await f.use(
      (s) => linkIssuedOf(
        s,
        linkAs(
          accounts,
          s,
          actor(main),
          claims,
          claims.expiresAt,
          () => f.cookies.now,
          f.cookies.sessions.registerBrowserAttempt(),
          issueUndo: true,
        ),
      ),
    );
    expect(result, isA<Linked>());
    return proof!;
  }

  group('a sign-out closes only its own stream with no other message', () {
    for (final (how, end) in [
      (
        'by reference',
        (Session s, CookiePilot pilot) => SessionEnd.byReference(s, pilot.ref),
      ),
      (
        'by bearer',
        (Session s, CookiePilot pilot) =>
            SessionEnd.byBearer(s, ssoDigest(pilot.bearer)),
      ),
    ]) {
      test(how, () async {
        final ended = await f.signIn(409);
        final other = await f.signIn(409);
        final endedStream = f.open(ended.viewer);
        final otherStream = f.open(other.viewer);
        await endedStream.next();
        await otherStream.next();

        await f.use((s) => end(s, ended.pilot));

        expect(published(), wokeOnly(ended.viewer.account));
        await endedStream.untilClosed();
        await otherStream.next();
        expect(endedStream.arrived, hasLength(1));
        expect(f.logs, contains(contains('no longer allowed')));
        expect(otherStream.closed, isFalse);
      }, timeout: scopedHangGuard);

      test('$how of a session that is gone publishes nothing', () async {
        final ended = await f.signIn(409);
        await f.cookies.end(ended.pilot);

        await f.use((s) => end(s, ended.pilot));

        expect(published(), isEmpty);
      }, timeout: scopedHangGuard);
    }
  });

  group('remote sign-out, eviction, unlink, undo, absorption and transfer '
      'each wake after commit', () {
    final paths = <String, Future<_Path> Function()>{
      'remote sign-out of one device': () async {
        final ended = await f.signIn(409);
        final actor = await f.signIn(409);
        final entry = await f.use(
          (s) async =>
              (await s.db.unsafeQuery(
                    'SELECT "entryKey"::text FROM esi_session '
                    'WHERE ref = @ref::text',
                    parameters: QueryParameters.named({'ref': ended.pilot.ref}),
                  )).single.single!
                  as String,
        );
        return (
          ended: ended,
          end: () async {
            final sealed = await f.use(
              (s) => f.cookies.sessions.revokeSession(
                s,
                SessionKey.of(actor.pilot.bearer),
                entry,
              ),
            );
            expect(Delivery.outcome(sealed!), SessionRevokeOutcome.revoked);
          },
        );
      },
      'remote sign-out of the other devices': () async {
        final ended = await f.signIn(409);
        final actor = await f.signIn(409);
        return (
          ended: ended,
          end: () async {
            final sealed = await f.use(
              (s) => f.cookies.sessions.revokeOthers(
                s,
                SessionKey.of(actor.pilot.bearer),
              ),
            );
            expect(
              Delivery.outcome(sealed!),
              SessionRevokeOutcome.revokedOthers,
            );
          },
        );
      },
      'eviction by a newer sign-in': () async {
        final ended = await f.signIn(409);
        for (var i = 0; i < 7; i++) {
          await f.cookies.signIn(409);
        }
        return (ended: ended, end: () => f.cookies.signIn(409));
      },
      'unlink': () async {
        final main = await f.signIn(409);
        await link(main, 410);
        final ended = await f.signIn(410);
        return (
          ended: ended,
          end: () async => expect(
            await f.use(
              (s) async => statusOf(
                accounts.unlink(
                  s,
                  SessionById(main.viewer),
                  410,
                  await keepAccess(s, 410),
                ),
              ),
            ),
            MemberAccountStatus.unlinked,
          ),
        );
      },
      'undo of a link': () async {
        final main = await f.signIn(409);
        final proof = await link(main, 410);
        final ended = await f.signIn(410);
        return (
          ended: ended,
          end: () async => expect(
            await f.use(
              (s) => undoOf(
                accounts.undo(s, SessionById(main.viewer), 410, proof),
              ),
            ),
            UndoResult.undone,
          ),
        );
      },
      'a link that absorbs a standalone account': () async {
        final main = await f.signIn(409);
        final ended = await f.signIn(410);
        expect(ended.viewer.account, isNot(main.viewer.account));
        return (ended: ended, end: () => link(main, 410));
      },
      'transfer at sign-in': () async => (
        ended: await f.signIn(409),
        end: () => f.cookies.signIn(409, owner: 'new-owner'),
      ),
    };
    for (final MapEntry(key: name, value: prepare) in paths.entries) {
      test(name, () async {
        final (:ended, :end) = await prepare();
        final stream = f.open(ended.viewer);
        await stream.next();
        expect(published(), isEmpty, reason: 'nothing ended yet');
        final beforePublish = <int>[];
        f.wakes.afterCommit = () async =>
            beforePublish.add(f.bus.published.length);

        await end();

        expect(await f.cookies.sessionExists(ended.pilot), isFalse);
        expect(published(), wokeOnly(ended.viewer.account));
        expect(beforePublish, [0], reason: 'one commit, then the wake-ups');
        await stream.untilClosed();
        expect(stream.arrived, hasLength(1));
        expect(f.logs, contains(contains('no longer allowed')));
      }, timeout: scopedHangGuard);
    }
  });

  group('a rolled-back session end publishes nothing', () {
    for (final commits in [false, true]) {
      test(
        commits ? 'and its committing twin does' : 'at an eviction',
        () async {
          final oldest = await f.signIn(409);
          for (var i = 0; i < 7; i++) {
            await f.cookies.signIn(409);
          }
          final stream = f.open(oldest.viewer);
          await stream.next();
          final claims = await f.cookies.claims(409);
          final now = f.cookies.now;
          // Reads one and two admit the proof and read three picks what to
          // evict. Read four admits the proof again, after the delete.
          var reads = 0;
          f.cookies.clockScript = () => ++reads >= 4 && !commits
              ? claims.expiresAt.add(const Duration(seconds: 1))
              : now;
          final reply = await f.use(
            (s) => f.cookies.sessions.signIn(
              s,
              claims,
              claims.expiresAt,
              f.cookies.sessions.registerBrowserAttempt(),
            ),
          );
          f.cookies.clockScript = null;

          expect(reply, commits ? isNotNull : isNull);
          expect(await f.cookies.sessionExists(oldest.pilot), !commits);
          if (commits) {
            expect(published(), wokeOnly(oldest.viewer.account));
            await stream.untilClosed();
          } else {
            expect(published(), isEmpty);
            await f.wake(oldest.viewer.account);
            await stream.next();
            expect(stream.closed, isFalse);
          }
        },
        timeout: scopedHangGuard,
      );
    }
  });

  test("a failed wake closes that class's streams, the others are checked "
      'and the sign-out succeeds', () async {
    final ended = await f.signIn(409);
    final other = await f.signIn(409);
    final endedChecked = f.open(ended.viewer);
    final endedLost = f.open(ended.viewer, dataClass: DataClass.skills);
    final otherChecked = f.open(other.viewer);
    final otherLost = f.open(other.viewer, dataClass: DataClass.skills);
    for (final stream in [endedChecked, endedLost, otherChecked, otherLost]) {
      await stream.next();
    }
    f.bus.failFor = (message) =>
        message is ScopedMessage && message.dataClass == DataClass.skills;

    final reply = await f.cookies.send(
      'auth/esi/session/end',
      body: jsonEncode({'sessionRef': ended.pilot.ref}),
      headers: f.cookies.browserHeaders(ended.pilot, namePilot: false),
    );

    expect(reply.status, 200);
    expect(jsonDecode(reply.body), {'status': 'ended'});
    expect(await f.cookies.sessionExists(ended.pilot), isFalse);
    await endedLost.untilClosed();
    await otherLost.untilClosed();
    await endedChecked.untilClosed();
    await otherChecked.next();
    expect(otherLost.arrived, hasLength(1));
    expect(otherChecked.closed, isFalse);
    expect(f.logs, contains(contains('wake-up lost')));
  }, timeout: scopedHangGuard);

  group('in a transaction its caller owns', () {
    /// The scope a path makes for [viewer] from its own lookup in [tx].
    Future<PrivacyScope?> scopeOf(
      Session s,
      Transaction tx,
      LiveViewer viewer,
    ) => PrivacyScopes.resolve(
      s,
      tx,
      (_) async => LiveViewer.forTest(
        viewer.account,
        viewer.session,
        request: s,
        transaction: tx,
      ),
    );

    /// Opens a transaction around two mutations of [viewer]'s own account.
    /// Each queues a session end; the first is rolled back when [abortFirst],
    /// and the whole transaction when [thenThrow].
    Future<void> twoEnds(
      LiveViewer viewer, {
      bool abortFirst = false,
      bool thenThrow = false,
    }) => f.use(
      (s) => PrivacyScopes.transaction(s, (tx) async {
        final scope = await scopeOf(s, tx, viewer);
        await scope!.mutate<void>('test: first', scope.own()!, (open) async {
          open.wakeAfterCommit(const ScopedMessage(DataClass.skills, 1));
          return abortFirst ? abort(null) : commit(null);
        });
        await scope.mutate<void>('test: second', scope.own()!, (open) async {
          open.wakeAfterCommit(const ScopedMessage(DataClass.permissions, 2));
          return commit(null);
        });
        expect(published(), isEmpty, reason: 'the transaction is still open');
        if (thenThrow) throw const FormatException('rolled back');
      }),
    );

    test('every released savepoint publishes after the commit', () async {
      final a = await f.signIn(409);
      await twoEnds(a.viewer);
      expect(published(), [(1, DataClass.skills), (2, DataClass.permissions)]);
    }, timeout: scopedHangGuard);

    test('a rolled-back savepoint drops only its own wake-ups', () async {
      final a = await f.signIn(409);
      await twoEnds(a.viewer, abortFirst: true);
      expect(published(), [(2, DataClass.permissions)]);
    }, timeout: scopedHangGuard);

    test('a rolled-back transaction publishes nothing', () async {
      final a = await f.signIn(409);
      await expectLater(
        twoEnds(a.viewer, thenThrow: true),
        throwsFormatException,
      );
      expect(published(), isEmpty);
    }, timeout: scopedHangGuard);

    test('a plain transaction has no commit to follow', () async {
      final a = await f.signIn(409);
      Object? thrown;
      await f.use(
        (s) => s.db.transaction((tx) async {
          final scope = await scopeOf(s, tx, a.viewer);
          await scope!.mutate<void>('test: plain', scope.own()!, (open) async {
            try {
              open.sessionsEnded(a.viewer.account);
            } on StateError catch (error) {
              thrown = error;
            }
            return commit(null);
          });
        }),
      );
      expect(thrown, isA<StateError>());
    }, timeout: scopedHangGuard);
  });

  group('a commit whose answer is lost closes the streams and publishes '
      'nothing', () {
    for (final (how, end)
        in <(String, Future<void> Function(Session, _SignedIn))>[
          ('at sign-out', (s, a) => SessionEnd.byReference(s, a.pilot.ref)),
          (
            'at sign-in',
            (s, a) async {
              final claims = await f.cookies.claims(409, owner: 'new-owner');
              await f.cookies.sessions.signIn(
                s,
                claims,
                claims.expiresAt,
                f.cookies.sessions.registerBrowserAttempt(),
              );
            },
          ),
          (
            'at remote sign-out',
            (s, a) async {
              final other = await f.cookies.signIn(409);
              f.wakes.afterCommit = () async => throw StateError('lost');
              await f.cookies.sessions.revokeOthers(
                s,
                SessionKey.of(other.bearer),
              );
            },
          ),
        ]) {
      test(how, () async {
        final a = await f.signIn(409);
        final stream = f.open(a.viewer);
        await stream.next();
        if (how != 'at remote sign-out') {
          f.wakes.afterCommit = () async => throw StateError('lost');
        }

        await expectLater(
          f.use((s) => end(s, a)),
          throwsA(isNot(isA<TypeError>())),
        );

        expect(published(), isEmpty);
        await stream.untilClosed();
        expect(stream.arrived, hasLength(1));
        expect(f.logs, contains(contains('unconfirmed')));
      }, timeout: scopedHangGuard);
    }
  });

  test('a transfer found by a refresh ends the session and wakes after '
      'commit', () async {
    final ended = await f.signIn(409);
    final read = await _refreshable(f, 409, newOwner: 'new-owner');
    final stream = f.open(ended.viewer);
    await stream.next();
    expect(published(), isEmpty);
    final beforePublish = <int>[];
    f.wakes.afterCommit = () async => beforePublish.add(f.bus.published.length);

    final result = await read(ended.viewer.account);

    expect(result, isA<VaultFailure<VaultBearer>>());
    final identity = await f.use(
      (s) => SsoIdentityRow.db.findFirstRow(
        s,
        where: (t) => t.characterId.equals(409),
      ),
    );
    expect((identity?.owner, identity?.accountId), ('new-owner', null));
    expect(await f.cookies.sessionExists(ended.pilot), isFalse);
    expect(published(), wokeOnly(ended.viewer.account));
    expect(beforePublish, [0]);
    await stream.untilClosed();
    expect(stream.arrived, hasLength(1));
    expect(f.logs, contains(contains('no longer allowed')));
  }, timeout: scopedHangGuard);
}

/// Stores a Skills permission of [character] whose access token has expired,
/// and returns a read of it through the real refresh, which EVE answers for
/// [newOwner].
Future<Future<VaultResult<VaultBearer>> Function(int account)> _refreshable(
  ScopedFixture f,
  int character, {
  required String newOwner,
}) async {
  const scope = 'esi-skills.read_skills.v1';
  final now = f.cookies.now;
  final key = JsonWebKey.generate('RS256', keyBitLength: 2048);
  String part(String name) =>
      (key.toJson()[name]! as String).replaceAll('=', '');
  final expiry = now.add(const Duration(minutes: 20));
  final token = JsonWebSignatureBuilder()
    ..stringContent = jsonEncode({
      'iss': 'login.eveonline.com',
      'aud': ['server', 'EVE Online'],
      'sub': 'CHARACTER:EVE:$character',
      'name': 'Pilot $character',
      'owner': newOwner,
      'exp': expiry.millisecondsSinceEpoch ~/ 1000,
      'scp': [scope],
    })
    ..addRecipient(
      JsonWebKey.fromJson({...key.toJson(), 'kid': 'refresh'}),
      algorithm: 'RS256',
    );
  const host = 'https://login.eveonline.com';
  final upstream = MockClient(
    (request) async => http.Response(
      jsonEncode(
        request.url.path.startsWith('/.well-known/')
            ? {
                'authorization_endpoint': '$host/authorize',
                'token_endpoint': '$host/token',
                'jwks_uri': '$host/jwks',
              }
            : {
                'token_type': 'Bearer',
                'refresh_token': 'rotated',
                'access_token': token.build().toCompactSerialization(),
              },
      ),
      200,
    ),
  );
  addTearDown(upstream.close);
  late final ServerSsoGrants grants;
  final vault = createServerEsiVault(
    f.cookies.pod.pod,
    now: () => now,
    readKey: () => base64Encode(List.filled(32, 18)),
    refresh: (authorization, token) =>
        f.use((s) => grants.refresh(s, authorization, token)),
  );
  final policy = ScopePolicy.parse(
    '{"revision":1,"enabledModules":["personalSkills"],'
    '"classes":{"characterSkills":"required"}}',
  )!;
  SharingPolicyStore(policy).bind(f.cookies.pod.pod);
  grants = ServerSsoGrants(
    sessions: f.cookies.sessions,
    gate: f.cookies.sessions.gate,
    vault: vault,
    oauth: CcpOAuth(upstream, now: () => now),
    verifier: CcpJwtVerifier(
      now: () => now,
      loadKeys: () async => [
        {
          'kty': 'RSA',
          'kid': 'refresh',
          'use': 'sig',
          'alg': 'RS256',
          'e': part('e'),
          'n': part('n'),
        },
      ],
    ),
    registration: CcpConfidential(
      'server',
      Uri.parse('$cookieOrigin/auth/esi/callback'),
      'secret',
    ),
  );
  final authorization = await f.use(
    (s) => s.db.transaction((tx) async {
      final activated = await vault.activateScoped(
        Opener.forTest(s, tx),
        character: character,
        holder: ServerSsoGrants.holder,
        refreshToken: 'stored',
        bearer: VaultBearer('expired', now),
        admit: ProofAdmission(DateTime.utc(9999), () => now),
      );
      final authorization = (activated as VaultActivated).authorization;
      await SsoHolderRow.db.insertRow(
        s,
        SsoHolderRow(
          characterId: character,
          generation: 1,
          phase: 'serverHeld',
          vaultGeneration: authorization.generation,
          grantFingerprint: policy.fingerprint,
          requestedScopes: [scope],
        ),
        transaction: tx,
      );
      return authorization;
    }),
  );
  return (int account) => CharacterRead.forTest(
    account,
    character,
  ).vault(() => vault.vault.bearer(authorization));
}
