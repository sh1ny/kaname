import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kaname_app/access_control/logic/connected_access.dart';
import 'package:kaname_app/esi_sso/data/session_credential.dart';
import 'package:kaname_app/esi_sso/logic/account.dart';
import 'package:kaname_app/esi_sso/logic/session_platform.dart';
import 'package:kaname_app/server/data/server_address.dart';
import 'package:kaname_app/server/logic/server_status.dart';
import 'package:kaname_app/static_data/data/admin_client.dart';
import 'package:kaname_app/static_data/data/rpc_call.dart';
import 'package:kaname_app/static_data/logic/admin_session_notifier.dart';
import 'package:kaname_app/static_data/logic/admin_session_state.dart';
import 'package:kaname_app/static_data/logic/server_static_data_status_notifier.dart';
import 'package:kaname_app/static_data/logic/static_data_notifier.dart';
import 'package:kaname_client/kaname_client.dart';

import '../esi_sso/support/web_session_support.dart';
import 'server_static_data_status_notifier_test.dart'
    show FakeStaticDataNotifier, FakeStatusClient, snapshot;
import 'support/admin_bearer.dart';
import 'support/admin_setting_cases.dart';
import 'support/static_data_fakes.dart' show FakeClock;

Future<void> _flush() => Future<void>.delayed(Duration.zero);

final class _Pending<T> {
  final _answer = Completer<RpcResult<T>>();
  final _settled = Completer<RpcResult<T>>();

  RpcCall<T> get call => (answer: _answer.future, settled: _settled.future);

  void reply(T value) {
    final result = RpcAnswered(value);
    if (!_answer.isCompleted) _answer.complete(result);
    _settled.complete(result);
  }

  /// The server refused with an HTTP status; the call never ran.
  void refuse(SessionRefusal refusal, {bool stillOut = false}) {
    final result = RpcUnanswered<T>(refusal: refusal);
    if (!_answer.isCompleted) _answer.complete(result);
    if (!stillOut) _settled.complete(result);
  }

  /// The settled call refused after the answer deadline passed.
  void refuseLate(SessionRefusal refusal) =>
      _settled.complete(RpcUnanswered<T>(refusal: refusal));

  void lose({bool stillOut = false}) {
    final result = RpcUnanswered<T>();
    _answer.complete(result);
    if (!stillOut) _settled.complete(result);
  }
}

final class _Command {
  _Command(
    this.credential, {
    this.id,
    this.revision,
    this.value,
    this.expected,
  });

  final SessionCredential credential;
  final String? id;
  final int? revision;
  final bool? value;
  final SettingRevision? expected;
  final result = _Pending<AdminAnswer>();

  void answer(AdminAnswerOutcome outcome, {AdminOperationView? operation}) =>
      result.reply(AdminAnswer(outcome: outcome, operation: operation));
}

final class _AdminApi implements StaticDataAdminClient {
  final updates = <_Command>[];
  final rollbacks = <_Command>[];
  final toggles = <_Command>[];
  final reads = <({String id, _Pending<AdminOperationAnswer> result})>[];

  @override
  RpcCall<AdminAnswer> updateNow(SessionCredential key, String operationId) {
    final command = _Command(key, id: operationId);
    updates.add(command);
    return command.result.call;
  }

  @override
  RpcCall<AdminAnswer> rollBack(
    SessionCredential key,
    String operationId,
    int expectedRevision,
  ) {
    final command = _Command(key, id: operationId, revision: expectedRevision);
    rollbacks.add(command);
    return command.result.call;
  }

  @override
  RpcCall<AdminAnswer> setAutoUpdate(
    SessionCredential key,
    bool value,
    SettingRevision expectedRevision,
    String writeId,
  ) {
    final command = _Command(
      key,
      id: writeId,
      value: value,
      expected: expectedRevision,
    );
    toggles.add(command);
    return command.result.call;
  }

  @override
  RpcCall<AdminOperationAnswer> operation(String operationId) {
    final result = _Pending<AdminOperationAnswer>();
    reads.add((id: operationId, result: result));
    return result.call;
  }
}

