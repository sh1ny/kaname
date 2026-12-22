// The assignment command and its projection (design D8, D9): a run ends with
// commit or abort, a projection is made only through the scope that releases
// it, an abort rolls the run's writes back and still releases the outcome, and
// a fault says only whether the write had begun.
import 'package:kaname_server/src/generated/protocol.dart';
import 'package:kaname_server/src/privacy/privacy_scope.dart';
import 'package:serverpod/serverpod.dart';
import 'package:test/test.dart';

import '../support/scratch_database.dart';
import 'access_test_install.dart';

/// A request session that keeps what the code under test logs.
final class _LogSession extends Session {
  _LogSession(Session source)
    : super(server: source.server, enableLogging: false, endpoint: 'Test') {
    updateAuthenticated(source.authenticated);
  }

  final logged = <({String message, Object? exception})>[];

  @override
  void log(
    String message, {
    LogLevel? level,
    dynamic exception,
    StackTrace? stackTrace,
    Map<String, Object?>? metadata,
  }) => logged.add((message: message, exception: exception));
}

final class _Permit implements AssignmentPermit {
  const _Permit(this.accountId);

  @override
  final int accountId;
}

void main() {
  late AccessTestInstall install;
  late AccessPilot admin;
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
  });

  /// Runs [run] as an administrator's command in a transaction that has a
  /// temporary table `t`, and returns what the command ended with.
  Future<AssignmentRun<AssignmentEnded<AccessMutation>>> command(
    Session s,
    Transaction tx,
    Future<RunEnd<AccessMutation>> Function(Opener open, AssignmentScope scope)
    run,
  ) async {
    final permit = _Permit(int.parse(admin.account));
    final context = await AssignmentAdmission.reference(s, tx, permit);
    return AssignmentCommand.run<
      AssignmentEnded<AccessMutation>,
      int,
      AccessMutation,
      _Permit
    >(
      session: s,
      transaction: tx,
      permit: permit,
      context: context,
      selection: null,
      lock: (open, target) async => 1,
      admit: (body) => body(permit, true),
      run: (open, fresh, scope, target, locked) => run(open, scope),
    );
  }

  Future<T> inTransaction<T>(
    Future<T> Function(Session s, Transaction tx) body,
  ) => install.asPilot(
    admin,
    (s) => s.db.transaction((tx) async {
      await s.db.unsafeExecute(
        'CREATE TEMP TABLE t (n int) ON COMMIT DROP',
        transaction: tx,
      );
      return body(s, tx);
    }),
  );

  Future<int> rows(Session s, Transaction tx) async =>
      (await s.db.unsafeQuery(
            'SELECT count(*)::int FROM t',
            transaction: tx,
          )).single.single!
          as int;

  Future<void> insert(Opener open) => open.session.db.unsafeExecute(
    'INSERT INTO t VALUES (1)',
    transaction: open.transaction,
  );

  Future<({AccessStatus status, GroupPerson? person, AccessGroup? group})>
  built(AssignmentScope scope, {AccessStatus status = AccessStatus.ok}) async =>
      (
        status: status,
        person: scope.person(
          key: 'k',
          own: false,
          name: 'Pinned',
          portrait: '1',
          position: null,
          equalNames: null,
          remove: 'r',
          state: MemberState.member,
          eligible: true,
        ),
        group: scope.group(
          id: '5',
          label: 'Five',
          isProtected: false,
          memberCount: 2,
          grants: ['a'],
          managerCount: 1,
        ),
      );

  test('a commit keeps the writes and releases outcome and projection as one '
      'mutation', () {
    return inTransaction((s, tx) async {
      final ran = await command(s, tx, (open, scope) async {
        open.beginWrite();
        await insert(open);
        final bound = await scope.project(open, (_) => built(scope));
        return commit(
          AccessMutation(
            status: AccessStatus.ok,
            groupId: '5',
            revision: '3',
            inserted: true,
          ),
          reply: bound,
        );
      });
      final AssignmentRan(:admitted, :wrote) =
          ran as AssignmentRan<AssignmentEnded<AccessMutation>>;
      expect(wrote, isTrue);
      expect(admitted.committed, isTrue);
      final reply = Delivery.assignment(
        admitted.scope,
        admitted.outcome,
        reply: admitted.reply,
      );
      expect(reply.status, AccessStatus.ok);
      expect(reply.revision, '3');
      expect(reply.inserted, isTrue);
      expect(reply.person?.name, 'Pinned');
      expect(reply.group?.label, 'Five');
      expect(await rows(s, tx), 1);
    });
  });

  test('an abort rolls the writes back and still releases the outcome', () {
    return inTransaction((s, tx) async {
      final ran = await command(s, tx, (open, scope) async {
        open.beginWrite();
        await insert(open);
        return abort(AccessMutation(status: AccessStatus.invalid));
      });
      final AssignmentRan(:admitted, :wrote) =
          ran as AssignmentRan<AssignmentEnded<AccessMutation>>;
      expect(wrote, isTrue);
      expect(admitted.committed, isFalse);
      expect(admitted.reply, isNull);
      expect(
        Delivery.assignment(admitted.scope, admitted.outcome).status,
        AccessStatus.invalid,
      );
      expect(await rows(s, tx), 0);
    });
  });

  test('a projection is released only for the scope that built it', () {
    return inTransaction((s, tx) async {
      final ran = await command(s, tx, (open, scope) async {
        final bound = await scope.project(open, (_) => built(scope));
        return commit(AccessMutation(status: AccessStatus.ok), reply: bound);
      });
      final other = await command(
        s,
        tx,
        (open, scope) async => commit(AccessMutation(status: AccessStatus.ok)),
      );
      final AssignmentRan(admitted: first) =
          ran as AssignmentRan<AssignmentEnded<AccessMutation>>;
      final AssignmentRan(admitted: second) =
          other as AssignmentRan<AssignmentEnded<AccessMutation>>;
      expect(
        () => Delivery.assignment(
          second.scope,
          second.outcome,
          reply: first.reply,
        ),
        throwsArgumentError,
      );
      expect(
        () => Delivery.assignment<Object>(
          first.scope,
          'text',
          reply: first.reply,
        ),
        throwsArgumentError,
      );
    });
  });

  test(
    'a projection whose read did not find its status carries that status',
    () {
      return inTransaction((s, tx) async {
        final ran = await command(s, tx, (open, scope) async {
          final bound = await scope.project(
            open,
            (_) => built(scope, status: AccessStatus.notFound),
          );
          return commit(AccessMutation(status: AccessStatus.ok), reply: bound);
        });
        final AssignmentRan(:admitted) =
            ran as AssignmentRan<AssignmentEnded<AccessMutation>>;
        expect(
          Delivery.assignment(
            admitted.scope,
            admitted.outcome,
            reply: admitted.reply,
          ).status,
          AccessStatus.notFound,
        );
      });
    },
  );

  /// Runs [run] through a logging session; expects the fault it raises to
  /// say [afterWrite], and its one log line to give the reason, category and
  /// type, never the message or the exception.
  Future<void> faults(
    Session s,
    Transaction tx,
    Future<RunEnd<AccessMutation>> Function(Opener open, AssignmentScope scope)
    run, {
    required bool afterWrite,
    String category = 'other',
    String type = 'StateError',
  }) async {
    final logs = _LogSession(s);
    addTearDown(logs.close);
    await expectLater(
      command(logs, tx, run),
      throwsA(
        isA<InternalRunFailed>().having(
          (e) => e.afterWrite,
          'afterWrite',
          afterWrite,
        ),
      ),
    );
    expect(logs.logged, [
      (
        message: 'assignment command: run failed ($category, $type)',
        exception: null,
      ),
    ]);
    expect('${logs.logged}', isNot(contains('secret text')));
  }

  test('a fault before the write mark is not a write', () {
    return inTransaction(
      (s, tx) => faults(
        s,
        tx,
        (open, scope) async => throw StateError('secret text'),
        afterWrite: false,
      ),
    );
  });

  test('a fault after the write mark says the write had begun', () {
    return inTransaction(
      (s, tx) => faults(s, tx, (open, scope) async {
        open.beginWrite();
        throw StateError('secret text');
      }, afterWrite: true),
    );
  });

  test('a fault rolls back the run and leaves the transaction usable', () {
    return inTransaction((s, tx) async {
      await s.db.unsafeExecute('INSERT INTO t VALUES (1)', transaction: tx);
      await faults(s, tx, (open, scope) async {
        open.beginWrite();
        await insert(open);
        throw StateError('secret text');
      }, afterWrite: true);
      expect(await rows(s, tx), 1, reason: 'the caller keeps its own write');
      await faults(
        s,
        tx,
        (open, scope) async {
          open.beginWrite();
          await insert(open);
          await open.session.db.unsafeQuery(
            "SELECT 1 / 0 WHERE 'secret text' IS NOT NULL",
            transaction: open.transaction,
          );
          return commit(AccessMutation(status: AccessStatus.ok));
        },
        afterWrite: true,
        category: 'database',
        type: 'DatabaseQueryException',
      );
      expect(await rows(s, tx), 1, reason: 'a database fault rolled back');
    });
  });

  test('a failed rollback still says the write had begun and ends the '
      'transaction', () async {
    late _LogSession logs;
    Object? fault;
    await expectLater(
      inTransaction((s, tx) async {
        logs = _LogSession(s);
        addTearDown(logs.close);
        try {
          await command(logs, tx, (open, scope) async {
            open.beginWrite();
            // Ends the transaction under the command, so rolling back to its
            // savepoint fails.
            await open.session.db.unsafeExecute(
              'ROLLBACK',
              transaction: open.transaction,
            );
            throw StateError('secret text');
          });
        } on InternalRunFailed catch (error) {
          fault = error;
        }
      }),
      throwsA(isA<DatabaseQueryException>()),
    );
    expect(
      fault,
      isA<InternalRunFailed>().having((e) => e.afterWrite, 'afterWrite', true),
    );
    expect(logs.logged.map((l) => l.message), [
      'assignment command: run failed (other, StateError)',
      startsWith('assignment command: rollback failed (database, '),
    ]);
    expect('${logs.logged}', isNot(contains('secret text')));
  });

  test('a projection cannot be built once the run has ended', () {
    return inTransaction((s, tx) async {
      Opener? kept;
      AssignmentScope? scope;
      await command(s, tx, (open, held) async {
        kept = open;
        scope = held;
        return commit(AccessMutation(status: AccessStatus.ok));
      });
      await expectLater(
        scope!.project(kept!, (_) => built(scope!)),
        throwsStateError,
      );
    });
  });
}
