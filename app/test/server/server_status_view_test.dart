import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:kaname_app/server/data/server_address.dart';
import 'package:kaname_app/server/logic/server_status.dart';
import 'package:kaname_app/server/ui/server_keys.dart';
import 'package:kaname_client/kaname_client.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump_shell.dart';
import 'fake_server_health.dart';

final _configured = ConfiguredServer(Uri.parse('http://127.0.0.1:8080/api/'));

void main() {
  testWidgets('A pending repeat check retains the accepted local time', (
    tester,
  ) async {
    final fake = FakeServerHealth();
    final first = DateTime.utc(2026, 12, 14, 23, 55);
    var now = first;
    await pumpShell(
      tester,
      location: '/settings/server',
      size: const Size(1440, 900),
      target: _configured,
      health: fake,
      extraOverrides: [serverCheckClockProvider.overrideWithValue(() => now)],
    );
    expect(find.text('Checking'), findsOne);
    expect(find.textContaining('Checked '), findsNothing);
    final report = HealthReport(
      version: '0.1.0',
      postgres: DependencyStatus.up,
      redis: DependencyStatus.up,
    );
    fake.answer(report);
    await tester.pumpAndSettle();
    String shown(DateTime stamp) =>
        'Checked ${DateFormat.yMMMd('en').add_Hm().format(stamp.toLocal())}';
    expect(find.text('Connected'), findsOne);
    expect(find.text(shown(first)), findsOne);
    now = first.add(const Duration(minutes: 10));
    await tester.tap(find.byKey(ServerKeys.checkAgain));
    await tester.pumpAndSettle();
    expect(find.text(shown(first)), findsOne);
    expect(find.text(shown(now)), findsNothing);
    expect(
      tester
          .widget<OutlinedButton>(find.byKey(ServerKeys.checkAgain))
          .onPressed,
      isNull,
    );
    fake.answer(report);
    await tester.pumpAndSettle();
    expect(find.text(shown(now)), findsOne);
    expect(find.text(shown(first)), findsNothing);
    expect(find.byKey(ServerKeys.version), findsNothing);
  });

  testWidgets('Redis down shows a public warning without dependency details', (
    tester,
  ) async {
    final fake = FakeServerHealth();
    await pumpShell(
      tester,
      location: '/settings/server',
      size: const Size(1440, 900),
      target: _configured,
      health: fake,
    );
    fake.answer(
      HealthReport(
        version: '0.1.0',
        postgres: DependencyStatus.up,
        redis: DependencyStatus.down,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Server connected with a dependency down'), findsOne);
    expect(find.text("Part of this server isn't working."), findsOne);
    expect(find.byKey(ServerKeys.postgres), findsNothing);
    expect(find.byKey(ServerKeys.redis), findsNothing);
    expect(find.text('Open Install health'), findsNothing);
    expect(find.byKey(ServerKeys.checkAgain), findsOne);
  });
}