final class _Fixture {
  /// With [browser], the app is a web tab over that server and the admin key
  /// is the shown session's cookie credential.
  _Fixture({this.browser}) {
    var next = 0;
    final web = browser == null ? null : FakeWebPlatform(browser!);
    container = ProviderContainer.test(
      overrides: [
        serverTargetProvider.overrideWithBuild(
          (_, _) => ConfiguredServer(
            web == null ? Uri.parse('http://localhost:8080/') : webServerBase,
          ),
        ),
        if (web != null) ...[
          webSessionPlatformProvider.overrideWithValue(web),
          accountTimersProvider.overrideWithValue(FakeTimers().create),
          desktopAccountProvider.overrideWith((_) async => null),
        ],
        staticDataStatusClientProvider.overrideWithValue(status),
        staticDataAdminClientProvider.overrideWithValue(api),
        staticDataProvider.overrideWith(FakeStaticDataNotifier.new),
        staticDataTimersProvider.overrideWithValue(clock.start),
        adminSessionElapsedProvider.overrideWithValue(
          () => clock.now().difference(DateTime.utc(2026)),
        ),
        if (web == null)
          staticDataAdminViewerProvider.overrideWith(
            (ref) => ref.watch(testBearerProvider)?.credential,
          ),
        staticDataAdminAuthorityProvider.overrideWith(
          web == null
              ? (ref) => ref.watch(testBearerProvider)
              : (ref) {
                  final session = ref.watch(connectedAccountSessionProvider);
                  final credential = session?.credentialFor(webServerBase);
                  return credential == null
                      ? null
                      : (
                          credential: credential,
                          snapshot:
                              ref.watch(testBearerProvider)?.snapshot ??
                              _adminSnapshot,
                        );
                },
        ),
        adminRequestIdProvider.overrideWithValue(() => 'operation-${++next}'),
      ],
    );
  }

  final FakeBrowserServer? browser;
  final clock = FakeClock();
  final status = FakeStatusClient();
  final api = _AdminApi();
  late final ProviderContainer container;

  AdminSessionNotifier get controller =>
      container.read(adminSessionProvider.notifier);
  AdminSessionState get state => container.read(adminSessionProvider);
  AdminSessionView get view => state.view;

  void setVisible(bool visible) => container
      .read(staticDataAdminVisibleProvider.notifier)
      .setVisible(visible);

  Future<void> start({bool withKey = true}) async {
    container.read(adminSessionProvider);
    setVisible(true);
    await _flush();
    status.complete(
      snapshot(build: 20).copyWith(previousBuild: 19, buildRevision: 4),
    );
    await _flush();
    if (withKey) await accept('key A');
  }

  /// The tab's viewer check, as a focus does.
  Future<void> checkViewer() async {
    await container.read(accountProvider.notifier).checkViewer();
    await _flush();
  }

  Future<void> accept(String key) async {
    container.read(testBearerProvider.notifier).set(key);
    // Resolve the new grant before waiting for its queued publication.
    container.read(staticDataAdminAuthorityProvider);
    await Future<void>.value();
    expect(state, isA<Admin>());
  }

  Future<String> follow({
    bool rollback = false,
    AdminAnswerOutcome outcome = AdminAnswerOutcome.noAnswerYet,
  }) async {
    if (rollback) {
      controller.rollBack(4);
    } else {
      controller.updateNow();
    }
    final send = (rollback ? api.rollbacks : api.updates).last;
    send.answer(outcome);
    await _flush();
    expect(view.job?.following, isTrue);
    return send.id!;
  }

  Future<void> record(
    AdminOperationReadState state, {
    SdeAdminOperationOutcome? outcome,
  }) async {
    api.reads.last.result.reply(
      AdminOperationAnswer(
        state: state,
        operation: outcome == null ? null : _operation(outcome),
      ),
    );
    await _flush();
  }

  Future<void> noRecordYet() async {
    for (var i = 0; i <= 6; i++) {
      await record(AdminOperationReadState.unknownOperation);
      if (i < 6) await clock.elapse(const Duration(seconds: 5));
    }
    expect(view.job?.canRetry, isTrue);
  }
}

final _adminSnapshot = AccessReady(
  AccessSummary(
    status: AccessStatus.ok,
    accountId: '4',
    capabilityIds: [staticDataAdminPermission],
    managesGroups: false,
    ordinaryCapabilities: [],
  ),
);

AdminOperationView _operation(SdeAdminOperationOutcome outcome) =>
    AdminOperationView(outcome: outcome, changedBuilds: false);

AdminAnswerOutcome? _answer(_Fixture fixture) => switch (fixture.view.message) {
  AdminJobAnswered(:final answer) => answer.outcome,
  _ => null,
};

