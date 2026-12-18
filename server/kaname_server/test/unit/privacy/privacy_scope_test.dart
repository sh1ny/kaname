// The scope binds its own parameters and runs only in the transaction it was
// made in. These tests use hand-written fakes that record the one database
// call a scoped query makes; the fragments' SQL is tested in fragments_test.
import 'package:kaname_core/kaname_core.dart';
import 'package:kaname_server/src/privacy/catalogue.dart';
import 'package:kaname_server/src/privacy/fragments.dart';
import 'package:kaname_server/src/privacy/privacy_scope.dart';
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
      (open) async => (account: account, session: sessionId),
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
        return (account: 1, session: 2);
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
  });
}
