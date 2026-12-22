part of 'privacy_scope.dart';

/// What names the session a live-session lookup reads (design D14).
///
/// Only the privacy module makes one: from the numbers Serverpod's
/// authentication handler set on the request, from the request's own
/// secret, or as the [LiveViewer] an earlier lookup found. A lookup never
/// takes a session or account number from anywhere else.
sealed class SessionCredential {
  const SessionCredential._();

  /// The account and session authentication selected for [session], or
  /// `null` when the request is not authenticated.
  static RequestCredential? ofRequest(Session session) {
    final auth = session.authenticated;
    if (auth == null) return null;
    final account = _wireId(auth.userIdentifier);
    final id = _wireId(auth.authId);
    return account == null || id == null
        ? null
        : RequestCredential._(account, id);
  }

  /// The session whose stored digest is [key].
  static KeyCredential key(SessionKey key) => KeyCredential._(key);

  /// The session whose credential is [bearer].
  static KeyCredential bearer(String bearer) =>
      KeyCredential._(SessionKey.of(bearer));

  static final _shape = RegExp(r'^[1-9][0-9]{0,18}$');

  static int? _wireId(String? value) =>
      value != null && _shape.hasMatch(value) ? int.tryParse(value) : null;
}

/// The account and session numbers authentication set on the request.
final class RequestCredential extends SessionCredential {
  const RequestCredential._(this.account, this.session) : super._();

  /// The account authentication selected.
  final int account;

  /// The exact session the request signed with.
  final int session;
}

/// The request's own secret, as the digest the session row stores.
final class KeyCredential extends SessionCredential {
  const KeyCredential._(this.key) : super._();

  /// The digest the lookup matches in its statement.
  final SessionKey key;
}

/// What a live-session lookup found: the viewer's account and the exact
/// session the request signed with.
///
/// Only [LiveSessions.found] makes one, from the session row a lookup read
/// for a [SessionCredential], stamped with the request and the lookup's
/// transaction. A scope accepts only a viewer from its own lookup, and a
/// recheck accepts only one from the same request.
final class LiveViewer extends SessionCredential {
  LiveViewer._(this.account, this.session, this._request, this._transaction)
    : super._();

  /// A viewer for a test that needs one without a lookup, stamped with
  /// [request] and [transaction] when given.
  ///
  /// The bypass check fails every use of this constructor under `lib/` and
  /// `bin/`.
  @visibleForTesting
  LiveViewer.forTest(
    this.account,
    this.session, {
    this._request,
    this._transaction,
  }) : super._();

  /// The viewer's account.
  final int account;

  /// The exact session the viewer signed with.
  final int session;

  final Session? _request;
  final Transaction? _transaction;

  @override
  bool operator ==(Object other) =>
      other is LiveViewer &&
      other.account == account &&
      other.session == session;

  @override
  int get hashCode => Object.hash(account, session);

  @override
  String toString() => 'LiveViewer';
}

/// Makes [LiveViewer]s from session rows (design D14).
abstract final class LiveSessions {
  /// The viewer of the session row [open]'s lookup read for [credential]:
  /// its [account] and [session] numbers.
  ///
  /// The bypass check allows this call only in the session-row readers.
  /// For a [RequestCredential] or a [LiveViewer], the numbers must be the
  /// credential's own, and a [LiveViewer] must come from [open]'s request;
  /// anything else throws an [ArgumentError]. For a [KeyCredential] the
  /// lookup matched the row by digest in its statement.
  static LiveViewer found(
    Opener open,
    SessionCredential credential, {
    required int account,
    required int session,
  }) {
    final (int, int)? expected = switch (credential) {
      RequestCredential(account: final a, session: final s) => (a, s),
      LiveViewer(account: final a, session: final s, :final _request)
          when _request == null || identical(_request, open._session) =>
        (a, s),
      LiveViewer() => throw ArgumentError.value(
        credential,
        'credential',
        'another request',
      ),
      KeyCredential() => null,
    };
    if (expected != null && expected != (account, session)) {
      throw ArgumentError.value(
        credential,
        'credential',
        'names another session',
      );
    }
    return LiveViewer._(account, session, open._session, open._transaction);
  }

  /// [viewer] when [transaction] is the one its lookup ran in; throws a
  /// [StateError] for a stored or earlier viewer.
  static LiveViewer? _ofLookup(LiveViewer? viewer, Transaction transaction) {
    if (viewer != null && !identical(viewer._transaction, transaction)) {
      throw StateError('A scope is made only from its own lookup.');
    }
    return viewer;
  }
}
