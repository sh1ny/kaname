/// The web page. `tool/run_web.dart` drives it.
library;

import 'dart:convert';
import 'dart:js_interop';

import 'package:flutter/widgets.dart';

import 'src/web/page_run.dart';

/// Takes a command as JSON and promises its answer as JSON.
@JS('spikeRun')
external set _spikeRun(JSFunction run);

void main() {
  runApp(
    const Directionality(
      textDirection: TextDirection.ltr,
      child: Text('Store spike'),
    ),
  );
  final page = PageRun();
  _spikeRun = (JSString command) {
    return page
        .run(jsonDecode(command.toDart) as Map<String, Object?>)
        .then((answer) => jsonEncode(answer).toJS)
        .toJS;
  }.toJS;
}
