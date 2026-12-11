import 'window_opener.dart';

/// Native apps open EVE's page with a link instead.
WindowOpener createWindowOpener() => const _NoWindows();

final class _NoWindows implements WindowOpener {
  const _NoWindows();

  @override
  OpenedWindow? open() => null;
}
