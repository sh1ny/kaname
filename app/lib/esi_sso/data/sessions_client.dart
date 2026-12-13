part of 'connected_account.dart';

/// The coarse client family reported at sign-in.
enum SessionFamily {
  app,
  edge,
  opera,
  firefox,
  chrome,
  safari,
  browser,
  unknown,
}

/// The coarse platform family, without versions or device names.
enum SessionSystem { android, ios, windows, macos, linux, chromeos, unknown }

/// One displayable sign-in. Its key is neither a credential nor an end reference.
typedef SessionEntry = ({
  String key,
  bool current,
  SessionFamily client,
  SessionSystem system,
  String characterName,
  DateTime? lastUsedAt,
  DateTime? expiresAt,
});

/// A read either supplies a complete validated page or no rows at all.
sealed class SessionsRead {}

/// Why the list could not be shown.
enum SessionsFailure implements SessionsRead {
  checkViewer,
  unsupported,
  unavailable,
}

/// A validated server page. Only the initial page contains the current row.
final class SessionsPage implements SessionsRead {
  SessionsPage._(this.entries, this.next);

  /// Entries ordered by activity, with the current session first.
  final List<SessionEntry> entries;

  /// Exclusive continuation; null on the last page.
  final String? next;

  static final _key = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
  );
  static final _clients = SessionFamily.values.asNameMap();
  static final _systems = SessionSystem.values.asNameMap();

  static DateTime? _date(Object? value) {
    if (value is! String || !value.endsWith('Z') || value.length > 27) {
      return null;
    }
    final date = DateTime.tryParse(value);
    if (date == null ||
        date.year < 1970 ||
        date.year > 9999 ||
        date.toIso8601String() != value) {
      return null;
    }
    return date;
  }

  static SessionEntry? _entry(Object? value, bool current) {
    if (value case <String, Object?>{
      'entry': final String key,
      'current': final bool marked,
      'characterName': final String name,
      'client': final String client,
      'system': final String system,
      'lastUsedAt': final used,
    }) {
      final family = _clients[client];
      final platform = _systems[system];
      final last = _date(used);
      final expiry = _date(value['expiresAt']);
      final hasDeadline = value.containsKey('expiresAt');
      if (marked != current ||
          !_key.hasMatch(key) ||
          family == null ||
          platform == null ||
          name.trim().isEmpty ||
          name.length > 128 ||
          value.length != (hasDeadline ? 7 : 6) ||
          (hasDeadline &&
              (!current || (value['expiresAt'] != null && expiry == null))) ||
          (used != null &&
              (last == null ||
                  last.microsecondsSinceEpoch %
                          const Duration(minutes: 5).inMicroseconds !=
                      0))) {
        return null;
      }
      return (
        key: key,
        current: current,
        client: family,
        system: platform,
        characterName: name,
        lastUsedAt: last,
        expiresAt: expiry,
      );
    }
    return null;
  }

  static int _minute(SessionEntry row) => row.lastUsedAt == null
      ? -1
      : row.lastUsedAt!.millisecondsSinceEpoch ~/
            Duration.millisecondsPerMinute;

  static SessionsRead _parse(Object? body, String? after) {
    const invalid = SessionsFailure.unavailable;
    if (body
        case {
              'status': 'ok',
              'entries': final List<Object?> items,
              'next': final String? next,
            } &&
            Map(length: 3)) {
      if (items.length > 6 || (items.isEmpty && after == null)) return invalid;
      final entries = <SessionEntry>[];
      int? previous;
      String? previousKey;
      if (after != null) {
        final parts = after.split(':');
        if (parts.length != 2 || !_key.hasMatch(parts.last)) return invalid;
        previous = parts.first == 'unknown' ? -1 : int.tryParse(parts.first);
        if (previous == null) return invalid;
        previousKey = parts.last;
      }
      for (final item in items) {
        final row = _entry(item, after == null && entries.isEmpty);
        if (row == null || entries.any((e) => e.key == row.key)) return invalid;
        if (!row.current) {
          final minute = _minute(row);
          if (previous != null &&
              (minute > previous ||
                  minute == previous && row.key.compareTo(previousKey!) >= 0)) {
            return invalid;
          }
          previous = minute;
          previousKey = row.key;
        }
        entries.add(row);
      }
      if (next != null &&
          (entries.length != 6 ||
              next !=
                  '${previous == -1 ? 'unknown' : previous}:$previousKey')) {
        return invalid;
      }
      return SessionsPage._(entries, next);
    }
    return invalid;
  }
}

/// A lost or ambiguous acknowledgment is never a reason to resend a write.
enum SignOutResult { confirmed, absent, refused, unconfirmed, checkViewer }

/// Account controls always use the authenticated session's original server.
extension SessionControls on ConnectedSession {
  /// Lists this account's live sessions, continuing after a validated page.
  Future<SessionsRead> sessions({String? after}) async {
    final reply = await _api._request(
      'sessions',
      {'after': ?after},
      credential: credential,
      sessionControl: true,
    );
    return switch (reply.code) {
      200 => SessionsPage._parse(reply.body, after),
      401 || 409 => SessionsFailure.checkViewer,
      404 => SessionsFailure.unsupported,
      _ => SessionsFailure.unavailable,
    };
  }

  /// Ends the other session with this exact list key.
  Future<SignOutResult> revokeEntry(String entry) => _end(entry);

  /// Ends every other session in one request, including unloaded rows.
  Future<SignOutResult> revokeOthers() => _end(null);

  Future<SignOutResult> _end(String? entry) async {
    final reply = await _api._request(
      entry == null ? 'revoke-others' : 'revoke-session',
      {'entry': ?entry},
      credential: credential,
      sessionControl: true,
    );
    if (reply.code == 401 || reply.code == 409) {
      return SignOutResult.checkViewer;
    }
    if (reply.body case {'status': final String status} && Map(length: 1)) {
      return switch ((reply.code, status)) {
        (200, 'revokedOthers') when entry == null => SignOutResult.confirmed,
        (200, 'revoked') when entry != null => SignOutResult.confirmed,
        (200, 'absent') when entry != null => SignOutResult.absent,
        (429, 'busy') => SignOutResult.refused,
        _ => SignOutResult.unconfirmed,
      };
    }
    return SignOutResult.unconfirmed;
  }
}
