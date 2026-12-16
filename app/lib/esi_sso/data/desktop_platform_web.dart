import 'native_installation.dart';

/// Web and browser sessions are connected-only.
const hasDesktopHolder = false;

/// No native credential runtime is available on the web.
Future<NativeInstallation?> openNativeInstallation() async => null;
