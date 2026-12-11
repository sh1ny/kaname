@Tags(['stack'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:kaname_client/kaname_client.dart';
import 'package:test/test.dart';

import 'support/stack_support.dart';

const _callback = '/auth/esi/callback';
const _browserCode = 'synthetic-stack-callback-code';
const _secret = 'synthetic-stack-client-secret';
const _vault = 'U1NTU1NTU1NTU1NTU1NTU1NTU1NTU1NTU1NTU1NTU1M=';
const _cookieName = '__Host-kaname-session';
// A well-formed session value. The callback tests never issue a session for
// it; the refusal test seeds one for it, since the stack cannot reach CCP.
const _sessionSentinel = 'stackSentinelSessionValue0123456789abcdefgh';
// A well-formed bearer no session was issued for.
const _otherBearer = 'stackOtherBearerValue0123456789abcdefghijkl';
const _referenceSentinel = 'stack-sentinel-session-reference-0001';
const _stateSentinel = 'stack-sentinel-callback-state-0001';
const _origin = 'http://localhost';
const _local = {
  'KANAME_ESI_SSO_CLIENT_ID': 'synthetic-stack-client',
  'KANAME_ESI_SSO_CLIENT_SECRET': _secret,
  'KANAME_ESI_SSO_REDIRECT_URI': '$stackOrigin$_callback',
  'KANAME_ESI_SSO_ALLOW_LOCAL_HTTP': 'true',
  'KANAME_ESI_VAULT_KEY': _vault,
  'KANAME_ESI_SCOPE_POLICY': '{"revision":1,"enabledModules":["personalSkills"],"classes":{"characterSkills":"required"}}',
};

Future<void> _recreateServer([Map<String, String>? config]) async {
  final result = await compose([
    'up',
    '--detach',
    '--wait',
    '--force-recreate',
    '--no-deps',
    'server',
  ], environment: config);
  expect(result.exitCode, 0, reason: 'The server should become ready');
  await waitUntilReady();
}

Future<void> _notAvailable() async {
  final answer = await http('GET', '$_callback?code=$_browserCode');
  expect(answer.status, anyOf(400, 404));
  expect(answer.body, isNot(contains(_browserCode)));
  expect((await http('GET', '/readyz')).status, 200);
  final client = Client('$stackOrigin/api/');
  try {
    expect((await client.staticData.status()).adminConfigured, isFalse);
  } finally {
    client.close();
  }
}

Map<String, String> _cookieCall({
  String? origin = _origin,
  bool marker = true,
  String reference = _referenceSentinel,
}) => {
  'cookie': '$_cookieName=$_sessionSentinel',
  'x-kaname-session': reference,
  'origin': ?origin,
  if (marker) 'x-serverpod-auth-mode': 'cookie',
};

/// Issues a live session for [_sessionSentinel] straight into the stack's
/// database and returns its reference.
///
/// The stack cannot reach CCP, so a sign-in cannot mint one. The rows are the
/// ones the server would write: the character, its account, and the session
/// with the cookie's digest and reference.
Future<String> _seedLiveSession() async {
  const digest =
      "encode(sha256(convert_to('$_sessionSentinel', 'UTF8')), 'hex')";
  await psql(
    'INSERT INTO esi_identity ("characterId", owner, "characterName", blocked)'
    " VALUES (90000001, 'stack-owner', 'Stack Pilot', false)",
  );
  await psql(
    'INSERT INTO member_account ("mainIdentityId") '
    'SELECT id FROM esi_identity WHERE "characterId" = 90000001',
  );
  await psql(
    'UPDATE esi_identity SET "accountId" = '
    '(SELECT id FROM member_account WHERE "mainIdentityId" = esi_identity.id) '
    'WHERE "characterId" = 90000001',
  );
  final reference = await psql(
    'INSERT INTO esi_session (digest, ref, "identityId", "accountId", '
    '"expiresAt") '
    'SELECT $digest, '
    "substr(encode(sha256(convert_to('kaname-session-ref-v1' || chr(10) || "
    "$digest, 'UTF8')), 'hex'), 1, 32), "
    "id, \"accountId\", (now() at time zone 'utc') + interval '1 day' "
    'FROM esi_identity WHERE "characterId" = 90000001 RETURNING ref',
  );
  return reference.split('\n').first.trim();
}

/// Removes what [_seedLiveSession] wrote, sessions first.
Future<void> _removeLiveSession() async {
  await psql(
    'DELETE FROM esi_session WHERE "identityId" IN '
    '(SELECT id FROM esi_identity WHERE "characterId" = 90000001)',
  );
  await psql(
    'UPDATE esi_identity SET "accountId" = NULL WHERE "characterId" = 90000001',
  );
  await psql(
    'DELETE FROM member_account WHERE "mainIdentityId" IN '
    '(SELECT id FROM esi_identity WHERE "characterId" = 90000001)',
  );
  await psql('DELETE FROM esi_identity WHERE "characterId" = 90000001');
}

Future<int> _viewer(Map<String, String> headers) async => (await httpRaw(
  'POST',
  '/auth/esi/viewer',
  headers: headers,
  body: '{}',
)).status;

void main() {
  const timeout = Timeout(Duration(minutes: 8));

  test('Browser returns to a configured self-host', () async {
    addTearDown(_recreateServer);
    await _recreateServer(_local);
    final answer = await httpRaw('GET', '$_callback?code=$_browserCode');
    expect(answer.status, 400);
    expect(answer.headers['referrer-policy'], ['no-referrer']);
    expect(answer.headers['cache-control'], ['no-store']);
    expect(utf8.decode(answer.bytes), isNot(contains(_browserCode)));
    final stopped = await compose(['stop', 'server']);
    expect(stopped.exitCode, 0);
    final proxyFailure = await http('GET', '$_callback?code=$_browserCode');
    expect(proxyFailure.status, 502);
    expect(proxyFailure.body.contains(_browserCode), isFalse);
    final logs = await compose(['logs', '--no-color', 'caddy', 'server']);
    expect(logs.exitCode, 0);
    for (final value in [_browserCode, _secret, _vault]) {
      expect(logs.output.contains(value), isFalse);
    }
  }, timeout: timeout);

  test('callback headers with a cookie', () async {
    addTearDown(_recreateServer);
    await _recreateServer(_local);
    final answer = await httpRaw(
      'GET',
      '$_callback?code=$_browserCode',
      headers: _cookieCall(),
    );
    expect(answer.status, 400);
    expect(answer.headers['referrer-policy'], ['no-referrer']);
    expect(answer.headers['cache-control'], ['no-store']);
    final text = utf8.decode(answer.bytes) + jsonEncode(answer.headers);
    for (final value in [_sessionSentinel, _referenceSentinel]) {
      expect(text, isNot(contains(value)));
    }
  }, timeout: timeout);

  test('cookie-mode refusals with a live cookie', () async {
    addTearDown(_recreateServer);
    addTearDown(_removeLiveSession);
    await _recreateServer(_local);
    final reference = await _seedLiveSession();
    // The same request a signed-in tab sends succeeds through the proxy, so
    // each refusal below is the server's answer to what is wrong with it.
    expect(await _viewer(_cookieCall(reference: reference)), 200);
    // Another site's origin, no origin, no marker and a bearer beside the
    // cookie are not authenticated by the live cookie.
    expect(
      await _viewer(
        _cookieCall(origin: 'http://evil.example', reference: reference),
      ),
      400,
    );
    expect(await _viewer(_cookieCall(origin: null, reference: reference)), 401);
    expect(
      await _viewer(_cookieCall(marker: false, reference: reference)),
      401,
    );
    expect(
      await _viewer({
        ..._cookieCall(reference: reference),
        'authorization': 'Bearer $_otherBearer',
      }),
      401,
    );
    // The reference names a session other than the cookie's.
    expect(await _viewer(_cookieCall()), 409);
    // The live session is untouched by the refusals.
    expect(await _viewer(_cookieCall(reference: reference)), 200);
  }, timeout: timeout);

  test('the proxy logs no cookie', () async {
    addTearDown(_recreateServer);
    await _recreateServer(_local);
    final headers = _cookieCall();
    expect((await httpRaw('GET', '/livez', headers: headers)).status, 200);
    expect(await _viewer(headers), 409);
    expect((await compose(['stop', 'server'])).exitCode, 0);
    final failure = await httpRaw(
      'POST',
      '/auth/esi/viewer',
      headers: headers,
      body: '{}',
    );
    expect(failure.status, 502);
    // A browser's callback that the proxy cannot forward carries a one-time
    // authorisation code and the attempt's state in its query.
    final callback = await httpRaw(
      'GET',
      '$_callback?code=$_browserCode&state=$_stateSentinel',
      headers: headers,
    );
    expect(callback.status, 502);
    final logs = await compose(['logs', '--no-color', 'caddy']);
    expect(logs.exitCode, 0);
    for (final value in [
      _sessionSentinel,
      _referenceSentinel,
      _browserCode,
      _stateSentinel,
      '$_callback?',
    ]) {
      expect(logs.output.contains(value), isFalse, reason: value);
    }
  }, timeout: timeout);

  test('Callback cannot be processed', () async {
    addTearDown(_recreateServer);
    await _recreateServer({..._local, 'KANAME_ESI_SSO_CLIENT_ID': ''});
    await _notAvailable();
  }, timeout: timeout);

  test('Owner uses the loopback stack without TLS', () async {
    addTearDown(_recreateServer);
    await _recreateServer(_local);
    final acceptedOrigin = await http('POST', _callback);
    expect(acceptedOrigin.status, 405);
    final client = HttpClient();
    addTearDown(() => client.close(force: true));
    final differentOrigin = await client.postUrl(
      Uri.parse('http://127.0.0.1$_callback'),
    );
    differentOrigin.headers.set('x-forwarded-host', 'localhost');
    final response = await differentOrigin.close();
    expect(response.statusCode, 400);
    await response.drain<void>();
  }, timeout: timeout);

  test('Plain HTTP is configured for a non-local host', () async {
    addTearDown(_recreateServer);
    await _recreateServer({
      ..._local,
      'KANAME_ESI_SSO_REDIRECT_URI': 'http://kaname.example$_callback',
    });
    await _notAvailable();
  }, timeout: timeout);

  test('Fully configured opt-in', () async {
    final result = await compose(
      ['config', '--format', 'json'],
      envFile: '/dev/null',
      environment: {
        'POSTGRES_PASSWORD': 'test',
        'REDIS_PASSWORD': 'test',
        'SERVERPOD_SERVICE_SECRET': 'test',
        ..._local,
      },
    );
    expect(result.exitCode, 0);
    final config = jsonDecode(result.output) as Map<String, Object?>;
    final services = config['services']! as Map<String, Object?>;
    for (final entry in services.entries) {
      final service = entry.value! as Map<String, Object?>;
      final environment = service['environment'] as Map<String, Object?>? ?? {};
      for (final variable in _local.entries) {
        expect(
          environment[variable.key],
          entry.key == 'server' ? variable.value : isNull,
          reason: '${entry.key}: ${variable.key}',
        );
      }
      final build = jsonEncode(service['build']);
      expect(build.contains(_secret) || build.contains(_vault), isFalse);
    }
  });

  test('Missing registration or vault key', () async {
    addTearDown(_recreateServer);
    await _recreateServer({..._local, 'KANAME_ESI_VAULT_KEY': ''});
    await _notAvailable();
  }, timeout: timeout);
}
