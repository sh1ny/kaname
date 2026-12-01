import 'package:kaname_client/kaname_client.dart' as api;
import 'package:kaname_server/src/esi/sso_sessions.dart';
import 'package:serverpod/serverpod.dart';

import 'test_access.dart';

const staticDataTestBearer = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
const _character = 700000;
final _fixtures = Expando<Future<AuthenticationInfo?>>();

Future<AuthenticationInfo?> staticDataTestAuthentication(
  Session session,
  String bearer,
) async {
  if (bearer != staticDataTestBearer) return null;
  final pod = session.serverpod;
  return _fixtures[pod] ??= pod.withSession((owner) async {
    await addTestSigner(
      owner,
      character: _character,
      digest: ssoDigest(bearer),
    );
    final sessions = SsoSessions.forPod(pod)!;
    return sessions.authenticate(owner, bearer);
  }, enableLogging: false);
}

api.Client staticDataTestClient(String url, {bool admin = true}) =>
    api.Client(url)..authKeyProvider = admin ? const _TestBearer() : null;

final class _TestBearer implements api.ClientAuthKeyProvider {
  const _TestBearer();

  @override
  Future<String> get authHeaderValue async =>
      api.wrapAsBearerAuthHeaderValue(staticDataTestBearer);
}
