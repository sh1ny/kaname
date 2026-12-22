import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kaname_store_spike/src/native/app_run.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'both candidates pass every step',
    // It only stops a hang; every step has its own, shorter limit.
    timeout: const Timeout(Duration(minutes: 30)),
    (tester) async {
      // The host reads the reports from the test's output.
      // ignore: avoid_print
      final failures = await tester.runAsync(() => runInApp(print));
      expect(failures, isEmpty);
    },
  );
}
