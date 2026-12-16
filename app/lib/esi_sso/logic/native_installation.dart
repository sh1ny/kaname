import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../data/native_installation.dart';

/// Shared by the address owner, desktop holder and connected account.
final nativeInstallationProvider = Provider<NativeInstallation?>((_) => null);

/// Each configured native target gets an independent, disposable transport.
final connectedTransportProvider = Provider<http.Client Function()>(
  (_) => http.Client.new,
);
