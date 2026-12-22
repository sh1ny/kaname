// The production start path (`serve`) reads KANAME_PRIVACY_MINIMUM_MEMBERS
// before the pod starts: a valid setting becomes the pod's threshold, and an
// invalid one refuses startup with an error naming the setting. Each test
// passes its own environment; none changes the process's.
library;

import 'package:kaname_server/server.dart' show serve;
import 'package:kaname_server/src/generated/serverpod.dart';
import 'package:kaname_server/src/privacy/privacy_threshold.dart';
import 'package:test/test.dart';

void main() {
  for (final (setting, effective) in [('8', 8), ('', 5)]) {
    test('serve binds the threshold from "$setting" as $effective', () async {
      final pod = _RecordingPod();
      await expectLater(
        serve(pod, environment: {privacyThresholdVariable: setting}),
        throwsA(same(_RecordingPod.stop)),
      );
      expect(pod.started, isTrue, reason: 'startup got as far as pod.start');
      expect(PrivacyThreshold.forPod(pod).minimumMembers, effective);
    });
  }

  for (final setting in ['3', 'five']) {
    test('serve refuses "$setting" before the pod starts', () async {
      final pod = _RecordingPod();
      await expectLater(
        serve(pod, environment: {privacyThresholdVariable: setting}),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains(privacyThresholdVariable),
          ),
        ),
      );
      expect(pod.started, isFalse);
    });
  }
}

/// A pod that records that startup reached [start], then stops it there, so
/// the test needs no database or listener.
final class _RecordingPod extends Serverpod {
  _RecordingPod() : super(['--mode', 'test']);

  static final Exception stop = Exception('stopped at pod.start');

  bool started = false;

  @override
  Future<void> start({bool runInGuardedZone = true}) async {
    started = true;
    throw stop;
  }
}
