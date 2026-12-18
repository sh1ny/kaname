/// The privacy scope, sealed values and the delivery exits (ADR 0027,
/// design D1, D2, D6 and D8).
///
/// A [PrivacyScope] says what one viewer may see. [PrivacyScopes] makes one
/// only from a live-session lookup the path already does, inside that path's
/// transaction. Data read without a scope comes back as a [Sealed] value that
/// only this module opens, and every exit to a person goes through
/// [Delivery]. [Aggregates] computes aggregates that only
/// [Delivery.release] opens, and [ReceiptAttribution] writes ESI call
/// receipts under the attribution fixed at dispatch admission.
library;

import 'package:kaname_core/kaname_core.dart';
import 'package:meta/meta.dart';
import 'package:serverpod/serverpod.dart';

import 'catalogue.dart';
import 'fragments.dart';
import 'privacy_threshold.dart';

part 'aggregate.dart';
part 'delivery.dart';
part 'receipt_attribution.dart';
part 'sealed.dart';

/// What a live-session lookup found: the viewer's account and the exact
/// session the request signed with.
typedef LiveViewer = ({int account, int session});

/// The parameter prefix only the scope may bind.
const _reserved = 'scope_';

/// What one viewer may see: personal data of their own account, and org
/// records.
///
/// A scope is a value with a private constructor; only [PrivacyScopes] makes
/// one. A scoped read names a personal table only through [table] and runs
/// the SQL through [query], which binds the viewer's account itself, so a
/// query cannot keep a fragment and point it at another account.
final class PrivacyScope {
  PrivacyScope._(this.account, this.sessionId, this._transaction);

  /// The viewer's account.
  final int account;

  /// The exact session the scope was made for.
  final int sessionId;

  final Transaction _transaction;

  /// Whether this viewer may see [dataClass] data of [owner].
  ///
  /// Without a sharing policy only the viewer's own account is allowed (C1).
  /// [DataClass.ownOnly] classes stay own-only whatever a later policy says.
  bool allows(DataClass dataClass, int owner) => owner == account;

  /// The owner-filtered subquery that reads [table] for this viewer.
  ///
  /// SQL that holds it runs only through [query]: the fragment binds
  /// `@scope_account`, which only [query] supplies.
  String table(PersonalTable table) => personalFragment(table);

  /// Runs [sql] with [parameters] in [transaction], binding `scope_account`
  /// to this viewer's [account].
  ///
  /// Throws an [ArgumentError] when a parameter name starts with `scope_`,
  /// and a [StateError] when [transaction] is not the one the scope was made
  /// in. Neither runs the statement.
  Future<DatabaseResult> query(
    Session session,
    String sql, {
    Map<String, Object?> parameters = const {},
    required Transaction transaction,
  }) async {
    for (final name in parameters.keys) {
      if (name.startsWith(_reserved)) {
        throw ArgumentError.value(name, 'parameters', 'reserved for the scope');
      }
    }
    if (!identical(transaction, _transaction)) {
      throw StateError(
        'A privacy scope reads only in the transaction it was made in.',
      );
    }
    return session.db.unsafeQuery(
      sql,
      parameters: QueryParameters.named({
        ...parameters,
        '${_reserved}account': account,
      }),
      transaction: transaction,
    );
  }
}

/// Makes privacy scopes.
///
/// C2: A scope is made only from a lookup the path already does, inside its
/// transaction, and is never cached across reads.
///
/// Each path keeps its existing live-session lookup (design D6); this module
/// runs it with an [Opener] for the path's own transaction and opens the
/// result as the scope. No path gains a lookup, and nothing here keeps a
/// scope after the call returns.
abstract final class PrivacyScopes {
  /// Runs [lookup] in [transaction] and makes the scope it found, or returns
  /// `null` when it found no live session.
  ///
  /// The [Opener] that [lookup] receives works only until [lookup] ends. The
  /// scope reads only in [transaction]. An error from [lookup] propagates to
  /// the caller, which keeps its existing mapping of it.
  static Future<PrivacyScope?> resolve(
    Session session,
    Transaction transaction,
    Future<LiveViewer?> Function(Opener open) lookup,
  ) async {
    final open = Opener._(session, transaction);
    try {
      return switch (await lookup(open)) {
        (:final account, :final session) => PrivacyScope._(
          account,
          session,
          transaction,
        ),
        null => null,
      };
    } finally {
      open._close();
    }
  }
}

/// The capability a privacy entry point passes to its callback: the
/// session and transaction to read in, and the right to open [Sealed]
/// values.
///
/// An opener works only while its callback runs; afterwards every member
/// throws a [StateError]. It appears only as a parameter type: never store
/// one in a field, a variable or a return value (design D2 rule 7).
final class Opener {
  Opener._(this._session, this._transaction);

  final Session _session;
  final Transaction _transaction;
  bool _closed = false;

  /// The session the entry point runs in.
  Session get session {
    _check();
    return _session;
  }

  /// The transaction the entry point runs in.
  Transaction get transaction {
    _check();
    return _transaction;
  }

  /// Opens [sealed] inside this callback.
  T call<T>(Sealed<T> sealed) {
    _check();
    return sealed._value;
  }

  void _check() {
    if (_closed) throw StateError('An opener works only inside its callback.');
  }

  void _close() => _closed = true;
}
