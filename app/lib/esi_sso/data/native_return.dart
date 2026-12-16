import 'package:kaname_esi_sso/kaname_esi_sso.dart';

/// The two untrusted values delivered by the OS or loopback. A proof never
/// crosses this boundary. In particular, do not stringify a returned URL.
final class NativeAnswer {
  NativeAnswer._(this.id, this.code);

  /// Identifies a candidate wait, not an account.
  final String id;

  /// One-use answer to send only with the proof of that wait.
  final String code;

  static final _query = RegExp(
    r'^attempt=([A-Za-z0-9_-]{43})&code=([A-Za-z0-9_-]{22})$',
  );

  /// Validates the literal form before any URI normalization or decoding.
  static NativeAnswer? parse(String target, {required String prefix}) {
    if (target.length > 256 || !target.startsWith(prefix)) return null;
    final match = _query.firstMatch(target.substring(prefix.length));
    return match == null ? null : NativeAnswer._(match[1]!, match[2]!);
  }
}

/// One desktop listener per process. The owner alone decides whether an
/// answer matches, is usable and what a browser may be told.
abstract interface class DesktopListener {
  /// Bind before starting approval. Later waits share the same port.
  Future<int> listen(DateTime until);

  /// Replace the previous recipient without retaining any earlier proof.
  void arm(
    String id,
    Future<NativeReturnPage> Function(NativeAnswer) receive, {
    required bool signingIn,
  });

  /// Stop delivering to this wait without closing still-live browser tabs.
  void retire(String id);

  /// Discard all callbacks and close the listening socket on process exit.
  Future<void> close();
}
