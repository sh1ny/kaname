import 'dart:async';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kaname_app/access_control/logic/connected_access.dart';
import 'package:kaname_app/settings/settings_sections.dart';
import 'package:kaname_app/static_data/logic/server_static_data_status_notifier.dart';
import 'package:kaname_client/kaname_client.dart';
import 'package:material_ui/material_ui.dart';

import '../support/install_admin_harness.dart';
import 'server_static_data_status_notifier_test.dart' show snapshot;

const _page = '/admin/static-data';
const _older = 3759120;
const _newer = 3766037;

StaticDataStatus _status(
  int active,
  int? previous, {
  bool autoUpdate = true,
  int revision = 4,
}) => snapshot(build: active).copyWith(
  previousBuild: previous,
  autoUpdate: autoUpdate,
  buildRevision: revision,
);

Future<void> _press(WidgetTester tester, String label) async {
  final button = find.text(label).last;
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pumpAndSettle();
}

void main() {
  for (final (configured, busy, offered) in [
    (true, false, true),
    (false, false, false),
    (true, true, false),
  ]) {
    testWidgets(
      'Empty-build copy follows the Update now action (configured=$configured, busy=$busy)',
      (tester) async {
        await withInstallAdmin(
          tester,
          location: _page,
          grants: ['static-data.admin'],
          configure: (f) =>
              f.staticOperation = (method, _) => fail('Unexpected: $method'),
          run: (f) async {
            f.status.complete(
              snapshot(busy: busy).copyWith(adminConfigured: configured),
            );
            await tester.pumpAndSettle();
            expect(
              find.text('This server has no static data yet.'),
              findsOneWidget,
            );
            expect(
              find.text('Update now'),
              offered ? findsOneWidget : findsNothing,
            );
            const base = 'Item names and the search stay empty until it has.';
            expect(
              find.text(
                offered
                    ? '$base Update now gets the newest build from EVE Online.'
                    : base,
              ),
              findsOneWidget,
            );
          },
        );
      },
    );
  }

  testWidgets(
    'An auto-update confirmation is announced only on its own visit',
    (tester) async {
      final writes = [Completer<AdminAnswer>(), Completer<AdminAnswer>()];
      await withInstallAdmin(
        tester,
        location: _page,
        grants: ['static-data.admin'],
        configure: (f) =>
            f.staticOperation = (method, _) async => switch (method) {
              'setAutoUpdate' => adminReply(
                await writes[f.count(method) - 1].future,
              ),
              _ => fail('Unexpected: $method'),
            },
        run: (f) async {
          final status = _status(_newer, _older);
          f.status.complete(status);
          await tester.pumpAndSettle();
          final setting = find.byType(Switch);
          final saved = find.text('Saved');

          await tester.ensureVisible(setting);
          await tester.tap(setting);
          await tester.pumpAndSettle();
          expect(find.text('Saving…'), findsOneWidget);
          writes.first.complete(
            AdminAnswer(
              outcome: AdminAnswerOutcome.settingConfirmed,
              autoUpdate: false,
              settingRevision: WriteRevision(id: 1),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.widget<Switch>(setting).value, isFalse);
          expect(saved, findsOneWidget);
          expect(
            find.ancestor(
              of: saved,
              matching: find.byWidgetPredicate(
                (widget) =>
                    widget is Semantics && widget.properties.liveRegion == true,
              ),
            ),
            findsOneWidget,
          );

          await tester.tap(setting);
          await tester.pumpAndSettle();
          expect(saved, findsNothing);
          f.shell.router.go('/settings/appearance');
          await tester.pumpAndSettle();
          writes.last.complete(
            AdminAnswer(
              outcome: AdminAnswerOutcome.settingConfirmed,
              autoUpdate: true,
              settingRevision: WriteRevision(id: 2),
            ),
          );
          await tester.pumpAndSettle();
          f.shell.router.go(_page);
          await tester.pumpAndSettle();
          f.status.complete(
            status.copyWith(
              autoUpdate: true,
              settingRevision: WriteRevision(id: 2),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.widget<Switch>(setting).value, isTrue);
          expect(saved, findsNothing);
        },
      );
    },
  );

  testWidgets('Static data has one focused phone heading and tall controls', (
    tester,
  ) async {
    await withInstallAdmin(
      tester,
      location: _page,
      size: const Size(390, 844),
      grants: ['static-data.admin'],
      configure: (f) =>
          f.staticOperation = (method, _) => fail('Unexpected: $method'),
      run: (f) async {
        f.status.complete(_status(_newer, _older));
        await tester.pumpAndSettle();
        final title = find.text('Static data');
        expect(title, findsOneWidget);
        expect(Focus.of(tester.element(title)).hasPrimaryFocus, isTrue);
        final update = tester.getSize(
          find.widgetWithText(FilledButton, 'Update now'),
        );
        expect(update.height, greaterThanOrEqualTo(48));
        expect(update.width, greaterThan(350));
        expect(
          tester
              .getSize(find.widgetWithText(OutlinedButton, 'Roll back'))
              .height,
          greaterThanOrEqualTo(48),
        );
        expect(
          tester.getSize(find.byType(Switch)).height,
          greaterThanOrEqualTo(48),
        );
      },
    );
  });

  for (final (outcome, message) in [
    (
      SdeAdminOperationOutcome.staged,
      'A build was imported and waits for Update now.',
    ),
    (SdeAdminOperationOutcome.held, 'A build is held back after a rollback.'),
  ]) {
    testWidgets('$outcome does not attribute another update to this request', (
      tester,
    ) async {
      await withInstallAdmin(
        tester,
        location: _page,
        grants: ['static-data.admin'],
        configure: (f) => f.staticOperation = (method, _) => switch (method) {
          'updateNow' => adminReply(
            AdminAnswer(outcome: AdminAnswerOutcome.started),
          ),
          'operation' => adminReply(
            AdminOperationAnswer(
              state: AdminOperationReadState.ended,
              operation: AdminOperationView(
                outcome: outcome,
                changedBuilds: false,
              ),
            ),
          ),
          _ => fail('Unexpected: $method'),
        },
        run: (f) async {
          f.status.complete(_status(_newer, _older));
          await tester.pumpAndSettle();
          await _press(tester, 'Update now');
          f.shell.container
              .read(serverStaticDataStatusProvider.notifier)
              .refresh();
          f.status.complete(_status(3771204, _newer, revision: 5));
          await tester.pumpAndSettle();
          expect(find.text('Build 3771204'), findsWidgets);
          expect(find.text(message), findsOneWidget);
        },
      );
    });
  }

  testWidgets('Confirming a rollback to an older or held newer build', (
    tester,
  ) async {
    final switched = Completer<AdminAnswer>();
    await withInstallAdmin(
      tester,
      location: _page,
      grants: ['static-data.admin'],
      configure: (f) =>
          f.staticOperation = (method, body) async => switch (method) {
            'rollBack' => adminReply(await switched.future),
            _ => fail('Unexpected: $method'),
          },
      run: (f) async {
        f.status.complete(_status(_newer, _older));
        await tester.pumpAndSettle();
        await _press(tester, 'Roll back');
        expect(
          find.text('Roll back from build $_newer to build $_older?'),
          findsOneWidget,
        );
        expect(
          find.text(
            'Items and changes that only build $_newer has disappear from Kaname.',
          ),
          findsOneWidget,
        );
        expect(
          find.textContaining("Auto-update won't bring build $_newer back."),
          findsOneWidget,
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(
          find.byType(AlertDialog),
          findsNothing,
          reason: 'Cancel starts focused',
        );
        expect(f.count('rollBack'), 0);

        f.shell.container
            .read(serverStaticDataStatusProvider.notifier)
            .refresh();
        f.status.complete(
          _status(_older, _newer, autoUpdate: false, revision: 5),
        );
        await tester.pumpAndSettle();
        await _press(tester, 'Roll back');
        expect(
          find.text('Switch from build $_older to build $_newer?'),
          findsOneWidget,
        );
        expect(
          find.textContaining(
            'Items and changes that only build $_newer has come back.',
          ),
          findsOneWidget,
        );
        expect(
          find.textContaining(
            'Auto-update is off, so build $_newer stays active',
          ),
          findsOneWidget,
        );
        expect(
          find.textContaining('still becomes active by itself'),
          findsNothing,
        );
        await _press(tester, 'Switch');
        expect(
          f.requests
              .singleWhere((r) => r.method == 'rollBack')
              .body['expectedRevision'],
          5,
        );
        switched.complete(
          AdminAnswer(
            outcome: AdminAnswerOutcome.rolledBack,
            activeBuild: _newer,
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.text('Switched from build $_older. Build $_newer is active.'),
          findsOneWidget,
        );
      },
    );
  });

  testWidgets('Builds change during rollback confirmation', (tester) async {
    await withInstallAdmin(
      tester,
      location: _page,
      grants: ['static-data.admin'],
      configure: (f) =>
          f.staticOperation = (method, _) =>
              fail('No mutation expected: $method'),
      run: (f) async {
        f.status.complete(_status(_newer, _older));
        await tester.pumpAndSettle();
        await _press(tester, 'Roll back');
        expect(find.byType(AlertDialog), findsOneWidget);
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsOneWidget);
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pumpAndSettle();
        final status = f.shell.container.read(
          serverStaticDataStatusProvider.notifier,
        );
        status.refresh();
        f.status.complete(_status(3771204, _newer, revision: 5));
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsNothing);
        expect(
          find.text(
            'The builds changed. Look at them again before you roll back.',
          ),
          findsOneWidget,
        );
        expect(f.count('rollBack'), 0);
        await _press(tester, 'Roll back');
        expect(
          find.text('Roll back from build 3771204 to build $_newer?'),
          findsOneWidget,
        );
        status.refresh();
        f.status.complete(
          _status(3771204, _newer, autoUpdate: false, revision: 5),
        );
        await tester.pumpAndSettle();
        expect(
          find.byType(AlertDialog),
          findsNothing,
          reason: 'the auto-update answer changed without a build switch',
        );
      },
    );
  });

  testWidgets('An unconfirmed auto-update write is not treated as On or Off', (
    tester,
  ) async {
    await withInstallAdmin(
      tester,
      location: _page,
      grants: ['static-data.admin'],
      configure: (f) => f.staticOperation = (method, _) => switch (method) {
        'setAutoUpdate' => adminReply(
          AdminAnswer(outcome: AdminAnswerOutcome.settingNotConfirmed),
        ),
        _ => fail('Unexpected: $method'),
      },
      run: (f) async {
        f.status.complete(_status(_newer, _older));
        await tester.pumpAndSettle();
        final setting = find.byType(Switch);
        await tester.ensureVisible(setting);
        await tester.tap(setting);
        await tester.pumpAndSettle();
        expect(find.text('Not confirmed'), findsOneWidget);
        expect(tester.widget<Switch>(setting).onChanged, isNull);
        await _press(tester, 'Roll back');
        expect(
          find.text("Kaname can't confirm whether auto-update is on."),
          findsOneWidget,
        );
        expect(find.textContaining("Auto-update won't bring"), findsNothing);
        expect(
          find.textContaining('Auto-update is off, so build'),
          findsNothing,
        );
      },
    );
  });

  testWidgets('Revoking a right hides admitted work without cancelling it', (
    tester,
  ) async {
    final read = Completer<AdminOperationAnswer>();
    await withInstallAdmin(
      tester,
      location: _page,
      grants: ['static-data.admin'],
      configure: (f) =>
          f.staticOperation = (method, _) async => switch (method) {
            'updateNow' => adminReply(
              AdminAnswer(outcome: AdminAnswerOutcome.started),
            ),
            'operation' => adminReply(await read.future),
            _ => fail('Unexpected: $method'),
          },
      run: (f) async {
        f.status.complete(_status(_newer, _older));
        await tester.pumpAndSettle();
        await _press(tester, 'Update now');
        expect(
          find.text('Updating. This can take a few minutes.'),
          findsOneWidget,
        );
        expect(f.count('operation'), 1);
        f.summary = () => adminReply(
          AccessSummary(
            status: AccessStatus.ok,
            accountId: '901',
            capabilityIds: [],
            managesGroups: false,
            ordinaryCapabilities: [],
          ),
        );
        await f.shell.container
            .read(connectedAccessProvider.notifier)
            .refresh();
        await tester.pumpAndSettle();
        expect(find.text("You can't open this page any more"), findsOneWidget);
        expect(
          find.text('The work you started on the server goes on.'),
          findsOneWidget,
        );
        expect(
          find.text('Updating. This can take a few minutes.'),
          findsNothing,
        );
        expect(find.text('Build $_newer'), findsNothing);
        expect(find.text('Roll back'), findsNothing);
        read.complete(
          AdminOperationAnswer(state: AdminOperationReadState.running),
        );
        await tester.pumpAndSettle();
        expect(f.count('operation'), 1);
      },
    );
  });

  testWidgets(
    'An admitted update resumes after the report and a fresh access check',
    (tester) async {
      final resumed = Completer<http.Response>();
      final checked = Completer<http.Response>();
      await withInstallAdmin(
        tester,
        location: _page,
        grants: ['static-data.admin'],
        configure: (f) =>
            f.staticOperation = (method, _) async => switch (method) {
              'updateNow' => adminReply(
                AdminAnswer(outcome: AdminAnswerOutcome.started),
              ),
              'operation' when f.count('operation') == 1 => adminReply(
                AdminOperationAnswer(state: AdminOperationReadState.running),
              ),
              'operation' => resumed.future,
              _ => fail('Unexpected: $method'),
            },
        run: (f) async {
          f.status.complete(_status(_newer, _older));
          await tester.pumpAndSettle();
          await _press(tester, 'Update now');
          expect(f.count('operation'), 1);
          f.shell.router.go(adminStaticDataReportPath);
          await tester.pumpAndSettle();
          f.summary = () => checked.future;
          f.shell.router.go(_page);
          await tester.pumpAndSettle();
          expect(f.count('operation'), 1);
          checked.complete(
            adminReply(
              AccessSummary(
                status: AccessStatus.ok,
                accountId: '901',
                capabilityIds: ['static-data.admin'],
                managesGroups: false,
                ordinaryCapabilities: [],
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(f.count('operation'), 2);
          f.status.complete(_status(_newer, _older));
          resumed.complete(
            adminReply(
              AdminOperationAnswer(state: AdminOperationReadState.running),
            ),
          );
          await tester.pumpAndSettle();
        },
      );
    },
  );

  testWidgets(
    'A replacement viewer does not follow the earlier admitted update',
    (tester) async {
      final send = Completer<http.Response>();
      final reads = Completer<http.Response>();
      await withInstallAdmin(
        tester,
        location: _page,
        grants: ['static-data.admin'],
        configure: (f) => f.staticOperation = (method, _) => switch (method) {
          'updateNow' => send.future,
          'operation' => reads.future,
          _ => fail('Unexpected: $method'),
        },
        run: (f) async {
          f.status.complete(_status(_newer, _older));
          await tester.pumpAndSettle();
          await _press(tester, 'Update now');
          expect(f.count('updateNow'), 1);
          await f.replaceViewer();
          await tester.pumpAndSettle();
          send.complete(
            adminReply(AdminAnswer(outcome: AdminAnswerOutcome.started)),
          );
          await tester.pumpAndSettle();
          expect(f.count('operation'), 0);
          expect(
            find.text('Updating. This can take a few minutes.'),
            findsNothing,
          );
          reads.complete(
            adminReply(
              AdminOperationAnswer(state: AdminOperationReadState.running),
            ),
          );
        },
      );
    },
  );

  testWidgets('A replacement viewer closes an open rollback question', (
    tester,
  ) async {
    await withInstallAdmin(
      tester,
      location: _page,
      grants: ['static-data.admin'],
      configure: (f) =>
          f.staticOperation = (method, _) =>
              fail('No mutation expected: $method'),
      run: (f) async {
        f.status.complete(_status(_newer, _older));
        await tester.pumpAndSettle();
        await _press(tester, 'Roll back');
        expect(find.byType(AlertDialog), findsOneWidget);
        await f.replaceViewer();
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsNothing);
        expect(f.count('rollBack'), 0);
        f.status.complete(_status(3771204, _newer, revision: 5));
        await tester.pumpAndSettle();
        await _press(tester, 'Roll back');
        expect(
          find.text('Roll back from build 3771204 to build $_newer?'),
          findsOneWidget,
        );
      },
    );
  });

  testWidgets(
    'The active build has no confirmed activation time or previous build',
    (tester) async {
      await withInstallAdmin(
        tester,
        location: _page,
        grants: ['static-data.admin'],
        run: (f) async {
          final base = _status(_newer, null);
          f.status.complete(
            base.copyWith(
              latestSwitch: StaticDataSwitchStatus(
                kind: SdeSwitchKind.forward,
                outcome: SdeSwitchOutcome.failed,
                toBuild: _newer,
                at: f.now,
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('Build $_newer'), findsOneWidget);
          expect(find.textContaining('since'), findsNothing);
          expect(find.text('Roll back'), findsNothing);
          f.shell.container
              .read(serverStaticDataStatusProvider.notifier)
              .refresh();
          f.status.complete(
            base.copyWith(
              latestSwitch: StaticDataSwitchStatus(
                kind: SdeSwitchKind.forward,
                outcome: SdeSwitchOutcome.succeeded,
                toBuild: _newer,
                at: f.now,
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.textContaining('Build $_newer, since'), findsOneWidget);
        },
      );
    },
  );
}
