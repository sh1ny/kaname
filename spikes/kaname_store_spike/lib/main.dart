/// The native app. It runs the workload and shows each step.
///
/// The release builds use it, so that they hold both candidates. The web page
/// is `main_web.dart`.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';

import 'src/native/app_run.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final lines = ValueNotifier('');
  runApp(
    Directionality(
      textDirection: TextDirection.ltr,
      child: ValueListenableBuilder(
        valueListenable: lines,
        builder: (_, text, _) => Text(text),
      ),
    ),
  );
  unawaited(runInApp((line) => lines.value += '$line\n'));
}
