import 'dart:async';

import 'package:kaname_core/kaname_core.dart';
import 'package:kaname_server/src/generated/protocol.dart';
import 'package:kaname_server/src/privacy/catalogue.dart';
import 'package:kaname_server/src/privacy/privacy_scope.dart';
import 'package:kaname_server/src/privacy/settlement_gate.dart';
import 'package:kaname_server/src/static_data/admission_connection_attempt.dart';
import 'package:kaname_server/src/static_data/postgres_connection_settings.dart';
import 'package:kaname_server/src/static_data/postgres_settings_resolver.dart';
import 'package:postgres/postgres.dart' as pg;
import 'package:serverpod/serverpod.dart';
import 'package:test/test.dart';

import 'announcer_support.dart';
import 'cookie_session_pod.dart';
import 'observe_postgres_lock.dart';

/// Only a hang guard: nothing in the scoped tests is timed.
const scopedHangGuard = Timeout(Duration(minutes: 3));

/// What a stream sent, in order, readable one value at a time.
final class Inbox<T> {
  /// Listens to [stream] now.
  Inbox(Stream<T> stream) {
    _subscription = stream.listen(
      (value) {
        _values.add(value);
        _wake();
      },
      onDone: () {
        closed = true;
        _wake();
      },
    );
  }

  late final StreamSubscription<T> _subscription;
  final List<T> _values = [];
  int _read = 0;
  Completer<void>? _waiting;

  /// Cancels the subscription, as a client that disconnects does.
  Future<void> cancel() => _subscription.cancel();

  /// Pauses the subscription, as a slow client does.
  void pause() => _subscription.pause();

  /// Resumes the subscription.
  void resume() => _subscription.resume();

  /// Whether the stream has ended.
  bool closed = false;

  /// Every value that has arrived so far.
  List<T> get arrived => List.unmodifiable(_values);

  void _wake() {
    final waiting = _waiting;
    _waiting = null;
    waiting?.complete();
  }

  /// The next value not yet taken; waits for it, or fails if the stream ends.
  Future<T> next() async {
    while (_read >= _values.length) {
      if (closed) fail('The stream ended before the next value.');
      await (_waiting ??= Completer<void>()).future;
    }
    return _values[_read++];
  }

  /// Waits for the stream to end.
  Future<void> untilClosed() async {
    while (!closed) {
      await (_waiting ??= Completer<void>()).future;
    }
  }
}

/// A one-shot event a test releases.
final class Barrier {
  /// Creates a barrier that the test's teardown releases, so a failed test
  /// never leaves code held.
  Barrier() {
    addTearDown(release);
  }

  final _reached = Completer<void>();
  final _released = Completer<void>();

  /// Called by the code under test: signals arrival and waits for release.
  Future<void> hold() {
    if (!_reached.isCompleted) _reached.complete();
    return _released.future;
  }

  /// Completes when the code under test has reached the barrier.
  Future<void> get reached => _reached.future;

  /// Lets the held code continue.
  void release() {
    if (!_released.isCompleted) _released.complete();
  }
}

/// A bus that counts live subscriptions and can fail a publish.
final class SpyBus implements RealtimeBus {
  /// Wraps [inner].
  SpyBus(this.inner);

  /// The bus underneath.
  final RealtimeBus inner;

  /// How many subscriptions are listening now.
  int active = 0;

  /// Whether the next [publish] throws.
  bool failPublish = false;

  /// Whether [publish] throws for one message.
  bool Function(Object? message)? failFor;

  /// Every message published through this bus, successful or not.
  final List<Object?> published = [];

  @override
  Future<void> publish<T>(Topic<T> topic, T message) async {
    published.add(message);
    if (failPublish || (failFor?.call(message) ?? false)) {
      throw StateError('publish failed');
    }
    await inner.publish(topic, message);
  }

  @override
  Stream<T> subscribe<T>(Topic<T> topic) {
    StreamSubscription<T>? subscription;
    late final StreamController<T> controller;
    controller = StreamController<T>(
      onListen: () {
        active++;
        subscription = inner
            .subscribe(topic)
            .listen(controller.add, onDone: controller.close);
      },
      onCancel: () {
        active--;
        return subscription?.cancel();
      },
    );
    return controller.stream;
  }
}

