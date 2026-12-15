import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kaname_app/esi_sso/data/session_credential.dart';
import 'package:kaname_app/l10n/generated/app_localizations.dart';
import 'package:kaname_app/server/data/server_address.dart';
import 'package:kaname_app/server/logic/server_status.dart';
import 'package:kaname_app/settings/ui/static_data_admin_controls.dart';
import 'package:kaname_app/settings/ui/static_data_public_reason.dart';
import 'package:kaname_app/settings/ui/static_data_section.dart';
import 'package:kaname_app/static_data/data/admin_client.dart';
import 'package:kaname_app/static_data/data/rpc_call.dart';
import 'package:kaname_app/static_data/logic/admin_session_notifier.dart';
import 'package:kaname_app/static_data/logic/server_static_data_status_notifier.dart';
import 'package:kaname_app/static_data/logic/static_data_notifier.dart';
import 'package:kaname_client/kaname_client.dart';
import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../server_static_data_status_notifier_test.dart'
    show FakeStaticDataNotifier, FakeStatusClient, snapshot;
import 'admin_bearer.dart';

class _FakeAdmin implements StaticDataAdminClient {
  final updates = <Completer<RpcResult<AdminAnswer>>>[];
  final rollbacks = <Completer<RpcResult<AdminAnswer>>>[];
  final reads = <Completer<RpcResult<AdminOperationAnswer>>>[];
  final settings = <Completer<RpcResult<AdminAnswer>>>[];
  final revisions = <int>[];

  RpcCall<T> _pending<T>(List<Completer<RpcResult<T>>> calls) {
    final pending = Completer<RpcResult<T>>();
    calls.add(pending);
    return (answer: pending.future, settled: pending.future);
  }

  @override
  RpcCall<AdminAnswer> updateNow(SessionCredential key, String operationId) =>
      _pending(updates);
  @override
  RpcCall<AdminAnswer> rollBack(
    SessionCredential key,
    String operationId,
    int expectedRevision,
  ) {
    revisions.add(expectedRevision);
    return _pending(rollbacks);
  }

  @override
  RpcCall<AdminAnswer> setAutoUpdate(
    SessionCredential key,
    bool value,
    SettingRevision expectedRevision,
    String writeId,
  ) => _pending(settings);
  @override
  RpcCall<AdminOperationAnswer> operation(String operationId) =>
      _pending(reads);
}

class _Harness {
  _Harness({this.address = 'http://localhost:8080/', bool configured = true})
    : status = snapshot(build: 20).copyWith(
        previousBuild: 19,
        buildRevision: 4,
        adminConfigured: configured,
      );
  final String address;
  final StaticDataStatus status;
  final api = _FakeAdmin();
  final statusClient = FakeStatusClient();
  late ProviderContainer container;

  Future<void> mount(WidgetTester tester) async {
    container = ProviderContainer(
      overrides: [
        serverTargetProvider.overrideWithBuild(
          (_, _) => ConfiguredServer(Uri.parse(address)),
        ),
        staticDataStatusClientProvider.overrideWithValue(statusClient),
        staticDataAdminViewerProvider.overrideWith(
          (ref) => ref.watch(testBearerProvider)?.credential,
        ),
        staticDataAdminAuthorityProvider.overrideWith(
          (ref) => ref.watch(testBearerProvider),
        ),
        staticDataAdminClientProvider.overrideWithValue(api),
        staticDataProvider.overrideWith(FakeStaticDataNotifier.new),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: EmberTheme.light(),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: StaticDataAdminSection()),
        ),
      ),
    );
    container.read(staticDataAdminVisibleProvider.notifier).setVisible(true);
    await tester.pump();
    statusClient.complete(status);
    await tester.pumpAndSettle();
  }

  Future<void> accept(WidgetTester tester) async {
    container.read(testBearerProvider.notifier).set('synthetic-admin-bearer');
    container.read(staticDataAdminAuthorityProvider);
    await tester.pump();
  }

  Future<void> tap(WidgetTester tester, String label) async {
    await tester.ensureVisible(find.text(label).last);
    await tester.tap(find.text(label).last);
    await tester.pump();
  }

  void dispose() => container.dispose();
}

