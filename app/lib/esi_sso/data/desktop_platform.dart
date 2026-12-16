import 'desktop_platform_web.dart'
    if (dart.library.io) 'desktop_platform_io.dart'
    as platform;
import 'native_installation.dart';

/// Whether this runtime supports a local credential holder (ADR 0017).
bool get hasDesktopHolder => platform.hasDesktopHolder;

/// Opens the shared installation on native platforms only.
Future<NativeInstallation?> openNativeInstallation() =>
    platform.openNativeInstallation();
