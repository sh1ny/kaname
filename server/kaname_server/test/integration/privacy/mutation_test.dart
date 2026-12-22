// The mutation entry point (design D8): commit keeps the run's writes, abort
// rolls them back and still releases the outcome, a named foreign-key
// rejection becomes its outcome at a statement or at settlement, and any
// other escape is a fault that says only whether the write had begun.
import 'package:kaname_server/src/generated/protocol.dart';
import 'package:kaname_server/src/privacy/privacy_scope.dart';
import 'package:serverpod/serverpod.dart';
import 'package:test/test.dart';

import '../support/character_fixture.dart';

void main() {
  late CharacterFixture f;

  setUp(() async {
    f = CharacterFixture();
    await f.start();
  });

  /// Runs [body] with a scope for account 1 in one transaction that has a
  /// parent table `p` (row 1) and a child table `c` whose foreign key is
  /// checked [deferred] or at each statement.
  Future<T> withScope<T>(
    Future<T> Function(Session s, Transaction tx, PrivacyScope scope) body, {
    bool deferred = false,
    int? ownedTarget,
  }) => f.use(
    (s) => s.db.transaction((tx) async {
      await s.db.unsafeExecute(
        'CREATE TEMP TABLE p (id int PRIMARY KEY) ON COMMIT DROP',
        transaction: tx,
      );
      await s.db.unsafeExecute(
        'CREATE TEMP TABLE c (p int REFERENCES p '
        '${deferred ? 'DEFERRABLE INITIALLY DEFERRED' : ''}) ON COMMIT DROP',
        transaction: tx,
      );
      await s.db.unsafeExecute('INSERT INTO p VALUES (1)', transaction: tx);
      final scope = ownedTarget == null
          ? await PrivacyScopes.resolve(
              s,
              tx,
              (open) async => LiveViewer.forTest(1, 1, transaction: tx),
            )
          : await PrivacyScopes.resolveTargeting(
              s,
              tx,
              ownedTarget,
              (open) async => (
                viewer: LiveViewer.forTest(1, 1, transaction: tx),
                targetOwned: true,
              ),
            );
      return body(s, tx, scope!);
    }),
  );

  Future<int> children(Session s, Transaction tx) async =>
      (await s.db.unsafeQuery(
            'SELECT count(*)::int FROM c',
            transaction: tx,
          )).single.single!
          as int;

  test("another viewer's target is refused before the run", () {
    return withScope((s, tx, scope) async {
      final other = (await PrivacyScopes.resolve(
        s,
        tx,
        (open) async => LiveViewer.forTest(2, 1, transaction: tx),
      ))!;
      var ran = false;
      expect(
        () => scope.mutate('test', other.own()!, (open) async {
          ran = true;
          return commit(MemberAccountStatus.unlinked);
        }),
        throwsArgumentError,
      );
      expect(ran, isFalse);
    });
  });

  test('commit keeps the run writes and releases a catalogued outcome', () {
    return withScope((s, tx, scope) async {
      final sealed = await scope.mutate('test', scope.own()!, (open) async {
        open.beginWrite();
        await open.session.db.unsafeExecute(
          'INSERT INTO c VALUES (1)',
          transaction: open.transaction,
        );
        return commit(MemberAccountStatus.unlinked);
      });
      expect(Delivery.outcome(sealed), MemberAccountStatus.unlinked);
      expect(await children(s, tx), 1);
    });
  });

  test('abort rolls back the run writes and still releases the outcome', () {
    return withScope((s, tx, scope) async {
      await s.db.unsafeExecute('INSERT INTO c VALUES (1)', transaction: tx);
      final sealed = await scope.mutate('test', scope.own()!, (open) async {
        open.beginWrite();
        await open.session.db.unsafeExecute(
          'INSERT INTO c VALUES (1)',
          transaction: open.transaction,
        );
        return abort(MemberAccountStatus.refused);
      });
      expect(Delivery.outcome(sealed), MemberAccountStatus.refused);
      // Only the run's own write is gone: the caller's earlier one stays.
      expect(await children(s, tx), 1);
    });
  });

  test('a named foreign-key rejection is the outcome at a statement', () {
    return withScope((s, tx, scope) async {
      final sealed = await scope.mutate('test', scope.own()!, (open) async {
        open.beginWrite();
        await open.session.db.unsafeExecute(
          'INSERT INTO c VALUES (2)',
          transaction: open.transaction,
        );
        return commit(MemberAccountStatus.unlinked);
      }, onForeignKeyViolation: MemberAccountStatus.refused);
      expect(Delivery.outcome(sealed), MemberAccountStatus.refused);
      expect(await children(s, tx), 0);
    });
  });

  test('a named foreign-key rejection is the outcome at settlement', () {
    return withScope(deferred: true, (s, tx, scope) async {
      final sealed = await scope.mutate('test', scope.own()!, (open) async {
        open.beginWrite();
        // Deferred: the statement passes, the check fails at settlement.
        await open.session.db.unsafeExecute(
          'INSERT INTO c VALUES (2)',
          transaction: open.transaction,
        );
        return commit(MemberAccountStatus.unlinked);
      }, onForeignKeyViolation: MemberAccountStatus.refused);
      expect(Delivery.outcome(sealed), MemberAccountStatus.refused);
      expect(await children(s, tx), 0);
    });
  });

  test('a fault rolls back and says whether the write had begun', () {
    return withScope((s, tx, scope) async {
      Future<Sealed<MemberAccountStatus>> run({required bool write}) =>
          scope.mutate('test', scope.own()!, (open) async {
            if (write) {
              open.beginWrite();
              await open.session.db.unsafeExecute(
                'INSERT INTO c VALUES (1)',
                transaction: open.transaction,
              );
            }
            // Unnamed: a foreign-key violation without a rejection is a
            // fault like any other.
            await open.session.db.unsafeExecute(
              'INSERT INTO c VALUES (2)',
              transaction: open.transaction,
            );
            return commit(MemberAccountStatus.unlinked);
          });
      await expectLater(
        run(write: false),
        throwsA(
          isA<InternalRunFailed>().having((e) => e.afterWrite, 'after', false),
        ),
      );
      await expectLater(
        run(write: true),
        throwsA(
          isA<InternalRunFailed>().having((e) => e.afterWrite, 'after', true),
        ),
      );
      // The transaction is still usable and the run's write is gone.
      expect(await children(s, tx), 0);
    });
  });

  test('an outcome type the catalogue does not list is not delivered', () {
    return withScope((s, tx, scope) async {
      final sealed = await scope.mutate(
        'test',
        scope.own()!,
        (open) async => commit(42),
      );
      expect(() => Delivery.outcome(sealed), throwsArgumentError);
    });
  });

  test('own gives a character only when the lookup projected it owned', () {
    return withScope(ownedTarget: 90, (s, tx, scope) async {
      expect(scope.own(90), isA<OwnCharacter>());
      expect(scope.own(91), isNull);
    });
  });

  test('own gives no character without a projected target', () {
    return withScope((s, tx, scope) async {
      expect(scope.own(), isA<OwnAccount>());
      expect(scope.own(90), isNull);
    });
  });

  test('a committed run issues its credential to the asking request only', () {
    return withScope((s, tx, scope) async {
      final sealed = await scope.mutate('test', scope.own()!, (open) async {
        open.beginWrite();
        open.issue(const IssuedCredential({'undoProof': 'secret'}));
        return commit(MemberAccountStatus.unlinked);
      });
      expect(Delivery.outcome(sealed), MemberAccountStatus.unlinked);
      expect(Delivery.issued(s, sealed), {'undoProof': 'secret'});
      await f.use((other) async {
        expect(() => Delivery.issued(other, sealed), throwsArgumentError);
      });
    });
  });

  test('an aborted run issues no credential', () {
    return withScope((s, tx, scope) async {
      final sealed = await scope.mutate('test', scope.own()!, (open) async {
        open.beginWrite();
        open.issue(const IssuedCredential({'undoProof': 'secret'}));
        return abort(MemberAccountStatus.refused);
      });
      expect(Delivery.issued(s, sealed), isNull);
      expect(Issuance.held(sealed), isNull);
    });
  });

  test('a run cannot issue twice', () {
    return withScope((s, tx, scope) async {
      await expectLater(
        scope.mutate('test', scope.own()!, (open) async {
          open.issue(const IssuedCredential({'a': 'b'}));
          open.issue(const IssuedCredential({'a': 'c'}));
          return commit(MemberAccountStatus.unlinked);
        }),
        throwsA(isA<InternalRunFailed>()),
      );
    });
  });

  test('a held credential goes only to the request that collects it', () {
    return withScope((s, tx, scope) async {
      final sealed = await scope.mutate('test', scope.own()!, (open) async {
        open.issue(const IssuedCredential({'undoProof': 'secret'}));
        return commit(MemberAccountStatus.unlinked);
      });
      final held = Issuance.held(sealed)!;
      await f.use((collector) async {
        // Held, it opens for nobody until a request collects it.
        expect(() => Delivery.issue(collector, held), throwsArgumentError);
        final taken = (await Issuance.run(
          collector,
          'test: collect',
          (open) async => commit(open(held)),
        ))!;
        expect(Delivery.issue(collector, taken), {'undoProof': 'secret'});
        expect(() => Delivery.issue(s, taken), throwsArgumentError);
      });
    });
  });
}
