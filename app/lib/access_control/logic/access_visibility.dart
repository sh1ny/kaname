import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The original bookmark, resolved only once the sign-in gate opens.
const accessManagementPath = '/settings/access';

/// Groups and access, the first Corp page.
const corpPath = '/corp/access';

/// Sharing policy, the second Corp page.
const sharingPolicyPath = '/corp/sharing-policy';

/// Whether [path] is one of the Corp pages, with or without a chosen group.
bool isCorpDestination(String path) =>
    path == corpPath ||
    path.startsWith('$corpPath?group=') ||
    path == sharingPolicyPath;

/// Canonical group key, or the empty string for a malformed selection.
String? corpGroup(Uri uri) {
  final keys = uri.queryParametersAll['group'];
  if (keys == null) return null;
  if (keys.length != 1) return '';
  final key = keys.single;
  if (!_positive.hasMatch(key) ||
      key.length > 19 ||
      (key.length == 19 && key.compareTo('9223372036854775807') > 0)) {
    return '';
  }
  return key;
}

final _positive = RegExp(r'^[1-9][0-9]*$');

/// Ignore unrelated query and fragment changes when rechecking authority.
String accessDestination(Uri uri) {
  if (uri.path == corpPath) {
    final key = corpGroup(uri);
    if (key != null) return '$corpPath?group=$key';
  }
  return uri.path;
}

/// The Admin area landing, which waits for the current viewer's grants.
const adminLandingPath = '/admin';

/// Whether visiting [path] requires fresh access confirmation.
bool isAccessDestination(String path) =>
    isCorpDestination(path) ||
    path == adminLandingPath ||
    path.startsWith('$adminLandingPath/');

/// The current visible route, or null when the app or the gate hides it.
final connectedAccessVisibilityProvider =
    NotifierProvider<ConnectedAccessVisibility, String?>(
      ConnectedAccessVisibility.new,
    );

/// Records route changes without coupling access refresh to widget lifetimes.
final class ConnectedAccessVisibility extends Notifier<String?> {
  @override
  String? build() => null;

  /// Sets the visible route's path, dropping query and fragment changes.
  void show(String? path) {
    if (path != state) state = path;
  }
}
