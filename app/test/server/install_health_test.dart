import 'dart:async';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:kaname_app/shell/ui/shell_keys.dart';
import 'package:kaname_client/kaname_client.dart';
import 'package:material_ui/material_ui.dart';

import '../static_data/server_static_data_status_notifier_test.dart'
    show snapshot;
import '../support/install_admin_harness.dart';

const _health = '/admin/health';
const _settings = '/settings/server';

Future<void> _check(WidgetTester tester) async {
  await tester.tap(find.text('Check now'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Install health has a report', (tester) async {
    final sweep = Completer<AffiliationSweepReport>();
    await withInstallAdmin(
      tester,
      location: _health,
      grants: ['access.admin', 'static-data.admin'],
      configure: (f) => f.sweep = () async => adminReply(await sweep.future),
      run: (f) async {
        expect(find.text('No answer yet'), findsOneWidget);
        expect(f.health.calls, 1, reason: 'share the initial public check');
        f.health.answer(f.healthy());
        await tester.pumpAndSettle();
        expect(find.textContaining('Server version 0.2.0'), findsOneWidget);
        expect(find.text('The server reaches Postgres.'), findsOneWidget);
        expect(find.text('The server reaches Redis.'), findsOneWidget);
        f.status.complete(snapshot(build: 3766037));
        sweep.complete(
          AffiliationSweepReport(
            status: AccessStatus.ok,
            phase: AffiliationSweepPhase.completed,
            finishedAt: f.now.subtract(const Duration(minutes: 12)),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.text('Build 3766037 is active. Auto-update is on.'),
          findsOneWidget,
        );
        expect(find.text('Finished'), findsOneWidget);
        expect(find.text('Open Static data'), findsOneWidget);

        f.sweep = null;
        tester
            .widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, 'Check now'),
            )
            .focusNode!
            .requestFocus();
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(find.text('The server reaches Postgres.'), findsOneWidget);
        expect(
          find.text('Build 3766037 is active. Auto-update is on.'),
          findsOneWidget,
        );
        expect(f.health.calls, 2);
        expect(f.status.calls, hasLength(2));
        expect(f.count('affiliationSweep'), 2);
        f.health.answer(f.healthy());
        f.status.complete(snapshot(build: 3771204));
        await tester.pumpAndSettle();
        expect(
          find.text('Build 3771204 is active. Auto-update is on.'),
          findsOneWidget,
        );
        expect(
          find.text('Build 3766037 is active. Auto-update is on.'),
          findsNothing,
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(
          f.health.calls,
          3,
          reason: 'keyboard focus returns to Check now',
        );
        f.health.answer(f.healthy());
        f.status.complete(snapshot(build: 3771204));
        await tester.pumpAndSettle();
      },
    );
  });

  testWidgets(
    'Phone Install health focuses its only heading and uses tall actions',
    (tester) async {
      await withInstallAdmin(
        tester,
        location: _health,
        size: const Size(390, 844),
        grants: ['access.admin', 'static-data.admin'],
        run: (f) async {
          f.health.answer(f.healthy());
          f.status.complete(snapshot(build: 3766037));
          await tester.pumpAndSettle();
          final title = find.byKey(ShellKeys.pageTitle);
          expect(find.text('Install health'), findsOneWidget);
          expect(Focus.of(tester.element(title)).hasPrimaryFocus, isTrue);
          final check = tester.getSize(
            find.widgetWithText(OutlinedButton, 'Check now'),
          );
          final builds = tester.getSize(
            find.widgetWithText(OutlinedButton, 'Open Static data'),
          );
          expect(check.height, greaterThanOrEqualTo(48));
          expect(check.width, greaterThan(350));
          expect(builds.height, greaterThanOrEqualTo(48));
        },
      );
    },
  );

  testWidgets('Install health without static-data control', (tester) async {
    await withInstallAdmin(
      tester,
      location: _health,
      run: (f) async {
        f.health.answer(f.healthy());
        await tester.pumpAndSettle();
        f.status.complete(snapshot());
        await tester.pumpAndSettle();
        expect(find.text('Not imported'), findsOneWidget);
        expect(find.textContaining('Ask a static-data admin.'), findsOneWidget);
        expect(find.text('Open Static data'), findsNothing);
        expect(find.text('Update now'), findsNothing);
        expect(find.text('Open EVE requests'), findsNothing);
      },
    );
  });

  testWidgets('Install checks return different outcomes', (tester) async {
    await withInstallAdmin(
      tester,
      location: _health,
      run: (f) async {
        expect(find.text('No answer yet'), findsOneWidget);
        f.health.answer(
          HealthReport(
            version: '0.2.0',
            postgres: DependencyStatus.up,
            redis: DependencyStatus.down,
          ),
        );
        await tester.pumpAndSettle();
        f.status.fail();
        await tester.pumpAndSettle();
        expect(
          find.textContaining("The server can't reach Redis."),
          findsOneWidget,
        );
        expect(find.text('Not known'), findsOneWidget);
        expect(find.text('Not set up'), findsOneWidget);
        expect(
          find.text('Kaname got no answer from the server.'),
          findsNothing,
        );
        f.sweep = () => adminReply({}, status: 500);
        await _check(tester);
        f.health.fail(StateError('private dependency address'));
        f.status.fail();
        await tester.pumpAndSettle();
        expect(
          find.text('Kaname got no answer from the server.'),
          findsOneWidget,
        );
        expect(find.textContaining('Last tried'), findsOneWidget);
        expect(find.text('private dependency address'), findsNothing);
        expect(find.text('Down'), findsNothing);
        expect(find.text('Server version 0.2.0'), findsNothing);
      },
    );
  });

  testWidgets('Database failure prevents confirming access', (tester) async {
    final renewed = Completer<AccessSummary>();
    await withInstallAdmin(
      tester,
      location: _health,
      run: (f) async {
        f.health.answer(f.healthy());
        await tester.pumpAndSettle();
        f.status.complete(snapshot(build: 3766037));
        await tester.pumpAndSettle();
        f.summary = () async => adminReply(await renewed.future);
        await _check(tester);
        f.health.answer(
          HealthReport(
            version: '0.2.0',
            postgres: DependencyStatus.down,
            redis: DependencyStatus.up,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('The server reaches Postgres.'), findsNothing);
        expect(find.textContaining('Build 3766037 is active.'), findsNothing);
        expect(find.text('Check now'), findsNothing);
        renewed.complete(
          AccessSummary(
            status: AccessStatus.unavailable,
            capabilityIds: [],
            managesGroups: false,
            ordinaryCapabilities: [],
          ),
        );
        await tester.pumpAndSettle();
        expect(
          f.health.calls,
          2,
          reason: 'a recheck of rights is not another health check',
        );
        expect(
          f.shell.router.routerDelegate.currentConfiguration.uri.path,
          _health,
        );
        expect(find.text('Cache'), findsNothing);
        f.shell.router.go(_settings);
        await tester.pumpAndSettle();
        expect(find.text("Part of this server isn't working."), findsOneWidget);
        expect(find.text('Open Install health'), findsNothing);
      },
    );
  });

  testWidgets('Recovered access reads both tiles under its fresh grant', (
    tester,
  ) async {
    final renewed = Completer<AccessSummary>();
    final supersededSweep = Completer<AffiliationSweepReport>();
    final currentSweep = Completer<AffiliationSweepReport>();
    await withInstallAdmin(
      tester,
      location: _health,
      configure: (f) =>
          f.sweep = () async => adminReply(await supersededSweep.future),
      run: (f) async {
        f.summary = () async => adminReply(await renewed.future);
        f.health.answer(
          HealthReport(
            version: '0.2.0',
            postgres: DependencyStatus.down,
            redis: DependencyStatus.up,
          ),
        );
        await tester.pumpAndSettle();
        f.status.complete(snapshot(build: 3766037));
        supersededSweep.complete(
          AffiliationSweepReport(status: AccessStatus.denied),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('Build 3766037 is active.'), findsNothing);
        expect(find.text('Check now'), findsNothing);

        f.sweep = () async => adminReply(await currentSweep.future);
        renewed.complete(
          AccessSummary(
            status: AccessStatus.ok,
            accountId: '901',
            capabilityIds: ['access.admin'],
            managesGroups: true,
            ordinaryCapabilities: [],
          ),
        );
        await tester.pumpAndSettle();
        expect(f.health.calls, 1);
        expect(f.status.calls, hasLength(2));
        expect(f.count('affiliationSweep'), 2);
        expect(find.textContaining('Build 3766037 is active.'), findsNothing);
        f.status.complete(snapshot(build: 3771204));
        currentSweep.complete(
          AffiliationSweepReport(
            status: AccessStatus.ok,
            phase: AffiliationSweepPhase.completed,
            finishedAt: f.now.subtract(const Duration(minutes: 12)),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.text('Build 3771204 is active. Auto-update is on.'),
          findsOneWidget,
        );
        expect(find.text('Finished'), findsOneWidget);
        expect(find.textContaining("can't reach Postgres"), findsOneWidget);
      },
    );
  });

  testWidgets('The sweep read is missing after access was confirmed', (
    tester,
  ) async {
    await withInstallAdmin(
      tester,
      location: _health,
      configure: (f) => f.sweep = () => adminReply({}, status: 500),
      run: (f) async {
        f.health.answer(f.healthy());
        await tester.pumpAndSettle();
        f.status.complete(snapshot(build: 3766037));
        await tester.pumpAndSettle();
        expect(find.text('Not known'), findsOneWidget);
        expect(find.text('The server reaches Postgres.'), findsOneWidget);
        f.sweep = () =>
            adminReply(AffiliationSweepReport(status: AccessStatus.denied));
        f.summary = () => adminReply(
          AccessSummary(
            status: AccessStatus.ok,
            accountId: '901',
            capabilityIds: [],
            managesGroups: false,
            ordinaryCapabilities: [],
          ),
        );
        await _check(tester);
        expect(find.text('The server reaches Postgres.'), findsNothing);
        expect(find.text('Check now'), findsNothing);
      },
    );
  });

  for (final (phase, shown, detail) in [
    (
      AffiliationSweepPhase.notYetRun,
      'Not run yet',
      "It hasn't run since the server started.",
    ),
    (AffiliationSweepPhase.running, 'Running', 'Started 2 minutes ago.'),
    (
      AffiliationSweepPhase.completedWithIssues,
      'Some skipped',
      'The next run tries them again.',
    ),
    (AffiliationSweepPhase.failed, 'Failed', 'The next run starts over.'),
    (AffiliationSweepPhase.interrupted, 'Failed', 'The next run starts over.'),
  ]) {
    testWidgets('Install health reports ${phase.name} on a phone', (
      tester,
    ) async {
      await withInstallAdmin(
        tester,
        location: _health,
        size: const Size(390, 844),
        configure: (f) => f.sweep = () => adminReply(
          AffiliationSweepReport(
            status: AccessStatus.ok,
            phase: phase,
            startedAt: phase == AffiliationSweepPhase.notYetRun
                ? null
                : f.now.subtract(const Duration(minutes: 2)),
            finishedAt:
                phase == AffiliationSweepPhase.running ||
                    phase == AffiliationSweepPhase.notYetRun
                ? null
                : f.now.subtract(const Duration(minutes: 1)),
          ),
        ),
        run: (f) async {
          f.health.answer(f.healthy());
          f.status.complete(snapshot(build: 3766037));
          await tester.pumpAndSettle();
          expect(find.text(shown), findsOneWidget);
          expect(find.textContaining(detail), findsOneWidget);
          if (phase == AffiliationSweepPhase.completedWithIssues ||
              phase == AffiliationSweepPhase.failed ||
              phase == AffiliationSweepPhase.interrupted) {
            expect(find.textContaining('once an hour'), findsNothing);
          }
        },
      );
    });
  }

  testWidgets('A rollback failure is not an update failure on Install health', (
    tester,
  ) async {
    await withInstallAdmin(
      tester,
      location: _health,
      run: (f) async {
        f.health.answer(f.healthy());
        final failed = StaticDataSwitchStatus(
          kind: SdeSwitchKind.rollback,
          outcome: SdeSwitchOutcome.failed,
          toBuild: 3759120,
          at: f.now,
        );
        final status = snapshot(build: 3766037);
        f.status.complete(status.copyWith(latestSwitch: failed));
        await tester.pumpAndSettle();
        expect(find.text('Last update failed'), findsNothing);
        expect(
          find.text('Build 3766037 is active. Auto-update is on.'),
          findsOneWidget,
        );

        await _check(tester);
        f.health.answer(f.healthy());
        f.status.complete(
          status.copyWith(
            latestSwitch: failed.copyWith(kind: SdeSwitchKind.forward),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Last update failed'), findsOneWidget);
      },
    );
  });

  testWidgets('Attention to static data follows the observed latest status', (
    tester,
  ) async {
    await withInstallAdmin(
      tester,
      location: _health,
      grants: ['access.admin', 'static-data.admin'],
      run: (f) async {
        f.health.answer(f.healthy());
        f.status.complete(
          snapshot(build: 3766037, staged: 3771204).copyWith(autoUpdate: false),
        );
        await tester.pumpAndSettle();
        expect(find.text('Newer build waiting'), findsOneWidget);
        expect(
          find.text(
            'Build 3766037 is active. Build 3771204 is ready, and auto-update is off.',
          ),
          findsOneWidget,
        );

        await _check(tester);
        f.health.answer(f.healthy());
        f.status.complete(
          snapshot(build: 3766037).copyWith(
            latestCheck: StaticDataCheckStatus(
              checkedAt: f.now,
              outcome: SdeCheckOutcome.failed,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Last update failed'), findsOneWidget);
        expect(
          find.textContaining('Build 3766037 is still active.'),
          findsOneWidget,
        );

        await _check(tester);
        f.health.answer(f.healthy());
        f.status.complete(
          snapshot(build: 3766037).copyWith(settlementStuck: true),
        );
        await tester.pumpAndSettle();
        expect(find.text('Restart needed'), findsOneWidget);
        expect(
          find.text('Work on static data is stuck. Restart the server.'),
          findsOneWidget,
        );
        expect(find.text('Last update failed'), findsNothing);
      },
    );
  });

  testWidgets(
    'A late sweep from a previous viewer cannot replace the current report',
    (tester) async {
      final oldSweep = Completer<AffiliationSweepReport>();
      await withInstallAdmin(
        tester,
        location: _health,
        configure: (f) =>
            f.sweep = () async => adminReply(await oldSweep.future),
        run: (f) async {
          f.health.answer(f.healthy());
          f.status.complete(snapshot(build: 3766037));
          await tester.pumpAndSettle();
          f.sweep = null;
          await f.replaceViewer();
          await tester.pumpAndSettle();
          expect(f.count('affiliationSweep'), 2);
          f.health.answer(f.healthy());
          f.status.complete(snapshot(build: 3771204));
          await tester.pumpAndSettle();
          oldSweep.complete(
            AffiliationSweepReport(
              status: AccessStatus.ok,
              phase: AffiliationSweepPhase.completed,
              finishedAt: f.now,
            ),
          );
          await tester.pumpAndSettle();
          expect(
            find.text('Build 3771204 is active. Auto-update is on.'),
            findsOneWidget,
          );
          expect(
            find.text('Build 3766037 is active. Auto-update is on.'),
            findsNothing,
          );
          expect(find.text('Not set up'), findsOneWidget);
          expect(find.text('Finished'), findsNothing);
        },
      );
    },
  );

  testWidgets('Check now in search opens Install health and makes one check', (
    tester,
  ) async {
    await withInstallAdmin(
      tester,
      location: _settings,
      run: (f) async {
        f.health.answer(f.healthy());
        await tester.pumpAndSettle();
        expect(find.text('Open Install health'), findsOneWidget);
        await tester.enterText(find.byType(EditableText), 'check now');
        await tester.pumpAndSettle();
        await tester.tap(find.text('Check now'));
        await tester.pumpAndSettle();
        expect(
          f.shell.router.routerDelegate.currentConfiguration.uri.path,
          _health,
        );
        expect(f.health.calls, 2);
        expect(f.count('affiliationSweep'), 1);
      },
    );
  });
}
