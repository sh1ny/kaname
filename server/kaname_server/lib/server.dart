import 'dart:io';

import 'package:kaname_esi_scheduler/kaname_esi_scheduler.dart'
    show EsiPriority;
import 'package:meta/meta.dart' show visibleForTesting;

import 'src/access_control/access_control_ingress.dart';
import 'src/affiliation/affiliation_runtime.dart';
import 'src/esi/esi_affiliation_lookup.dart';
import 'src/esi/member_roster_endpoint.dart';
import 'src/esi/server_esi_runtime.dart';
import 'src/esi/server_sso.dart';
import 'src/generated/serverpod.dart';
import 'src/kaname_serverpod.dart';
import 'src/network/trusted_proxies.dart';
import 'src/privacy/privacy_scope.dart';
import 'src/privacy/privacy_threshold.dart';
import 'src/privacy/scoped_binding.dart';
import 'src/realtime/server_clock.dart';
import 'src/sharing/sharing_policy_store.dart';
import 'src/static_data/bundle_announcement_runtime.dart';
import 'src/static_data/bundle_announcer_start.dart';
import 'src/static_data/bundle_route.dart';
import 'src/static_data/report_route.dart';
import 'src/static_data/static_data_access.dart';
import 'src/static_data/static_data_start.dart';

/// Starts the Serverpod server with the generated protocol and endpoints.
///
/// After the server has started, the monolith role in the development,
/// staging and production run modes starts its static-data work: the compute
/// worker, the daily build check's schedule and, when one is due (no active
/// build, say), a check (design D6, D8). The check runs detached, so
/// requests are served meanwhile. The bundle announcer starts in every run
/// mode, before the static-data work, so the first announcement is installed
/// as soon as the database answers (D4, C29); its 19-second limit is armed
/// before the server starts, because the API listener accepts subscriptions
/// before `pod.start()` returns. The bundle and report routes are registered
/// before the server starts, when the API listener still takes middleware.
Future<void> run(List<String> args) {
  final environment = Platform.environment;
  final pod = KanameServerpod(
    args,
    environment: environment,
    configOverride: ServerSso.webSessionConfig(environment),
    authenticationHandler: (session, bearer) async =>
        ServerSso.of(session.serverpod)?.authenticate(session, bearer),
  );
  configureKanameEsi(
    pod,
    environment,
    serviceSecret: pod.getPassword('serviceSecret'),
  );
  return serve(pod);
}

/// Binds SSO and affiliation before listening, sharing one ESI scheduler.
///
/// [serviceSecret] is the resolved Serverpod password. Without a usable
/// scheduler, affiliation does not register work; SSO keeps its own gate.
/// [createRuntime] replaces the exchange port in integration tests without
/// changing the startup gates, scheduler context, or shutdown ordering.
void configureKanameEsi(
  Serverpod pod,
  Map<String, String> environment, {
  required String? serviceSecret,
  ServerEsiRuntime Function()? createRuntime,
}) {
  ServerEsiRuntime? esi;
  ServerEsiRuntime openEsi() => esi ??=
      createRuntime?.call() ??
      ServerEsiRuntime.forPod(
        pod,
        userAgent: 'Kaname/0.0.1 (+https://github.com/sh1ny/kaname)',
        onStateFailure: () =>
            stderr.writeln('esi: scheduler state unavailable'),
      );
  final AffiliationRuntime? affiliation;
  switch (affiliationAvailability(pod.config, pod.runMode, serviceSecret)) {
    case AffiliationAvailability.inactive:
      affiliation = null;
    case AffiliationAvailability.missingScheduler:
      stderr.writeln(
        'affiliation: Redis or service secret not configured; refresh disabled',
      );
      affiliation = null;
    case AffiliationAvailability.enabled:
      final client = openEsi().client(EsiPriority.sync, poll: true);
      affiliation = AffiliationRuntime.bind(
        pod,
        lookup: (ids) => lookupAffiliation(
          BackgroundWork.start(BackgroundJob.affiliationSweep),
          client,
          ids,
        ),
        report: stderr.writeln,
      );
  }
  ServerSso.install(
    pod,
    environment,
    esiRuntime: openEsi,
    afterFirstIdentity: affiliation?.enqueueFirstKnown,
  );
  if (esi case final runtime?) {
    pod.experimental.shutdownTasks.addTask('esi-runtime', runtime.close);
  }
}

