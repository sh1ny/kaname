import 'package:http/http.dart' as http;
import 'package:kaname_esi_scheduler/kaname_esi_scheduler.dart';
import 'package:kaname_esi_sso/kaname_esi_sso.dart';
import 'package:kaname_esi_vault/kaname_esi_vault.dart';
import 'package:serverpod/serverpod.dart';

import '../network/trusted_proxies.dart';
import 'member_roster_store.dart';
import 'organisation_labels.dart';
import 'server_esi_runtime.dart';
import 'server_esi_vault.dart';
import 'server_sso_grants.dart';
import 'sso_cookie_request.dart';
import 'sso_handoff.dart';
import 'sso_route.dart';
import 'sso_sessions.dart';
import 'sso_skills.dart';

/// Production SSO for one main-isolate Serverpod instance (ADR 0017).
final class ServerSso {
  ServerSso._(this.sessions, this.grants, this.vault, this.route);

  static final _instances = Expando<ServerSso>();
  static final _id = RegExp(r'^[A-Za-z0-9_-]{1,128}$');
  static final _positiveId = RegExp(r'^[1-9][0-9]{0,18}$');

  /// The installed SSO runtime, or null when the operator has disabled it.
  static ServerSso? of(Serverpod pod) => _instances[pod];

  /// The live Kaname session store, independent of CCP access scopes.
  final SsoSessions sessions;

  /// Policy and generation checks for ESI requests.
  final ServerSsoGrants grants;

  /// The encrypted server credential vault.
  final EsiTokenVault vault;

  /// The confidential callback and browser confirmation routes.
  final SsoRoute route;

  /// The cookie settings Serverpod needs for the registered callback.
  ///
  /// The `__Host-kaname-session` cookie and the allowed origins come from the
  /// origin of the registered callback, so Serverpod refuses a call from any
  /// other origin and reads the session from the cookie only for the app's
  /// own. An unusable callback leaves the configuration unchanged: SSO is then
  /// disabled and no cookie is read (design D1).
  static ServerpodConfig Function(ServerpodConfig) webSessionConfig(
    Map<String, String> env,
  ) => switch (_redirect(env)) {
    final redirect? => (config) => SsoCookieRequest.configure(
      config,
      origin: redirect.origin,
    ),
    null => (config) => config,
  };

  /// The registered callback when it has the shape the install requires.
  ///
  /// Plain HTTP counts only as the exact `http://localhost` callback with the
  /// local-development opt-in.
  static Uri? _redirect(Map<String, String> env) {
    final redirect = Uri.tryParse(env['KANAME_ESI_SSO_REDIRECT_URI'] ?? '');
    final localhost = env['KANAME_ESI_SSO_ALLOW_LOCAL_HTTP'] == 'true';
    if (redirect == null ||
        !redirect.hasAuthority ||
        redirect.host.isEmpty ||
        redirect.hasQuery ||
        redirect.hasFragment ||
        redirect.userInfo.isNotEmpty ||
        redirect.path != '/auth/esi/callback' ||
        (redirect.scheme != 'https' &&
            !(localhost &&
                redirect.toString() == 'http://localhost/auth/esi/callback'))) {
      return null;
    }
    return redirect;
  }

  /// Installs SSO before the API listener starts. Bad config fails closed.
  static ServerSso? install(
    Serverpod pod,
    Map<String, String> env, {
    required ServerEsiRuntime Function() esiRuntime,
    Future<void> Function(int identityId)? afterFirstIdentity,
  }) {
    final id = env['KANAME_ESI_SSO_CLIENT_ID'];
    final secret = env['KANAME_ESI_SSO_CLIENT_SECRET'];
    final redirect = _redirect(env);
    final localhost = env['KANAME_ESI_SSO_ALLOW_LOCAL_HTTP'] == 'true';
    if (id == null ||
        !_id.hasMatch(id) ||
        secret == null ||
        secret.isEmpty ||
        secret.length > 512 ||
        redirect == null) {
      pod.server.addMiddleware(SsoRoute.disabledMiddleware);
      return null;
    }
    final now = DateTime.now;
    final sessions = SsoSessions(
      bootstrapCharacters: _bootstrapCharacters(
        env['KANAME_ESI_SSO_ADMIN_CHARACTERS'],
      ),
      afterFirstIdentity: afterFirstIdentity,
    );
    final registration = CcpConfidential(id, redirect, secret);
    final client = http.Client();
    final oauth = CcpOAuth(client, now: now);
    final verifier = CcpJwtVerifier(now: now, loadKeys: oauth.loadSigningKeys);
    late final ServerSsoGrants grants;
    final ServerEsiVault serverVault;
    try {
      serverVault = createServerEsiVault(
        pod,
        readKey: () => env['KANAME_ESI_VAULT_KEY'],
        now: now,
        refresh: (authorization, token) => pod.withSession(
          (s) => grants.refresh(s, authorization, token),
          enableLogging: false,
        ),
      );
    } on VaultKeyConfigurationException {
      client.close();
      pod.server.addMiddleware(SsoRoute.disabledMiddleware);
      return null;
    }
    grants = ServerSsoGrants(
      sessions: sessions,
      gate: sessions.gate,
      policy: ScopePolicy.parse(env['KANAME_ESI_SCOPE_POLICY']),
      vault: serverVault,
      oauth: oauth,
      verifier: verifier,
      registration: registration,
    );
    final vault = serverVault.vault;
    final esi =
        pod.config.redis?.enabled == true &&
            (pod.getPassword('serviceSecret')?.isNotEmpty ?? false)
        ? esiRuntime()
        : null;
    MemberRosterStore.install(
      pod,
      grants.policy,
      esi == null
          ? null
          : OrganisationLabels.forClient(
              esi.client(EsiPriority.interactive),
              now: now,
            ),
    );
    final route = SsoRoute(
      registration: registration,
      allowLocalHttp: localhost,
      trustedProxies: readTrustedProxies(env),
      oauth: oauth,
      verifier: verifier,
      sessions: sessions,
      now: now,
      grants: grants,
      handoff: SsoHandoff(
        sessions: sessions,
        vault: vault,
        now: now,
        grants: grants,
      ),
      skills: ServerSsoSkills(
        sessions: sessions,
        grants: grants,
        vault: vault,
        clientId: id,
        client: esi == null
            ? null
            : (principal) =>
                  esi.client(EsiPriority.interactive, principal: principal),
      ),
      withSession: <T>(Future<T> Function(Session) action) =>
          pod.withSession<T>(action, enableLogging: false),
    );
    pod.server.addMiddleware(route.middleware);
    sessions.bind(pod);
    final runtime = ServerSso._(sessions, grants, vault, route);
    _instances[pod] = runtime;
    return runtime;
  }

  /// Serverpod invokes this only for an incoming, origin-matched session.
  Future<AuthenticationInfo?> authenticate(
    Session session,
    String bearer,
  ) async {
    if (!route.acceptsRpcSession(session, bearer: bearer)) return null;
    return sessions.authenticate(session, bearer);
  }

  static Set<int> _bootstrapCharacters(String? setting) {
    if (setting == null || setting.isEmpty || setting.length > 4096) {
      return const {};
    }
    final ids = <int>{};
    for (final item in setting.split(',')) {
      final text = item.trim();
      final id = _positiveId.hasMatch(text)
          ? int.tryParse(text, radix: 10)
          : null;
      if (id == null) return const {};
      ids.add(id);
    }
    return ids;
  }
}