/// Registers administrator-control widget regressions with the section suite.
void staticDataAdminWidgetCases() {
  testWidgets('Signed-in admin sees controls without a credential field', (
    tester,
  ) async {
    final h = _Harness();
    await h.mount(tester);
    await h.accept(tester);
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Update now'), findsOneWidget);
    h.dispose();
  });
  testWidgets('Server cannot grant admin access', (tester) async {
    final h = _Harness(configured: false);
    await h.mount(tester);
    expect(
      find.text('Admin actions are not configured on this server.'),
      findsOneWidget,
    );
    expect(find.byType(TextField), findsNothing);
    h.dispose();
  });
  testWidgets(
    'Insecure remote connection still shows the status but not actions',
    (tester) async {
      final h = _Harness(address: 'http://example.com/');
      await h.mount(tester);
      expect(
        find.text('Admin actions need a secure connection.'),
        findsOneWidget,
      );
      expect(find.text('Builds'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      h.dispose();
    },
  );
  testWidgets('Local stack shows confirmed capability controls', (
    tester,
  ) async {
    final h = _Harness();
    await h.mount(tester);
    expect(
      find.text('These actions require permission to manage static data.'),
      findsOneWidget,
    );
    await h.accept(tester);
    expect(find.text('Update now'), findsOneWidget);
    h.dispose();
  });
  testWidgets('Key check unanswered: no legacy input or retry', (tester) async {
    final h = _Harness(address: 'https://example.com/');
    await h.mount(tester);
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Check key'), findsNothing);
    expect(find.text('Update now'), findsNothing);
    expect(find.text('Builds'), findsOneWidget);
    expect(h.api.updates, isEmpty);
    h.dispose();
  });
  testWidgets('an unanswered press hides Update now and Roll back', (
    tester,
  ) async {
    final h = _Harness();
    await h.mount(tester);
    await h.accept(tester);
    await h.tap(tester, 'Update now');
    expect(h.api.updates, hasLength(1));
    expect(find.text('Update now'), findsNothing);
    expect(find.text('Roll back'), findsNothing);
    h.dispose();
  });
  for (final outcome in [
    AdminAnswerOutcome.started,
    AdminAnswerOutcome.noAnswerYet,
  ]) {
    testWidgets(
      outcome == AdminAnswerOutcome.started
          ? 'Update now answered started shows work running, hides the actions and follows'
          : 'no answer yet shows watching the server and follows the job',
      (tester) async {
        final h = _Harness();
        await h.mount(tester);
        await h.accept(tester);
        await h.tap(tester, 'Update now');
        h.api.updates.single.complete(
          RpcAnswered(AdminAnswer(outcome: outcome)),
        );
        await tester.pump();
        expect(
          find.text(
            outcome == AdminAnswerOutcome.started
                ? 'Updating. This can take a few minutes.'
                : "Kaname doesn't know yet whether this worked.",
          ),
          findsOneWidget,
        );
        expect(find.text('Update now'), findsNothing);
        expect(h.api.reads, hasLength(1));
        h.dispose();
      },
    );
  }
  testWidgets('Sign-out hides the operation and its controls', (tester) async {
    final h = _Harness();
    await h.mount(tester);
    await h.accept(tester);
    await h.tap(tester, 'Update now');
    h.api.updates.single.complete(
      RpcAnswered(AdminAnswer(outcome: AdminAnswerOutcome.started)),
    );
    await tester.pump();
    final progress = find.text('Updating. This can take a few minutes.');
    expect(progress, findsOneWidget);
    expect(find.text('Roll back'), findsNothing);
    h.container.read(testBearerProvider.notifier).set(null);
    await tester.pump();
    expect(progress, findsNothing);
    expect(find.text('Update now'), findsNothing);
    expect(find.text('Roll back'), findsNothing);
    h.dispose();
  });
  testWidgets('Permission changes on the same connection', (tester) async {
    final h = _Harness();
    await h.mount(tester);
    await h.accept(tester);
    final setting = find.byType(Switch);
    await tester.ensureVisible(setting);
    await tester.tap(setting);
    await tester.pump();
    h.api.settings.single.complete(
      RpcAnswered(AdminAnswer(outcome: AdminAnswerOutcome.notAuthorized)),
    );
    await tester.pump();
    expect(setting, findsNothing);
    expect(find.text('Update now'), findsNothing);
    await h.accept(tester);
    expect(setting, findsOneWidget);
    expect(find.text('Update now'), findsOneWidget);
    h.dispose();
  });
  testWidgets('cancelling the rollback confirmation makes no call', (
    tester,
  ) async {
    final h = _Harness();
    await h.mount(tester);
    await h.accept(tester);
    await h.tap(tester, 'Roll back');
    await tester.pumpAndSettle();
    expect(find.text('Roll back from build 20 to build 19?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(h.api.rollbacks, isEmpty);
    h.dispose();
  });
  testWidgets(
    'a confirmed rollback sends the shown revision and shows N active and N+1 held',
    (tester) async {
      final h = _Harness();
      await h.mount(tester);
      await h.accept(tester);
      await h.tap(tester, 'Roll back');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Roll back').last);
      await tester.pump();
      expect(h.api.revisions, [4]);
      h.api.rollbacks.single.complete(
        RpcAnswered(
          AdminAnswer(outcome: AdminAnswerOutcome.rolledBack, activeBuild: 19),
        ),
      );
      await tester.pump();
      h.statusClient.complete(
        h.status.copyWith(
          activeBuild: 19,
          previousBuild: 20,
          heldBuild: 20,
          buildRevision: 5,
        ),
      );
      await tester.pump();
      expect(find.text('Active'), findsOneWidget);
      expect(find.text('Build 19'), findsOneWidget);
      expect(find.text('Build 20, held back after a rollback'), findsOneWidget);
      expect(
        find.text('Rolled back from build 20. Build 19 is active.'),
        findsOneWidget,
      );
      h.dispose();
    },
  );
  testWidgets(
    'rollback failed shows the reason in text and the builds unchanged',
    (tester) async {
      final h = _Harness();
      await h.mount(tester);
      await h.accept(tester);
      await h.tap(tester, 'Roll back');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Roll back').last);
      await tester.pump();
      h.api.rollbacks.single.complete(
        RpcAnswered(
          AdminAnswer(
            outcome: AdminAnswerOutcome.rollbackFailed,
            reason: PublicReason.switchFailed,
          ),
        ),
      );
      await tester.pump();
      final l10n = AppLocalizations.of(
        tester.element(find.byType(StaticDataAdminControls)),
      );
      final reason = staticDataPublicReason(l10n, PublicReason.switchFailed);
      expect(find.text('The rollback failed.'), findsOneWidget);
      expect(find.text(reason), findsOneWidget);
      expect(find.textContaining('is still active.'), findsNothing);
      expect(find.text('Build 20'), findsOneWidget);
      expect(find.text('Build 19'), findsOneWidget);
      h.statusClient.complete(h.status);
      await tester.pump();
      expect(find.text('$reason Build 20 is still active.'), findsOneWidget);
      h.dispose();
    },
  );
  testWidgets('rollback shows uncertainty while its outcome is still watched', (
    tester,
  ) async {
    final h = _Harness();
    await h.mount(tester);
    await h.accept(tester);
    await h.tap(tester, 'Roll back');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Roll back').last);
    await tester.pump();
    h.api.rollbacks.single.complete(
      RpcAnswered(AdminAnswer(outcome: AdminAnswerOutcome.outcomeUnknown)),
    );
    await tester.pump();
    expect(
      find.text("Kaname doesn't know yet whether this worked."),
      findsOneWidget,
    );
    expect(find.text("Kaname couldn't find out how this ended."), findsNothing);
    expect(find.text('Update now'), findsNothing);
    expect(h.api.reads, hasLength(1));
    h.dispose();
  });
  testWidgets(
    'import running, worker not running and update failed show in text and the actions return when idle',
    (tester) async {
      final h = _Harness();
      await h.mount(tester);
      await h.accept(tester);
      for (final (outcome, reason, text) in [
        (
          AdminAnswerOutcome.importRunning,
          null,
          'An import is already running. Try again when it has finished.',
        ),
        (
          AdminAnswerOutcome.workerNotRunning,
          null,
          "The part of the server that imports static data isn't running. Restart the server.",
        ),
        (
          AdminAnswerOutcome.updateFailed,
          PublicReason.other,
          'The update failed.',
        ),
      ]) {
        await h.tap(tester, 'Update now');
        h.api.updates.last.complete(
          RpcAnswered(AdminAnswer(outcome: outcome, reason: reason)),
        );
        await tester.pump();
        expect(find.text(text), findsOneWidget);
        expect(find.text('Update now'), findsOneWidget);
        expect(find.text('Build 20'), findsOneWidget);
        if (reason != null) {
          final l10n = AppLocalizations.of(
            tester.element(find.byType(StaticDataAdminControls)),
          );
          expect(
            find.text(staticDataPublicReason(l10n, reason)),
            findsOneWidget,
          );
        }
      }
      h.dispose();
    },
  );
}