/// Wires the bundle route and announcer into [pod], starts it, then starts
/// the announcer and the static-data work, as [run] does for its pod.
///
/// [run] builds its pod from the command line; tests pass one built for
/// them, so they exercise this same order (C29).
/// Refuses to start with a database pool smaller than 16 connections (D28),
/// or with an entry of `KANAME_TRUSTED_PROXIES` that is not an IP address
/// or CIDR range: the [TrustedProxiesError] names it. Also refuses a
/// `KANAME_PRIVACY_MINIMUM_MEMBERS` that is not a whole number of at least 5,
/// with a [StateError] naming the setting; unset or empty means 5.
///
/// Both settings come from [environment], which defaults to the process
/// environment; tests pass their own so they never change the process's.
Future<void> serve(
  Serverpod pod, {
  @visibleForTesting Map<String, String>? environment,
  @visibleForTesting ServerClock scopedClock = const SystemClock(),
  @visibleForTesting void Function()? scopedAttemptEnded,
}) async {
  final maxConnections =
      pod.config.database?.maxConnectionCount ??
      DatabaseConfig.defaultMaxConnectionCount;
  if (maxConnections < 16) {
    throw StateError(
      'maxConnectionCount must be at least 16 (configured: $maxConnections)',
    );
  }
  final settings = environment ?? Platform.environment;
  bundleAnnouncementRuntime.trustedProxies = readTrustedProxies(settings);
  readPrivacyThreshold(settings).bind(pod);
  // Closed until its boot watermark passes, and built before any endpoint or
  // listener exists, so no scoped stream can be admitted first (D4).
  final scoped = bindScopedDelivery(
    pod,
    clock: scopedClock,
    attemptEnded: scopedAttemptEnded,
  );

  final announcer = buildBundleAnnouncer(pod);
  pod.server.addMiddleware(MemberRosterIngress().middleware);
  pod.server.addMiddleware(AccessControlIngress().middleware);
  // After both guards, so the session lookup never runs ahead of their limits.
  if (ServerSso.of(pod) case final sso?) {
    pod.server.addMiddleware(sso.route.staleSession);
  }
  pod.server.addMiddleware(BundleRoute(announcer: announcer).middleware);
  pod.server.addMiddleware(
    ReportRoute(read: () => StaticDataAccess.forPod(pod).report.read())
        .middleware,
  );
  // The API listener accepts subscriptions before pod.start() returns, while
  // later startup work can still wait on the database; the first
  // announcement's limit runs from before that (C29).
  announcer.armFirstInstall();
  await pod.start();
  scoped.start();
  await SharingPolicyStore.forPod(pod)?.importAtStart(pod);
  StaticDataAccess.forPod(pod);
  startBundleAnnouncer(pod, announcer);
  startStaticData(pod);
  await scheduleEsiCallLogPrune(pod);
  if (ServerSso.of(pod) != null) await _scheduleSsoSessionPrune(pod);
}

const _esiCallLogPruneId = 'kaname-esi-call-log-prune';

/// Registers the bounded recurring sweep on the monolith outside test mode.
Future<void> scheduleEsiCallLogPrune(Serverpod pod) async {
  if (pod.runMode == 'test' || pod.config.role.name != 'monolith') return;
  try {
    await pod.futureCalls.cancel(_esiCallLogPruneId);
    await pod.futureCalls
        .callRecurring(identifier: _esiCallLogPruneId)
        .cron('* * * * *')
        .esiCallLogPruneCall
        .run();
  } on Exception {
    stderr.writeln('esi-call-log: could not schedule pruning');
  }
}

Future<void> _scheduleSsoSessionPrune(Serverpod pod) async {
  if (pod.runMode == 'test' || pod.config.role.name != 'monolith') return;
  const id = 'kaname-esi-session-prune';
  try {
    await pod.futureCalls.cancel(id);
    await pod.futureCalls
        .callRecurring(identifier: id)
        .cron('* * * * *')
        .ssoSessionPruneCall
        .run();
  } on Exception {
    stderr.writeln('esi-sso: could not schedule session pruning');
  }
}
