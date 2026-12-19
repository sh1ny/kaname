// The production start path (`serve`) builds the settlement gate closed,
// before the pod registers endpoints or listens, and opens it only when every
// transaction older than the boot watermark has settled (design D4, "After a
// restart"). The retry schedule runs on an injected clock; nothing waits for
// a duration, and the only real-time limit is the hang guard.
@Tags(['settlement-gate'])
library;

import 'dart:async';

import 'package:kaname_core/kaname_core.dart';
import 'package:kaname_server/server.dart' show serve;
import 'package:kaname_server/src/generated/serverpod.dart';
import 'package:kaname_server/src/privacy/privacy_scope.dart';
import 'package:kaname_server/src/privacy/settlement_gate.dart';
import 'package:kaname_server/src/static_data/admission_connection_attempt.dart';
import 'package:kaname_server/src/static_data/postgres_settings_resolver.dart';
import 'package:postgres/postgres.dart' as pg;
import 'package:test/test.dart';

import '../support/announcer_support.dart';
import '../support/scoped_fixture.dart';
import '../support/scratch_database.dart';

void main() {
  test('a pod started through serve refuses a scoped admission until the boot '
      'watermark passes, then admits', () async {
    final run = await _start();
    final pair = (0, DataClass.charactersAndAlts);
    final stream = _Stream();
    expect(
      run.gate.admit(pair, stream),
      isNull,
      reason: 'the gate is closed before startup has finished',
    );
    await run.openOldTransaction();
    await run.finishStartup();
    expect(run.gate.watermarkAttempts, 1);
    expect(
      run.gate.admit(pair, stream),
      isNull,
      reason: 'an older transaction is still open',
    );

    await run.old.execute('COMMIT');
    run.clock.elapse(run.gate.retryEvery);
    await run.gate.untilOpen(pair);
    expect(run.gate.admit(pair, stream), isNotNull);
  }, timeout: scopedHangGuard);

  test('shutdown cancels the gate\'s retry timer', () async {
    final run = await _start();
    await run.openOldTransaction();
    await run.finishStartup();
    expect(run.clock.activeTimers, 1, reason: 'the retry is scheduled');

    await run.pod.shutdown(exitProcess: false);
    expect(run.clock.activeTimers, 0);
  }, timeout: scopedHangGuard);
}

/// A pod started through `serve`, held after its listener binds.
Future<_Run> _start() async {
  final database = await ScratchDatabase.create();
  addTearDown(database.drop);
  final clock = FakeClock();
  final ended = Ticks();
  final pod = _HeldPod(
    ['--mode', 'test', '--apply-migrations'],
    configOverride: (config) => config.copyWith(
      database: (config.database! as PostgresDatabaseConfig).withName(
        database.name,
      ),
    ),
  );
  final served = serve(pod, scopedClock: clock, scopedAttemptEnded: ended.tick);
  addTearDown(() async {
    if (!pod.hold.isCompleted) pod.hold.complete();
    await served;
    await pod.shutdown(exitProcess: false);
  });
  await pod.listening.future;
  final session = await pod.createSession(enableLogging: false);
  addTearDown(session.close);
  return _Run(
    pod: pod,
    served: served,
    clock: clock,
    ended: ended,
    gate: ScopedWakes.of(session)!.gate,
  );
}

final class _Run {
  _Run({
    required this.pod,
    required this.served,
    required this.clock,
    required this.ended,
    required this.gate,
  });

  final _HeldPod pod;
  final Future<void> served;
  final FakeClock clock;
  final Ticks ended;
  final SettlementGate gate;
  late final pg.Connection old;

  /// Opens a transaction older than the boot watermark and leaves it open:
  /// the previous process's leftover.
  Future<void> openOldTransaction() async {
    final settings = await pod.withSession(
      resolveWorkerPostgresSettings,
      enableLogging: false,
    );
    old = await openAdmissionConnection(
      settings,
      applicationName: 'kaname-test-old-process',
    );
    addTearDown(old.close);
    await old.execute('BEGIN');
    await old.execute('SELECT pg_current_xact_id()');
  }

  /// Ends the held startup and waits until the boot attempt has polled once.
  Future<void> finishStartup() async {
    pod.hold.complete();
    await served;
    expect(
      gate.attempting || gate.polls > 0,
      isTrue,
      reason: 'serve starts the gate once the pod has started',
    );
    while (gate.polls < 1 || gate.attempting) {
      await ended.atLeast(ended.count + 1);
    }
  }
}

final class _Stream implements GatedStream {
  @override
  void lose(StreamLoss loss) {}
}

final class _HeldPod extends Serverpod {
  _HeldPod(super.args, {super.configOverride});

  final Completer<void> listening = Completer<void>();
  final Completer<void> hold = Completer<void>();

  @override
  Future<void> start({bool runInGuardedZone = true}) async {
    await super.start(runInGuardedZone: false);
    listening.complete();
    await hold.future;
  }
}
