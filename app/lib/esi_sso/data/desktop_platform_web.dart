import 'native_installation.dart';
import 'native_return.dart';

/// Creates the process listener when a desktop request needs one.
DesktopListener? desktopListener() => null;

/// Web and browser sessions are connected-only.
const hasDesktopHolder = false;

/// No native credential runtime is available on the web.
Future<NativeInstallation?> openNativeInstallation() async => null;