/// One server with sessions, a bus, a settlement gate and its publisher.
final class ScopedFixture {
  /// The log lines the stream, the publisher, the gate and the bus wrote.
  final List<String> logs = [];

  /// The injected clock of the gate.
  final FakeClock clock = FakeClock();

  /// The bus every stream listens to.
  late final SpyBus bus = SpyBus(InMemoryRealtimeBus(log: logs.add));

  /// The server and its sessions.
  late final CookiePod cookies;

  /// The gate under test.
  late SettlementGate gate;

  /// The publisher installed on the server.
  late final ScopedWakes wakes;

  /// The settings of the scratch database.
  late final PostgresConnectionSettings settings;

  /// How many connections the gate opened.
  int opens = 0;

  /// Runs before the gate opens a connection; may throw to fail the attempt.
  Future<void> Function()? beforeOpen;

  /// The session the streams read through.
  late final Session session;

  /// How many attempts of any gate of this fixture have ended.
  final Ticks ended = Ticks();

  /// A gate on the injected clock, closed until it settles its boot outcome.
  SettlementGate newGate() {
    final gate = SettlementGate(
      open: () async {
        opens++;
        await beforeOpen?.call();
        return connect('kaname-test-gate');
      },
      clock: clock,
      log: (_, message) => logs.add('gate: $message'),
      attemptEnded: ended.tick,
    );
    addTearDown(gate.stop);
    return gate;
  }

  /// Waits until [target] has no attempt in flight.
  Future<void> untilIdle([SettlementGate? target]) async {
    final gate = target ?? this.gate;
    while (gate.attempting) {
      await ended.atLeast(ended.count + 1);
    }
  }

  /// Starts the server, the gate and the publisher.
  ///
  /// With [settle] the gate's boot outcome is settled before this returns.
  Future<void> start({bool settle = true}) async {
    cookies = await CookiePod.start();
    addTearDown(cookies.stop);
    addTearDown(cookies.close);
    settings = await cookies.pod.pod.withSession(
      resolveWorkerPostgresSettings,
      enableLogging: false,
    );
    session = await cookies.pod.pod.createSession(enableLogging: false);
    addTearDown(session.close);
    gate = newGate();
    wakes = ScopedWakes(
      bus: bus,
      topic: scopedTestTopic,
      gate: gate,
      log: logs.add,
    );
    ScopedWakes.install(cookies.pod.pod, wakes);
    gate.start();
    if (settle) await gate.untilOpen((0, DataClass.charactersAndAlts));
  }

  /// A direct connection to the scratch database.
  Future<pg.Connection> connect(String name) =>
      openAdmissionConnection(settings, applicationName: name);

  /// Signs [character] in and returns the viewer the stream reads for.
  Future<({CookiePilot pilot, LiveViewer viewer})> signIn(
    int character, {
    String owner = 'owner',
  }) async {
    final pilot = await cookies.signIn(character, owner: owner);
    final id = await sessionId(pilot);
    return (pilot: pilot, viewer: LiveViewer.forTest(pilot.accountId, id));
  }

  /// The number of [pilot]'s session row.
  Future<int> sessionId(CookiePilot pilot) => cookies.pod.pod.withSession(
    (s) async =>
        (await s.db.unsafeQuery(
              'SELECT id FROM esi_session WHERE ref = @ref::text',
              parameters: QueryParameters.named({'ref': pilot.ref}),
            )).single.single!
            as int,
    enableLogging: false,
  );

  /// Runs [action] on a fresh session.
  Future<T> use<T>(Future<T> Function(Session) action) =>
      cookies.pod.pod.withSession(action, enableLogging: false);

  /// Links [character] to [account] as an alt.
  Future<void> addAlt(int account, int character) => use((s) async {
    await SsoIdentityRow.db.insertRow(
      s,
      SsoIdentityRow(
        characterId: character,
        accountId: account,
        owner: 'alt-$character',
        characterName: 'Alt $character',
        blocked: false,
      ),
    );
  });

