/// Wire fixtures for session management. Larger numbers sort first on ties.
String sessionKey(int number) =>
    '11111111-2222-4333-8444-${number.toRadixString(16).padLeft(12, '0')}';

/// The first item represents the session making the request.
Map<String, Object?> signInRow(
  int id, {
  String client = 'firefox',
  String system = 'windows',
  String name = 'Aster Vey',
  DateTime? used,
  DateTime? expiry,
}) => {
  'entry': sessionKey(id),
  'current': id == 0,
  'client': client,
  'system': system,
  'characterName': name,
  'lastUsedAt': used?.toIso8601String(),
  if (expiry != null) 'expiresAt': expiry.toIso8601String(),
};

/// One page, optionally followed by more pre-upgrade rows.
Map<String, Object?> signIns(
  List<Map<String, Object?>> rows, {
  bool more = false,
}) => {
  'status': 'ok',
  'entries': rows,
  'next': more ? 'unknown:${rows.last['entry']}' : null,
};
