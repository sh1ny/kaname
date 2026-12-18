import 'package:kaname_server/src/affiliation/affiliation_store.dart';
import 'package:kaname_server/src/privacy/privacy_scope.dart';
import 'package:serverpod/serverpod.dart';

/// Runs [body] with an [Opener] on a transaction of its own.
///
/// For tests that call an internal helper the privacy module otherwise hands
/// an opener only to its entry points.
Future<T> inOpener<T>(Session session, Future<T> Function(Opener open) body) =>
    session.db.transaction((tx) => body(Opener.forTest(session, tx)));

/// Runs [body] with an [Opener] on the caller's transaction [tx].
Future<T> withOpener<T>(
  Session session,
  Transaction tx,
  Future<T> Function(Opener open) body,
) => body(Opener.forTest(session, tx));

/// An affiliation store whose every step runs in a transaction of its own on
/// [session], as a background run's steps do.
AffiliationStore testStore(Session session) => AffiliationStore(
  <T>(Future<T> Function(Opener open) body) => inOpener(session, body),
);
