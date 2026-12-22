// The scope binds its own parameters and runs only in the transaction it was
// made in. These tests use hand-written fakes that record the one database
// call a scoped query makes; the fragments' SQL is tested in fragments_test.
import 'package:kaname_core/kaname_core.dart';
import 'package:kaname_server/src/generated/protocol.dart' show AccessStatus;
import 'package:kaname_server/src/privacy/catalogue.dart';
import 'package:kaname_server/src/privacy/fragments.dart';
import 'package:kaname_server/src/privacy/privacy_scope.dart';
import 'package:kaname_server/src/privacy/privacy_threshold.dart';
import 'package:serverpod/serverpod.dart';
import 'package:test/test.dart';

/// One `unsafeQuery` call the scope made.
typedef _Call = ({
  String sql,
  Map<String, Object?> parameters,
  Transaction? transaction,
});

final class _FakeTransaction implements Transaction {
  @override
  Object? noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('transaction ${invocation.memberName}');
}

final class _FakeResult implements DatabaseResult {
  @override
  Object? noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('result ${invocation.memberName}');
}

final class _FakeDatabase implements Database {
  final calls = <_Call>[];
  final result = _FakeResult();

  @override
  Future<DatabaseResult> unsafeQuery(
    String query, {
    int? timeoutInSeconds,
    Transaction? transaction,
    QueryParameters? parameters,
  }) async {
    calls.add((
      sql: query,
      parameters: switch (parameters) {
        QueryParametersNamed(:final parameters) => parameters,
        _ => throw StateError('the scope binds named parameters'),
      },
      transaction: transaction,
    ));
    return result;
  }

  @override
  Object? noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('database ${invocation.memberName}');
}

final class _FakeSession implements Session {
  @override
  final _FakeDatabase db = _FakeDatabase();

  @override
  Object? noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('session ${invocation.memberName}');
}