void main() {
  adminSettingCases();

  test('no answer yet keeps following X until it ends up to date', () async {
    final f = _Fixture();
    await f.start();
    final id = await f.follow();
    expect(_answer(f), AdminAnswerOutcome.noAnswerYet);
    for (var i = 0; i < 4; i++) {
      await f.record(AdminOperationReadState.waiting);
      await f.clock.elapse(const Duration(seconds: 5));
    }
    expect(f.api.reads.map((read) => read.id), everyElement(id));
    await f.record(
      AdminOperationReadState.ended,
      outcome: SdeAdminOperationOutcome.upToDate,
    );
    expect(
      (f.view.message! as AdminJobEnded).operation.outcome,
      SdeAdminOperationOutcome.upToDate,
    );
    expect(f.view.job, isNull);
  });

  for (final unrelatedRollback in [false, true]) {
    test(
      unrelatedRollback
          ? 'X own outcome switched is shown after another admin rollback'
          : 'a repair ending first does not end following X',
      () async {
        final f = _Fixture();
        await f.start();
        final id = await f.follow();
        f.container.read(serverStaticDataStatusProvider.notifier).refresh();
        f.status.complete(
          snapshot(busy: false, build: unrelatedRollback ? 19 : 20).copyWith(
            previousBuild: unrelatedRollback ? 20 : 19,
            buildRevision: 9,
          ),
        );
        await _flush();
        expect(f.view.job?.id, id);
        await f.record(
          AdminOperationReadState.ended,
          outcome: SdeAdminOperationOutcome.switched,
        );
        expect(
          (f.view.message! as AdminJobEnded).operation.outcome,
          SdeAdminOperationOutcome.switched,
        );
      },
    );
  }

  test('an 8 s operation read starts no second read', () async {
    final f = _Fixture();
    await f.start();
    await f.follow();
    await f.clock.elapse(const Duration(seconds: 8));
    expect(f.api.reads, hasLength(1));
    await f.record(AdminOperationReadState.running);
    await f.clock.elapse(const Duration(seconds: 5));
    expect(f.api.reads, hasLength(2));
  });

  test(
    'returning with a read out starts none and uses its answer for X',
    () async {
      final f = _Fixture();
      await f.start();
      final id = await f.follow();
      f.api.reads.single.result.lose(stillOut: true);
      f.setVisible(false);
      await f.clock.elapse(const Duration(seconds: 60));
      f.setVisible(true);
      expect(f.api.reads, hasLength(1));
      expect(f.api.reads.single.id, id);
      await f.record(
        AdminOperationReadState.ended,
        outcome: SdeAdminOperationOutcome.upToDate,
      );
      expect(f.view.message, isA<AdminJobEnded>());
      expect(f.view.job, isNull);
    },
  );

  test(
    'the report child suspends operation reads until Settings returns',
    () async {
      final f = _Fixture();
      await f.start();
      final id = await f.follow();
      await f.record(AdminOperationReadState.running);
      f.setVisible(false);
      await f.clock.elapse(const Duration(minutes: 1));
      expect(f.api.reads, hasLength(1));
      f.setVisible(true);
      expect(f.api.reads, hasLength(2));
      expect(f.api.reads.last.id, id);
    },
  );

  test('a running answer on return schedules the next read 5 s later inside the limit', () async {
    final f = _Fixture();
    await f.start();
    await f.follow();
    f.setVisible(false);
    await f.clock.elapse(const Duration(minutes: 2));
    f.setVisible(true);
    expect(f.api.reads, hasLength(1));
    await f.record(AdminOperationReadState.running);
    await f.clock.elapse(const Duration(seconds: 4));
    expect(f.api.reads, hasLength(1));
    await f.clock.elapse(const Duration(seconds: 1));
    expect(f.api.reads, hasLength(2));
  });

  test('a running answer 3 s before the limit starts no read and shows outcome unknown at 10 min', () async {
    final f = _Fixture();
    await f.start();
    await f.follow();
    await f.clock.elapse(const Duration(seconds: 597));
    await f.record(AdminOperationReadState.running);
    await f.clock.elapse(const Duration(seconds: 2));
    expect(f.view.job, isNotNull);
    await f.clock.elapse(const Duration(seconds: 1));
    expect(f.api.reads, hasLength(1));
    expect(f.view.message, isA<AdminJobUnknown>());
    expect(f.view.job, isNull);
  });

  for (final ended in [true, false]) {
    test(
      'a read answering after the limit shows ${ended ? 'its ended outcome' : 'outcome unknown'}',
      () async {
        final f = _Fixture();
        await f.start();
        await f.follow();
        f.setVisible(false);
        await f.clock.elapse(const Duration(minutes: 11));
        f.setVisible(true);
        expect(f.view.job, isNotNull);
        expect(f.api.reads, hasLength(1));
        await f.record(
          ended
              ? AdminOperationReadState.ended
              : AdminOperationReadState.running,
          outcome: ended ? SdeAdminOperationOutcome.upToDate : null,
        );
        expect(f.view.job, isNull);
        expect(
          f.view.message,
          ended ? isA<AdminJobEnded>() : isA<AdminJobUnknown>(),
        );
      },
    );
  }

  test('a rollback with no answer before the timeout shows no answer yet and follows X', () async {
    final f = _Fixture();
    await f.start();
    f.controller.rollBack(4);
    f.api.rollbacks.single.result.lose(stillOut: true);
    await _flush();
    expect(_answer(f), AdminAnswerOutcome.noAnswerYet);
    expect(f.view.job?.following, isTrue);
    expect(f.api.reads.single.id, f.api.rollbacks.single.id);
  });

  test(
    'unknown operation for 30 s shows no record yet with Try again resending X',
    () async {
      final f = _Fixture();
      await f.start();
      final id = await f.follow();
      expect(f.view.job?.canRetry, isFalse);
      await f.noRecordYet();
      expect(f.view.job?.noRecord, isTrue);
      f.controller.retryJob();
      expect(f.api.updates, hasLength(2));
      expect(f.api.updates.last.id, id);
      expect(f.view.job?.canRetry, isFalse);
    },
  );

  test(
    'A replacement viewer cannot retry the earlier job or setting write',
    () async {
      final f = _Fixture();
      await f.start();
      await f.follow(rollback: true);
      await f.noRecordYet();
      f.controller.setAutoUpdate(false);
      f.api.toggles.single.result.lose();
      await _flush();
      expect(f.view.setting?.notConfirmed, isTrue);
      expect(f.view.job?.canRetry, isTrue);

      await f.accept('key B');
      f.controller.retryJob();
      f.controller.retryAutoUpdate();
      expect(f.api.rollbacks, hasLength(1));
      expect(f.api.toggles, hasLength(1));
      expect(f.view.job, isNull);
      expect(f.view.setting?.notConfirmed, isFalse);
      f.controller.updateNow();
      expect(f.api.updates.single.credential, const BearerCredential('key B'));
    },
  );

  test('following stops at 10 min with outcome unknown', () async {
    final f = _Fixture();
    await f.start();
    await f.follow();
    await f.record(AdminOperationReadState.running);
    f.setVisible(false);
    await f.clock.elapse(const Duration(minutes: 10));
    f.setVisible(true);
    expect(f.view.job, isNull);
    expect(f.view.message, isA<AdminJobUnknown>());
    expect(f.api.reads, hasLength(1));
    f.controller.updateNow();
    expect(f.api.updates, hasLength(1));

    f.controller.checkBuildsAfterUnknown();
    f.status.complete(snapshot(build: 20));
    await _flush();
    f.controller.updateNow();
    expect(
      f.api.updates,
      hasLength(1),
      reason: 'the first read began before Check the builds',
    );

    f.status.complete(snapshot(build: 21));
    await _flush();
    f.controller.updateNow();
    expect(f.api.updates, hasLength(2));
  });

  test(
    'a resend answered ended rolled back is final and releases the job',
    () async {
      final f = _Fixture();
      await f.start();
      final id = await f.follow(rollback: true);
      await f.noRecordYet();
      f.controller.retryJob();
      final resend = f.api.rollbacks.last;
      expect(resend.id, id);
      expect(resend.revision, 4);
      resend.answer(
        AdminAnswerOutcome.ended,
        operation: _operation(SdeAdminOperationOutcome.rolledBack),
      );
      await _flush();
      expect(f.view.job, isNull);
      expect(
        (f.view.message! as AdminJobEnded).operation.outcome,
        SdeAdminOperationOutcome.rolledBack,
      );
    },
  );

  test(
    'builds changed shows its message and reads the status at once',
    () async {
      final f = _Fixture();
      await f.start();
      f.controller.rollBack(4);
      f.api.rollbacks.single.answer(AdminAnswerOutcome.buildsChanged);
      await _flush();
      expect(_answer(f), AdminAnswerOutcome.buildsChanged);
      expect(f.view.job, isNull);
      expect(f.status.calls, hasLength(2));
    },
  );

  test(
    'rollback outcome unknown follows X until it ends or 10 min pass',
    () async {
      final f = _Fixture();
      await f.start();
      final id = await f.follow(
        rollback: true,
        outcome: AdminAnswerOutcome.outcomeUnknown,
      );
      expect(_answer(f), AdminAnswerOutcome.outcomeUnknown);
      expect(f.api.reads.single.id, id);
      await f.record(
        AdminOperationReadState.ended,
        outcome: SdeAdminOperationOutcome.rolledBack,
      );
      expect(f.view.job, isNull);
    },
  );

  test('admin busy on a first press releases it and follows nothing', () async {
    final f = _Fixture();
    await f.start();
    f.controller.updateNow();
    f.controller.updateNow();
    expect(f.api.updates, hasLength(1));
    expect(f.view.job?.sending, isTrue);
    f.api.updates.single.answer(AdminAnswerOutcome.adminBusy);
    await _flush();
    expect(_answer(f), AdminAnswerOutcome.adminBusy);
    expect(f.view.job, isNull);
    expect(f.api.reads, isEmpty);
  });

  for (final outcome in [
    AdminAnswerOutcome.ended,
    AdminAnswerOutcome.noAnswerYet,
  ]) {
    test(
      'a late resend answer ${outcome.name} for X after Y was pressed is dropped',
      () async {
        final f = _Fixture();
        await f.start();
        final x = await f.follow();
        await f.noRecordYet();
        f.controller.retryJob();
        final resend = f.api.updates.last;
        await f.clock.elapse(const Duration(seconds: 5));
        await f.record(
          AdminOperationReadState.ended,
          outcome: SdeAdminOperationOutcome.upToDate,
        );
        f.controller.updateNow();
        final y = f.api.updates.last.id;
        expect(y, isNot(x));
        resend.answer(
          outcome,
          operation: _operation(SdeAdminOperationOutcome.upToDate),
        );
        await _flush();
        expect(f.view.job?.id, y);
        expect(f.view.message, isA<AdminJobSending>());
      },
    );
  }

  test(
    'a refused resend shows the refusal beside waiting and does not release X',
    () async {
      final f = _Fixture();
      await f.start();
      final id = await f.follow();
      await f.noRecordYet();
      f.controller.retryJob();
      f.api.updates.last.answer(AdminAnswerOutcome.adminBusy);
      await _flush();
      expect(_answer(f), AdminAnswerOutcome.adminBusy);
      expect(f.view.job?.id, id);
      expect(f.view.job?.following, isTrue);
      f.controller.updateNow();
      expect(f.api.updates, hasLength(2));
      await f.clock.elapse(const Duration(seconds: 5));
      expect(f.api.reads.last.id, id);
    },
  );

  test(
    'a denied admin call drops mutation authority and hides the admin controls',
    () async {
      final f = _Fixture();
      await f.start();
      f.controller.updateNow();
      f.api.updates.single.answer(AdminAnswerOutcome.notAuthorized);
      await _flush();
      expect(f.state, isA<ReadOnlyAdmin>());
      f.controller.updateNow();
      expect(f.api.updates, hasLength(1));
    },
  );

  test(
    'Delayed denial from an older session leaves the new admin authorized',
    () async {
      final f = _Fixture();
      await f.start();
      f.controller.updateNow();
      f.controller.setAutoUpdate(false);
      f.api.updates.single.answer(AdminAnswerOutcome.notAuthorized);
      await _flush();
      expect(f.state, isA<ReadOnlyAdmin>());
      await f.accept('key B');
      f.api.toggles.single.answer(AdminAnswerOutcome.notAuthorized);
      await _flush();
      expect(f.state, isA<Admin>());
      expect(f.view.setting?.saving, isFalse);
      f.controller.updateNow();
      expect(f.api.updates.last.credential, const BearerCredential('key B'));
    },
  );

  test('a new app session is read-only until signed in', () async {
    final first = _Fixture();
    await first.start();
    final restarted = _Fixture();
    await restarted.start(withKey: false);
    expect(restarted.state, isA<ReadOnlyAdmin>());
  });

  test(
    'a denied setting write pauses reads without replacing the admitted job',
    () async {
      final f = _Fixture();
      await f.start();
      final id = await f.follow();
      f.controller.setAutoUpdate(false);
      f.api.toggles.single.answer(AdminAnswerOutcome.notAuthorized);
      await _flush();
      expect(f.state, isA<ReadOnlyAdmin>());
      expect(f.view.job?.id, id);
      f.setVisible(false);
      await f.record(AdminOperationReadState.running);
      await f.clock.elapse(const Duration(seconds: 5));
      expect(f.api.reads, hasLength(1));
      f.setVisible(true);
      expect(
        f.api.reads,
        hasLength(1),
        reason: 'visibility returned before the grant',
      );
      await f.accept('key A');
      expect(f.api.reads, hasLength(2));
      expect(f.api.reads.last.id, id);
    },
  );

  test(
    'a late HTTP refusal of a press denies it and drops authority',
    () async {
      final f = _Fixture();
      await f.start();
      f.controller.updateNow();
      final send = f.api.updates.single;
      send.result.lose(stillOut: true);
      await _flush();
      expect(_answer(f), AdminAnswerOutcome.noAnswerYet);
      expect(f.view.job?.following, isTrue);

      final reads = f.api.reads.length;
      send.result.refuseLate(SessionRefusal.capability);
      await _flush();

      expect(_answer(f), AdminAnswerOutcome.notAuthorized);
      expect(f.state, isA<ReadOnlyAdmin>());
      // The first send never ran, so the job it started is not followed.
      expect(f.view.job, isNull);
      expect(_answer(f), AdminAnswerOutcome.notAuthorized);
      await f.clock.elapse(const Duration(seconds: 30));
      expect(f.api.reads, hasLength(reads));
    },
  );

  group('a refusal checks the session that sent the write', () {
    final a = refOf('a');
    final b = refOf('b');

    Future<_Fixture> open() async {
      final server = FakeBrowserServer()..signIn(a);
      final f = _Fixture(browser: server);
      await f.checkViewer();
      await f.start(withKey: false);
      expect(f.state, isA<Admin>());
      return f;
    }

    test('a setting write refused after another session took over', () async {
      final f = await open();
      f.controller.setAutoUpdate(false);
      f.browser!.signIn(b, name: 'Other Pilot', memberId: '77');
      await f.checkViewer();
      final viewers = f.browser!.to('/auth/esi/viewer').length;

      f.api.toggles.single.result.refuse(SessionRefusal.checkSession);
      await _flush();

      // The write belonged to A; B is not asked about it.
      expect(f.browser!.to('/auth/esi/viewer'), hasLength(viewers));
      expect(f.view.setting!.notConfirmed, isFalse);
    });

    test(
      'a 409 on the write keeps authority and checks the sender once',
      () async {
        final f = await open();
        final access = f.container.read(connectedAccessProvider);
        f.controller.setAutoUpdate(false);
        final viewers = f.browser!.to('/auth/esi/viewer').length;

        f.api.toggles.single.result.refuse(SessionRefusal.checkSession);
        await _flush();

        expect(f.state, isA<Admin>());
        expect(f.container.read(connectedAccessProvider), same(access));
        expect(f.browser!.to('/auth/esi/viewer'), hasLength(viewers + 1));
        expect(f.view.setting!.notConfirmed, isFalse);
        expect(f.view.setting!.canRetry, isFalse);
      },
    );

    test('a 403 on the write drops authority and asks no session', () async {
      final f = await open();
      f.controller.setAutoUpdate(false);
      final viewers = f.browser!.to('/auth/esi/viewer').length;

      f.api.toggles.single.result.refuse(SessionRefusal.capability);
      await _flush();

      expect(f.state, isA<ReadOnlyAdmin>());
      expect(f.browser!.to('/auth/esi/viewer'), hasLength(viewers));
    });

    test('a 409 on a press keeps authority', () async {
      final f = await open();
      f.controller.updateNow();
      f.api.updates.single.result.refuse(SessionRefusal.checkSession);
      await _flush();

      expect(f.state, isA<Admin>());
    });

    test('a job press refused after another session took over', () async {
      final f = await open();
      f.controller.updateNow();
      f.browser!.signIn(b, name: 'Other Pilot', memberId: '77');
      await f.checkViewer();
      final viewers = f.browser!.to('/auth/esi/viewer').length;

      f.api.updates.single.result.refuse(SessionRefusal.checkSession);
      await _flush();

      expect(f.browser!.to('/auth/esi/viewer'), hasLength(viewers));
    });
  });
}
