import 'dart:io';

import 'package:serverpod/serverpod.dart';
// `internalSession` is in an extension that serverpod.dart does not export; it
// is the session that stays open until shutdown, which the bus needs.
// ignore: implementation_imports
import 'package:serverpod/src/server/serverpod.dart'
    show ServerpodInternalMethods;

import '../realtime/server_clock.dart';
import '../realtime/serverpod_realtime_bus.dart';
import '../static_data/admission_connection_attempt.dart';
import '../static_data/postgres_connection_settings.dart';
import '../static_data/postgres_settings_resolver.dart';
import 'privacy_scope.dart';
import 'settlement_gate.dart';

/// Builds the process's [SettlementGate] and installs the scoped publisher
/// for [pod] (design D4, "After a restart").
///
/// The gate starts closed with one pending outcome for the whole process, so
/// call this before the pod registers endpoints and starts listening: no
/// scoped stream can be admitted until [SettlementGate.start] has run, after
/// the pod has started, and the boot watermark has passed. The gate's
/// connection settings are resolved on its first attempt, because an embedded
/// database only answers once the pod has started. Shutdown stops the gate,
/// which cancels its retry timer and closes its connection.
///
/// No production scoped topic exists yet, so the publisher posts on
/// [scopedTestTopic]; the first change that adds a scoped topic replaces it.
/// [clock] and [attemptEnded] let a test drive the retry schedule.
SettlementGate bindScopedDelivery(
  Serverpod pod, {
  ServerClock clock = const SystemClock(),
  void Function()? attemptEnded,
}) {
  void log(String message) => stderr.writeln('privacy: $message');
  PostgresConnectionSettings? settings;
  final gate = SettlementGate(
    open: () async {
      settings ??= await pod.withSession(
        resolveWorkerPostgresSettings,
        enableLogging: false,
      );
      return openAdmissionConnection(
        settings!,
        applicationName: 'kaname-settlement-gate',
      );
    },
    clock: clock,
    log: (_, message) => log(message),
    attemptEnded: attemptEnded,
  );
  ScopedWakes.install(
    pod,
    ScopedWakes(
      bus: ServerpodRealtimeBus(pod.internalSession, log: log),
      topic: scopedTestTopic,
      gate: gate,
      log: log,
    ),
  );
  pod.experimental.shutdownTasks.addTask('settlement-gate', () async {
    gate.stop();
  });
  return gate;
}