  /// Writes one call-log receipt of [character] for [account].
  Future<int> addReceipt(int account, int character) => use((s) async {
    final generation = (await s.db.unsafeQuery(
      'SELECT "ownershipGeneration" FROM esi_identity '
      'WHERE "characterId" = @c::bigint',
      parameters: QueryParameters.named({'c': character}),
    )).single.single!;
    final rows = await s.db.unsafeQuery(
      '''
      INSERT INTO esi_call_log_entry
        ("recordedAt", operation, outcome, status, cost, "latencyMicros",
         bucket, "memberId", "characterId", "accountExcluded",
         "ownershipGeneration")
      VALUES (now() AT TIME ZONE 'UTC', 'op', 'ok', 200, 1, 1, 'b',
         @a::bigint, @c::bigint, false, @g::bigint)
      RETURNING id
      ''',
      parameters: QueryParameters.named({
        'a': account,
        'c': character,
        'g': generation,
      }),
    );
    return rows.single.single! as int;
  });

  /// The reader the tests use: the viewer's receipt numbers, newest last,
  /// each receipt's character a subject that must stay unblocked.
  ScopedReader<List<int>> receipts({
    Future<void> Function(List<int> value)? afterRead,
  }) => (scope, session, transaction) async {
    final rows = await scope.query(session, '''
      SELECT r.id, r."characterId", r."ownershipGeneration",
             i."membershipRevision"
      FROM ${scope.table(PersonalTable.esiCallLogEntry)} AS r
      JOIN ${scope.table(PersonalTable.esiIdentity)} AS i
        ON i."characterId" = r."characterId"
      ORDER BY r.id
      ''', transaction: transaction);
    final value = [for (final row in rows) row[0]! as int];
    await afterRead?.call(value);
    return ScopedRead(value, [
      for (final row in rows)
        (
          character: row[1]! as int,
          generation: row[2]! as int,
          membership: row[3]! as int,
          requireUnblocked: true,
        ),
    ]);
  };

  /// Opens a scoped stream for [viewer]; fails the test if it is refused.
  ScopedAdmission<List<int>> admit(
    LiveViewer viewer, {
    ScopedReader<List<int>>? reader,
    ScopedDeliveryHooks? hooks,
    DataClass dataClass = DataClass.charactersAndAlts,
    SettlementGate? gate,
  }) => ScopedDelivery.admit<List<int>>(
    session: session,
    sessions: cookies.sessions,
    bus: bus,
    topic: scopedTestTopic,
    gate: gate ?? this.gate,
    dataClass: dataClass,
    viewer: viewer,
    reader: reader ?? receipts(),
    log: logs.add,
    hooks: hooks,
  );

  /// Opens a stream and returns what it sends.
  Inbox<List<int>> open(
    LiveViewer viewer, {
    ScopedReader<List<int>>? reader,
    ScopedDeliveryHooks? hooks,
    DataClass dataClass = DataClass.charactersAndAlts,
    SettlementGate? gate,
  }) => switch (admit(
    viewer,
    reader: reader,
    hooks: hooks,
    dataClass: dataClass,
    gate: gate,
  )) {
    ScopedAdmitted(:final stream) => Inbox(stream),
    ScopedRefused(:final reason) => throw TestFailure('Refused: $reason'),
  };

  /// Publishes a wake-up for [account].
  Future<void> wake(
    int account, [
    DataClass dataClass = DataClass.charactersAndAlts,
  ]) => bus.publish(scopedTestTopic, ScopedMessage(dataClass, account));

  /// Waits for Postgres to report a backend blocked by [holder].
  ///
  /// [waiter] is the operation that must queue behind [holder]. If it settles
  /// first, the test fails at once: it did not wait for the lock.
  Future<void> untilBlockedBy(int holder, Future<Object?> waiter) async {
    try {
      await use((s) => observePostgresLock(s, holder, waiter));
    } on TestFailure {
      fail(
        'The operation did not wait for the lock held by backend $holder: it '
        'finished while that backend still held it.',
      );
    }
  }
}

/// Counts events and lets a test wait until a count is reached.
final class Ticks {
  /// How many events have happened.
  int count = 0;
  final List<(int, Completer<void>)> _waiting = [];

  /// Records one event.
  void tick() {
    count++;
    _waiting.removeWhere((waiter) {
      final (target, completer) = waiter;
      if (count < target) return false;
      completer.complete();
      return true;
    });
  }

  /// Completes once at least [target] events have happened.
  Future<void> atLeast(int target) {
    if (count >= target) return Future.value();
    final completer = Completer<void>();
    _waiting.add((target, completer));
    return completer.future;
  }
}