void main() {
  late _FakeSession session;
  late _FakeTransaction transaction;

  setUp(() {
    session = _FakeSession();
    transaction = _FakeTransaction();
  });

  Future<PrivacyScope> scopeFor(int account, {int sessionId = 7}) async {
    final scope = await PrivacyScopes.resolve(
      session,
      transaction,
      (open) async =>
          LiveViewer.forTest(account, sessionId, transaction: transaction),
    );
    return scope!;
  }

  group('PrivacyScopes.resolve', () {
    test(
      'makes a scope for the live account and session the lookup found',
      () async {
        final scope = await scopeFor(41, sessionId: 9);
        expect(scope.account, 41);
        expect(scope.sessionId, 9);
      },
    );

    test('gives no scope when the lookup finds no live session', () async {
      final scope = await PrivacyScopes.resolve(
        session,
        transaction,
        (open) async => null,
      );
      expect(scope, isNull);
    });

    test('the lookup runs in the caller\'s transaction, and its opener '
        'closes when the lookup ends', () async {
      late Opener kept;
      await PrivacyScopes.resolve(session, transaction, (open) async {
        expect(open.session, same(session));
        expect(open.transaction, same(transaction));
        kept = open;
        return LiveViewer.forTest(1, 2, transaction: transaction);
      });
      expect(() => kept.session, throwsStateError);
      expect(() => kept.transaction, throwsStateError);
    });

    test('a failed lookup gives no scope and closes its opener', () async {
      late Opener kept;
      await expectLater(
        PrivacyScopes.resolve(session, transaction, (open) async {
          kept = open;
          throw const FormatException('lookup failed');
        }),
        throwsFormatException,
      );
      expect(() => kept.session, throwsStateError);
    });
  });

  group('PrivacyScope', () {
    test('allows only its own account without a sharing policy', () async {
      final scope = await scopeFor(41);
      for (final dataClass in DataClass.values) {
        expect(scope.allows(dataClass, 41), isTrue, reason: dataClass.name);
        expect(scope.allows(dataClass, 42), isFalse, reason: dataClass.name);
      }
    });

    test('table gives the owner-filtered fragment', () async {
      final scope = await scopeFor(41);
      for (final table in PersonalTable.values) {
        expect(scope.table(table), personalFragment(table));
      }
    });

    test('query binds scope_account to its own account', () async {
      final scope = await scopeFor(41);
      final sql =
          'SELECT r.id FROM ${scope.table(PersonalTable.esiCallLogEntry)} '
          'AS r WHERE r.id < @id';
      final result = await scope.query(
        session,
        sql,
        parameters: {'id': 100},
        transaction: transaction,
      );
      expect(result, same(session.db.result));
      expect(session.db.calls, hasLength(1));
      final call = session.db.calls.single;
      expect(call.sql, sql);
      expect(call.parameters, {'id': 100, 'scope_account': 41});
      expect(call.transaction, same(transaction));
    });

    test('query refuses a caller parameter named scope_*', () async {
      final scope = await scopeFor(41);
      for (final name in ['scope_account', 'scope_other']) {
        await expectLater(
          scope.query(
            session,
            'SELECT 1 FROM ${scope.table(PersonalTable.esiIdentity)} AS i',
            parameters: {name: 42},
            transaction: transaction,
          ),
          throwsArgumentError,
          reason: name,
        );
      }
      expect(session.db.calls, isEmpty);
    });

    test(
      'query refuses another transaction than the scope was made in',
      () async {
        final scope = await scopeFor(41);
        await expectLater(
          scope.query(
            session,
            'SELECT 1 FROM ${scope.table(PersonalTable.esiIdentity)} AS i',
            transaction: _FakeTransaction(),
          ),
          throwsStateError,
        );
        expect(session.db.calls, isEmpty);
      },
    );
  });

  group('Lookup stamps (design D14)', () {
    test('a scope is made only from a viewer its own lookup stamped', () async {
      for (final viewer in [
        LiveViewer.forTest(1, 2),
        LiveViewer.forTest(1, 2, transaction: _FakeTransaction()),
      ]) {
        await expectLater(
          PrivacyScopes.resolve(session, transaction, (open) async => viewer),
          throwsStateError,
        );
      }
    });

    test('a recheck accepts only a viewer from its own request', () async {
      final other = _FakeSession();
      await PrivacyScopes.resolve(session, transaction, (open) async {
        expect(
          () => LiveSessions.found(
            open,
            LiveViewer.forTest(1, 2, request: other),
            account: 1,
            session: 2,
          ),
          throwsArgumentError,
        );
        expect(
          () => LiveSessions.found(
            open,
            LiveViewer.forTest(1, 2, request: session),
            account: 1,
            session: 3,
          ),
          throwsArgumentError,
        );
        return LiveSessions.found(
          open,
          LiveViewer.forTest(1, 2, request: session),
          account: 1,
          session: 2,
        );
      });
    });
  });

  group('OwnRead (design D14)', () {
    const sql = 'SELECT 1 FROM t WHERE t.id = @id';

    test('a key reads only inside its run, in the scope transaction, '
        'binding own_account', () async {
      final scope = await scopeFor(41);
      final key = scope.readKey();
      await expectLater(key.query(sql), throwsStateError);
      expect(session.db.calls, isEmpty);
      await OwnRead.run(session, key, (key) async {
        await key.query(sql, parameters: {'id': 1});
        await key.query('$sql AND t.p = @own_proof', proof: 'digest');
        return null;
      });
      expect(session.db.calls.map((c) => c.parameters), [
        {'id': 1, 'own_account': 41},
        {'own_account': 41, 'own_proof': 'digest'},
      ]);
      expect(
        session.db.calls.map((c) => c.transaction),
        everyElement(same(transaction)),
      );
      await expectLater(key.query(sql), throwsStateError);
    });

    test('a key refuses parameters named scope_* or own_*, and a scope '
        'refuses own_*', () async {
      final scope = await scopeFor(41);
      await OwnRead.run(session, scope.readKey(), (key) async {
        for (final name in ['scope_account', 'own_account', 'own_proof']) {
          await expectLater(
            key.query(sql, parameters: {name: 42}),
            throwsArgumentError,
            reason: name,
          );
        }
        return null;
      });
      await expectLater(
        scope.query(
          session,
          sql,
          parameters: {'own_account': 42},
          transaction: transaction,
        ),
        throwsArgumentError,
      );
      expect(session.db.calls, isEmpty);
    });

    test('a result leaves through no other delivery exit', () async {
      final scope = await scopeFor(41);
      Future<Sealed<T>> own<T>(T value) =>
          OwnRead.run(session, scope.readKey(), (key) async => value);
      final status = await own(AccessStatus.ok);
      expect(() => Delivery.outcome(status), throwsArgumentError);
      expect(
        Delivery.outcome(sealForTesting(AccessStatus.ok)),
        AccessStatus.ok,
      );
      final rows = await own([const PublicAggregate<int>(1)]);
      final threshold = readPrivacyThreshold(const <String, String>{});
      expect(() => Delivery.release(rows, threshold), throwsArgumentError);
      final credential = await own(
        const IssuedCredential(<String, Object?>{'a': 1}),
      );
      expect(() => Delivery.issue(session, credential), throwsArgumentError);
      final work = BackgroundWork.start(BackgroundJob.affiliationSweep);
      final end = await own(SweepEnd.completed);
      expect(() => work.end(end), throwsArgumentError);
    });

    test('a run refuses a key from another request', () async {
      final scope = await scopeFor(41);
      await expectLater(
        OwnRead.run(_FakeSession(), scope.readKey(), (key) async => 1),
        throwsArgumentError,
      );
    });

    test('a result opens only for the request that ran it', () async {
      final scope = await scopeFor(41);
      final sealed = await OwnRead.run(
        session,
        scope.readKey(),
        (key) async => 7,
      );
      expect(OwnRead.open(session, sealed), 7);
      expect(() => OwnRead.open(_FakeSession(), sealed), throwsArgumentError);
      expect(
        () => OwnRead.open(session, sealForTesting(7)),
        throwsArgumentError,
      );
      final other = _FakeSession();
      await PrivacyScopes.resolve(other, transaction, (open) async {
        expect(() => open(sealed), throwsStateError);
        return null;
      });
      await PrivacyScopes.resolve(session, transaction, (open) async {
        expect(open(sealed), 7);
        return null;
      });
    });
  });

  group('Delivery', () {
    test('hands plain values through unchanged', () async {
      final scope = await scopeFor(41);
      final page = ['row'];
      expect(Delivery.scoped(scope, page), same(page));
      expect(Delivery.public(page), same(page));
      expect(Delivery.status('denied'), 'denied');
    });

    test('accepts no sealed value, whatever its type', () async {
      final scope = await scopeFor(41);
      final sealed = sealForTesting(true);
      expect(() => Delivery.scoped(scope, sealed), throwsArgumentError);
      expect(() => Delivery.public(sealed), throwsArgumentError);
      expect(() => Delivery.status<Object>(sealed), throwsArgumentError);
    });

    test('a public stream refuses a scoped topic before it '
        'subscribes', () {
      final bus = _RecordingBus();
      final steps = <String>[];
      expect(
        () => PublicDelivery.stream<ScopedMessage>(
          session: session,
          bus: bus,
          topic: scopedTestTopic,
          scope: const PublicDeliveryScope(),
          installed: () => ScopedMessage(DataClass.charactersAndAlts, 41),
          revisionOf: (_) => 1,
          firstInstalled: Future.value(),
          expiry: (_) {
            steps.add('timer');
            throw StateError('no timer for a refused topic');
          },
          onListened: () => steps.add('listened'),
          onSent: () => steps.add('sent'),
          onEnd: () => steps.add('end'),
          onServerEnd: () => steps.add('server end'),
        ),
        throwsArgumentError,
      );
      expect(bus.subscribed, isEmpty);
      expect(steps, isEmpty);
    });
  });
}

/// A bus that records each subscription and delivers nothing.
final class _RecordingBus implements RealtimeBus {
  final subscribed = <Topic<Object?>>[];

  @override
  Future<void> publish<T>(Topic<T> topic, T message) async {}

  @override
  Stream<T> subscribe<T>(Topic<T> topic) {
    subscribed.add(topic);
    return const Stream.empty();
  }
}
